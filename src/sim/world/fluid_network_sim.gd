class_name FluidNetworkSim
extends RefCounted
## O(V + E) deterministic directed water pressure, cistern buffer, filtration & leak solver (V3-7 / Phase P6A).
## Reuses the exact same port-graph vocabulary as PowerNetworkSim and DataNetworkSim (ADR-032, ADR-045):
## - Strict L/min supply conservation across disconnected pipe islands (disconnected island = 0 L/min).
## - Powered pumps pressurize downstream pipes; failed impeller seals create real water leaks & pressure drops.
## - Pressurized cisterns refill on surplus and buffer pressure when pumps fail or trip offline.
## - Filtration banks purify raw water; shutoff valves isolate downstream leaking/unfiltered branches.
## - Zero SceneTree dependencies; fast dirty-signature skip when steady-state.

const PRESSURE_NOMINAL := 80.0
const PRESSURE_LOW := 45.0
const RAW_WATER_PURITY := 68.0
const FILTERED_PURITY := 98.0
const FAILED_FILTER_PURITY := 52.0
const FAILED_SEAL_LEAK_LPM := 14.0
const DEGRADED_SEAL_LEAK_LPM := 4.0
const ROOM_DOMESTIC_DRAW_LPM := 2.5
const CISTERN_PACE_MULT := 4.0

var edges: Array[Dictionary] = []
var room_water_feeder: Dictionary = {} # room_id -> eq_id
var room_water_pressure: Dictionary = {} # room_id -> float (0..100)
var room_water_purity: Dictionary = {} # room_id -> float (0..100)
var room_water_leak: Dictionary = {} # room_id -> bool

var has_water_network: bool = false
var total_supply_lpm: float = 0.0
var total_demand_lpm: float = 0.0
var total_allocated_lpm: float = 0.0
var total_leak_lpm: float = 0.0
var avg_water_pressure_pct: float = 100.0
var avg_water_purity_pct: float = 100.0
var active_leak_count: int = 0
var islands: Array[Dictionary] = []
var did_recompute: bool = false

var _feeder_cache: Dictionary = {}
var _last_sig: int = -1
var _has_active_cisterns: bool = false
var _cistern_step_rates_lpm: Dictionary = {}


func configure(blueprint: Dictionary, room_order: Array[String], rooms: Dictionary) -> void:
	edges.clear()
	room_water_feeder.clear()
	room_water_pressure.clear()
	room_water_purity.clear()
	room_water_leak.clear()
	islands.clear()
	_feeder_cache.clear()
	_last_sig = -1
	_has_active_cisterns = false
	_cistern_step_rates_lpm.clear()
	did_recompute = false

	var nets: Dictionary = blueprint.get("networks", {})
	for raw_e in nets.get("water", []):
		if not (raw_e is Dictionary):
			continue
		var eg := raw_e as Dictionary
		edges.append({
			"edge_id": str(eg.get("edge_id", "")),
			"from_eq": str(eg.get("from_eq", "")),
			"from_port": str(eg.get("from_port", "water_out")),
			"to_eq": str(eg.get("to_eq", "")),
			"to_port": str(eg.get("to_port", "water_in")),
			"rated_lpm": maxf(float(eg.get("rated_lpm", 48.0)), 1.0),
			"flow_lpm": 0.0,
			"load_ratio": 0.0,
			"pressurized": false,
			"purity_pct": 100.0,
		})

	for r in blueprint.get("rooms", []):
		if not (r is Dictionary):
			continue
		var rd := r as Dictionary
		var rid := str(rd.get("id", ""))
		if rid.is_empty():
			continue
		var wfeq := str(rd.get("water_feeder_eq", ""))
		if not wfeq.is_empty():
			room_water_feeder[rid] = wfeq

	for rid in room_order:
		room_water_pressure[rid] = 100.0
		room_water_purity[rid] = 100.0
		room_water_leak[rid] = false
		if rooms.has(rid):
			rooms[rid]["water_pressure_pct"] = 100.0
			rooms[rid]["water_purity_pct"] = 100.0
			rooms[rid]["water_leak"] = false

	has_water_network = not edges.is_empty()
	total_supply_lpm = 0.0
	total_demand_lpm = 0.0
	total_allocated_lpm = 0.0
	total_leak_lpm = 0.0
	avg_water_pressure_pct = 100.0
	avg_water_purity_pct = 100.0
	active_leak_count = 0


