class_name PowerNetworkSim
extends RefCounted
## O(V + E) deterministic directed supply & breaker island solver (ADR-032).
## Enforces single-source MW conservation, disconnected-island 0 MW isolation,
## sustained-overload breaker trips (> trip_delay_s), and authoritative room power states.

const POWERED_THRESHOLD := 0.92
const BROWNOUT_THRESHOLD := 0.45

var edges: Array[Dictionary] = []
var room_lighting_breaker: Dictionary = {} # room_id -> eq_id
var room_light_mw: Dictionary = {} # room_id -> float

var total_supply_mw: float = 0.0
var total_demand_mw: float = 0.0
var total_allocated_mw: float = 0.0
var tripped_breakers: Array[String] = []
var islands: Array[Dictionary] = []
var last_trip_events: Array[Dictionary] = []


func configure(blueprint: Dictionary) -> void:
	edges.clear()
	room_lighting_breaker.clear()
	room_light_mw.clear()
	tripped_breakers.clear()
	islands.clear()
	last_trip_events.clear()

	var nets: Dictionary = blueprint.get("networks", {})
	for raw_e in nets.get("power", []):
		if not (raw_e is Dictionary):
			continue
		var eg := raw_e as Dictionary
		edges.append({
			"edge_id": str(eg.get("edge_id", "")),
			"from_eq": str(eg.get("from_eq", "")),
			"from_port": str(eg.get("from_port", "pwr_out")),
			"to_eq": str(eg.get("to_eq", "")),
			"to_port": str(eg.get("to_port", "pwr_in")),
			"rated_mw": maxf(float(eg.get("rated_mw", 24.0)), 1.0),
			"flow_mw": 0.0,
			"load_ratio": 0.0,
			"energized": false,
		})

	for r in blueprint.get("rooms", []):
		if not (r is Dictionary):
			continue
		var rd := r as Dictionary
		var rid := str(rd.get("id", ""))
		if rid.is_empty():
			continue
		room_light_mw[rid] = maxf(float(rd.get("room_light_mw", 1.5)), 0.0)
		var lbeq := str(rd.get("lighting_breaker_eq", ""))
		if not lbeq.is_empty():
			room_lighting_breaker[rid] = lbeq


func solve(sim_dt: float, equipment: EquipmentStore, rooms: Dictionary, room_order: Array[String]) -> void:
	last_trip_events.clear()
	_solve_pass(sim_dt, equipment, rooms, room_order, true)
	if not last_trip_events.is_empty():
		# Immediate re-solve after any breaker trip so downstream rooms darken on the exact same tick!
		_solve_pass(0.0, equipment, rooms, room_order, false)
	equipment.refresh_all_states()


