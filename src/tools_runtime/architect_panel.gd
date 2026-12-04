class_name ArchitectPanel
extends PanelContainer
## Player-facing right drawer for Silo Architect Mode (ADR-038, ADR-044).
## Plain-English controls (>= 12px fonts, >= 48px touch targets), starter/clone library,
## starting population/seed/stock sliders, live TopologyValidator Launch Checklist,
## and 1-click launch into Observer Survival Lab or Committed Departmental Play.

signal room_template_selected(template_id: String)
signal equipment_def_selected(def_id: String)
signal diagnostic_focus_requested(room_id: String, entity_id: String)
signal delete_selected_requested()
signal starter_requested(kind: String)
signal blueprint_load_requested(path: String)
signal blueprint_save_requested(silo_name: String)
signal metadata_changed(silo_name: String)
signal equipment_tuned(eq_id: String, patch: Dictionary)
signal stock_changed(seals: int, relays: int, coils: int)
signal launch_observer_requested(seed_val: int, pop: int)
signal launch_role_requested(role_id: String, seed_val: int, pop: int)

var active_room_template: String = "modular_shell"
var active_eq_def: String = "eq_def_cold_reserve_scrubber"
var starting_seed: int = 7742
var starting_pop: int = 120
var stock_seals: int = 4
var stock_relays: int = 4
var stock_coils: int = 2

var _scroll: ScrollContainer
var _root_vb: VBoxContainer
var _status_lbl: Label
var _bp_opt: OptionButton
var _name_edit: LineEdit
var _seed_spin: SpinBox
var _pop_spin: SpinBox
var _seals_spin: SpinBox
var _relays_spin: SpinBox
var _coils_spin: SpinBox
var _palette_box: VBoxContainer
var _inspect_box: VBoxContainer
var _checklist_box: VBoxContainer
var _launch_obs_btn: Button
var _launch_eng_btn: Button
var _launch_it_btn: Button

