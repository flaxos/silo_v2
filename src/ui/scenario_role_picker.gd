class_name ScenarioRolePicker
extends ColorRect
## Shared diegetic Scenario & Role Picker modal used by both TitleStage and PauseMenuOverlay (V3-9, ADR-047).
## Discovers all shipped and user-authored scenarios via ScenarioSchema, presents clear plain-English badges
## (Quick Intro, Flagship Campaign, Water/Heat/Supply, Survival), and pairs them with role authority cards.

signal launch_requested(scenario_path: String, role_id: String)
signal closed()

const SCENARIO_ORDER := [
	"slice_subsector_06_fault",
	"silo_09_campaign",
	"hydro_thermal_07",
	"cold_reserve_09",
]

const SCENARIO_META := {
	"slice_subsector_06_fault": {
		"name": "Sub-Sector 06",
		"badge": "QUICK INTRO · 5 MIN",
		"badge_col": SiloUITheme.COL_OK,
		"blurb": "Compact 7-room vertical slice. Learn breakers, Spine Porter hauls, Safe Lockout repair, and IT blind spots fast.",
	},
	"silo_09_campaign": {
		"name": "SILO-09 Campaign",
		"badge": "FLAGSHIP · 30 CYCLES",
		"badge_col": SiloUITheme.COL_AMBER_HDR,
		"blurb": "Full 10-level, 31-room canonical Silo with 800 dwellers, zero lifts, multi-deck crises, and institutional politics.",
	},
	"hydro_thermal_07": {
		"name": "Hydro-Thermal Depot 07",
		"badge": "WATER · HEAT · SUPPLY",
		"badge_col": SiloUITheme.COL_INTEL,
		"blurb": "10-room water & thermal depot showcasing pressure valves, heat chillers, scrap fabrication, and Quartermaster squads.",
	},
	"cold_reserve_09": {
		"name": "Cold Reserve 09",
		"badge": "10-CYCLE SURVIVAL",
		"badge_col": Color(0.56, 0.78, 0.96, 1.0),
		"blurb": "Hard-pressed modular reserve silo built for tight spare-part conservation and high-stakes maintenance triage.",
	},
}

const ROLE_CARDS := [
	{
		"id": KnowledgeStore.ROLE_ENG,
		"title": "Chief Engineer",
		"subtitle": "Grid, Machinery & Valves",
		"desc": "Flip switchboard breakers, isolate water leaks, send Porters down the Spine, and swap worn parts in Safe Lockout.",
		"icon": "parts",
		"col": SiloUITheme.COL_AMBER_HDR,
	},
	{
		"id": KnowledgeStore.ROLE_IT,
		"title": "Head of IT",
		"subtitle": "Telemetry, Blind Spots & Disclosure",
		"desc": "Restore dead Data Relays, trace cable pulses, query human informants, and choose whether to transmit, alter, or suppress faults.",
		"icon": "monitor",
		"col": SiloUITheme.COL_INTEL,
	},
	{
		"id": KnowledgeStore.ROLE_QM,
		"title": "Quartermaster",
		"subtitle": "Supply, Squads & Fabrication",
		"desc": "Command Spine Porter squads, set stair lane priorities, craft spare parts from Scrap Stock, and keep reserves above quota.",
		"icon": "item_part_seal",
		"col": QuartermasterPanelBuilder.COL_QM_GOLD,
	},
	{
		"id": KnowledgeStore.ROLE_OBSERVER,
		"title": "Observer AI",
		"subtitle": "Hands-Off Autonomous Baseline",
		"desc": "Watch Head of IT AI, Chief Engineer AI, and Quartermaster AI cooperate in real time with zero player intervention.",
		"icon": "population",
		"col": SiloUITheme.COL_OK,
	},
]

var discovered_scenarios: Array[Dictionary] = []
var selected_scenario_path: String = ""
var selected_role_id: String = KnowledgeStore.ROLE_ENG
var mid_run_notice: bool = false