func solve(sim_dt: float, equipment: EquipmentStore, rooms: Dictionary, room_order: Array[String]) -> void:
	if equipment == null or room_order.is_empty():
		return

	# Check whether any water pipes or water-role equipment exist in this blueprint
	var any_water_eq := not edges.is_empty()
	if not any_water_eq:
		for iid in equipment.order:
			if str(equipment.instances[iid].get("water_role", "none")) != "none":
				any_water_eq = true
				break
	has_water_network = any_water_eq
	if not has_water_network:
		did_recompute = false
		avg_water_pressure_pct = 100.0
		avg_water_purity_pct = 100.0
		active_leak_count = 0
		return

	# Fast steady-state skip: update cistern charge/discharge in O(C) without re-running pipe BFS when topology/faults are unchanged
	if sim_dt > 0.0 and _last_sig != -1 and not islands.is_empty():
		var fsig := _compute_fluid_sig(equipment)
		if fsig == _last_sig:
			if not _has_active_cisterns:
				did_recompute = false
				return
			var still_active := false
			var crossed := false
			var dt_scale := (sim_dt / 60.0) * CISTERN_PACE_MULT
			for cid_s in _cistern_step_rates_lpm.keys():
				var ci: Dictionary = equipment.instances.get(cid_s, {})
				if ci.is_empty():
					continue
				var rate_lpm := float(_cistern_step_rates_lpm[cid_s])
				var prev_l := float(ci.get("cistern_stored_l", 0.0))
				var cap_l := float(ci.get("cistern_capacity_l", 400.0))
				var next_l := clampf(prev_l + rate_lpm * dt_scale, 0.0, cap_l)
				ci["cistern_stored_l"] = next_l
				if rate_lpm < 0.0:
					if next_l <= 0.1:
						crossed = true
					else:
						still_active = true
				elif rate_lpm > 0.0 and next_l < cap_l - 0.05:
					still_active = true
			_has_active_cisterns = still_active
			if not crossed:
				_last_sig = _compute_fluid_sig(equipment)
				did_recompute = false
				return
			sim_dt = 0.0 # Already integrated above; recompute downstream collapse cleanly

	did_recompute = true
	_solve_pass(sim_dt, equipment, rooms, room_order)
	_last_sig = _compute_fluid_sig(equipment)


func _compute_fluid_sig(equipment: EquipmentStore) -> int:
	var sig := edges.size() * 29 + equipment.order.size() * 17
	for iid in equipment.order:
		var inst: Dictionary = equipment.instances[iid]
		var wrole := str(inst.get("water_role", "none"))
		if wrole == "none":
			continue
		var bits := (1 if bool(inst.get("isolated", false)) else 0)
		bits |= (2 if bool(inst.get("valve_open", true)) else 0)
		bits |= (4 if float(inst.get("powered_ratio", 0.0)) >= 0.45 else 0)
		bits |= (8 if (wrole == "cistern" and float(inst.get("cistern_stored_l", 0.0)) > 0.1) else 0)
		var comps: Dictionary = inst["components"]
		var shift := 4
		for cid in inst["component_order"]:
			var fs := str(comps[cid]["fault_state"])
			var code := 0 if fs == EquipmentStore.COMP_NOMINAL else (1 if fs == EquipmentStore.COMP_DEGRADED else 2)
			bits |= (code << shift)
			shift += 2
		sig = (sig * 131 + bits + 11) & 0x7FFFFFFF
	return sig


