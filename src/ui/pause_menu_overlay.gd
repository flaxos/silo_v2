class_name PauseMenuOverlay
extends ColorRect
## Clean diegetic Pause & Operations Menu for VerticalSliceStage (V3-9, ADR-047).
## Houses Save/Load, Switch Scenario/Role (via shared ScenarioRolePicker), Contextual Tips toggle,
## Silo Architect entry, and Return to Title — keeping dev/meta chrome out of the live gameplay Top Bar!

signal resumed()
signal save_requested()
signal load_requested()
signal switch_scenario_requested(scenario_path: String, role_id: String)
signal toggle_hints_requested()
signal start_tutorial_requested()
signal open_architect_requested()
signal return_to_title_requested()

var scenario_picker: ScenarioRolePicker

var _built: bool = false
var _frame: PanelContainer
var _scroll: ScrollContainer
var _was_paused_before_open: bool = false
var _context_lbl: Label
var _status_lbl: Label
var _hints_btn: Button
var _load_btn: Button
var _resume_btn: Button
var _active_scenario_path: String = ""
var _active_role_id: String = KnowledgeStore.ROLE_ENG


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.015, 0.024, 0.032, 0.78)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_frame = PanelContainer.new()
	_frame.custom_minimum_size = Vector2(460.0, 0.0)
	_frame.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_AMBER_HDR, 2, 6, 20, 18))
	center.add_child(_frame)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_frame.add_child(_scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	_scroll.add_child(v)

	var title_lbl := Label.new()
	title_lbl.text = "OPERATIONS PAUSED"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_TITLE)
	title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	v.add_child(title_lbl)

	_context_lbl = Label.new()
	_context_lbl.text = "SILO-09 · Chief Engineer"
	_context_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_context_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_context_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_context_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	v.add_child(_context_lbl)

	_status_lbl = Label.new()
	_status_lbl.text = ""
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.visible = false
	_status_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_status_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	v.add_child(_status_lbl)

	var sep1 := HSeparator.new()
	v.add_child(sep1)

	_resume_btn = SiloUITheme.make_btn(SiloUITheme.label_for_input("RESUME OPERATION [ESC]", "RESUME OPERATION"), SiloUITheme.COL_OK, 46.0, SiloUITheme.FS_CARD)
	_resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resume_btn.pressed.connect(close_menu)
	v.add_child(_resume_btn)

	# Save / Load row
	var sl_row := HBoxContainer.new()
	sl_row.add_theme_constant_override("separation", 8)
	v.add_child(sl_row)

	var b_save := SiloUITheme.make_btn("SAVE SNAPSHOT", SiloUITheme.COL_OK, 42.0, SiloUITheme.FS_BODY, "Save full deterministic v2 snapshot (including mid-haul Porters & Standing Policies).")
	b_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_save.pressed.connect(func() -> void: save_requested.emit())
	sl_row.add_child(b_save)

	_load_btn = SiloUITheme.make_btn("LOAD SNAPSHOT", SiloUITheme.COL_INTEL, 42.0, SiloUITheme.FS_BODY, "Restore your saved v2 snapshot bit-for-bit.")
	_load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_load_btn.pressed.connect(func() -> void: load_requested.emit())
	sl_row.add_child(_load_btn)

	var b_switch := SiloUITheme.make_btn("SWITCH SCENARIO / ROLE", SiloUITheme.COL_AMBER_HDR, 42.0, SiloUITheme.FS_BODY, "Pick another Silo scenario or switch department role cleanly.", "monitor")
	b_switch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_switch.pressed.connect(_on_open_picker)
	v.add_child(b_switch)

	_hints_btn = SiloUITheme.make_btn("CONTEXTUAL TIPS: ON", SiloUITheme.COL_INTEL, 40.0, SiloUITheme.FS_BODY, "Enable, reset, or disable inline cutaway tips.")
	_hints_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hints_btn.pressed.connect(func() -> void: toggle_hints_requested.emit())
	v.add_child(_hints_btn)

	var b_tut := SiloUITheme.make_btn("PLAY GUIDED TUTORIAL (5 MIN)", SiloUITheme.COL_OK, 40.0, SiloUITheme.FS_BODY, "Launch the interactive 3-Act teaching tutorial covering Engineer, Head of IT & Quartermaster.", "habitat")
	b_tut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_tut.pressed.connect(func() -> void:
		visible = false
		start_tutorial_requested.emit()
	)
	v.add_child(b_tut)

	var sep2 := HSeparator.new()
	v.add_child(sep2)

	var b_arch := SiloUITheme.make_btn("SILO ARCHITECT & SURVIVAL LAB", SiloUITheme.COL_PROSE, 40.0, SiloUITheme.FS_BODY, "Open custom blueprint builder & 1x-20x Observer Survival Lab.", "parts")
	b_arch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_arch.pressed.connect(func() -> void:
		visible = false
		open_architect_requested.emit()
	)
	v.add_child(b_arch)

	var b_title := SiloUITheme.make_btn("RETURN TO TITLE SCREEN", SiloUITheme.COL_BORDER_STEEL, 40.0, SiloUITheme.FS_BODY, "Leave this run and return to the live-cutaway Title Screen.")
	b_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_title.pressed.connect(func() -> void:
		visible = false
		return_to_title_requested.emit()
	)
	v.add_child(b_title)

	scenario_picker = ScenarioRolePicker.new()
	scenario_picker.setup()
	scenario_picker.launch_requested.connect(_on_picker_launch)
	add_child(scenario_picker)


