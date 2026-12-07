class_name ScenarioSchema
extends RefCounted
## Canonical v1.0.0 Scenario schema normalization, validation, discovery, and deterministic JSON export (ADR-035, ADR-043).
## Zero SceneTree dependencies; shared by ScenarioEditorDrawer, tools/blueprint_cli.gd, and tests.

const CURRENT_SCHEMA_VERSION := "1.0.0"
const VALID_ROLES := ["engineering", "it", "quartermaster", "observer"]
const ALLOWED_OVERRIDE_CMDS := ["inject_comp_wear", "set_equip_isolated", "toggle_equip_breaker", "toggle_fluid_valve"]


static func make_default_scenario(bp: Dictionary, bp_path: String) -> Dictionary:
	var bp_id := str(bp.get("blueprint_id", "custom_silo"))
	var silo_name := str(bp.get("silo_name", "Custom Silo"))
	var target_eq := ""
	var relay_eq := ""
	var divert_eq := ""
	var wh_room := ""

	for eq_raw in bp.get("equipment", []):
		if not (eq_raw is Dictionary):
			continue
		var eq := eq_raw as Dictionary
		var iid := str(eq.get("instance_id", ""))
		var did := str(eq.get("def_id", ""))
		if target_eq.is_empty() and (did.find("scrubber") != -1 or did.find("pump") != -1):
			target_eq = iid
		elif relay_eq.is_empty() and did.find("relay") != -1:
			relay_eq = iid
		elif divert_eq.is_empty() and (did.find("generator") != -1 or did.find("capacitor") != -1):
			divert_eq = iid

	for r_raw in bp.get("rooms", []):
		if not (r_raw is Dictionary):
			continue
		var rm := r_raw as Dictionary
		var tags: Array = rm.get("tags", [])
		if "supply_warehouse" in tags or "supply" in tags:
			wh_room = str(rm.get("id", ""))
			break
	if wh_room.is_empty() and not (bp.get("rooms", []) as Array).is_empty():
		wh_room = str((bp["rooms"][0] as Dictionary).get("id", ""))

	var overrides: Array = []
	if not target_eq.is_empty():
		overrides.append({
			"cmd": "inject_comp_wear",
			"authority": "scenario_init",
			"payload": {"eq_id": target_eq, "comp_id": "impeller_seal", "health": 12.0},
		})
	if not relay_eq.is_empty():
		overrides.append({
			"cmd": "inject_comp_wear",
			"authority": "scenario_init",
			"payload": {"eq_id": relay_eq, "comp_id": "signal_repeater", "health": 5.0},
		})

	var sc := {
		"schema_version": CURRENT_SCHEMA_VERSION,
		"scenario_id": "%s_scenario" % bp_id,
		"title": "%s — Custom Systemic Scenario" % silo_name,
		"blueprint_id": bp_id,
		"blueprint_path": bp_path,
		"default_seed": 7001,
		"population": clampi((bp.get("rooms", []) as Array).size() * 10, 24, 800),
		"campaign_cycles": 0,
		"difficulty": "director",
		"playable_roles": ["engineering", "it", "observer"],
		"default_role": "engineering",
		"initial_overrides": overrides,
		"objectives": {
			"engineering": ["restore_air_quality_above_85", "zero_prolonged_blackout"],
			"it": ["resolve_primary_disclosure", "survive_audit_below_60_suspicion"],
		},
	}
	if not target_eq.is_empty():
		sc["ticket_01"] = {
			"id": "primary_fault_response",
			"title": "PRIMARY FAULT — %s" % silo_name.to_upper(),
			"target_eq_id": target_eq,
			"relay_eq_id": relay_eq,
			"divert_eq_id": divert_eq,
			"required_item_id": "part_seal",
			"warehouse_room_id": wh_room,
		}
	return normalize_scenario(sc)