func _solve_pass(sim_dt: float, equipment: EquipmentStore, rooms: Dictionary, room_order: Array[String]) -> void:
	var out_edges: Dictionary = {}
	var undir_adj: Dictionary = {}
	var conducting: Dictionary = {}
	var water_nodes: Array[String] = []
	var node_leak: Dictionary = {}
	var node_demand: Dictionary = {}
	_has_active_cisterns = false
	_cistern_step_rates_lpm.clear()

	for iid in equipment.order:
		var inst: Dictionary = equipment.instances[iid]
		var wrole := str(inst.get("water_role", "none"))
		if wrole == "none":
			continue
		water_nodes.append(iid)
		out_edges[iid] = []
		undir_adj[iid] = []
		var cond := equipment.is_fluid_conducting(iid)
		conducting[iid] = cond
		node_demand[iid] = equipment.get_effective_water_demand_lpm(iid) if cond else 0.0
		node_leak[iid] = equipment.get_water_leak_lpm(iid) if cond else 0.0
		inst["water_leaking"] = false

	for edge in edges:
		var u := str(edge["from_eq"])
		var v := str(edge["to_eq"])
		if not conducting.get(u, false) or not conducting.get(v, false):
			continue
		if not out_edges.has(u):
			out_edges[u] = []
			undir_adj[u] = []
		if not out_edges.has(v):
			out_edges[v] = []
			undir_adj[v] = []
		(out_edges[u] as Array).append(edge)
		(undir_adj[u] as Array).append(v)
		(undir_adj[v] as Array).append(u)

	# Partition conducting fluid nodes into connected pipe islands via BFS
	var node_island: Dictionary = {}
	islands.clear()
	var next_id := 0
	for iid in water_nodes:
		if node_island.has(iid):
			continue
		if not bool(conducting.get(iid, false)):
			var cinst: Dictionary = equipment.instances[iid]
			cinst["water_ratio"] = 0.0
			cinst["water_purity_pct"] = 0.0
			cinst["water_leaking"] = false
			continue
		var comp: Array[String] = []
		var q: Array[String] = [iid]
		node_island[iid] = next_id
		var qi := 0
		while qi < q.size():
			var cur := q[qi]
			qi += 1
			comp.append(cur)
			for nxt in undir_adj.get(cur, []):
				var ns := str(nxt)
				if not node_island.has(ns):
					node_island[ns] = next_id
					q.append(ns)
		islands.append({
			"id": next_id,
			"nodes": comp,
			"supply_lpm": 0.0,
			"demand_lpm": 0.0,
			"leak_lpm": 0.0,
			"ratio": 0.0,
			"purity_pct": 100.0,
		})
		next_id += 1

	# Map domestic water demand from rooms (housing/medical/agro/canteen) onto their wired water feeder
	var node_total_dem: Dictionary = node_demand.duplicate()
	for rid in room_order:
		var wfeq := _resolve_room_water_feeder(rid, equipment, rooms)
		if not wfeq.is_empty() and _room_draws_water(rooms.get(rid, {})):
			node_total_dem[wfeq] = float(node_total_dem.get(wfeq, 0.0)) + ROOM_DOMESTIC_DRAW_LPM

	var subtree_cache: Dictionary = {}
	total_supply_lpm = 0.0
	total_demand_lpm = 0.0
	total_allocated_lpm = 0.0
	total_leak_lpm = 0.0
	active_leak_count = 0

	for rid in room_order:
		room_water_leak[rid] = false

	# Solve each connected pipe island independently (disconnected islands get 0 L/min!)
	for isl in islands:
		var nodes: Array = isl["nodes"]
		var pump_sup := 0.0
		var cistern_cap_lpm := 0.0
		var active_cisterns: Array[String] = []
		var reachable_from_src: Dictionary = {}
		var sq: Array[String] = []

		for nid in nodes:
			var inst: Dictionary = equipment.instances[nid]
			var wrole := str(inst.get("water_role", "none"))
			if wrole == "pump":
				var s_lpm := equipment.get_effective_water_supply_lpm(nid)
				if s_lpm > 0.0:
					pump_sup += s_lpm
					reachable_from_src[nid] = true
					sq.append(nid)
			elif wrole == "cistern":
				var stored := float(inst.get("cistern_stored_l", 0.0))
				var cap := float(inst.get("cistern_capacity_l", 400.0))
				if stored < cap - 0.1 or stored > 0.1:
					active_cisterns.append(nid)
				if stored > 0.1:
					cistern_cap_lpm += float(inst.get("cistern_max_discharge_lpm", 36.0))
					if not reachable_from_src.has(nid):
						reachable_from_src[nid] = true
						sq.append(nid)

		# Directed BFS downstream from pumps & charged cisterns
		var sqi := 0
		while sqi < sq.size():
			var cur := sq[sqi]
			sqi += 1
			for e in out_edges.get(cur, []):
				var nxt := str(e["to_eq"])
				if not reachable_from_src.has(nxt):
					reachable_from_src[nxt] = true
					sq.append(nxt)

		var base_dem := 0.0
		var isl_leak := 0.0
		for nid in nodes:
			if reachable_from_src.has(nid):
				base_dem += float(node_total_dem.get(nid, 0.0))
				var lk := float(node_leak.get(nid, 0.0))
				if lk > 0.0:
					isl_leak += lk
					var inst_l: Dictionary = equipment.instances[nid]
					inst_l["water_leaking"] = true
					var lrid := str(inst_l["room_id"])
					if room_water_leak.has(lrid):
						room_water_leak[lrid] = true
					active_leak_count += 1

		var dem := base_dem + isl_leak
		var eff_sup := pump_sup
		if pump_sup < dem and cistern_cap_lpm > 0.0:
			var deficit := dem - pump_sup
			var draw_cis := minf(deficit, cistern_cap_lpm)
			eff_sup += draw_cis
			if not active_cisterns.is_empty():
				var rate_lpm_d := -(draw_cis / float(active_cisterns.size()))
				var per_c_liters := (-rate_lpm_d) * (sim_dt / 60.0) * CISTERN_PACE_MULT
				for cid in active_cisterns:
					var ci: Dictionary = equipment.instances[cid]
					var prev_l := float(ci.get("cistern_stored_l", 0.0))
					if prev_l > 0.0:
						_cistern_step_rates_lpm[cid] = rate_lpm_d
						if sim_dt > 0.0:
							ci["cistern_stored_l"] = maxf(0.0, prev_l - per_c_liters)
						_has_active_cisterns = true
		elif pump_sup > dem + 0.5 and not active_cisterns.is_empty():
			var surplus := pump_sup - dem
			var rate_lpm_c := surplus / float(active_cisterns.size())
			var add_l := rate_lpm_c * (sim_dt / 60.0) * CISTERN_PACE_MULT
			for cid in active_cisterns:
				var ci: Dictionary = equipment.instances[cid]
				var prev_l := float(ci.get("cistern_stored_l", 0.0))
				var cap_l := float(ci.get("cistern_capacity_l", 400.0))
				if prev_l < cap_l - 0.05:
					_cistern_step_rates_lpm[cid] = rate_lpm_c
					if sim_dt > 0.0:
						ci["cistern_stored_l"] = minf(cap_l, prev_l + add_l)
					_has_active_cisterns = true

		var ratio := clampf(eff_sup / maxf(dem, 0.001), 0.0, 1.0) if eff_sup > 0.001 else 0.0
		if eff_sup > 0.001 and dem <= 0.001:
			ratio = 1.0

		# Filtration purity propagation along directed edges (raw pump = 68%, healthy filter = 98%, fouled filter = 52%)
		var in_deg: Dictionary = {}
		for nid in nodes:
			if reachable_from_src.has(nid):
				in_deg[nid] = 0
		for nid in nodes:
			if not reachable_from_src.has(nid):
				continue
			for e in out_edges.get(nid, []):
				var nxt := str(e["to_eq"])
				if reachable_from_src.has(nxt):
					in_deg[nxt] = int(in_deg.get(nxt, 0)) + 1

		var node_purity: Dictionary = {}
		var node_visits: Dictionary = {}
		var pq: Array[String] = []
		for nid in nodes:
			if not reachable_from_src.has(nid):
				node_purity[nid] = 0.0
				continue
			var inst_p: Dictionary = equipment.instances[nid]
			var wrole := str(inst_p.get("water_role", "none"))
			if wrole == "pump":
				node_purity[nid] = RAW_WATER_PURITY
				pq.append(nid)
			elif wrole == "cistern" and int(in_deg.get(nid, 0)) == 0:
				var prev_pur := float(inst_p.get("water_purity_pct", 90.0))
				node_purity[nid] = prev_pur if prev_pur > 10.0 else 90.0
				pq.append(nid)
			elif wrole == "filter":
				node_purity[nid] = _filter_output_purity(inst_p, equipment)
				pq.append(nid)
			else:
				node_purity[nid] = -1.0

		var p_steps := 0
		var max_p_steps := maxi(nodes.size() * 4, 16)
		var pqi := 0
		while pqi < pq.size() and p_steps < max_p_steps:
			var cur := pq[pqi]
			pqi += 1
			p_steps += 1
			var cur_inst: Dictionary = equipment.instances[cur]
			var cur_role := str(cur_inst.get("water_role", "none"))
			var cur_pur := float(node_purity.get(cur, RAW_WATER_PURITY))
			if cur_pur < 0.0:
				cur_pur = RAW_WATER_PURITY
			for e in out_edges.get(cur, []):
				var nxt := str(e["to_eq"])
				if not reachable_from_src.has(nxt):
					continue
				var n_inst: Dictionary = equipment.instances[nxt]
				var n_role := str(n_inst.get("water_role", "none"))
				var next_pur := _filter_output_purity(n_inst, equipment) if n_role == "filter" else cur_pur
				var prev_n := float(node_purity.get(nxt, -1.0))
				var visits := int(node_visits.get(nxt, 0))
				var should_update := (prev_n < 0.0) or (cur_role == "filter" and absf(next_pur - prev_n) > 0.5)
				if should_update and visits < 3:
					node_purity[nxt] = next_pur
					node_visits[nxt] = visits + 1
					pq.append(nxt)
		for nid in nodes:
			if reachable_from_src.has(nid) and float(node_purity.get(nid, -1.0)) < 0.0:
				node_purity[nid] = RAW_WATER_PURITY

		var isl_pur_sum := 0.0
		var isl_pur_cnt := 0
		for nid in nodes:
			var inst_f: Dictionary = equipment.instances[nid]
			var reached := reachable_from_src.has(nid)
			inst_f["water_ratio"] = ratio if reached else 0.0
			var pur := float(node_purity.get(nid, 0.0)) if reached else 0.0
			inst_f["water_purity_pct"] = pur
			if reached:
				isl_pur_sum += pur
				isl_pur_cnt += 1

		isl["supply_lpm"] = eff_sup
		isl["demand_lpm"] = dem
		isl["leak_lpm"] = isl_leak
		isl["ratio"] = ratio
		isl["purity_pct"] = (isl_pur_sum / float(isl_pur_cnt)) if isl_pur_cnt > 0 else 0.0

		total_supply_lpm += eff_sup
		total_demand_lpm += dem
		total_allocated_lpm += minf(eff_sup, dem)
		total_leak_lpm += isl_leak

	# Update edge flows & pressurization
	for edge in edges:
		var u := str(edge["from_eq"])
		var v := str(edge["to_eq"])
		if bool(conducting.get(u, false)) and bool(conducting.get(v, false)):
			var wu := float(equipment.instances[u].get("water_ratio", 0.0))
			var wv := float(equipment.instances[v].get("water_ratio", 0.0))
			if wu > 0.0 and wv > 0.0:
				var flow := _sum_downstream_cached(v, out_edges, node_total_dem, node_leak, subtree_cache) * wv
				edge["pressurized"] = true
				edge["flow_lpm"] = maxf(flow, 2.0 * wv)
				edge["load_ratio"] = float(edge["flow_lpm"]) / maxf(float(edge["rated_lpm"]), 1.0)
				edge["purity_pct"] = float(equipment.instances[u].get("water_purity_pct", RAW_WATER_PURITY))
				continue
		edge["pressurized"] = false
		edge["flow_lpm"] = 0.0
		edge["load_ratio"] = 0.0
		edge["purity_pct"] = 0.0

	# Sync authoritative per-room water pressure, purity & leak indicators
	var sum_p := 0.0
	var sum_pur := 0.0
	var fallback_ratio := clampf(total_supply_lpm / maxf(total_demand_lpm, 0.001), 0.0, 1.0) if total_supply_lpm > 0.001 else 0.0
	var fallback_pur := 0.0
	var fpur_n := 0
	for isl in islands:
		if float(isl["ratio"]) > 0.0:
			fallback_pur += float(isl["purity_pct"])
			fpur_n += 1
	var default_pur := (fallback_pur / float(fpur_n)) if fpur_n > 0 else 0.0

	for rid in room_order:
		var feeder := _resolve_room_water_feeder(rid, equipment, rooms)
		var p_pct := fallback_ratio * 100.0
		var pur_pct := default_pur
		if not feeder.is_empty() and equipment.instances.has(feeder):
			var fi: Dictionary = equipment.instances[feeder]
			p_pct = float(fi.get("water_ratio", 0.0)) * 100.0
			pur_pct = float(fi.get("water_purity_pct", 0.0))
		room_water_pressure[rid] = p_pct
		room_water_purity[rid] = pur_pct
		sum_p += p_pct
		sum_pur += pur_pct
		if rooms.has(rid):
			var rd: Dictionary = rooms[rid]
			rd["water_pressure_pct"] = p_pct
			rd["water_purity_pct"] = pur_pct
			rd["water_leak"] = bool(room_water_leak.get(rid, false))

	var rn := float(maxi(room_order.size(), 1))
	avg_water_pressure_pct = sum_p / rn
	avg_water_purity_pct = sum_pur / rn