var _bp_paths: Array[String] = []
var _syncing: bool = false
var _last_sig: String = ""
var _seed_seq: int = 7742
var _built: bool = false


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	clip_contents = true
	custom_minimum_size = Vector2(416.0, 0.0)
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_AMBER_HDR, 2, 0))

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
	hdr.text = "SILO ARCHITECT · CUSTOM BUILDER"
	hdr.add_theme_font_override("font", SiloUITheme.sans_bold())
	hdr.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	hdr.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	_root_vb.add_child(hdr)

	_status_lbl = Label.new()
	_status_lbl.text = "Design your subterranean silo, validate wiring, test autonomously, then step inside."
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_status_lbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	_root_vb.add_child(_status_lbl)

	# 1. Blueprint Library & Starters
	_add_sec_hdr("BLUEPRINT LIBRARY & STARTERS")
	var st_row := HBoxContainer.new()
	st_row.add_theme_constant_override("separation", 5)
	_root_vb.add_child(st_row)
	for spec in [
		["blank_4l", "NEW 4-LEVEL"],
		["clone_silo09", "CLONE SILO-09"],
		["clone_cold", "CLONE 12-ROOM"],
	]:
		var b := SiloUITheme.make_btn(str(spec[1]), SiloUITheme.COL_BORDER_STEEL, SiloUITheme.btn_h(34.0), SiloUITheme.FS_META)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_k := str(spec[0])
		b.pressed.connect(func() -> void: starter_requested.emit(cap_k))
		st_row.add_child(b)

	var lib_row := HBoxContainer.new()
	lib_row.add_theme_constant_override("separation", 5)
	_root_vb.add_child(lib_row)
	_bp_opt = OptionButton.new()
	_bp_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bp_opt.clip_text = true
	_bp_opt.custom_minimum_size.y = SiloUITheme.btn_h(34.0)
	lib_row.add_child(_bp_opt)

	var b_load := SiloUITheme.make_btn("OPEN", SiloUITheme.COL_INTEL, SiloUITheme.btn_h(34.0), SiloUITheme.FS_META)
	b_load.pressed.connect(func() -> void:
		if _bp_opt.selected >= 0 and _bp_opt.selected < _bp_paths.size():
			blueprint_load_requested.emit(_bp_paths[_bp_opt.selected])
	)
	lib_row.add_child(b_load)

	var b_save := SiloUITheme.make_btn("SAVE", SiloUITheme.COL_OK, SiloUITheme.btn_h(34.0), SiloUITheme.FS_META, "Save custom blueprint to your personal library.")
	b_save.pressed.connect(func() -> void: blueprint_save_requested.emit(_name_edit.text.strip_edges()))
	lib_row.add_child(b_save)

	# 2. Silo Name, Population, Seed & Warehouse Starting Stock
	_add_sec_hdr("SILO IDENTITY & STARTING RESOURCES")
	var n_row := HBoxContainer.new()
	n_row.add_theme_constant_override("separation", 6)
	_root_vb.add_child(n_row)
	var nl := Label.new()
	nl.text = "Silo Name"
	nl.custom_minimum_size.x = 84.0
	nl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	n_row.add_child(nl)
	_name_edit = LineEdit.new()
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.custom_minimum_size.y = SiloUITheme.btn_h(32.0)
	_name_edit.text_submitted.connect(func(t: String) -> void: metadata_changed.emit(t.strip_edges()))
	_name_edit.focus_exited.connect(func() -> void:
		if not _syncing:
			metadata_changed.emit(_name_edit.text.strip_edges())
	)
	n_row.add_child(_name_edit)

	var p_grid := GridContainer.new()
	p_grid.columns = 2
	p_grid.add_theme_constant_override("h_separation", 8)
	p_grid.add_theme_constant_override("v_separation", 6)
	_root_vb.add_child(p_grid)

	_pop_spin = _make_grid_spin(p_grid, "Starting Dwellers", 24, 1200, 120, 12)
	_pop_spin.value_changed.connect(func(v: float) -> void: starting_pop = int(v))

	var s_lbl := Label.new()
	s_lbl.text = "Simulation Seed"
	s_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	p_grid.add_child(s_lbl)
	var s_box := HBoxContainer.new()
	s_box.add_theme_constant_override("separation", 4)
	p_grid.add_child(s_box)
	_seed_spin = SpinBox.new()
	_seed_spin.min_value = 1
	_seed_spin.max_value = 999999
	_seed_spin.value = starting_seed
	_seed_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_spin.value_changed.connect(func(v: float) -> void: starting_seed = int(v))
	s_box.add_child(_seed_spin)
	var b_rnd := SiloUITheme.make_btn("RND", SiloUITheme.COL_INTEL, SiloUITheme.btn_h(30.0), SiloUITheme.FS_META)
	b_rnd.pressed.connect(func() -> void:
		_seed_seq = (_seed_seq * 1103 + 12345) % 99991 + 100
		starting_seed = _seed_seq
		_seed_spin.value = starting_seed
	)
	s_box.add_child(b_rnd)

	var stock_row := HBoxContainer.new()
	stock_row.add_theme_constant_override("separation", 6)
	_root_vb.add_child(stock_row)
	_seals_spin = _make_stock_spin(stock_row, "Seals", 4)
	_relays_spin = _make_stock_spin(stock_row, "Relays", 4)
	_coils_spin = _make_stock_spin(stock_row, "Coils", 2)

	# 3. Contextual Build Tool Palette + Inspector + Launch Checklist
	_palette_box = VBoxContainer.new()
	_palette_box.add_theme_constant_override("separation", 5)
	_root_vb.add_child(_palette_box)

	_inspect_box = VBoxContainer.new()
	_inspect_box.add_theme_constant_override("separation", 5)
	_root_vb.add_child(_inspect_box)

	_checklist_box = VBoxContainer.new()
	_checklist_box.add_theme_constant_override("separation", 5)
	_root_vb.add_child(_checklist_box)

	# 4. Launch Controls (Survival Lab + Committed Role Entry)
	_add_sec_hdr("TEST & ENTER YOUR SILO")
	_launch_obs_btn = SiloUITheme.make_btn("▶ RUN SURVIVAL LAB (AUTONOMOUS AI)", SiloUITheme.COL_OK, SiloUITheme.btn_h(44.0), SiloUITheme.FS_BODY, "Stress-test your silo at 1x-20x speed with autonomous AI departments and inspect your Survival Report Card.")
	_launch_obs_btn.pressed.connect(func() -> void: launch_observer_requested.emit(starting_seed, starting_pop))
	_root_vb.add_child(_launch_obs_btn)

	var role_row := HBoxContainer.new()
	role_row.add_theme_constant_override("separation", 6)
	_root_vb.add_child(role_row)

	_launch_eng_btn = SiloUITheme.make_btn("ENTER AS ENGINEER", SiloUITheme.COL_AMBER_HDR, SiloUITheme.btn_h(42.0), SiloUITheme.FS_META, "Enter this silo directly as Chief Engineer with real grid & repair authority.")
	_launch_eng_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_launch_eng_btn.pressed.connect(func() -> void: launch_role_requested.emit(KnowledgeStore.ROLE_ENG, starting_seed, starting_pop))
	role_row.add_child(_launch_eng_btn)

	_launch_it_btn = SiloUITheme.make_btn("ENTER AS HEAD OF IT", SiloUITheme.COL_INTEL, SiloUITheme.btn_h(42.0), SiloUITheme.FS_META, "Enter this silo directly as Head of IT with strict data-link blind spots.")
	_launch_it_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_launch_it_btn.clip_text = true
	_launch_it_btn.pressed.connect(func() -> void: launch_role_requested.emit(KnowledgeStore.ROLE_IT, starting_seed, starting_pop))
	role_row.add_child(_launch_it_btn)

	var b_qm := SiloUITheme.make_btn("ENTER AS QUARTERMASTER (SUPPLY & LOGISTICS)", QuartermasterPanelBuilder.COL_QM_GOLD, SiloUITheme.btn_h(40.0), SiloUITheme.FS_META, "Enter this silo directly as Quartermaster: manage Porter Spine squads, Workshop part crafting & reserve quotas.")
	b_qm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_qm.clip_text = true
	b_qm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b_qm.pressed.connect(func() -> void: launch_role_requested.emit(KnowledgeStore.ROLE_QM, starting_seed, starting_pop))
	_root_vb.add_child(b_qm)


