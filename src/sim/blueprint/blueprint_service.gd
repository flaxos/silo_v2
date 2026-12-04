class_name BlueprintService
extends RefCounted
## Transactional SceneTree-free Blueprint authoring service with full Command-Pattern Undo/Redo
## and atomic batch mutations (ADR-031, ADR-035). Shared by SiloWorkbench, CLI, and Silo Architect.

const MAX_UNDO_HISTORY := 64

var blueprint: Dictionary = {}
var catalog: EquipmentCatalog
var source_path: String = ""
var dirty: bool = false

var _undo_stack: Array[Dictionary] = []
var _redo_stack: Array[Dictionary] = []


func _init(p_catalog: EquipmentCatalog = null) -> void:
	catalog = p_catalog if p_catalog != null else EquipmentCatalog.load_from_file()


func load_from_dict(raw: Dictionary, p_source_path: String = "") -> void:
	blueprint = BlueprintSchema.normalize_blueprint(raw)
	source_path = p_source_path
	dirty = false
	_undo_stack.clear()
	_redo_stack.clear()


func create_blank_blueprint(
	bp_id: String,
	silo_name: String,
	levels: int = 4,
	wing_slots: int = 1,
	allow_lifts: bool = false
) -> Dictionary:
	var clamped_levels := clampi(levels, 3, 12)
	var grid := BlueprintSchema.DEFAULT_GRID.duplicate(true)
	grid["wing_slots"] = clampi(wing_slots, 1, 3)
	var raw := {
		"schema_version": BlueprintSchema.CURRENT_SCHEMA_VERSION,
		"blueprint_id": bp_id,
		"silo_name": silo_name,
		"rules": {"allow_lifts": allow_lifts, "min_levels": 3, "max_levels": 12},
		"grid": grid,
		"spine": {
			"spine_levels": clamped_levels,
			"has_generator_gantry": false,
			"chasm_tres": "res://assets/rooms/spine/spine_chasm_backdrop.tres",
			"chasm_emission": "res://assets/rooms/spine/spine_chasm_backdrop_e.png",
		},
		"level_labels": [],
		"rooms": [],
		"equipment": [],
		"networks": {"power": [], "data": []},
		"initial_inventories": {},
	}
	load_from_dict(raw, "")
	dirty = true
	return {"ok": true, "blueprint_id": bp_id}


func set_metadata(patch: Dictionary) -> Dictionary:
	_push_undo_snapshot()
	for k in ["blueprint_id", "silo_name"]:
		if patch.has(k) and not str(patch[k]).is_empty():
			blueprint[k] = str(patch[k])
	if patch.has("rules") and patch["rules"] is Dictionary:
		for rk in (patch["rules"] as Dictionary).keys():
			blueprint["rules"][rk] = patch["rules"][rk]
	if patch.has("grid") and patch["grid"] is Dictionary:
		for gk in (patch["grid"] as Dictionary).keys():
			blueprint["grid"][gk] = patch["grid"][gk]
	if patch.has("spine") and patch["spine"] is Dictionary:
		for sk in (patch["spine"] as Dictionary).keys():
			blueprint["spine"][sk] = patch["spine"][sk]
	if patch.has("level_labels") and patch["level_labels"] is Array:
		blueprint["level_labels"] = (patch["level_labels"] as Array).duplicate(true)
	return {"ok": true}


func set_initial_inventory(room_id: String, items: Dictionary, max_slots: int = 24) -> Dictionary:
	if _find_room_index(room_id) == -1:
		return {"ok": false, "error": "Room '%s' does not exist." % room_id}
	var clean_items: Dictionary = {}
	for item_id in items.keys():
		var iid := str(item_id)
		if catalog != null and not catalog.has_item(iid):
			return {"ok": false, "error": "Unknown inventory item_id '%s'." % iid}
		var qty := int(items[item_id])
		if qty > 0:
			clean_items[iid] = qty
	_push_undo_snapshot()
	if not (blueprint.get("initial_inventories") is Dictionary):
		blueprint["initial_inventories"] = {}
	blueprint["initial_inventories"][room_id] = {
		"max_slots": maxi(max_slots, 4),
		"items": clean_items,
	}
	return {"ok": true, "room_id": room_id}