func fit_viewport(vp_size: Vector2 = Vector2.ZERO) -> void:
	if not _built or _frame == null:
		return
	var vp := vp_size
	if vp.x < 10.0 or vp.y < 10.0:
		vp = get_viewport_rect().size if is_inside_tree() else Vector2(1600.0, 900.0)
	if vp.x < 10.0 or vp.y < 10.0:
		vp = Vector2(1600.0, 900.0)
	var fw := clampf(vp.x - 32.0, 380.0, 460.0)
	var max_scroll_h := clampf(vp.y - 68.0, 340.0, 520.0)
	_frame.custom_minimum_size = Vector2(fw, 0.0)
	if _scroll != null:
		_scroll.custom_minimum_size = Vector2(fw - 40.0, minf(480.0, max_scroll_h))
	if _resume_btn != null:
		_resume_btn.text = SiloUITheme.label_for_input("RESUME OPERATION [ESC]", "RESUME OPERATION")
		_resume_btn.custom_minimum_size.y = SiloUITheme.btn_h(46.0)


func open_menu(ws: WorldState, scenario_path: String, hints_enabled: bool) -> void:
	setup()
	fit_viewport()
	_active_scenario_path = scenario_path
	_active_role_id = ws.active_role_id if ws != null else KnowledgeStore.ROLE_ENG
	_was_paused_before_open = ws.clock.paused if ws != null else false
	if ws != null and not ws.clock.paused:
		ws.enqueue_command(WorldState.CMD_TOGGLE_PAUSE, {})
		ws.step_fixed(0.0)

	var sname := ws.silo_name if ws != null else "SILO-09"
	var rtitle := ScenarioRolePicker._role_title(_active_role_id)
	var time_s := ""
	if ws != null and ws.sys_campaign.enabled:
		if ws.sys_campaign.endless_continued:
			time_s = " · Y%d C%02d (ENDLESS)" % [ws.clock.year, ws.clock.cycle_in_year]
		else:
			time_s = " · C%02d/%d" % [mini(ws.clock.total_cycles + 1, ws.sys_campaign.target_cycles), ws.sys_campaign.target_cycles]
	elif ws != null:
		time_s = " · SEED #%d" % ws.scenario_seed
	_context_lbl.text = "%s · %s%s" % [sname.to_upper(), rtitle.to_upper(), time_s]
	_status_lbl.visible = false
	sync_state(hints_enabled, FileAccess.file_exists(VerticalSliceStage.SLICE_SAVE_PATH))
	if scenario_picker != null:
		scenario_picker.visible = false
	visible = true


func close_menu(ws: WorldState = null) -> void:
	if scenario_picker != null and scenario_picker.visible:
		scenario_picker.close_picker()
		return
	if not visible:
		return
	visible = false
	if ws != null and (not _was_paused_before_open) and ws.clock.paused:
		ws.enqueue_command(WorldState.CMD_TOGGLE_PAUSE, {})
		ws.step_fixed(0.0)
	resumed.emit()


func sync_state(hints_enabled: bool, has_save: bool) -> void:
	if _hints_btn != null:
		_hints_btn.text = "CONTEXTUAL TIPS: ON" if hints_enabled else "CONTEXTUAL TIPS: OFF (TAP TO RESET)"
	if _load_btn != null:
		_load_btn.disabled = not has_save


func show_status(msg: String, col: Color) -> void:
	if _status_lbl == null:
		return
	_status_lbl.text = msg
	_status_lbl.add_theme_color_override("font_color", col)
	_status_lbl.visible = not msg.is_empty()


func _on_open_picker() -> void:
	if scenario_picker != null:
		scenario_picker.open_picker(_active_scenario_path, _active_role_id, true)


func _on_picker_launch(scenario_path: String, role_id: String) -> void:
	visible = false
	switch_scenario_requested.emit(scenario_path, role_id)