func _solve_pass(
	sim_dt: float,
	equipment: EquipmentStore,
	rooms: Dictionary,
	room_order: Array[String],
	allow_trips: bool
) -> void:
	# 1. Build active directed & undirected adjacency strictly across conducting nodes
	var out_edges: Dictionary = {}
	var undir_adj: Dictionary = {}
	for iid in equipment.order:
		out_edges[iid] = []
		undir_adj[iid] = []

	for edge in edges:
		var u := str(edge["from_eq"])
		var v := str(edge["to_eq"])
		if not equipment.instances.has(u) or not equipment.instances.has(v):
			continue
		if not equipment.is_breaker_conducting(u) or not equipment.is_breaker_conducting(v):
			continue
		(out_edges[u] as Array).append(edge)
		(undir_adj[u] as Array).append(v)
		(undir_adj[v] as Array).append(u)

	# 2. Partition conducting nodes into connected electrical islands via BFS
	var node_island: Dictionary = {}
	islands.clear()
	var next_island_id := 0
	for iid in equipment.order:
		if node_island.has(iid):
			continue
		if not equipment.is_breaker_conducting(iid):
			equipment.instances[iid]["powered_ratio"] = 0.0
			equipment.instances[iid]["last_load_mw"] = 0.0
			continue
		var comp: Array[String] = []
		var q: Array[String] = [iid]
		node_island[iid] = next_island_id
		while not q.is_empty():
			var cur: String = q.pop_front()
			comp.append(cur)
			for nxt in undir_adj[cur]:
				var ns := str(nxt)
				if not node_island.has(ns):
					node_island[ns] = next_island_id
					q.append(ns)
		islands.append({"id": next_island_id, "nodes": comp, "supply_mw": 0.0, "demand_mw": 0.0, "ratio": 0.0})
		next_island_id += 1

	# 3. Map each room's lighting load to its feeding equipment node
	var node_room_light_mw: Dictionary = {}
	for rid in room_order:
		var lbeq := _resolve_room_power_feeder(rid, equipment)
		if not lbeq.is_empty():
			node_room_light_mw[lbeq] = float(node_room_light_mw.get(lbeq, 0.0)) + float(room_light_mw.get(rid, 1.5))

	# 4. Compute per-island supply/demand, downstream breaker loads & overload trips
	total_supply_mw = 0.0
	total_demand_mw = 0.0
	total_allocated_mw = 0.0
	tripped_breakers.clear()

	for isl in islands:
		var nodes: Array = isl["nodes"]
		var sup := 0.0
		var dem := 0.0
		var reachable_from_gen: Dictionary = {}
		var gq: Array[String] = []
		for nid in nodes:
			var s_mw := equipment.get_effective_supply_mw(nid)
			if s_mw > 0.0:
				sup += s_mw
				reachable_from_gen[nid] = true
				gq.append(nid)
		# Only nodes downstream of an active generator receive power (directed supply semantics!)
		while not gq.is_empty():
			var cur: String = gq.pop_front()
			for e in out_edges.get(cur, []):
				var nxt := str(e["to_eq"])
				if not reachable_from_gen.has(nxt):
					reachable_from_gen[nxt] = true
					gq.append(nxt)

		for nid in nodes:
			if reachable_from_gen.has(nid):
				dem += equipment.get_effective_power_draw_mw(nid) + float(node_room_light_mw.get(nid, 0.0))

		var ratio := clampf(sup / maxf(dem, 0.001), 0.0, 1.0) if sup > 0.001 else 0.0
		if sup > 0.001 and dem <= 0.001:
			ratio = 1.0
		isl["supply_mw"] = sup
		isl["demand_mw"] = dem
		isl["ratio"] = ratio
		total_supply_mw += sup
		total_demand_mw += dem
		total_allocated_mw += minf(sup, dem)

		for nid in nodes:
			var inst: Dictionary = equipment.instances[nid]
			inst["powered_ratio"] = ratio if reachable_from_gen.has(nid) else 0.0

		# Compute downstream load for each breaker in this energized island
		for nid in nodes:
			var inst: Dictionary = equipment.instances[nid]
			if str(inst["power_role"]) != "breaker":
				continue
			if not reachable_from_gen.has(nid) or sup <= 0.001:
				inst["last_load_mw"] = 0.0
				inst["overload_timer_s"] = 0.0
				continue
			var down_mw := _sum_downstream_live_mw(nid, out_edges, equipment, node_room_light_mw)
			inst["last_load_mw"] = down_mw
			if allow_trips and sim_dt > 0.0:
				var trip_mw := float(inst["trip_rating_mw"])
				if down_mw > trip_mw + 0.01:
					inst["overload_timer_s"] = float(inst["overload_timer_s"]) + sim_dt
					if float(inst["overload_timer_s"]) >= float(inst["trip_delay_s"]):
						inst["breaker_tripped"] = true
						inst["breaker_closed"] = false
						inst["overload_timer_s"] = 0.0
						last_trip_events.append({
							"eq_id": nid,
							"room_id": str(inst["room_id"]),
							"load_mw": down_mw,
							"trip_rating_mw": trip_mw,
						})
				else:
					inst["overload_timer_s"] = maxf(0.0, float(inst["overload_timer_s"]) - sim_dt * 1.5)

	for iid in equipment.order:
		if bool(equipment.instances[iid]["breaker_tripped"]):
			tripped_breakers.append(iid)

	# 5. Update edge flow & energization readouts
	for edge in edges:
		var u := str(edge["from_eq"])
		var v := str(edge["to_eq"])
		if equipment.is_breaker_conducting(u) and equipment.is_breaker_conducting(v):
			var p_u := float(equipment.instances[u]["powered_ratio"])
			var p_v := float(equipment.instances[v]["powered_ratio"])
			if p_u > 0.0 and p_v > 0.0:
				var flow := _sum_downstream_live_mw(v, out_edges, equipment, node_room_light_mw) * p_v
				edge["energized"] = true
				edge["flow_mw"] = flow
				edge["load_ratio"] = flow / maxf(float(edge["rated_mw"]), 0.01)
				continue
		edge["energized"] = false
		edge["flow_mw"] = 0.0
		edge["load_ratio"] = 0.0

	# 6. Authoritatively set each room's power_state from its wired feeder
	for rid in room_order:
		if not rooms.has(rid):
			continue
		var rdata: Dictionary = rooms[rid]
		var feeder := _resolve_room_power_feeder(rid, equipment)
		var r_ratio := 0.0
		if not feeder.is_empty() and equipment.instances.has(feeder) and equipment.is_breaker_conducting(feeder):
			r_ratio = float(equipment.instances[feeder]["powered_ratio"])
		var pstate := WorldState.POWER_BLACKOUT
		if r_ratio >= POWERED_THRESHOLD:
			pstate = WorldState.POWER_POWERED
		elif r_ratio >= BROWNOUT_THRESHOLD:
			pstate = WorldState.POWER_BROWNOUT
		rdata["power_state"] = pstate
		rdata["power_ratio"] = r_ratio
		rdata["breaker_cut"] = (pstate == WorldState.POWER_BLACKOUT)


func _resolve_room_power_feeder(room_id: String, equipment: EquipmentStore) -> String:
	if room_lighting_breaker.has(room_id):
		return str(room_lighting_breaker[room_id])
	for iid in equipment.order:
		var inst: Dictionary = equipment.instances[iid]
		if str(inst["room_id"]) == room_id and str(inst["power_role"]) != "none":
			return iid
	return ""


func _sum_downstream_live_mw(
	root_id: String,
	out_edges: Dictionary,
	equipment: EquipmentStore,
	node_room_light_mw: Dictionary
) -> float:
	var visited: Dictionary = {root_id: true}
	var queue: Array[String] = [root_id]
	var total := 0.0
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		total += equipment.get_effective_power_draw_mw(cur) + float(node_room_light_mw.get(cur, 0.0))
		for e in out_edges.get(cur, []):
			var nxt := str(e["to_eq"])
			if not visited.has(nxt):
				visited[nxt] = true
				queue.append(nxt)
	return total
