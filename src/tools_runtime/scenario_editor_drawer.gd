class_name ScenarioEditorDrawer
extends PanelContainer
## Runtime Scenario Editor drawer mounted inside SiloWorkbench (ADR-031, ADR-043).
## Imports, edits, validates, exports canonical scenario JSONs, and launches directly into Sim Lab or Live Stage!

signal scenario_blueprint_requested(bp_path: String)
signal test_scenario_requested(scenario_dict: Dictionary)
signal play_live_requested(scenario_path: String, role_id: String)
signal status_message(msg: String, col: Color)

var scenario: Dictionary = {}
var source_path: String = ""
var _service: BlueprintService
var _catalog: EquipmentCatalog

var _scroll: ScrollContainer
var _root_vb: VBoxContainer
var _scenario_opt: OptionButton
var _id_edit: LineEdit
var _title_edit: LineEdit
var _bp_lbl: Label
var _seed_spin: SpinBox
var _pop_spin: SpinBox
var _cycles_spin: SpinBox
var _role_opt: OptionButton
var _target_eq_opt: OptionButton
var _relay_eq_opt: OptionButton
var _divert_eq_opt: OptionButton
var _wh_room_opt: OptionButton
var _ov_eq_opt: OptionButton
var _ov_comp_opt: OptionButton
var _ov_health_spin: SpinBox
var _ov_list_box: VBoxContainer
var _val_lbl: Label