static func normalize_scenario(raw: Dictionary) -> Dictionary:
	var sc := raw.duplicate(true)
	sc["schema_version"] = CURRENT_SCHEMA_VERSION
	sc["scenario_id"] = str(sc.get("scenario_id", "custom_scenario")).strip_edges()
	sc["title"] = str(sc.get("title", "Untitled Scenario")).strip_edges()
	sc["blueprint_id"] = str(sc.get("blueprint_id", "")).strip_edges()
	sc["blueprint_path"] = str(sc.get("blueprint_path", "")).strip_edges()
	sc["default_seed"] = maxi(1, int(sc.get("default_seed", 6001)))
	sc["population"] = clampi(int(sc.get("population", 48)), 1, 1200)
	sc["campaign_cycles"] = maxi(0, int(sc.get("campaign_cycles", 0)))
	sc["difficulty"] = str(sc.get("difficulty", "director"))
	var def_role := str(sc.get("default_role", "engineering"))
	if def_role not in VALID_ROLES:
		def_role = "engineering"
	sc["default_role"] = def_role

	var roles_clean: Array = []
	for r in sc.get("playable_roles", ["engineering", "it", "observer"]):
		var rs := str(r)
		if rs in VALID_ROLES and rs not in roles_clean:
			roles_clean.append(rs)
	if roles_clean.is_empty():
		roles_clean = ["engineering", "it", "observer"]
	sc["playable_roles"] = roles_clean

	var ov_clean: Array = []
	for ov_raw in sc.get("initial_overrides", []):
		if ov_raw is Dictionary:
			var ov := (ov_raw as Dictionary).duplicate(true)
			ov["cmd"] = str(ov.get("cmd", "inject_comp_wear"))
			ov["authority"] = str(ov.get("authority", "scenario_init"))
			if not (ov.get("payload") is Dictionary):
				ov["payload"] = {}
			ov_clean.append(ov)
	sc["initial_overrides"] = ov_clean

	if sc.has("ticket_01") and sc["ticket_01"] is Dictionary:
		sc["ticket_01"] = (sc["ticket_01"] as Dictionary).duplicate(true)
	if not (sc.get("objectives") is Dictionary):
		sc["objectives"] = {}
	return sc


static func to_canonical_json(sc_raw: Dictionary) -> String:
	var norm := normalize_scenario(sc_raw)
	return JSON.stringify(norm, "  ", true, false) + "\n"