func load_from_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Failed to open blueprint file: %s" % path}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return {"ok": false, "error": "Invalid JSON root in blueprint: %s" % path}
	load_from_dict(parsed as Dictionary, path)
	return {"ok": true, "blueprint_id": str(blueprint.get("blueprint_id", "")), "hash": get_hash()}


func save_to_file(path: String = "", require_valid: bool = true) -> Dictionary:
	var target := path if not path.is_empty() else source_path
	if target.is_empty():
		return {"ok": false, "error": "No target path specified for blueprint save."}
	if require_valid:
		var v := validate()
		if not bool(v["ok"]):
			return {"ok": false, "error": "Blueprint has %d validation error(s)." % int(v["error_count"]), "validation": v}
	var json_text := export_canonical_json()
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Failed to write blueprint file: %s" % target}
	f.store_string(json_text)
	f.flush()
	f.close()
	source_path = target
	dirty = false
	return {"ok": true, "path": target, "hash": get_hash()}


func export_canonical_json() -> String:
	blueprint = BlueprintSchema.normalize_blueprint(blueprint)
	return BlueprintSchema.to_canonical_json(blueprint)


func get_hash() -> String:
	return BlueprintSchema.compute_blueprint_hash(BlueprintSchema.normalize_blueprint(blueprint))


func validate(check_disk_assets: bool = true) -> Dictionary:
	return TopologyValidator.validate(blueprint, catalog, check_disk_assets)


func can_undo() -> bool:
	return not _undo_stack.is_empty()


func can_redo() -> bool:
	return not _redo_stack.is_empty()


func undo() -> bool:
	if _undo_stack.is_empty():
		return false
	_redo_stack.append(blueprint.duplicate(true))
	blueprint = _undo_stack.pop_back()
	dirty = true
	return true


func redo() -> bool:
	if _redo_stack.is_empty():
		return false
	_undo_stack.append(blueprint.duplicate(true))
	blueprint = _redo_stack.pop_back()
	dirty = true
	return true


func _push_undo_snapshot() -> void:
	_undo_stack.append(blueprint.duplicate(true))
	if _undo_stack.size() > MAX_UNDO_HISTORY:
		_undo_stack.pop_front()
	_redo_stack.clear()
	dirty = true


func add_room(room_id: String, level: int, wing: String, slot: int, template_id: String = "deep_mechanical", col_span: int = 1, row_span: int = 1, custom_tags: Array = [], lighting_breaker_eq: String = "") -> Dictionary:
	if room_id.is_empty() or _find_room_index(room_id) != -1:
		return {"ok": false, "error": "Invalid or duplicate room_id '%s'." % room_id}
	var rules: Dictionary = blueprint.get("rules", {})
	var max_lvls := int(rules.get("max_levels", 12))
	if level < 1 or (level + maxi(row_span, 1) - 1) > max_lvls:
		return {"ok": false, "error": "Level %d out of allowed bounds [1..%d]." % [level, max_lvls]}
	var grid: Dictionary = blueprint.get("grid", BlueprintSchema.DEFAULT_GRID)
	var wing_slots := maxi(int(grid.get("wing_slots", 2)), 1)
	if wing != "center_mega" and (slot < 0 or slot + maxi(col_span, 1) > wing_slots):
		return {"ok": false, "error": "Slot %d exceeds wing_slots (%d)." % [slot, wing_slots]}
	if _is_cell_occupied(level, wing, slot, col_span, row_span, ""):
		return {"ok": false, "error": "Target cell L%02d %s slot %d is already occupied." % [level, wing, slot]}

	_push_undo_snapshot()
	var room := BlueprintSchema.make_room_from_template(room_id, template_id, level, wing, slot, col_span, row_span)
	if not custom_tags.is_empty():
		room["tags"] = custom_tags.duplicate(true)
	if not lighting_breaker_eq.is_empty():
		room["lighting_breaker_eq"] = lighting_breaker_eq
	(blueprint["rooms"] as Array).append(room)
	_sync_levels_after_room_edit(level + maxi(row_span, 1) - 1)
	return {"ok": true, "room_id": room_id}