func set_status_message(msg: String, col: Color = SiloUITheme.COL_INTEL) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func refresh_blueprint_library(current_path: String) -> void:
	_bp_paths = ScenarioSchema.list_blueprint_paths(true)
	if _bp_opt == null:
		return
	_bp_opt.clear()
	for i in range(_bp_paths.size()):
		var p := _bp_paths[i]
		var tag := "[MY SILO] " if p.begins_with("user://") else ""
		_bp_opt.add_item(tag + p.get_file().get_basename().replace("_", " ").capitalize(), i)
		if p == current_path:
			_bp_opt.select(i)


func sync_stock_from_blueprint(bp: Dictionary) -> void:
	_syncing = true
	var invs: Dictionary = bp.get("initial_inventories", {})
	var found := false
	for rid in invs.keys():
		var c: Variant = invs[rid]
		if c is Dictionary:
			var items: Dictionary = (c as Dictionary).get("items", {})
			stock_seals = int(items.get("part_seal", 4))
			stock_relays = int(items.get("part_relay", 4))
			stock_coils = int(items.get("part_coil", 2))
			found = true
			break
	if not found:
		stock_seals = 4
		stock_relays = 4
		stock_coils = 2
	if _seals_spin != null:
		_seals_spin.value = stock_seals
		_relays_spin.value = stock_relays
		_coils_spin.value = stock_coils
	_syncing = false