func _filter_output_purity(inst: Dictionary, equipment: EquipmentStore) -> float:
	var worst := equipment.get_worst_component_health(str(inst["instance_id"]))
	if worst < EquipmentStore.FAILED_HEALTH_THRESHOLD:
		return FAILED_FILTER_PURITY
	if bool(inst.get("isolated", false)):
		return RAW_WATER_PURITY
	if str(inst.get("power_role", "none")) != "none" and float(inst.get("powered_ratio", 0.0)) < 0.45:
		return RAW_WATER_PURITY
	if worst < EquipmentStore.DEGRADED_HEALTH_THRESHOLD:
		return lerpf(FAILED_FILTER_PURITY, FILTERED_PURITY, (worst - EquipmentStore.FAILED_HEALTH_THRESHOLD) / (EquipmentStore.DEGRADED_HEALTH_THRESHOLD - EquipmentStore.FAILED_HEALTH_THRESHOLD))
	return FILTERED_PURITY


func _resolve_room_water_feeder(room_id: String, equipment: EquipmentStore, rooms: Dictionary) -> String:
	if _feeder_cache.has(room_id):
		return str(_feeder_cache[room_id])
	var res := ""
	if room_water_feeder.has(room_id):
		res = str(room_water_feeder[room_id])
	else:
		for iid in equipment.order:
			var inst: Dictionary = equipment.instances[iid]
			if str(inst["room_id"]) == room_id and str(inst.get("water_role", "none")) != "none":
				res = iid
				break
		if res.is_empty():
			# Fallback to nearest filtration bank or cistern in the silo
			var best_cis := ""
			var best_filt := ""
			for iid in equipment.order:
				var wr := str(equipment.instances[iid].get("water_role", "none"))
				if wr == "filter" and best_filt.is_empty():
					best_filt = iid
				elif wr == "cistern" and best_cis.is_empty():
					best_cis = iid
			res = best_filt if not best_filt.is_empty() else best_cis
	_feeder_cache[room_id] = res
	return res