func delete_room(room_id: String) -> Dictionary:
	var idx := _find_room_index(room_id)
	if idx == -1:
		return {"ok": false, "error": "Room '%s' not found." % room_id}
	_push_undo_snapshot()
	(blueprint["rooms"] as Array).remove_at(idx)
	# Remove any equipment placed inside the deleted room and dangling edges
	var removed_eq: Dictionary = {}
	var kept_eq: Array = []
	for eq in blueprint.get("equipment", []):
		if eq is Dictionary and str(eq.get("room_id", "")) == room_id:
			removed_eq[str(eq.get("instance_id", ""))] = true
		else:
			kept_eq.append(eq)
	blueprint["equipment"] = kept_eq
	_prune_edges_for_removed_equipment(removed_eq)
	return {"ok": true, "room_id": room_id, "removed_equipment": removed_eq.size()}


func set_room_tags(room_id: String, tags: Array) -> Dictionary:
	var idx := _find_room_index(room_id)
	if idx == -1:
		return {"ok": false, "error": "Room '%s' not found." % room_id}
	_push_undo_snapshot()
	var clean_tags: Array = []
	for t in tags:
		var ts := str(t).strip_edges()
		if not ts.is_empty() and ts not in clean_tags:
			clean_tags.append(ts)
	blueprint["rooms"][idx]["tags"] = clean_tags
	return {"ok": true, "room_id": room_id, "tags": clean_tags}


func set_room_meta(room_id: String, patch: Dictionary) -> Dictionary:
	var idx := _find_room_index(room_id)
	if idx == -1:
		return {"ok": false, "error": "Room '%s' not found." % room_id}
	_push_undo_snapshot()
	var rd: Dictionary = blueprint["rooms"][idx]
	for k in ["name", "tier", "department", "backdrop_tres", "emission_png", "room_light_mw", "lighting_breaker_eq"]:
		if patch.has(k):
			rd[k] = patch[k]
	return {"ok": true, "room_id": room_id}


func place_equipment(instance_id: String, def_id: String, room_id: String, local_pos: Array = [0.0, 0.24], initial_state: Dictionary = {}, label: String = "") -> Dictionary:
	if instance_id.is_empty() or _find_eq_index(instance_id) != -1:
		return {"ok": false, "error": "Invalid or duplicate equipment instance_id '%s'." % instance_id}
	if _find_room_index(room_id) == -1:
		return {"ok": false, "error": "Room '%s' does not exist." % room_id}
	if catalog == null or not catalog.has_def(def_id):
		return {"ok": false, "error": "Unknown equipment def_id '%s'." % def_id}
	_push_undo_snapshot()
	var lx := clampf(float(local_pos[0]) if local_pos.size() >= 1 else 0.0, -0.42, 0.42)
	var ly := clampf(float(local_pos[1]) if local_pos.size() >= 2 else 0.24, -0.38, 0.34)
	var entry := {
		"instance_id": instance_id,
		"def_id": def_id,
		"room_id": room_id,
		"local_pos": [snappedf(lx, 0.01), snappedf(ly, 0.01)],
		"initial_state": initial_state.duplicate(true),
	}
	if not label.is_empty():
		entry["label"] = label
	(blueprint["equipment"] as Array).append(entry)
	return {"ok": true, "instance_id": instance_id}