static func load_from_file(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {"ok": false, "error": "Scenario file not found: %s" % path}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Failed to open scenario file: %s" % path}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {"ok": false, "error": "Invalid JSON root in scenario: %s" % path}
	return {"ok": true, "scenario": normalize_scenario(parsed as Dictionary), "path": path}


static func save_to_file(sc_raw: Dictionary, path: String, catalog: EquipmentCatalog = null, require_valid: bool = true) -> Dictionary:
	if path.is_empty():
		return {"ok": false, "error": "No target path specified for scenario save."}
	var norm := normalize_scenario(sc_raw)
	if require_valid:
		var val := validate_scenario(norm, catalog, true)
		if not bool(val["ok"]):
			return {"ok": false, "error": "Scenario has %d validation error(s)." % int(val["error_count"]), "validation": val}
	var parent_dir := path.get_base_dir()
	if parent_dir.begins_with("user://"):
		DirAccess.make_dir_recursive_absolute(parent_dir)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Failed to write scenario file: %s" % path}
	f.store_string(to_canonical_json(norm))
	f.flush()
	f.close()
	return {"ok": true, "path": path, "scenario_id": str(norm["scenario_id"])}


static func validate_scenario(
	sc_raw: Dictionary,
	catalog: EquipmentCatalog = null,
	check_disk_assets: bool = true,
	loaded_blueprint: Dictionary = {}
) -> Dictionary:
	var sc := normalize_scenario(sc_raw)
	var cat := catalog if catalog != null else EquipmentCatalog.load_from_file()
	var diags: Array[Dictionary] = []

	if str(sc.get("scenario_id", "")).is_empty():
		diags.append(_diag("ERROR", "MISSING_SCENARIO_ID", "Scenario ID cannot be empty."))
	if str(sc.get("title", "")).is_empty():
		diags.append(_diag("ERROR", "MISSING_TITLE", "Scenario title cannot be empty."))

	var bp: Dictionary = loaded_blueprint
	var bp_path := str(sc.get("blueprint_path", ""))
	if bp.is_empty():
		if bp_path.is_empty() or not FileAccess.file_exists(bp_path):
			diags.append(_diag("ERROR", "MISSING_BLUEPRINT", "Referenced blueprint_path '%s' does not exist." % bp_path))
		else:
			var svc := BlueprintService.new(cat)
			var lr := svc.load_from_file(bp_path)
			if not bool(lr.get("ok", false)):
				diags.append(_diag("ERROR", "INVALID_BLUEPRINT", str(lr.get("error", "Blueprint load failed."))))
			else:
				bp = svc.blueprint

	var bp_val: Dictionary = {"ok": true, "error_count": 0, "warning_count": 0, "diagnostics": []}
	var eq_defs_by_id: Dictionary = {}
	var rooms_by_id: Dictionary = {}
	if not bp.is_empty():
		bp_val = TopologyValidator.validate(bp, cat, check_disk_assets)
		for bd in bp_val.get("diagnostics", []):
			if bd is Dictionary and str((bd as Dictionary).get("severity", "")) == "ERROR":
				diags.append(_diag("ERROR", "BLUEPRINT_" + str(bd.get("code", "ERR")), str(bd.get("message", ""))))
		if not str(sc.get("blueprint_id", "")).is_empty() and str(sc["blueprint_id"]) != str(bp.get("blueprint_id", "")):
			diags.append(_diag("WARNING", "BLUEPRINT_ID_MISMATCH", "Scenario blueprint_id '%s' differs from blueprint '%s'." % [str(sc["blueprint_id"]), str(bp.get("blueprint_id", ""))]))
		for r in bp.get("rooms", []):
			if r is Dictionary:
				rooms_by_id[str((r as Dictionary).get("id", ""))] = r
		for eq in bp.get("equipment", []):
			if eq is Dictionary:
				eq_defs_by_id[str((eq as Dictionary).get("instance_id", ""))] = str((eq as Dictionary).get("def_id", ""))

	# Validate initial_overrides against loaded blueprint + catalog
	for i in range((sc["initial_overrides"] as Array).size()):
		var ov: Dictionary = sc["initial_overrides"][i]
		var cmd := str(ov.get("cmd", ""))
		if cmd not in ALLOWED_OVERRIDE_CMDS:
			diags.append(_diag("ERROR", "INVALID_OVERRIDE_CMD", "Override #%d uses unsupported command '%s'." % [i + 1, cmd]))
		var pl: Dictionary = ov.get("payload", {})
		var eq_id := str(pl.get("eq_id", ""))
		if not bp.is_empty():
			if eq_id.is_empty() or not eq_defs_by_id.has(eq_id):
				diags.append(_diag("ERROR", "OVERRIDE_UNKNOWN_EQ", "Override #%d references missing equipment '%s'." % [i + 1, eq_id]))
			elif cmd == "inject_comp_wear":
				var comp_id := str(pl.get("comp_id", ""))
				var edef := cat.get_def(str(eq_defs_by_id[eq_id]))
				var found_comp := false
				for cdef in edef.get("components", []):
					if cdef is Dictionary and str((cdef as Dictionary).get("id", "")) == comp_id:
						found_comp = true
						break
				if not found_comp:
					diags.append(_diag("ERROR", "OVERRIDE_UNKNOWN_COMP", "Override #%d references unknown component '%s' on '%s'." % [i + 1, comp_id, eq_id]))

	# Validate ticket_01 bindings if present
	if sc.has("ticket_01") and sc["ticket_01"] is Dictionary and not bp.is_empty():
		var t01: Dictionary = sc["ticket_01"]
		for k in ["target_eq_id", "relay_eq_id", "divert_eq_id"]:
			var tid := str(t01.get(k, ""))
			if not tid.is_empty() and not eq_defs_by_id.has(tid):
				diags.append(_diag("ERROR", "TICKET01_UNKNOWN_EQ", "ticket_01.%s references missing equipment '%s'." % [k, tid]))
		var wh := str(t01.get("warehouse_room_id", ""))
		if not wh.is_empty() and not rooms_by_id.has(wh):
			diags.append(_diag("ERROR", "TICKET01_UNKNOWN_ROOM", "ticket_01.warehouse_room_id references missing room '%s'." % wh))
		var req_item := str(t01.get("required_item_id", ""))
		if not req_item.is_empty() and not cat.has_item(req_item):
			diags.append(_diag("ERROR", "TICKET01_UNKNOWN_ITEM", "ticket_01.required_item_id references unknown item '%s'." % req_item))

	var err_count := 0
	var warn_count := 0
	for d in diags:
		if str(d["severity"]) == "ERROR":
			err_count += 1
		else:
			warn_count += 1
	return {
		"ok": err_count == 0,
		"error_count": err_count,
		"warning_count": warn_count,
		"diagnostics": diags,
		"blueprint_validation": bp_val,
	}


static func list_json_files(dirs: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for dpath in dirs:
		var da := DirAccess.open(dpath)
		if da == null:
			continue
		da.list_dir_begin()
		var fname := da.get_next()
		while not fname.is_empty():
			if not da.current_is_dir() and fname.ends_with(".json"):
				var full := dpath.path_join(fname)
				if full not in out:
					out.append(full)
			fname = da.get_next()
		da.list_dir_end()
	out.sort()
	return out


static func list_scenario_paths(include_user: bool = true) -> Array[String]:
	var dirs: Array[String] = ["res://data/scenarios"]
	if include_user:
		dirs.append("user://scenarios")
	return list_json_files(dirs)


static func list_blueprint_paths(include_user: bool = true) -> Array[String]:
	var dirs: Array[String] = ["res://data/blueprints"]
	if include_user:
		dirs.append("user://blueprints")
	return list_json_files(dirs)


static func _diag(sev: String, code: String, msg: String) -> Dictionary:
	return {"severity": sev, "code": code, "message": msg}