static func _room_draws_water(r: Dictionary) -> bool:
	var tags: Array = r.get("tags", [])
	for t in ["housing", "agro_farm", "canteen", "medical", "supply_warehouse"]:
		if t in tags:
			return true
	return false


func _sum_downstream_cached(
	root_id: String,
	out_edges: Dictionary,
	node_dem: Dictionary,
	node_leak: Dictionary,
	cache: Dictionary
) -> float:
	if cache.has(root_id):
		return float(cache[root_id])
	var visited: Dictionary = {root_id: true}
	var q: Array[String] = [root_id]
	var total := 0.0
	var qi := 0
	while qi < q.size():
		var cur := q[qi]
		qi += 1
		total += float(node_dem.get(cur, 0.0)) + float(node_leak.get(cur, 0.0))
		for e in out_edges.get(cur, []):
			var nxt := str(e["to_eq"])
			if not visited.has(nxt):
				visited[nxt] = true
				q.append(nxt)
	cache[root_id] = total
	return total


func get_room_pressure(room_id: String) -> float:
	return float(room_water_pressure.get(room_id, 100.0))


func get_room_purity(room_id: String) -> float:
	return float(room_water_purity.get(room_id, 100.0))


func to_dict() -> Dictionary:
	return {
		"has_water_network": has_water_network,
		"room_water_pressure": room_water_pressure.duplicate(true),
		"room_water_purity": room_water_purity.duplicate(true),
		"room_water_leak": room_water_leak.duplicate(true),
		"avg_water_pressure_pct": avg_water_pressure_pct,
		"avg_water_purity_pct": avg_water_purity_pct,
		"active_leak_count": active_leak_count,
	}


func from_dict(data: Dictionary) -> void:
	has_water_network = bool(data.get("has_water_network", not edges.is_empty()))
	var rp: Variant = data.get("room_water_pressure", {})
	if rp is Dictionary:
		room_water_pressure = (rp as Dictionary).duplicate(true)
	var rpur: Variant = data.get("room_water_purity", {})
	if rpur is Dictionary:
		room_water_purity = (rpur as Dictionary).duplicate(true)
	var rl: Variant = data.get("room_water_leak", {})
	if rl is Dictionary:
		room_water_leak = (rl as Dictionary).duplicate(true)
	avg_water_pressure_pct = float(data.get("avg_water_pressure_pct", 100.0))
	avg_water_purity_pct = float(data.get("avg_water_purity_pct", 100.0))
	active_leak_count = int(data.get("active_leak_count", 0))
	_last_sig = -1