func move_equipment(instance_id: String, room_id: String, local_pos: Array) -> Dictionary:
	var idx := _find_eq_index(instance_id)
	if idx == -1:
		return {"ok": false, "error": "Equipment '%s' not found." % instance_id}
	if _find_room_index(room_id) == -1:
		return {"ok": false, "error": "Room '%s' does not exist." % room_id}
	_push_undo_snapshot()
	var lx := clampf(float(local_pos[0]) if local_pos.size() >= 1 else 0.0, -0.42, 0.42)
	var ly := clampf(float(local_pos[1]) if local_pos.size() >= 2 else 0.24, -0.38, 0.34)
	blueprint["equipment"][idx]["room_id"] = room_id
	blueprint["equipment"][idx]["local_pos"] = [snappedf(lx, 0.01), snappedf(ly, 0.01)]
	return {"ok": true, "instance_id": instance_id}


func update_equipment_state(instance_id: String, patch: Dictionary) -> Dictionary:
	var idx := _find_eq_index(instance_id)
	if idx == -1:
		return {"ok": false, "error": "Equipment '%s' not found." % instance_id}
	_push_undo_snapshot()
	var eq: Dictionary = blueprint["equipment"][idx]
	if patch.has("label") and not str(patch["label"]).strip_edges().is_empty():
		eq["label"] = str(patch["label"]).strip_edges()
	if not (eq.get("initial_state") is Dictionary):
		eq["initial_state"] = {}
	var st: Dictionary = eq["initial_state"]
	for k in ["trip_rating_mw", "rated_supply_mw", "power_demand_mw", "air_scrub_output", "rated_water_lpm", "valve_open", "closed", "isolated"]:
		if patch.has(k):
			st[k] = patch[k]
	return {"ok": true, "instance_id": instance_id}


func delete_equipment(instance_id: String) -> Dictionary:
	var idx := _find_eq_index(instance_id)
	if idx == -1:
		return {"ok": false, "error": "Equipment '%s' not found." % instance_id}
	_push_undo_snapshot()
	(blueprint["equipment"] as Array).remove_at(idx)
	_prune_edges_for_removed_equipment({instance_id: true})
	return {"ok": true, "instance_id": instance_id}


func connect_ports(network: String, from_eq: String, from_port: String, to_eq: String, to_port: String, rated_val: float = 24.0, edge_id: String = "") -> Dictionary:
	if network not in ["power", "data", "water"]:
		return {"ok": false, "error": "Unsupported network '%s'." % network}
	if from_eq == to_eq:
		return {"ok": false, "error": "Cannot connect equipment '%s' to itself." % from_eq}
	var fi := _find_eq_index(from_eq)
	var ti := _find_eq_index(to_eq)
	if fi == -1 or ti == -1:
		return {"ok": false, "error": "Source or target equipment missing (%s -> %s)." % [from_eq, to_eq]}
	var from_def := str(blueprint["equipment"][fi].get("def_id", ""))
	var to_def := str(blueprint["equipment"][ti].get("def_id", ""))
	var compat := catalog.are_ports_compatible(from_def, from_port, to_def, to_port, network)
	if not bool(compat.get("ok", false)):
		return {"ok": false, "error": str(compat.get("reason", "Incompatible ports."))}

	if not blueprint["networks"].has(network) or not (blueprint["networks"][network] is Array):
		blueprint["networks"][network] = []
	var edges: Array = blueprint["networks"][network]
	for e in edges:
		if e is Dictionary and str(e.get("from_eq", "")) == from_eq and str(e.get("from_port", "")) == from_port and str(e.get("to_eq", "")) == to_eq and str(e.get("to_port", "")) == to_port:
			return {"ok": false, "error": "Identical edge already exists."}

	var eid := edge_id if not edge_id.is_empty() else _generate_edge_id(network)
	if _edge_exists(eid):
		return {"ok": false, "error": "Duplicate edge_id '%s'." % eid}

	_push_undo_snapshot()
	var new_edge := {
		"edge_id": eid,
		"from_eq": from_eq,
		"from_port": from_port,
		"to_eq": to_eq,
		"to_port": to_port,
	}
	if network == "power":
		new_edge["rated_mw"] = maxf(rated_val, 1.0)
	elif network == "water":
		new_edge["rated_lpm"] = maxf(rated_val, 1.0)
	edges.append(new_edge)
	return {"ok": true, "edge_id": eid}


