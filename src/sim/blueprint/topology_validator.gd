class_name TopologyValidator
extends RefCounted
## Deterministic rule engine validating blueprints, rooms, equipment, and network graphs (ADR-031, ADR-035).
## Emits structured diagnostics: {severity: "ERROR"|"WARNING", code, entity_id, room_id, message, quick_fix_hint}.

const SEV_ERROR := "ERROR"
const SEV_WARNING := "WARNING"


static func validate(bp_raw: Dictionary, catalog: EquipmentCatalog, check_disk_assets: bool = true) -> Dictionary:
	var bp := BlueprintSchema.normalize_blueprint(bp_raw)
	var diagnostics: Array[Dictionary] = []

	var rules: Dictionary = bp.get("rules", {})
	var min_lvls := int(rules.get("min_levels", 3))
	var max_lvls := int(rules.get("max_levels", 12))
	var allow_lifts := bool(rules.get("allow_lifts", false))

	var resolver := BlueprintResolver.new()
	resolver.bind(bp)

	# 1. Level count rule
	if resolver.level_count < min_lvls or resolver.level_count > max_lvls:
		diagnostics.append(_diag(
			SEV_ERROR, "INVALID_LEVEL_COUNT", bp.get("blueprint_id", ""), "",
			"Blueprint level count %d outside allowed range [%d..%d]." % [resolver.level_count, min_lvls, max_lvls],
			"Keep silo depth between %d and %d levels." % [min_lvls, max_lvls]
		))

	# 2. Duplicate room IDs, cell overlaps, missing backdrop assets, forbidden lifts
	var seen_room_ids: Dictionary = {}
	var occupied_cells: Dictionary = {} # "lvl:wing:slot" -> room_id
	var grid: Dictionary = bp.get("grid", BlueprintSchema.DEFAULT_GRID)
	var wing_slots := maxi(int(grid.get("wing_slots", 2)), 1)

	for r in bp.get("rooms", []):
		if not (r is Dictionary):
			continue
		var rd := r as Dictionary
		var rid := str(rd.get("id", ""))
		if rid.is_empty():
			diagnostics.append(_diag(SEV_ERROR, "DUPLICATE_ID", "", "", "Room has empty id.", "Assign a unique room_id."))
			continue
		if seen_room_ids.has(rid):
			diagnostics.append(_diag(SEV_ERROR, "DUPLICATE_ID", rid, rid, "Duplicate room_id '%s'." % rid, "Rename or delete the duplicate room."))
		seen_room_ids[rid] = true

		var lvl0 := int(rd.get("level", 1))
		var wing := str(rd.get("wing", "left"))
		var slot0 := int(rd.get("slot", 0))
		var cspan := maxi(int(rd.get("col_span", 1)), 1)
		var rspan := maxi(int(rd.get("row_span", 1)), 1)

		if lvl0 < 1 or (lvl0 + rspan - 1) > max_lvls:
			diagnostics.append(_diag(SEV_ERROR, "INVALID_LEVEL_COUNT", rid, rid, "Room '%s' level range L%02d..L%02d exceeds bounds." % [rid, lvl0, lvl0 + rspan - 1], "Move room inside 1..%d." % max_lvls))

		for dl in range(rspan):
			var cl := lvl0 + dl
			if wing == "center_mega":
				for side in ["left", "right"]:
					var key := "%d:%s:0" % [cl, side]
					if occupied_cells.has(key):
						diagnostics.append(_diag(SEV_ERROR, "ROOM_OVERLAP", rid, rid, "Room '%s' overlaps '%s' at L%02d %s." % [rid, str(occupied_cells[key]), cl, side], "Move or resize one of the overlapping rooms."))
					occupied_cells[key] = rid
			else:
				for ds in range(cspan):
					var cs := slot0 + ds
					if cs < 0 or cs >= wing_slots:
						diagnostics.append(_diag(SEV_ERROR, "ROOM_OVERLAP", rid, rid, "Room '%s' slot %d exceeds grid wing_slots (%d)." % [rid, cs, wing_slots], "Place room inside valid wing slots or increase grid.wing_slots."))
					var key := "%d:%s:%d" % [cl, wing, cs]
					if occupied_cells.has(key):
						diagnostics.append(_diag(SEV_ERROR, "ROOM_OVERLAP", rid, rid, "Room '%s' overlaps '%s' at L%02d %s slot %d." % [rid, str(occupied_cells[key]), cl, wing, cs], "Move or delete one of the overlapping rooms."))
					occupied_cells[key] = rid

		if check_disk_assets:
			var bpath := str(rd.get("backdrop_tres", ""))
			if bpath.is_empty() or not FileAccess.file_exists(bpath):
				diagnostics.append(_diag(SEV_ERROR, "MISSING_ASSET", rid, rid, "Room '%s' missing backdrop_tres '%s'." % [rid, bpath], "Assign a valid Style-A .tres backdrop."))
			var epath := str(rd.get("emission_png", ""))
			if not epath.is_empty() and not FileAccess.file_exists(epath):
				diagnostics.append(_diag(SEV_ERROR, "MISSING_ASSET", rid, rid, "Room '%s' missing emission_png '%s'." % [rid, epath], "Assign a valid _e.png emission mask."))

	# 3. Walkable reachability to Central Spine
	var reachable := resolver.get_spine_reachable_rooms()
	for rid in resolver.room_order:
		if not reachable.has(rid):
			diagnostics.append(_diag(
				SEV_ERROR, "ROOM_UNREACHABLE", rid, rid,
				"Room '%s' has no walkable doorway path to the Central Spine." % rid,
				"Add an adjacent bay bridging this room to slot 0 on the Spine."
			))

	# 4. Equipment validation (duplicate IDs, valid room, valid catalog def, asset existence, zero lifts)
	var seen_eq_ids: Dictionary = {}
	var eq_by_id: Dictionary = {}
	for eq in bp.get("equipment", []):
		if not (eq is Dictionary):
			continue
		var ed := eq as Dictionary
		var iid := str(ed.get("instance_id", ""))
		var def_id := str(ed.get("def_id", ""))
		var rid := str(ed.get("room_id", ""))
		if iid.is_empty():
			diagnostics.append(_diag(SEV_ERROR, "DUPLICATE_ID", "", rid, "Equipment entry missing instance_id.", "Assign a unique instance_id."))
			continue
		if seen_eq_ids.has(iid):
			diagnostics.append(_diag(SEV_ERROR, "DUPLICATE_ID", iid, rid, "Duplicate equipment instance_id '%s'." % iid, "Rename or delete the duplicate equipment."))
		seen_eq_ids[iid] = true
		eq_by_id[iid] = ed

		if not seen_room_ids.has(rid):
			diagnostics.append(_diag(SEV_ERROR, "INVALID_PORT_CONNECT", iid, rid, "Equipment '%s' references missing room '%s'." % [iid, rid], "Move equipment into an existing room."))

		if not allow_lifts and (def_id.to_lower().find("lift") != -1 or def_id.to_lower().find("elevator") != -1):
			diagnostics.append(_diag(SEV_ERROR, "LIFT_FORBIDDEN", iid, rid, "Lifts are forbidden when blueprint rules.allow_lifts == false (ADR-007/038).", "Remove lift equipment or enable custom ruleset."))

		if catalog == null or not catalog.has_def(def_id):
			diagnostics.append(_diag(SEV_ERROR, "MISSING_ASSET", iid, rid, "Equipment '%s' references unknown catalog def_id '%s'." % [iid, def_id], "Select a valid definition from data/equipment_catalog.json."))
		elif check_disk_assets:
			var tpath := catalog.get_asset_tres_path(def_id)
			if tpath.is_empty() or not FileAccess.file_exists(tpath):
				diagnostics.append(_diag(SEV_ERROR, "MISSING_ASSET", iid, rid, "Equipment '%s' (%s) asset missing: '%s'." % [iid, def_id, tpath], "Compile equipment sprites via compile_assets.py."))

	# 5. Network edge validation (power, data, water)
	var seen_edge_ids: Dictionary = {}
	var nets: Dictionary = bp.get("networks", {})
	var power_adj: Dictionary = {} # from_eq -> Array[to_eq]
	for net_name in ["power", "data", "water"]:
		var edges: Array = nets.get(net_name, [])
		for edge in edges:
			if not (edge is Dictionary):
				continue
			var eg := edge as Dictionary
			var eid := str(eg.get("edge_id", ""))
			var from_eq := str(eg.get("from_eq", ""))
			var from_port := str(eg.get("from_port", ""))
			var to_eq := str(eg.get("to_eq", ""))
			var to_port := str(eg.get("to_port", ""))

			if eid.is_empty() or seen_edge_ids.has(eid):
				diagnostics.append(_diag(SEV_ERROR, "DUPLICATE_ID", eid, "", "Empty or duplicate network edge_id '%s'." % eid, "Assign a unique edge_id."))
			seen_edge_ids[eid] = true

			if from_eq == to_eq:
				diagnostics.append(_diag(SEV_ERROR, "INVALID_PORT_CONNECT", eid, "", "Self-loop edge '%s' on '%s'." % [eid, from_eq], "Connect two distinct equipment instances."))
				continue
			if not eq_by_id.has(from_eq) or not eq_by_id.has(to_eq):
				diagnostics.append(_diag(SEV_ERROR, "INVALID_PORT_CONNECT", eid, "", "Dangling %s edge '%s' (%s -> %s)." % [net_name, eid, from_eq, to_eq], "Remove dangling edge or restore missing equipment."))
				continue
			if catalog != null:
				var from_def := str(eq_by_id[from_eq].get("def_id", ""))
				var to_def := str(eq_by_id[to_eq].get("def_id", ""))
				var compat := catalog.are_ports_compatible(from_def, from_port, to_def, to_port, net_name)
				if not bool(compat.get("ok", false)):
					diagnostics.append(_diag(SEV_ERROR, "INVALID_PORT_CONNECT", eid, str(eq_by_id[to_eq].get("room_id", "")), "Edge '%s': %s." % [eid, str(compat.get("reason", "incompatible"))], "Wire matching port types from OUT -> IN."))
					continue
			if net_name == "power":
				if not power_adj.has(from_eq):
					power_adj[from_eq] = []
				(power_adj[from_eq] as Array).append(to_eq)

	# 6. Advisory warnings: UNPOWERED_CRITICAL, BREAKER_UNDERSIZED, NO_SUPPLY_PATH
	if catalog != null:
		var powered_nodes: Dictionary = {}
		var q: Array[String] = []
		for iid in eq_by_id.keys():
			var d := catalog.get_def(str(eq_by_id[iid].get("def_id", "")))
			if str(d.get("power_role", "")) == "generator":
				powered_nodes[iid] = true
				q.append(str(iid))
		while not q.is_empty():
			var cur: String = q.pop_front()
			for nxt in power_adj.get(cur, []):
				var ns := str(nxt)
				if not powered_nodes.has(ns):
					powered_nodes[ns] = true
					q.append(ns)

		for iid in eq_by_id.keys():
			var ed: Dictionary = eq_by_id[iid]
			var d := catalog.get_def(str(ed.get("def_id", "")))
			var cat := str(d.get("category", ""))
			if (cat == "life_support" or cat == "it_core") and not powered_nodes.has(iid):
				diagnostics.append(_diag(SEV_WARNING, "UNPOWERED_CRITICAL", str(iid), str(ed.get("room_id", "")), "Critical equipment '%s' (%s) has no power path from a generator." % [str(iid), cat], "Wire a power edge from a generator or breaker panel."))

		# Breaker downstream rated load check
		for iid in eq_by_id.keys():
			var ed: Dictionary = eq_by_id[iid]
			var d := catalog.get_def(str(ed.get("def_id", "")))
			if str(d.get("power_role", "")) != "breaker":
				continue
			var trip_mw := float((ed.get("initial_state", {}) as Dictionary).get("trip_rating_mw", d.get("trip_rating_mw", 24.0)))
			var down_mw := _sum_downstream_rated_mw(str(iid), power_adj, eq_by_id, bp, catalog)
			if down_mw > trip_mw + 0.01:
				diagnostics.append(_diag(SEV_WARNING, "BREAKER_UNDERSIZED", str(iid), str(ed.get("room_id", "")), "Breaker '%s' downstream rated demand (%.1f MW) exceeds trip rating (%.1f MW)." % [str(iid), down_mw, trip_mw], "Split load across another breaker or raise trip_rating_mw."))

		# Supply warehouse path check
		var supply_rooms := resolver.get_rooms_with_tag("supply_warehouse")
		if supply_rooms.is_empty() and not eq_by_id.is_empty():
			diagnostics.append(_diag(SEV_WARNING, "NO_SUPPLY_PATH", "", "", "No room tagged 'supply_warehouse' found for spare parts storage.", "Tag a reachable room with 'supply_warehouse'."))

	var err_count := 0
	var warn_count := 0
	for d in diagnostics:
		if str(d.get("severity", "")) == SEV_ERROR:
			err_count += 1
		else:
			warn_count += 1

	return {
		"ok": (err_count == 0),
		"error_count": err_count,
		"warning_count": warn_count,
		"diagnostics": diagnostics,
	}


static func _sum_downstream_rated_mw(
	breaker_id: String,
	power_adj: Dictionary,
	eq_by_id: Dictionary,
	bp: Dictionary,
	catalog: EquipmentCatalog
) -> float:
	var visited: Dictionary = {breaker_id: true}
	var queue: Array[String] = [breaker_id]
	var total := 0.0
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		var ed: Dictionary = eq_by_id.get(cur, {})
		var d := catalog.get_def(str(ed.get("def_id", "")))
		total += float(d.get("power_demand_mw", 0.0))
		for nxt in power_adj.get(cur, []):
			var ns := str(nxt)
			if not visited.has(ns):
				visited[ns] = true
				queue.append(ns)
	for r in bp.get("rooms", []):
		if r is Dictionary:
			var lbeq := str((r as Dictionary).get("lighting_breaker_eq", ""))
			if visited.has(lbeq):
				total += float((r as Dictionary).get("room_light_mw", 1.5))
	return total


static func _diag(sev: String, code: String, entity_id: String, room_id: String, message: String, hint: String) -> Dictionary:
	return {
		"severity": sev,
		"code": code,
		"entity_id": entity_id,
		"room_id": room_id,
		"message": message,
		"quick_fix_hint": hint,
	}
