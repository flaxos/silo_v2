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
var did_recompute: bool = false
var _feeder_cache: Dictionary = {} # room_id -> eq_id (cleared on configure)
var _last_power_sig: int = -1
var _any_breaker_overloaded: bool = false


func configure(blueprint: Dictionary) -> void:
	edges.clear()
	room_lighting_breaker.clear()
	room_light_mw.clear()
	tripped_breakers.clear()
	islands.clear()
	last_trip_events.clear()
	did_recompute = false
	_feeder_cache.clear()
	_last_power_sig = -1
	_any_breaker_overloaded = false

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


func get_downstream_equipment(start_eq_id: String) -> Array[String]:
	## Pure wiring-diagram BFS returning all equipment IDs downstream of start_eq_id (zero epistemic leak).
	var out: Array[String] = []
	var visited: Dictionary = {start_eq_id: true}
	var q: Array[String] = [start_eq_id]
	var head := 0
	while head < q.size():
		var cur := q[head]
		head += 1
		for eg in edges:
			if str(eg["from_eq"]) == cur:
				var nxt := str(eg["to_eq"])
				if not visited.has(nxt):
					visited[nxt] = true
					out.append(nxt)
					q.append(nxt)
	return out


func solve(sim_dt: float, equipment: EquipmentStore, rooms: Dictionary, room_order: Array[String]) -> void:
	last_trip_events.clear()
	# Fast steady-state dirty-signature check: skip full graph BFS when topology/faults/breakers unchanged & no overload timer active!
	if sim_dt > 0.0 and not _any_breaker_overloaded and _last_power_sig != -1 and not islands.is_empty():
		var psig := _compute_power_sig(equipment)
		if psig == _last_power_sig:
			did_recompute = false
			return
	did_recompute = true
	_solve_pass(sim_dt, equipment, rooms, room_order, true)
	if not last_trip_events.is_empty():
		# Immediate re-solve after any breaker trip so downstream rooms darken on the exact same tick!
		_solve_pass(0.0, equipment, rooms, room_order, false)
		equipment.refresh_all_states()
	elif sim_dt <= 0.0:
		equipment.refresh_all_states()
	_last_power_sig = _compute_power_sig(equipment)


func _compute_power_sig(equipment: EquipmentStore) -> int:
	var sig := edges.size() * 31 + equipment.order.size() * 13
	for iid in equipment.order:
		var inst: Dictionary = equipment.instances[iid]
		var bits := (1 if bool(inst["isolated"]) else 0)
		bits |= (2 if bool(inst["breaker_closed"]) else 0)
		bits |= (4 if bool(inst["breaker_tripped"]) else 0)
		var comps: Dictionary = inst["components"]
		var shift := 3
		for cid in inst["component_order"]:
			var fs := str(comps[cid]["fault_state"])
			var code := 0 if fs == EquipmentStore.COMP_NOMINAL else (1 if fs == EquipmentStore.COMP_DEGRADED else 2)
			bits |= (code << shift)
			shift += 2
		sig = (sig * 131 + bits + 7) & 0x7FFFFFFF
	return sig