var _built: bool = false
var _frame: PanelContainer
var _close_btn: Button
var _title_lbl: Label
var _notice_lbl: Label
var _scenario_list: VBoxContainer
var _role_list: VBoxContainer
var _launch_btn: Button
var _summary_lbl: Label


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.015, 0.022, 0.030, 0.84)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_frame = PanelContainer.new()
	_frame.custom_minimum_size = Vector2(980.0, 620.0)
	_frame.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_AMBER_HDR, 2, 6, 18, 16))
	center.add_child(_frame)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 12)
	_frame.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 2)
	hdr.add_child(hv)

	_title_lbl = Label.new()
	_title_lbl.text = "CHOOSE SCENARIO & DEPARTMENT ROLE"
	_title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_TITLE)
	_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	hv.add_child(_title_lbl)

	_notice_lbl = Label.new()
	_notice_lbl.text = "Pick a Silo scenario on the left and your department seat on the right."
	_notice_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_notice_lbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	hv.add_child(_notice_lbl)

	_close_btn = SiloUITheme.make_btn(SiloUITheme.label_for_input("CLOSE [ESC]", "CLOSE"), SiloUITheme.COL_BORDER_STEEL, 36.0, SiloUITheme.FS_META)
	_close_btn.pressed.connect(close_picker)
	hdr.add_child(_close_btn)

	# Two-column body
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root_v.add_child(cols)

	# Left Column: Scenarios
	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_v.size_flags_stretch_ratio = 1.05
	left_v.add_theme_constant_override("separation", 8)
	cols.add_child(left_v)

	left_v.add_child(SiloUITheme.make_section_header("▣", "1. SELECT SILO SCENARIO", SiloUITheme.COL_AMBER_HDR))
	var sc_scroll := ScrollContainer.new()
	sc_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_v.add_child(sc_scroll)

	_scenario_list = VBoxContainer.new()
	_scenario_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scenario_list.add_theme_constant_override("separation", 8)
	sc_scroll.add_child(_scenario_list)

	# Right Column: Roles
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.size_flags_stretch_ratio = 1.0
	right_v.add_theme_constant_override("separation", 8)
	cols.add_child(right_v)

	right_v.add_child(SiloUITheme.make_section_header("◈", "2. SELECT YOUR ROLE", SiloUITheme.COL_INTEL))
	var rl_scroll := ScrollContainer.new()
	rl_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rl_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_v.add_child(rl_scroll)

	_role_list = VBoxContainer.new()
	_role_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_role_list.add_theme_constant_override("separation", 8)
	rl_scroll.add_child(_role_list)

	# Footer bar
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	root_v.add_child(foot)

	_summary_lbl = Label.new()
	_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_lbl.clip_text = true
	_summary_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_summary_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	_summary_lbl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
	foot.add_child(_summary_lbl)

	var b_cancel := SiloUITheme.make_btn("CANCEL", SiloUITheme.COL_BORDER_STEEL, 44.0, SiloUITheme.FS_BODY)
	b_cancel.custom_minimum_size.x = 120.0
	b_cancel.pressed.connect(close_picker)
	foot.add_child(b_cancel)

	_launch_btn = SiloUITheme.make_btn("LAUNCH MISSION", SiloUITheme.COL_AMBER_HDR, 44.0, SiloUITheme.FS_CARD, "Start the selected scenario in this department role.")
	_launch_btn.custom_minimum_size.x = 220.0
	_launch_btn.pressed.connect(_on_launch_pressed)
	foot.add_child(_launch_btn)


func fit_viewport(vp_size: Vector2 = Vector2.ZERO) -> void:
	if not _built or _frame == null:
		return
	var vp := vp_size
	if vp.x < 10.0 or vp.y < 10.0:
		vp = get_viewport_rect().size if is_inside_tree() else Vector2(1600.0, 900.0)
	if vp.x < 10.0 or vp.y < 10.0:
		vp = Vector2(1600.0, 900.0)
	_frame.custom_minimum_size = Vector2(minf(980.0, maxf(600.0, vp.x - 28.0)), minf(620.0, maxf(440.0, vp.y - 24.0)))
	if _close_btn != null:
		_close_btn.text = SiloUITheme.label_for_input("CLOSE [ESC]", "CLOSE")
		_close_btn.custom_minimum_size.y = SiloUITheme.btn_h(36.0)
	if _launch_btn != null:
		_launch_btn.custom_minimum_size.y = SiloUITheme.btn_h(44.0)


func open_picker(initial_scenario_path: String = "", initial_role_id: String = "", is_mid_run: bool = false) -> void:
	setup()
	fit_viewport()
	mid_run_notice = is_mid_run
	_title_lbl.text = "SWITCH SCENARIO OR ROLE" if is_mid_run else "CHOOSE SCENARIO & DEPARTMENT ROLE"
	_notice_lbl.text = "Starting a new scenario or role resets the active run (save first if you want to keep progress)." if is_mid_run else "Pick a Silo scenario on the left and your department seat on the right."
	_notice_lbl.add_theme_color_override("font_color", SiloUITheme.COL_WARN if is_mid_run else SiloUITheme.COL_MUTED)

	_discover_scenarios()
	if not initial_scenario_path.is_empty() and _has_scenario_path(initial_scenario_path):
		selected_scenario_path = initial_scenario_path
	elif not discovered_scenarios.is_empty():
		selected_scenario_path = str(discovered_scenarios[0]["path"])

	var cur := _get_selected_scenario()
	var allowed := _get_roles_for_scenario(cur)
	if not initial_role_id.is_empty() and allowed.has(initial_role_id):
		selected_role_id = initial_role_id
	else:
		var def_r := str(cur.get("default_role", KnowledgeStore.ROLE_ENG))
		selected_role_id = def_r if allowed.has(def_r) else (allowed[0] if not allowed.is_empty() else KnowledgeStore.ROLE_ENG)

	_rebuild_lists()
	visible = true