func disconnect_edge(edge_id: String) -> Dictionary:
	for net_name in ["power", "data", "water"]:
		if not blueprint["networks"].has(net_name):
			continue
		var edges: Array = blueprint["networks"][net_name]
		for i in range(edges.size()):
			if edges[i] is Dictionary and str(edges[i].get("edge_id", "")) == edge_id:
				_push_undo_snapshot()
				edges.remove_at(i)
				return {"ok": true, "edge_id": edge_id, "network": net_name}
	return {"ok": false, "error": "Edge '%s' not found." % edge_id}


func apply_ops_batch(ops: Array, validate_after: bool = true) -> Dictionary:
	## Applies an ordered array of structured mutation operations atomically.
	## If any operation or final TopologyValidator check fails, rolls back completely!
	var snap := blueprint.duplicate(true)
	var undo_depth := _undo_stack.size()
	var results: Array[Dictionary] = []

	for op_entry in ops:
		if not (op_entry is Dictionary):
			blueprint = snap
			_undo_stack.resize(undo_depth)
			return {"ok": false, "error": "Operation entry must be a Dictionary."}
		var op := op_entry as Dictionary
		var kind := str(op.get("op", ""))
		var res := {"ok": false, "error": "Unknown op '%s'" % kind}
		match kind:
			"add_room":
				res = add_room(str(op.get("id", "")), int(op.get("level", 1)), str(op.get("wing", "left")), int(op.get("slot", 0)), str(op.get("template", "deep_mechanical")), int(op.get("col_span", 1)), int(op.get("row_span", 1)), op.get("tags", []), str(op.get("lighting_breaker_eq", "")))
			"delete_room":
				res = delete_room(str(op.get("id", "")))
			"set_room_tags":
				res = set_room_tags(str(op.get("id", "")), op.get("tags", []))
			"set_room_meta":
				res = set_room_meta(str(op.get("id", "")), op.get("patch", {}))
			"place_equipment":
				res = place_equipment(str(op.get("instance_id", "")), str(op.get("def_id", "")), str(op.get("room_id", "")), op.get("local_pos", [0.0, 0.24]), op.get("initial_state", {}), str(op.get("label", "")))
			"move_equipment":
				res = move_equipment(str(op.get("instance_id", "")), str(op.get("room_id", "")), op.get("local_pos", [0.0, 0.24]))
			"delete_equipment":
				res = delete_equipment(str(op.get("instance_id", "")))
			"connect_ports":
				var cnet := str(op.get("network", "power"))
				var rval := float(op.get("rated_lpm", 48.0)) if cnet == "water" else float(op.get("rated_mw", 24.0))
				res = connect_ports(cnet, str(op.get("from_eq", "")), str(op.get("from_port", "")), str(op.get("to_eq", "")), str(op.get("to_port", "")), rval, str(op.get("edge_id", "")))
			"disconnect_edge":
				res = disconnect_edge(str(op.get("edge_id", "")))
			"set_metadata":
				res = set_metadata(op.get("patch", {}))
			"set_initial_inventory":
				res = set_initial_inventory(str(op.get("room_id", "")), op.get("items", {}), int(op.get("max_slots", 24)))
		results.append(res)
		if not bool(res.get("ok", false)):
			blueprint = snap
			_undo_stack.resize(undo_depth)
			return {"ok": false, "error": "Batch rolled back at op '%s': %s" % [kind, str(res.get("error", ""))], "results": results}

	if validate_after:
		var v := validate()
		if not bool(v["ok"]):
			blueprint = snap
			_undo_stack.resize(undo_depth)
			return {"ok": false, "error": "Batch rolled back: validation failed (%d errors)." % int(v["error_count"]), "validation": v}

	# Collapse batch into a single undo entry
	_undo_stack.resize(undo_depth)
	_undo_stack.append(snap)
	if _undo_stack.size() > MAX_UNDO_HISTORY:
		_undo_stack.pop_front()
	_redo_stack.clear()
	dirty = true
	return {"ok": true, "applied": ops.size(), "hash": get_hash(), "results": results}


