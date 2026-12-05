class_name DataNetworkSim
extends RefCounted
## O(V + E) deterministic directed Data Trunk & Sensor/CCTV reachability solver (ADR-032, ADR-034).
## Traces live telemetry paths from IT Mainframe roots through powered Trunk Relays to Sensors/CCTV,
## and identifies the exact broken upstream hop whenever a downstream node loses signal.

var edges: Array[Dictionary] = []
var eq_online: Dictionary = {} # eq_id -> bool
var eq_path: Dictionary = {} # eq_id -> Array[String] (live or topological shortest path from root)
var eq_failed_hop: Dictionary = {} # eq_id -> String (exact broken upstream eq_id when offline)
var eq_fail_reason: Dictionary = {} # eq_id -> String ("unpowered"|"repeater_failed"|"isolated"|"optic_failed"|"no_route")
var room_data_online: Dictionary = {} # room_id -> bool
var room_cctv_online: Dictionary = {} # room_id -> bool
var eq_sensor_noisy: Dictionary = {} # eq_id -> bool
var root_ids: Array[String] = []
var did_recompute: bool = false
var _last_state_sig: int = -1


func configure(blueprint: Dictionary) -> void:
	edges.clear()
	eq_online.clear()
	eq_path.clear()
	eq_failed_hop.clear()
	eq_fail_reason.clear()
	room_data_online.clear()
	room_cctv_online.clear()
	eq_sensor_noisy.clear()
	root_ids.clear()
	did_recompute = false
	_last_state_sig = -1

	var nets: Dictionary = blueprint.get("networks", {})
	for raw_e in nets.get("data", []):
		if not (raw_e is Dictionary):
			continue
		var eg := raw_e as Dictionary
		edges.append({
			"edge_id": str(eg.get("edge_id", "")),
			"from_eq": str(eg.get("from_eq", "")),
			"from_port": str(eg.get("from_port", "data_out")),
			"to_eq": str(eg.get("to_eq", "")),
			"to_port": str(eg.get("to_port", "data_in")),
			"online": false,
			"blocked_reason": "",
		})