func close_picker() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _discover_scenarios() -> void:
	discovered_scenarios.clear()
	var paths := ScenarioSchema.list_scenario_paths(true)
	var by_id: Dictionary = {}
	var extras: Array[Dictionary] = []
	for p in paths:
		var raw := _load_json(p)
		if raw.is_empty():
			continue
		var sid := str(raw.get("scenario_id", p.get_file().get_basename()))
		var meta: Dictionary = SCENARIO_META.get(sid, {})
		var is_user := p.begins_with("user://")
		var disp_name := str(meta.get("name", raw.get("short_title", raw.get("title", sid))))
		if is_user:
			disp_name = "[CUSTOM] " + disp_name
		var entry := {
			"path": p,
			"scenario_id": sid,
			"name": disp_name,
			"badge": str(meta.get("badge", "CUSTOM SCENARIO" if is_user else "SYSTEMIC SILO")),
			"badge_col": meta.get("badge_col", SiloUITheme.COL_PROSE),
			"blurb": str(meta.get("blurb", raw.get("title", "Data-driven Silo scenario."))),
			"default_role": str(raw.get("default_role", KnowledgeStore.ROLE_ENG)),
			"playable_roles": raw.get("playable_roles", []),
			"population": int(raw.get("population", 0)),
			"cycles": int(raw.get("campaign_cycles", 0)),
		}
		if SCENARIO_ORDER.has(sid) and not is_user:
			by_id[sid] = entry
		else:
			extras.append(entry)

	for ordered_id in SCENARIO_ORDER:
		if by_id.has(ordered_id):
			discovered_scenarios.append(by_id[ordered_id])
	for ex in extras:
		discovered_scenarios.append(ex)