var _scenario_paths: Array[String] = []
var _eq_ids: Array[String] = []
var _room_ids: Array[String] = []
var _ov_comp_ids: Array[String] = []
var _syncing: bool = false
var _built: bool = false


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	clip_contents = true
	custom_minimum_size = Vector2(400.0, 0.0)
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_INTEL, 2, 0))

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 14)
	_scroll.add_child(margin)

	_root_vb = VBoxContainer.new()
	_root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vb.add_theme_constant_override("separation", 8)
	margin.add_child(_root_vb)

	var hdr := Label.new()
	hdr.text = "SCENARIO EDITOR · IMPORT / VALIDATE / TEST"
	hdr.add_theme_font_override("font", SiloUITheme.sans_bold())
	hdr.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	hdr.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	_root_vb.add_child(hdr)

	# 1. Scenario File Selector Row
	_add_sec_hdr("SCENARIO FILE")
	_scenario_opt = OptionButton.new()
	_scenario_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scenario_opt.clip_text = true
	_scenario_opt.custom_minimum_size.y = SiloUITheme.btn_h(34.0)
	_root_vb.add_child(_scenario_opt)

	var f_row := HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 6)
	_root_vb.add_child(f_row)

	var b_load := SiloUITheme.make_btn("LOAD SELECTED", SiloUITheme.COL_INTEL, SiloUITheme.btn_h(34.0), SiloUITheme.FS_META)
	b_load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_load.pressed.connect(_on_load_selected)
	f_row.add_child(b_load)

	var b_new := SiloUITheme.make_btn("NEW FOR BP", SiloUITheme.COL_AMBER_HDR, SiloUITheme.btn_h(34.0), SiloUITheme.FS_META)
	b_new.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_new.pressed.connect(_on_new_for_blueprint)
	f_row.add_child(b_new)

	# 2. Metadata & Parameters
	_add_sec_hdr("SCENARIO METADATA & PARAMETERS")
	_bp_lbl = Label.new()
	_bp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bp_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_bp_lbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	_root_vb.add_child(_bp_lbl)

	_id_edit = _make_labeled_line("Scenario ID")
	_id_edit.text_changed.connect(func(t: String) -> void:
		if not _syncing:
			scenario["scenario_id"] = t.strip_edges()
			_refresh_validation()
	)
	_title_edit = _make_labeled_line("Display Title")
	_title_edit.text_changed.connect(func(t: String) -> void:
		if not _syncing:
			scenario["title"] = t
			_refresh_validation()
	)

	var num_grid := GridContainer.new()
	num_grid.columns = 2
	num_grid.add_theme_constant_override("h_separation", 8)
	num_grid.add_theme_constant_override("v_separation", 6)
	_root_vb.add_child(num_grid)

	_seed_spin = _make_grid_spin(num_grid, "Seed", 1, 999999, 6001)
	_seed_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing:
			scenario["default_seed"] = int(v)
	)
	_pop_spin = _make_grid_spin(num_grid, "Dwellers", 12, 1200, 48)
	_pop_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing:
			scenario["population"] = int(v)
	)
	_cycles_spin = _make_grid_spin(num_grid, "Campaign Cycles", 0, 60, 0)
	_cycles_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing:
			scenario["campaign_cycles"] = int(v)
	)

	var r_lbl := Label.new()
	r_lbl.text = "Default Role"
	r_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	num_grid.add_child(r_lbl)
	_role_opt = OptionButton.new()
	_role_opt.add_item("Chief Engineer", 0)
	_role_opt.add_item("Head of IT", 1)
	_role_opt.add_item("Observer AI", 2)
	_role_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing and idx >= 0 and idx < ScenarioSchema.VALID_ROLES.size():
			scenario["default_role"] = ScenarioSchema.VALID_ROLES[idx]
	)
	num_grid.add_child(_role_opt)

	# 3. Initial Fault Overrides
	_add_sec_hdr("INITIAL FAULT OVERRIDES")
	_ov_list_box = VBoxContainer.new()
	_ov_list_box.add_theme_constant_override("separation", 4)
	_root_vb.add_child(_ov_list_box)

	var add_card := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_INSET)
	_root_vb.add_child(add_card)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 6)
	add_card.add_child(av)

	_ov_eq_opt = OptionButton.new()
	_ov_eq_opt.clip_text = true
	_ov_eq_opt.item_selected.connect(func(_idx: int) -> void: _populate_override_components())
	av.add_child(_ov_eq_opt)

	var comp_h := HBoxContainer.new()
	comp_h.add_theme_constant_override("separation", 6)
	av.add_child(comp_h)

	_ov_comp_opt = OptionButton.new()
	_ov_comp_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ov_comp_opt.clip_text = true
	comp_h.add_child(_ov_comp_opt)

	_ov_health_spin = SpinBox.new()
	_ov_health_spin.min_value = 0
	_ov_health_spin.max_value = 100
	_ov_health_spin.value = 12
	_ov_health_spin.suffix = "%"
	_ov_health_spin.custom_minimum_size.x = 92.0
	comp_h.add_child(_ov_health_spin)

	var b_add_ov := SiloUITheme.make_btn("+ ADD WEAR OVERRIDE", SiloUITheme.COL_WARN, SiloUITheme.btn_h(34.0), SiloUITheme.FS_META)
	b_add_ov.pressed.connect(_on_add_override)
	av.add_child(b_add_ov)

	# 4. Primary Ticket / Objective Bindings
	_add_sec_hdr("PRIMARY OBJECTIVE TARGETS")
	_target_eq_opt = _make_labeled_opt("Fault Machine")
	_relay_eq_opt = _make_labeled_opt("Data Relay")
	_divert_eq_opt = _make_labeled_opt("Divert Machine")
	_wh_room_opt = _make_labeled_opt("Supply Warehouse")
	for opt_ctrl: OptionButton in [_target_eq_opt, _relay_eq_opt, _divert_eq_opt, _wh_room_opt]:
		opt_ctrl.item_selected.connect(func(_i: int) -> void: _sync_ticket_from_controls())

	# 5. Validation Readout & Action Buttons
	_add_sec_hdr("VALIDATION & EXPORT")
	_val_lbl = Label.new()
	_val_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_val_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_val_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_root_vb.add_child(_val_lbl)

	var act1 := HBoxContainer.new()
	act1.add_theme_constant_override("separation", 6)
	_root_vb.add_child(act1)

	var b_val := SiloUITheme.make_btn("VALIDATE", SiloUITheme.COL_INTEL, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
	b_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_val.pressed.connect(func() -> void:
		var v := _refresh_validation()
		status_message.emit(
			"Scenario valid! Ready to save or test." if bool(v["ok"]) else "Scenario has %d validation error(s)." % int(v["error_count"]),
			SiloUITheme.COL_OK if bool(v["ok"]) else SiloUITheme.COL_CRIT
		)
	)
	act1.add_child(b_val)

	var b_save := SiloUITheme.make_btn("SAVE SCENARIO", SiloUITheme.COL_OK, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
	b_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_save.pressed.connect(save_current_scenario)
	act1.add_child(b_save)

	var act2 := HBoxContainer.new()
	act2.add_theme_constant_override("separation", 6)
	_root_vb.add_child(act2)

	var b_test := SiloUITheme.make_btn("▶ TEST IN SIM LAB", SiloUITheme.COL_AMBER_HDR, SiloUITheme.btn_h(38.0), SiloUITheme.FS_META)
	b_test.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_test.pressed.connect(func() -> void:
		var v := _refresh_validation()
		if not bool(v["ok"]):
			status_message.emit("Fix %d scenario error(s) before testing." % int(v["error_count"]), SiloUITheme.COL_CRIT)
			return
		test_scenario_requested.emit(ScenarioSchema.normalize_scenario(scenario))
	)
	act2.add_child(b_test)

	var b_play := SiloUITheme.make_btn("PLAY LIVE STAGE", SiloUITheme.COL_OK, SiloUITheme.btn_h(38.0), SiloUITheme.FS_META)
	b_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_play.pressed.connect(_on_play_live)
	act2.add_child(b_play)


func bind_context(service: BlueprintService, catalog: EquipmentCatalog) -> void:
	setup()
	_service = service
	_catalog = catalog
	refresh_scenario_list()
	_populate_blueprint_dropdowns()
	if scenario.is_empty():
		var matched := _find_matching_scenario_for_blueprint(str(service.blueprint.get("blueprint_id", "")))
		if not matched.is_empty():
			load_scenario_file(matched, false)
		else:
			scenario = ScenarioSchema.make_default_scenario(service.blueprint, service.source_path)
			source_path = ""
			_sync_controls_from_scenario()
	else:
		_sync_controls_from_scenario()


func refresh_scenario_list() -> void:
	_scenario_paths = ScenarioSchema.list_scenario_paths(true)
	if _scenario_opt == null:
		return
	_scenario_opt.clear()
	for i in range(_scenario_paths.size()):
		var p := _scenario_paths[i]
		var tag := "[USER] " if p.begins_with("user://") else ""
		_scenario_opt.add_item(tag + p.get_file(), i)
		if p == source_path:
			_scenario_opt.select(i)


func load_scenario_file(path: String, emit_bp_request: bool = true) -> Dictionary:
	var res := ScenarioSchema.load_from_file(path)
	if not bool(res.get("ok", false)):
		status_message.emit(str(res.get("error", "Load failed")), SiloUITheme.COL_CRIT)
		return res
	scenario = res["scenario"]
	source_path = path
	var bp_path := str(scenario.get("blueprint_path", ""))
	if emit_bp_request and not bp_path.is_empty() and _service != null and bp_path != _service.source_path:
		scenario_blueprint_requested.emit(bp_path)
	_populate_blueprint_dropdowns()
	_sync_controls_from_scenario()
	refresh_scenario_list()
	status_message.emit("Loaded scenario '%s'." % str(scenario.get("title", path.get_file())), SiloUITheme.COL_INTEL)
	return res


func save_current_scenario(custom_path: String = "") -> Dictionary:
	var target := custom_path
	if target.is_empty():
		var sid := str(scenario.get("scenario_id", "custom_scenario")).to_lower().replace(" ", "_")
		if not source_path.is_empty() and source_path.begins_with("user://"):
			target = source_path
		else:
			target = "user://scenarios/%s.json" % sid
	var res := ScenarioSchema.save_to_file(scenario, target, _catalog, true)
	if bool(res.get("ok", false)):
		source_path = target
		refresh_scenario_list()
		status_message.emit("Saved scenario -> %s" % target, SiloUITheme.COL_OK)
	else:
		status_message.emit(str(res.get("error", "Scenario save failed.")), SiloUITheme.COL_CRIT)
	_refresh_validation()
	return res


func _on_load_selected() -> void:
	var idx := _scenario_opt.selected
	if idx >= 0 and idx < _scenario_paths.size():
		load_scenario_file(_scenario_paths[idx], true)


func _on_new_for_blueprint() -> void:
	if _service == null:
		return
	scenario = ScenarioSchema.make_default_scenario(_service.blueprint, _service.source_path)
	source_path = ""
	_populate_blueprint_dropdowns()
	_sync_controls_from_scenario()
	status_message.emit("Created new scenario linked to %s." % str(_service.blueprint.get("silo_name", "")), SiloUITheme.COL_AMBER_HDR)


func _on_add_override() -> void:
	if _ov_eq_opt.selected < 0 or _ov_eq_opt.selected >= _eq_ids.size():
		return
	if _ov_comp_opt.selected < 0 or _ov_comp_opt.selected >= _ov_comp_ids.size():
		return
	var eq_id := _eq_ids[_ov_eq_opt.selected]
	var comp_id := _ov_comp_ids[_ov_comp_opt.selected]
	var health_v := float(_ov_health_spin.value)
	var ovs: Array = scenario.get("initial_overrides", [])
	ovs.append({
		"cmd": "inject_comp_wear",
		"authority": "scenario_init",
		"payload": {"eq_id": eq_id, "comp_id": comp_id, "health": health_v},
	})
	scenario["initial_overrides"] = ovs
	_rebuild_override_list()
	_refresh_validation()


func _on_play_live() -> void:
	var v := _refresh_validation()
	if not bool(v["ok"]):
		status_message.emit("Fix scenario errors before launching Live Stage.", SiloUITheme.COL_CRIT)
		return
	var play_path := source_path
	if play_path.is_empty():
		var sr := save_current_scenario()
		if not bool(sr.get("ok", false)):
			return
		play_path = str(sr["path"])
	play_live_requested.emit(play_path, str(scenario.get("default_role", "engineering")))


func _populate_blueprint_dropdowns() -> void:
	_eq_ids.clear()
	_room_ids.clear()
	if _service == null:
		return
	for eq_raw in _service.blueprint.get("equipment", []):
		if eq_raw is Dictionary:
			_eq_ids.append(str((eq_raw as Dictionary).get("instance_id", "")))
	for r_raw in _service.blueprint.get("rooms", []):
		if r_raw is Dictionary:
			_room_ids.append(str((r_raw as Dictionary).get("id", "")))

	_fill_eq_opt(_ov_eq_opt, false)
	_fill_eq_opt(_target_eq_opt, true)
	_fill_eq_opt(_relay_eq_opt, true)
	_fill_eq_opt(_divert_eq_opt, true)

	_wh_room_opt.clear()
	_wh_room_opt.add_item("(None)", 0)
	for i in range(_room_ids.size()):
		var rid := _room_ids[i]
		var rname := _room_label(rid)
		_wh_room_opt.add_item(rname, i + 1)
	_populate_override_components()


func _fill_eq_opt(opt: OptionButton, include_none: bool) -> void:
	opt.clear()
	var offset := 0
	if include_none:
		opt.add_item("(None)", 0)
		offset = 1
	for i in range(_eq_ids.size()):
		opt.add_item(_eq_label(_eq_ids[i]), i + offset)


func _populate_override_components() -> void:
	_ov_comp_ids.clear()
	_ov_comp_opt.clear()
	if _service == null or _catalog == null or _ov_eq_opt.selected < 0 or _ov_eq_opt.selected >= _eq_ids.size():
		return
	var eq_id := _eq_ids[_ov_eq_opt.selected]
	var def_id := ""
	for eq_raw in _service.blueprint.get("equipment", []):
		if eq_raw is Dictionary and str((eq_raw as Dictionary).get("instance_id", "")) == eq_id:
			def_id = str((eq_raw as Dictionary).get("def_id", ""))
			break
	var edef := _catalog.get_def(def_id)
	for c_raw in edef.get("components", []):
		if c_raw is Dictionary:
			var cd := c_raw as Dictionary
			var cid := str(cd.get("id", ""))
			_ov_comp_ids.append(cid)
			_ov_comp_opt.add_item(str(cd.get("name", cid)), _ov_comp_ids.size() - 1)


func _sync_controls_from_scenario() -> void:
	_syncing = true
	_id_edit.text = str(scenario.get("scenario_id", ""))
	_title_edit.text = str(scenario.get("title", ""))
	_bp_lbl.text = "Blueprint: %s (%s)" % [str(scenario.get("blueprint_id", "")), str(scenario.get("blueprint_path", "")).get_file()]
	_seed_spin.value = int(scenario.get("default_seed", 6001))
	_pop_spin.value = int(scenario.get("population", 48))
	_cycles_spin.value = int(scenario.get("campaign_cycles", 0))
	var ridx := ScenarioSchema.VALID_ROLES.find(str(scenario.get("default_role", "engineering")))
	_role_opt.select(maxi(0, ridx))

	var t01: Dictionary = scenario.get("ticket_01", {}) if scenario.get("ticket_01") is Dictionary else {}
	_select_opt_id(_target_eq_opt, _eq_ids, str(t01.get("target_eq_id", "")), true)
	_select_opt_id(_relay_eq_opt, _eq_ids, str(t01.get("relay_eq_id", "")), true)
	_select_opt_id(_divert_eq_opt, _eq_ids, str(t01.get("divert_eq_id", "")), true)
	_select_opt_id(_wh_room_opt, _room_ids, str(t01.get("warehouse_room_id", "")), true)
	_syncing = false
	_rebuild_override_list()
	_refresh_validation()


func _sync_ticket_from_controls() -> void:
	if _syncing:
		return
	var teq := _get_opt_id(_target_eq_opt, _eq_ids, true)
	var req := _get_opt_id(_relay_eq_opt, _eq_ids, true)
	var deq := _get_opt_id(_divert_eq_opt, _eq_ids, true)
	var wh := _get_opt_id(_wh_room_opt, _room_ids, true)
	if teq.is_empty() and req.is_empty() and wh.is_empty():
		scenario.erase("ticket_01")
	else:
		var t01: Dictionary = (scenario.get("ticket_01", {}) as Dictionary).duplicate(true)
		t01["id"] = str(t01.get("id", "primary_fault_response"))
		t01["title"] = str(t01.get("title", "PRIMARY FAULT RESPONSE"))
		t01["target_eq_id"] = teq
		t01["relay_eq_id"] = req
		t01["divert_eq_id"] = deq
		t01["warehouse_room_id"] = wh
		t01["required_item_id"] = str(t01.get("required_item_id", "part_seal"))
		scenario["ticket_01"] = t01
	_refresh_validation()


func _rebuild_override_list() -> void:
	for c in _ov_list_box.get_children():
		c.queue_free()
	var ovs: Array = scenario.get("initial_overrides", [])
	if ovs.is_empty():
		var emp := Label.new()
		emp.text = "No initial fault overrides configured."
		emp.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		emp.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
		_ov_list_box.add_child(emp)
		return
	for i in range(ovs.size()):
		var ov: Dictionary = ovs[i]
		var pl: Dictionary = ov.get("payload", {})
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_ov_list_box.add_child(row)
		var lbl := Label.new()
		lbl.text = "• %s · %s -> %.0f%%" % [_eq_label(str(pl.get("eq_id", ""))), str(pl.get("comp_id", "")), float(pl.get("health", 0.0))]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		lbl.add_theme_color_override("font_color", SiloUITheme.COL_WARN)
		row.add_child(lbl)
		var del_b := SiloUITheme.make_btn("×", SiloUITheme.COL_CRIT, SiloUITheme.btn_h(28.0), SiloUITheme.FS_META)
		var cap_i := i
		del_b.pressed.connect(func() -> void:
			var arr: Array = scenario.get("initial_overrides", [])
			if cap_i >= 0 and cap_i < arr.size():
				arr.remove_at(cap_i)
				scenario["initial_overrides"] = arr
				_rebuild_override_list()
				_refresh_validation()
		)
		row.add_child(del_b)


func _refresh_validation() -> Dictionary:
	var bp := _service.blueprint if _service != null else {}
	var v := ScenarioSchema.validate_scenario(scenario, _catalog, true, bp)
	if bool(v["ok"]):
		_val_lbl.text = "VALID SCENARIO · 0 ERRORS / %d WARN" % int(v["warning_count"])
		_val_lbl.add_theme_color_override("font_color", SiloUITheme.COL_OK)
	else:
		var lines: Array[String] = ["INVALID · %d ERROR(S):" % int(v["error_count"])]
		for d in v["diagnostics"]:
			if str(d.get("severity", "")) == "ERROR":
				lines.append("- %s" % str(d.get("message", "")))
		_val_lbl.text = "\n".join(lines)
		_val_lbl.add_theme_color_override("font_color", SiloUITheme.COL_CRIT)
	return v


func _find_matching_scenario_for_blueprint(bp_id: String) -> String:
	for p in _scenario_paths:
		var lr := ScenarioSchema.load_from_file(p)
		if bool(lr.get("ok", false)) and str((lr["scenario"] as Dictionary).get("blueprint_id", "")) == bp_id:
			return p
	return ""


func _eq_label(eq_id: String) -> String:
	if _service == null:
		return eq_id
	for eq_raw in _service.blueprint.get("equipment", []):
		if eq_raw is Dictionary and str((eq_raw as Dictionary).get("instance_id", "")) == eq_id:
			var ed := eq_raw as Dictionary
			var lbl := str(ed.get("label", ""))
			if not lbl.is_empty():
				return lbl
			if _catalog != null:
				return str(_catalog.get_def(str(ed.get("def_id", ""))).get("name", eq_id))
	return eq_id


func _room_label(room_id: String) -> String:
	if _service == null:
		return room_id
	for r_raw in _service.blueprint.get("rooms", []):
		if r_raw is Dictionary and str((r_raw as Dictionary).get("id", "")) == room_id:
			return str((r_raw as Dictionary).get("name", room_id))
	return room_id


func _select_opt_id(opt: OptionButton, ids: Array[String], val: String, has_none: bool) -> void:
	if val.is_empty():
		opt.select(0)
		return
	var idx := ids.find(val)
	if idx >= 0:
		opt.select(idx + (1 if has_none else 0))
	else:
		opt.select(0)


func _get_opt_id(opt: OptionButton, ids: Array[String], has_none: bool) -> String:
	var sel := opt.selected - (1 if has_none else 0)
	if sel >= 0 and sel < ids.size():
		return ids[sel]
	return ""


func _add_sec_hdr(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", SiloUITheme.sans_bold())
	l.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	l.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	_root_vb.add_child(l)


func _make_labeled_line(caption: String) -> LineEdit:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_root_vb.add_child(row)
	var l := Label.new()
	l.text = caption
	l.custom_minimum_size.x = 112.0
	l.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	row.add_child(l)
	var le := LineEdit.new()
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.custom_minimum_size.y = SiloUITheme.btn_h(32.0)
	row.add_child(le)
	return le


func _make_labeled_opt(caption: String) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_root_vb.add_child(row)
	var l := Label.new()
	l.text = caption
	l.custom_minimum_size.x = 124.0
	l.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	row.add_child(l)
	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.clip_text = true
	opt.custom_minimum_size.y = SiloUITheme.btn_h(32.0)
	row.add_child(opt)
	return opt


func _make_grid_spin(grid: GridContainer, caption: String, min_v: float, max_v: float, def_v: float) -> SpinBox:
	var l := Label.new()
	l.text = caption
	l.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	grid.add_child(l)
	var sb := SpinBox.new()
	sb.min_value = min_v
	sb.max_value = max_v
	sb.value = def_v
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(sb)
	return sb