func generate_unique_room_id(prefix: String = "r_bay") -> String:
	var n := 1
	while _find_room_index("%s_%02d" % [prefix, n]) != -1:
		n += 1
	return "%s_%02d" % [prefix, n]


func generate_unique_equipment_id(def_id: String) -> String:
	var base := def_id.replace("eq_def_", "eq_")
	var n := 1
	while _find_eq_index("%s_%02d" % [base, n]) != -1:
		n += 1
	return "%s_%02d" % [base, n]


func _find_room_index(room_id: String) -> int:
	var rooms: Array = blueprint.get("rooms", [])
	for i in range(rooms.size()):
		if rooms[i] is Dictionary and str(rooms[i].get("id", "")) == room_id:
			return i
	return -1


func _find_eq_index(instance_id: String) -> int:
	var eqs: Array = blueprint.get("equipment", [])
	for i in range(eqs.size()):
		if eqs[i] is Dictionary and str(eqs[i].get("instance_id", "")) == instance_id:
			return i
	return -1


func _edge_exists(edge_id: String) -> bool:
	for net_name in ["power", "data", "water"]:
		if not blueprint["networks"].has(net_name):
			continue
		for e in blueprint["networks"][net_name]:
			if e is Dictionary and str(e.get("edge_id", "")) == edge_id:
				return true
	return false


func _generate_edge_id(network: String) -> String:
	var pfx := "pe_" if network == "power" else ("we_" if network == "water" else "de_")
	var n := 1
	while _edge_exists("%s%03d" % [pfx, n]):
		n += 1
	return "%s%03d" % [pfx, n]


func _is_cell_occupied(level: int, wing: String, slot: int, col_span: int, row_span: int, ignore_id: String) -> bool:
	for r in blueprint.get("rooms", []):
		if not (r is Dictionary):
			continue
		var rd := r as Dictionary
		if str(rd.get("id", "")) == ignore_id:
			continue
		var rl0 := int(rd.get("level", 1))
		var rl1 := rl0 + maxi(int(rd.get("row_span", 1)), 1) - 1
		var tl1 := level + maxi(row_span, 1) - 1
		if tl1 < rl0 or level > rl1:
			continue
		var rw := str(rd.get("wing", "left"))
		if wing == "center_mega" or rw == "center_mega":
			return true
		if rw != wing:
			continue
		var rs0 := int(rd.get("slot", 0))
		var rs1 := rs0 + maxi(int(rd.get("col_span", 1)), 1) - 1
		var ts1 := slot + maxi(col_span, 1) - 1
		if not (ts1 < rs0 or slot > rs1):
			return true
	return false


func _prune_edges_for_removed_equipment(removed_eq: Dictionary) -> void:
	if removed_eq.is_empty():
		return
	for net_name in ["power", "data", "water"]:
		if not blueprint["networks"].has(net_name):
			continue
		var kept: Array = []
		for e in blueprint["networks"][net_name]:
			if e is Dictionary:
				var f := str(e.get("from_eq", ""))
				var t := str(e.get("to_eq", ""))
				if not removed_eq.has(f) and not removed_eq.has(t):
					kept.append(e)
		blueprint["networks"][net_name] = kept


func _sync_levels_after_room_edit(reached_level: int) -> void:
	var labels: Array = blueprint.get("level_labels", [])
	while labels.size() < reached_level:
		var nl := labels.size() + 1
		labels.append({"level": nl, "tier": "deep_mechanical", "label": "L%02d · SECTOR DECK" % nl})
	blueprint["level_labels"] = labels
	var spine: Dictionary = blueprint.get("spine", {})
	if not bool(spine.get("has_generator_gantry", false)):
		spine["spine_levels"] = maxi(int(spine.get("spine_levels", 3)), labels.size())
	blueprint["spine"] = spine