func _rebuild_lists() -> void:
	for c in _scenario_list.get_children():
		_scenario_list.remove_child(c)
		c.queue_free()
	for c in _role_list.get_children():
		_role_list.remove_child(c)
		c.queue_free()

	for sc in discovered_scenarios:
		var p := str(sc["path"])
		var is_sel := (p == selected_scenario_path)
		var bcol: Color = sc["badge_col"]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", SiloUITheme.panel_style(
			Color(0.085, 0.125, 0.165, 0.98) if is_sel else SiloUITheme.COL_BG_CARD,
			bcol if is_sel else SiloUITheme.COL_BORDER_STEEL,
			2 if is_sel else 1, 5, 12, 10
		))
		_scenario_list.add_child(card)

		var cap_p := p
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_select_scenario(cap_p)
		)

		var cv := VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var top_r := HBoxContainer.new()
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_theme_constant_override("separation", 8)
		cv.add_child(top_r)

		var b_sel := SiloUITheme.make_btn(
			("%s" % str(sc["name"])).to_upper(),
			bcol if is_sel else SiloUITheme.COL_BORDER_STEEL,
			36.0, SiloUITheme.FS_CARD
		)
		b_sel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_sel.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b_sel.clip_text = true
		b_sel.pressed.connect(func() -> void: _select_scenario(cap_p))
		top_r.add_child(b_sel)

		var badge_lbl := Label.new()
		badge_lbl.text = str(sc["badge"])
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
		badge_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		badge_lbl.add_theme_color_override("font_color", bcol)
		top_r.add_child(badge_lbl)

		var blurb := Label.new()
		blurb.text = str(sc["blurb"])
		blurb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		blurb.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		blurb.add_theme_color_override("font_color", SiloUITheme.COL_PROSE if is_sel else SiloUITheme.COL_MUTED)
		cv.add_child(blurb)

	var cur_sc := _get_selected_scenario()
	var allowed := _get_roles_for_scenario(cur_sc)
	var def_role := str(cur_sc.get("default_role", KnowledgeStore.ROLE_ENG))

	for rc in ROLE_CARDS:
		var rid := str(rc["id"])
		if not allowed.has(rid):
			continue
		var is_sel := (rid == selected_role_id)
		var rcol: Color = rc["col"]
		var rcard := PanelContainer.new()
		rcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rcard.add_theme_stylebox_override("panel", SiloUITheme.panel_style(
			Color(0.085, 0.125, 0.165, 0.98) if is_sel else SiloUITheme.COL_BG_CARD,
			rcol if is_sel else SiloUITheme.COL_BORDER_STEEL,
			2 if is_sel else 1, 5, 12, 10
		))
		_role_list.add_child(rcard)

		var cap_r := rid
		rcard.mouse_filter = Control.MOUSE_FILTER_STOP
		rcard.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		rcard.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_select_role(cap_r)
		)

		var rv := VBoxContainer.new()
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rv.add_theme_constant_override("separation", 4)
		rcard.add_child(rv)

		var rtop := HBoxContainer.new()
		rtop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rtop.add_theme_constant_override("separation", 8)
		rv.add_child(rtop)

		var rb := SiloUITheme.make_btn(
			str(rc["title"]).to_upper(),
			rcol if is_sel else SiloUITheme.COL_BORDER_STEEL,
			38.0, SiloUITheme.FS_CARD,
			str(rc["desc"]),
			str(rc["icon"])
		)
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		rb.clip_text = true
		rb.pressed.connect(func() -> void: _select_role(cap_r))
		rtop.add_child(rb)

		if rid == def_role:
			var rec_l := Label.new()
			rec_l.text = "RECOMMENDED"
			rec_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rec_l.add_theme_font_override("font", SiloUITheme.mono_bold())
			rec_l.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
			rec_l.add_theme_color_override("font_color", SiloUITheme.COL_OK)
			rtop.add_child(rec_l)

		var rsub := Label.new()
		rsub.text = str(rc["subtitle"])
		rsub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rsub.add_theme_font_override("font", SiloUITheme.sans_bold())
		rsub.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		rsub.add_theme_color_override("font_color", rcol)
		rv.add_child(rsub)

		var rdesc := Label.new()
		rdesc.text = str(rc["desc"])
		rdesc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rdesc.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		rdesc.add_theme_color_override("font_color", SiloUITheme.COL_PROSE if is_sel else SiloUITheme.COL_MUTED)
		rv.add_child(rdesc)

	var r_title := _role_title(selected_role_id)
	_summary_lbl.text = "Ready: %s  ·  Role: %s" % [str(cur_sc.get("name", "SILO-09")), r_title]


func _select_scenario(path: String) -> void:
	selected_scenario_path = path
	var cur := _get_selected_scenario()
	var allowed := _get_roles_for_scenario(cur)
	var def_r := str(cur.get("default_role", KnowledgeStore.ROLE_ENG))
	if allowed.has(def_r):
		selected_role_id = def_r
	elif not allowed.has(selected_role_id):
		selected_role_id = allowed[0] if not allowed.is_empty() else KnowledgeStore.ROLE_ENG
	_rebuild_lists()


func _select_role(role_id: String) -> void:
	selected_role_id = role_id
	_rebuild_lists()


func _on_launch_pressed() -> void:
	if selected_scenario_path.is_empty():
		return
	var sc_p := selected_scenario_path
	var r_id := selected_role_id
	visible = false
	launch_requested.emit(sc_p, r_id)


func _has_scenario_path(path: String) -> bool:
	for sc in discovered_scenarios:
		if str(sc["path"]) == path:
			return true
	return false


func _get_selected_scenario() -> Dictionary:
	for sc in discovered_scenarios:
		if str(sc["path"]) == selected_scenario_path:
			return sc
	return discovered_scenarios[0] if not discovered_scenarios.is_empty() else {}


func _get_roles_for_scenario(sc: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var raw_roles: Variant = sc.get("playable_roles", [])
	if raw_roles is Array and not (raw_roles as Array).is_empty():
		for r in raw_roles:
			var rs := str(r)
			if not out.has(rs):
				out.append(rs)
	if out.is_empty():
		out = [KnowledgeStore.ROLE_ENG, KnowledgeStore.ROLE_IT, KnowledgeStore.ROLE_QM, KnowledgeStore.ROLE_OBSERVER]
	elif not out.has(KnowledgeStore.ROLE_OBSERVER):
		out.append(KnowledgeStore.ROLE_OBSERVER)
	return out


static func _role_title(role_id: String) -> String:
	for rc in ROLE_CARDS:
		if str(rc["id"]) == role_id:
			return str(rc["title"])
	return role_id.capitalize()


static func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}