func solve(equipment: EquipmentStore, rooms: Dictionary, room_order: Array[String]) -> void:
	# Fast dirty-signature check: skip full dual-BFS graph solve when no node's power/isolation/fault changed!
	var sig := edges.size() * 31 + equipment.order.size() * 7
	for iid in equipment.order:
		var inst_chk: Dictionary = equipment.instances[iid]
		var bits := (1 if float(inst_chk.get("powered_ratio", 0.0)) >= 0.45 else 0)
		bits |= (2 if bool(inst_chk.get("isolated", false)) else 0)
		var comps_chk: Dictionary = inst_chk["components"]
		var ci := 2
		for cid in inst_chk["component_order"]:
			var fs := str(comps_chk[cid]["fault_state"])
			var code := 0 if fs == EquipmentStore.COMP_NOMINAL else (1 if fs == EquipmentStore.COMP_DEGRADED else 2)
			bits |= (code << ci)
			ci += 2
		sig = (sig * 131 + bits + 17) & 0x7FFFFFFF
	if sig == _last_state_sig and not eq_online.is_empty():
		did_recompute = false
		return
	did_recompute = true
	_last_state_sig = sig

	eq_online.clear()
	eq_path.clear()
	eq_failed_hop.clear()
	eq_fail_reason.clear()
	room_data_online.clear()
	room_cctv_online.clear()
	eq_sensor_noisy.clear()
	root_ids.clear()

	# 1. Evaluate node-level transmission health & build directed adjacency
	var out_edges: Dictionary = {}
	var node_block: Dictionary = {} # eq_id -> String ("" if node can transmit/receive cleanly)
	for iid in equipment.order:
		out_edges[iid] = []
		eq_online[iid] = false
		eq_sensor_noisy[iid] = equipment.is_sensor_corrupted(iid)
		var inst: Dictionary = equipment.instances[iid]
		if str(inst.get("data_role", "none")) == "root":
			root_ids.append(iid)
		node_block[iid] = _evaluate_node_block_reason(inst, equipment)

	for edge in edges:
		var u := str(edge["from_eq"])
		var v := str(edge["to_eq"])
		if out_edges.has(u) and equipment.instances.has(v):
			(out_edges[u] as Array).append(edge)

	# 2. Pass 1: Live BFS from active roots across active bus relays
	var live_q: Array[String] = []
	for rid in root_ids:
		if str(node_block.get(rid, "")) == "":
			eq_online[rid] = true
			eq_path[rid] = [rid]
			live_q.append(rid)

	while not live_q.is_empty():
		var cur: String = live_q.pop_front()
		var cur_inst: Dictionary = equipment.instances[cur]
		var cur_role := str(cur_inst.get("data_role", "none"))
		if cur_role != "root" and cur_role != "bus":
			continue
		for edge in out_edges.get(cur, []):
			var nxt := str(edge["to_eq"])
			if bool(eq_online.get(nxt, false)):
				continue
			var nxt_block := str(node_block.get(nxt, ""))
			if nxt_block.is_empty():
				eq_online[nxt] = true
				var p: Array[String] = []
				for hop in eq_path[cur]:
					p.append(str(hop))
				p.append(nxt)
				eq_path[nxt] = p
				live_q.append(nxt)

	# 3. Pass 2: Topological BFS ignoring faults so offline nodes pinpoint their exact failed hop
	var topo_path: Dictionary = {}
	var topo_q: Array[String] = []
	for rid in root_ids:
		topo_path[rid] = [rid]
		topo_q.append(rid)

	while not topo_q.is_empty():
		var cur: String = topo_q.pop_front()
		for edge in out_edges.get(cur, []):
			var nxt := str(edge["to_eq"])
			if not topo_path.has(nxt):
				var p: Array[String] = []
				for hop in topo_path[cur]:
					p.append(str(hop))
				p.append(nxt)
				topo_path[nxt] = p
				topo_q.append(nxt)

	for iid in equipment.order:
		if bool(eq_online.get(iid, false)):
			continue
		if not topo_path.has(iid):
			eq_path[iid] = []
			eq_failed_hop[iid] = ""
			eq_fail_reason[iid] = "no_route"
			continue
		var tp: Array = topo_path[iid]
		eq_path[iid] = tp
		var found_hop := ""
		var found_reason := "no_route"
		for hop_raw in tp:
			var hop := str(hop_raw)
			var blk := str(node_block.get(hop, ""))
			if not blk.is_empty():
				found_hop = hop
				found_reason = blk
				break
		eq_failed_hop[iid] = found_hop
		eq_fail_reason[iid] = found_reason

	# 4. Annotate edges with live online status
	for edge in edges:
		var u := str(edge["from_eq"])
		var v := str(edge["to_eq"])
		var u_on := bool(eq_online.get(u, false))
		var v_on := bool(eq_online.get(v, false))
		edge["online"] = u_on and v_on
		if edge["online"]:
			edge["blocked_reason"] = ""
		elif not u_on:
			edge["blocked_reason"] = str(eq_fail_reason.get(u, "upstream_offline"))
		else:
			edge["blocked_reason"] = str(eq_fail_reason.get(v, "node_offline"))

	# 5. Update authoritative room data & CCTV availability
	for rid in room_order:
		room_data_online[rid] = false
		room_cctv_online[rid] = false

	for iid in equipment.order:
		var inst: Dictionary = equipment.instances[iid]
		var rid := str(inst.get("room_id", ""))
		if not rooms.has(rid):
			continue
		if bool(eq_online.get(iid, false)):
			room_data_online[rid] = true
			var drole := str(inst.get("data_role", "none"))
			if drole == "leaf" or drole == "root":
				room_cctv_online[rid] = true

	for rid in room_order:
		if rooms.has(rid):
			rooms[rid]["data_online"] = bool(room_data_online.get(rid, false))
			rooms[rid]["cctv_online"] = bool(room_cctv_online.get(rid, false))