func invalidate_cache() -> void:
	_last_sig = ""


func refresh(tool_id: String, service: BlueprintService, validation: Dictionary, sel_room_id: String, sel_eq_id: String) -> void:
	var sig := "arch|%s|%s|%s|%s|%s|%d|%d|%s" % [
		tool_id, active_room_template, active_eq_def, sel_room_id, sel_eq_id,
		int(validation.get("error_count", 0)), int(validation.get("warning_count", 0)),
		service.get_hash().substr(0, 10)
	]
	if sig == _last_sig:
		return
	_last_sig = sig

	_syncing = true
	_name_edit.text = str(service.blueprint.get("silo_name", "CUSTOM SILO"))
	_syncing = false

	_clear_box(_palette_box)
	_clear_box(_inspect_box)
	_clear_box(_checklist_box)

	if tool_id == "add_room":
		_add_sec_hdr_to(_palette_box, "ROOM PALETTE (TAP EMPTY BAY SLOT)")
		for tid in BlueprintSchema.ROOM_TEMPLATES.keys():
			var tmpl: Dictionary = BlueprintSchema.ROOM_TEMPLATES[tid]
			var is_sel := (str(tid) == active_room_template)
			var btn := SiloUITheme.make_btn(
				str(tmpl.get("name", tid)).to_upper(),
				SiloUITheme.COL_OK if is_sel else SiloUITheme.COL_BORDER_STEEL,
				SiloUITheme.btn_h(34.0),
				SiloUITheme.FS_META
			)
			var cap_tid := str(tid)
			btn.pressed.connect(func() -> void:
				active_room_template = cap_tid
				_last_sig = ""
				room_template_selected.emit(cap_tid)
			)
			_palette_box.add_child(btn)
	elif tool_id == "place_eq":
		_add_sec_hdr_to(_palette_box, "MACHINERY PALETTE (TAP INSIDE ANY ROOM)")
		for did in service.catalog.def_order:
			var d := service.catalog.get_def(did)
			var is_sel := (did == active_eq_def)
			var role_tag := str(d.get("power_role", "utility")).capitalize()
			var mw_txt := ""
			if float(d.get("rated_supply_mw", 0.0)) > 0.0:
				mw_txt = " · +%.0f MW" % float(d["rated_supply_mw"])
			elif float(d.get("power_demand_mw", 0.0)) > 0.0:
				mw_txt = " · %.0f MW" % float(d["power_demand_mw"])
			var btn := SiloUITheme.make_btn(
				"%s (%s%s)" % [str(d.get("name", did)), role_tag, mw_txt],
				SiloUITheme.COL_OK if is_sel else SiloUITheme.COL_BORDER_STEEL,
				SiloUITheme.btn_h(34.0),
				SiloUITheme.FS_META
			)
			var cap_did := did
			btn.pressed.connect(func() -> void:
				active_eq_def = cap_did
				_last_sig = ""
				equipment_def_selected.emit(cap_did)
			)
			_palette_box.add_child(btn)
	elif tool_id == "wire_power" or tool_id == "wire_data":
		_add_sec_hdr_to(_palette_box, "TAP-TO-WIRE (%s)" % ("POWER CONDUIT" if tool_id == "wire_power" else "DATA TRUNK"))
		_add_body(_palette_box, "Tap an OUT socket on your power/data source, then tap an IN socket on the target machine. Works identically on mouse and touchscreens! Press Esc to cancel.")

	# Inspector for selected machine or room
	var resolver := BlueprintResolver.new()
	resolver.bind(service.blueprint)
	if not sel_eq_id.is_empty() and resolver.equipment_by_id.has(sel_eq_id):
		var eq: Dictionary = resolver.equipment_by_id[sel_eq_id]
		var eq_def := service.catalog.get_def(str(eq.get("def_id", "")))
		var eq_name := str(eq.get("label", eq_def.get("name", "Machine")))
		var rname := str(resolver.rooms_by_id.get(str(eq.get("room_id", "")), {}).get("name", "Bay"))
		_add_sec_hdr_to(_inspect_box, "SELECTED MACHINE: %s" % eq_name.to_upper(), SiloUITheme.COL_INTEL)
		_add_body(_inspect_box, "Bay: %s  |  Type: %s" % [rname, str(eq_def.get("name", ""))])
		var prole := str(eq_def.get("power_role", "none"))
		var ist: Dictionary = eq.get("initial_state", {}) if eq.get("initial_state") is Dictionary else {}
		if prole == "breaker":
			var cur_trip := float(ist.get("trip_rating_mw", eq_def.get("trip_rating_mw", 24.0)))
			_add_tuning_spin(_inspect_box, "Breaker Trip Rating (MW)", 8.0, 90.0, cur_trip, 2.0, func(v: float) -> void:
				equipment_tuned.emit(sel_eq_id, {"trip_rating_mw": v})
			)
		elif prole == "generator":
			var cur_sup := float(ist.get("rated_supply_mw", eq_def.get("rated_supply_mw", 42.0)))
			_add_tuning_spin(_inspect_box, "Generator Output (MW)", 10.0, 120.0, cur_sup, 2.0, func(v: float) -> void:
				equipment_tuned.emit(sel_eq_id, {"rated_supply_mw": v})
			)
		var del_b := SiloUITheme.make_btn("REMOVE MACHINE", SiloUITheme.COL_CRIT, SiloUITheme.btn_h(34.0), SiloUITheme.FS_META)
		del_b.pressed.connect(func() -> void: delete_selected_requested.emit())
		_inspect_box.add_child(del_b)
	elif not sel_room_id.is_empty() and resolver.rooms_by_id.has(sel_room_id):
		var rm: Dictionary = resolver.rooms_by_id[sel_room_id]
		_add_sec_hdr_to(_inspect_box, "SELECTED BAY: %s" % str(rm.get("name", "Room")).to_upper(), SiloUITheme.COL_INTEL)
		_add_body(_inspect_box, "Level L%02d · %s Wing · Lighting Load %.1f MW" % [
			int(rm.get("level", 1)),
			str(rm.get("wing", "")).capitalize(),
			float(rm.get("room_light_mw", 1.5)),
		])
		var del_r := SiloUITheme.make_btn("REMOVE ROOM BAY", SiloUITheme.COL_CRIT, SiloUITheme.btn_h(34.0), SiloUITheme.FS_META)
		del_r.pressed.connect(func() -> void: delete_selected_requested.emit())
		_inspect_box.add_child(del_r)

	# Launch Readiness Checklist (plain English!)
	var errs := int(validation.get("error_count", 0))
	var warns := int(validation.get("warning_count", 0))
	var ready := (errs == 0)
	_launch_obs_btn.disabled = not ready
	_launch_eng_btn.disabled = not ready
	_launch_it_btn.disabled = not ready

	var chk_col := SiloUITheme.COL_OK if (ready and warns == 0) else (SiloUITheme.COL_WARN if ready else SiloUITheme.COL_CRIT)
	_add_sec_hdr_to(_checklist_box, "LAUNCH CHECKLIST · %d ERR / %d WARN" % [errs, warns], chk_col)

	var has_gen := false
	var has_scrub := false
	var has_it := false
	var has_wh := false
	for eq_raw in service.blueprint.get("equipment", []):
		if eq_raw is Dictionary:
			var ed := service.catalog.get_def(str((eq_raw as Dictionary).get("def_id", "")))
			if str(ed.get("power_role", "")) == "generator":
				has_gen = true
			if float(ed.get("air_scrub_output", 0.0)) > 0.0:
				has_scrub = true
			if str(ed.get("data_role", "")) == "root":
				has_it = true
	for r_raw in service.blueprint.get("rooms", []):
		if r_raw is Dictionary:
			var tags: Array = (r_raw as Dictionary).get("tags", [])
			if "supply_warehouse" in tags or "supply" in tags:
				has_wh = true

	var summary_lines := [
		"%s Walkable Zero-Lift Spine & Valid Bays" % ("✓" if ready else "✕"),
		"%s Power Generation Placed" % ("✓" if has_gen else "•"),
		"%s Air Scrubber Life Support" % ("✓" if has_scrub else "•"),
		"%s IT Telemetry Core" % ("✓" if has_it else "•"),
		"%s Spare-Parts Supply Warehouse" % ("✓" if has_wh else "•"),
	]
	_add_body(_checklist_box, "\n".join(summary_lines), SiloUITheme.COL_OK if ready else SiloUITheme.COL_PROSE)

	for d in validation.get("diagnostics", []):
		var sev := str(d.get("severity", "WARNING"))
		var col := SiloUITheme.COL_CRIT if sev == "ERROR" else SiloUITheme.COL_WARN
		var dbtn := SiloUITheme.make_btn(
			"[%s] %s" % [sev, str(d.get("message", ""))],
			col, SiloUITheme.btn_h(38.0), SiloUITheme.FS_META,
			str(d.get("quick_fix_hint", "Click to focus this bay."))
		)
		dbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var cap_rid := str(d.get("room_id", ""))
		var cap_eid := str(d.get("entity_id", ""))
		dbtn.pressed.connect(func() -> void: diagnostic_focus_requested.emit(cap_rid, cap_eid))
		_checklist_box.add_child(dbtn)