func _solve_pass(
	sim_dt: float,
	equipment: EquipmentStore,
	rooms: Dictionary,
	room_order: Array[String],
	allow_trips: bool
) -> void:
	# 1. Pre-compute conducting flags, own draw MW, and active directed/undirected adjacency ONCE (O(V+E))
	var out_edges: Dictionary = {}
	var undir_adj: Dictionary = {}
	var conducting: Dictionary = {}
	var node_draw: Dictionary = {}
	for iid in equipment.order:
		out_edges[iid] = []
		undir_adj[iid] = []
		var cond := equipment.is_breaker_conducting(iid)
		conducting[iid] = cond
		node_draw[iid] = equipment.get_effective_power_draw_mw(iid) if cond else 0.0

	for edge in edges:
		var u := str(edge["from_eq"])
		var v := str(edge["to_eq"])
		if not conducting.get(u, false) or not conducting.get(v, false):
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
		if not bool(conducting[iid]):
			var cinst: Dictionary = equipment.instances[iid]
			cinst["powered_ratio"] = 0.0
			cinst["last_load_mw"] = 0.0
			continue
		var comp: Array[String] = []
		var q: Array[String] = [iid]
		node_island[iid] = next_island_id
		var qi := 0
		while qi < q.size():
			var cur := q[qi]
			qi += 1
			comp.append(cur)
			for nxt in undir_adj[cur]:
				var ns := str(nxt)
				if not node_island.has(ns):
					node_island[ns] = next_island_id
					q.append(ns)
		islands.append({"id": next_island_id, "nodes": comp, "supply_mw": 0.0, "demand_mw": 0.0, "ratio": 0.0})
		next_island_id += 1

	# 3. Map each room's lighting load to its cached feeding equipment node
	var node_own_mw: Dictionary = node_draw.duplicate()
	for rid in room_order:
		var lbeq := _resolve_room_power_feeder(rid, equipment)
		if not lbeq.is_empty():
			node_own_mw[lbeq] = float(node_own_mw.get(lbeq, 0.0)) + float(room_light_mw.get(rid, 1.5))

	# Memoized subtree MW cache computed lazily per node (O(V+E) total instead of 18x BFS!)
	var subtree_cache: Dictionary = {}

	# 4. Compute per-island supply/demand, downstream breaker loads & overload trips
	total_supply_mw = 0.0
	total_demand_mw = 0.0
	total_allocated_mw = 0.0
	tripped_breakers.clear()
	_any_breaker_overloaded = false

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
		var gqi := 0
		while gqi < gq.size():
			var cur := gq[gqi]
			gqi += 1
			for e in out_edges[cur]:
				var nxt := str(e["to_eq"])
				if not reachable_from_gen.has(nxt):
					reachable_from_gen[nxt] = true
					gq.append(nxt)

		for nid in nodes:
			if reachable_from_gen.has(nid):
				dem += float(node_own_mw.get(nid, 0.0))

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

		for nid in nodes:
			var inst: Dictionary = equipment.instances[nid]
			if str(inst["power_role"]) != "breaker":
				continue
			if not reachable_from_gen.has(nid) or sup <= 0.001:
				inst["last_load_mw"] = 0.0
				inst["overload_timer_s"] = 0.0
				continue
			var down_mw := _sum_downstream_cached(nid, out_edges, node_own_mw, subtree_cache)
			inst["last_load_mw"] = down_mw
			var trip_mw := float(inst["trip_rating_mw"])
			if down_mw > trip_mw + 0.01:
				_any_breaker_overloaded = true
			if allow_trips and sim_dt > 0.0:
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
					if float(inst["overload_timer_s"]) > 0.0:
						_any_breaker_overloaded = true

	for iid in equipment.order:
		if bool(equipment.instances[iid]["breaker_tripped"]):
			tripped_breakers.append(iid)

	# 5. Update edge flow & energization readouts using memoized subtree loads (proportional share for parallel generator feeders!)
	var incoming_gen_supply: Dictionary = {} # to_eq -> total active supply MW of incoming generator edges
	for edge in edges:
		var u := str(edge["from_eq"])
		var v := str(edge["to_eq"])
		if bool(conducting.get(u, false)) and bool(conducting.get(v, false)):
			var s_u := equipment.get_effective_supply_mw(u)
			if s_u > 0.0:
				incoming_gen_supply[v] = float(incoming_gen_supply.get(v, 0.0)) + s_u

	for edge in edges:
		var u := str(edge["from_eq"])
		var v := str(edge["to_eq"])
		if bool(conducting.get(u, false)) and bool(conducting.get(v, false)):
			var p_u := float(equipment.instances[u]["powered_ratio"])
			var p_v := float(equipment.instances[v]["powered_ratio"])
			if p_u > 0.0 and p_v > 0.0:
				var flow := _sum_downstream_cached(v, out_edges, node_own_mw, subtree_cache) * p_v
				var s_u := equipment.get_effective_supply_mw(u)
				var tot_s := float(incoming_gen_supply.get(v, 0.0))
				if s_u > 0.0 and tot_s > s_u + 0.001:
					flow *= (s_u / tot_s)
				edge["energized"] = true
				edge["flow_mw"] = flow
				edge["load_ratio"] = flow / maxf(float(edge["rated_mw"]), 0.01)
				continue
		edge["energized"] = false
		edge["flow_mw"] = 0.0
		edge["load_ratio"] = 0.0

	# 6. Authoritatively set each room's power_state from its cached wired feeder
	for rid in room_order:
		if not rooms.has(rid):
			continue
		var rdata: Dictionary = rooms[rid]
		var feeder := _resolve_room_power_feeder(rid, equipment)
		var r_ratio := 0.0
		if not feeder.is_empty() and bool(conducting.get(feeder, false)):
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
	if _feeder_cache.has(room_id):
		return str(_feeder_cache[room_id])
	var res := ""
	if room_lighting_breaker.has(room_id):
		res = str(room_lighting_breaker[room_id])
	else:
		for iid in equipment.order:
			var inst: Dictionary = equipment.instances[iid]
			if str(inst["room_id"]) == room_id and str(inst["power_role"]) != "none":
				res = iid
				break
	_feeder_cache[room_id] = res
	return res


func _sum_downstream_cached(
	root_id: String,
	out_edges: Dictionary,
	node_own_mw: Dictionary,
	cache: Dictionary
) -> float:
	if cache.has(root_id):
		return float(cache[root_id])
	var visited: Dictionary = {root_id: true}
	var queue: Array[String] = [root_id]
	var total := 0.0
	var qi := 0
	while qi < queue.size():
		var cur := queue[qi]
		qi += 1
		total += float(node_own_mw.get(cur, 0.0))
		for e in out_edges.get(cur, []):
			var nxt := str(e["to_eq"])
			if not visited.has(nxt):
				visited[nxt] = true
				queue.append(nxt)
	cache[root_id] = total
	return total