func is_equipment_online(eq_id: String) -> bool:
	return bool(eq_online.get(eq_id, false))


func is_room_data_online(room_id: String) -> bool:
	return bool(room_data_online.get(room_id, false))


func is_room_cctv_online(room_id: String) -> bool:
	return bool(room_cctv_online.get(room_id, false))


func get_online_edge_count() -> int:
	var n := 0
	for e in edges:
		if bool(e.get("online", false)):
			n += 1
	return n


func get_offline_relays(equipment: EquipmentStore) -> Array[String]:
	var out: Array[String] = []
	for iid in equipment.order:
		var inst: Dictionary = equipment.instances[iid]
		if str(inst.get("data_role", "none")) == "bus" and not is_equipment_online(iid):
			out.append(iid)
	return out


func get_signal_trace(target_eq_or_room_id: String, equipment: EquipmentStore) -> Dictionary:
	## Traces the shortest cable path from an IT Mainframe root to the target equipment or room.
	## When offline, truncates path_eq_ids right at failed_at_eq_id so visuals spark at the exact break!
	var eq_id := target_eq_or_room_id
	if not equipment.instances.has(eq_id):
		for iid in equipment.order:
			var inst: Dictionary = equipment.instances[iid]
			if str(inst.get("room_id", "")) == target_eq_or_room_id:
				if eq_path.has(iid) and not (eq_path[iid] as Array).is_empty():
					eq_id = iid
					break

	if not equipment.instances.has(eq_id):
		return {
			"target_eq_id": target_eq_or_room_id,
			"reachable": false,
			"path_eq_ids": [],
			"failed_at_eq_id": "",
			"reason": "no_route",
		}

	var reachable := is_equipment_online(eq_id)
	var raw_path: Array = eq_path.get(eq_id, [])
	var failed_hop := str(eq_failed_hop.get(eq_id, ""))
	var reason := "" if reachable else str(eq_fail_reason.get(eq_id, "no_route"))

	var traced: Array[String] = []
	for hop_raw in raw_path:
		var hop := str(hop_raw)
		traced.append(hop)
		if not reachable and hop == failed_hop:
			break

	return {
		"target_eq_id": eq_id,
		"reachable": reachable,
		"path_eq_ids": traced,
		"failed_at_eq_id": failed_hop,
		"reason": reason,
	}


func _evaluate_node_block_reason(inst: Dictionary, equipment: EquipmentStore) -> String:
	var drole := str(inst.get("data_role", "none"))
	var prole := str(inst.get("power_role", "none"))

	if drole == "root":
		if bool(inst["isolated"]):
			return "isolated"
		if prole != "none" and float(inst["powered_ratio"]) < 0.45:
			return "unpowered"
		if equipment.has_open_circuit_fault(inst):
			return "mainframe_fault"
		return ""

	if drole == "bus":
		if bool(inst["isolated"]):
			return "isolated"
		if prole != "none" and float(inst["powered_ratio"]) < 0.45:
			return "unpowered"
		var comps: Dictionary = inst["components"]
		for cid in inst["component_order"]:
			var c: Dictionary = comps[cid]
			var sym: Dictionary = c.get("symptom", {})
			if str(c["fault_state"]) == EquipmentStore.COMP_FAILED and float(sym.get("output_mult_failed", 1.0)) <= 0.01:
				return "repeater_failed"
		return ""

	if drole == "leaf":
		if bool(inst["isolated"]):
			return "isolated"
		var comps_l: Dictionary = inst["components"]
		for cid in inst["component_order"]:
			var c: Dictionary = comps_l[cid]
			var sym: Dictionary = c.get("symptom", {})
			if str(c["fault_state"]) == EquipmentStore.COMP_FAILED and float(sym.get("output_mult_failed", 1.0)) <= 0.01:
				return "optic_failed"
		return ""

	# Passive equipment data_tap (e.g. scrubber/generator telemetry tap): readable whenever upstream bus is live!
	return ""