func _make_stock_spin(row: HBoxContainer, label: String, def_v: int) -> SpinBox:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	row.add_child(vb)
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	l.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	vb.add_child(l)
	var sb := SpinBox.new()
	sb.min_value = 0
	sb.max_value = 30
	sb.value = def_v
	sb.value_changed.connect(func(_v: float) -> void:
		if not _syncing and _seals_spin != null and _relays_spin != null and _coils_spin != null:
			stock_seals = int(_seals_spin.value)
			stock_relays = int(_relays_spin.value)
			stock_coils = int(_coils_spin.value)
			stock_changed.emit(stock_seals, stock_relays, stock_coils)
	)
	vb.add_child(sb)
	return sb


func _add_tuning_spin(parent: VBoxContainer, caption: String, min_v: float, max_v: float, val: float, step_v: float, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var l := Label.new()
	l.text = caption
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	row.add_child(l)
	var sb := SpinBox.new()
	sb.min_value = min_v
	sb.max_value = max_v
	sb.step = step_v
	sb.value = val
	sb.custom_minimum_size.x = 104.0
	sb.value_changed.connect(func(v: float) -> void: cb.call(v))
	row.add_child(sb)


func _make_grid_spin(grid: GridContainer, caption: String, min_v: float, max_v: float, def_v: float, step_v: float) -> SpinBox:
	var l := Label.new()
	l.text = caption
	l.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	grid.add_child(l)
	var sb := SpinBox.new()
	sb.min_value = min_v
	sb.max_value = max_v
	sb.step = step_v
	sb.value = def_v
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(sb)
	return sb


func _add_sec_hdr(text: String) -> void:
	_add_sec_hdr_to(_root_vb, text, SiloUITheme.COL_AMBER_HDR)


func _add_sec_hdr_to(parent: VBoxContainer, text: String, col: Color = SiloUITheme.COL_AMBER_HDR) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", SiloUITheme.sans_bold())
	l.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)


func _add_body(parent: VBoxContainer, text: String, col: Color = SiloUITheme.COL_PROSE) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)


func _clear_box(box: VBoxContainer) -> void:
	for c in box.get_children():
		c.queue_free()
