class_name WorkbenchToolbar
extends PanelContainer
## Top authoring & Sim Lab toolbar for SiloWorkbench (ADR-031).
## Styled via SiloUITheme (>= 12px fonts, >= 48px touch targets).

signal back_requested()
signal tool_selected(tool_id: String)
signal blueprint_cycle_requested()
signal scenario_drawer_toggled()
signal undo_requested()
signal redo_requested()
signal save_requested()
signal test_run_toggled()
signal pause_toggled()
signal step_once_requested()
signal speed_selected(speed: float)
signal toggle_power_overlay()
signal toggle_air_overlay()

var _title_lbl: Label
var _edit_row: HBoxContainer
var _sim_row: HBoxContainer
var _scenario_btn: Button
var _test_btn: Button
var _tool_btns: Dictionary = {}


func _ready() -> void:
	setup()


func setup() -> void:
	if _title_lbl != null:
		return
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 0.0
	offset_bottom = 58.0
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 2, 0))

	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 6)
	add_child(tb)

	var back_btn := SiloUITheme.make_btn("← SILO-09", SiloUITheme.COL_BORDER_STEEL, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	tb.add_child(back_btn)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_CARD)
	_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	tb.add_child(_title_lbl)

	_edit_row = HBoxContainer.new()
	_edit_row.add_theme_constant_override("separation", 4)
	tb.add_child(_edit_row)
	for spec in [
		["select", "SELECT"],
		["add_room", "+ROOM"],
		["place_eq", "+EQUIP"],
		["wire_power", "WIRE PWR"],
		["wire_data", "WIRE DATA"],
		["delete", "DEL"],
	]:
		var tid := str(spec[0])
		var b := SiloUITheme.make_btn(str(spec[1]), SiloUITheme.COL_BORDER_STEEL, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
		b.pressed.connect(func() -> void: tool_selected.emit(tid))
		_edit_row.add_child(b)
		_tool_btns[tid] = b

	var undo_btn := SiloUITheme.make_btn("UNDO", SiloUITheme.COL_BORDER_STEEL, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
	undo_btn.pressed.connect(func() -> void: undo_requested.emit())
	_edit_row.add_child(undo_btn)

	var redo_btn := SiloUITheme.make_btn("REDO", SiloUITheme.COL_BORDER_STEEL, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
	redo_btn.pressed.connect(func() -> void: redo_requested.emit())
	_edit_row.add_child(redo_btn)

	var save_btn := SiloUITheme.make_btn("SAVE", SiloUITheme.COL_INTEL, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
	save_btn.pressed.connect(func() -> void: save_requested.emit())
	_edit_row.add_child(save_btn)

	var bp_btn := SiloUITheme.make_btn("SWITCH BP", SiloUITheme.COL_AMBER_HDR, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META, "Cycle between available blueprints in data/blueprints/ and user://blueprints/.")
	bp_btn.pressed.connect(func() -> void: blueprint_cycle_requested.emit())
	_edit_row.add_child(bp_btn)

	_scenario_btn = SiloUITheme.make_btn("SCENARIO", SiloUITheme.COL_INTEL, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META, "Open or close the Scenario Editor drawer (import, edit overrides, validate, save, and test scenarios).")
	_scenario_btn.pressed.connect(func() -> void: scenario_drawer_toggled.emit())
	_edit_row.add_child(_scenario_btn)

	_sim_row = HBoxContainer.new()
	_sim_row.add_theme_constant_override("separation", 4)
	_sim_row.visible = false
	tb.add_child(_sim_row)

	var pause_btn := SiloUITheme.make_btn("PAUSE/PLAY", SiloUITheme.COL_INTEL, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
	pause_btn.pressed.connect(func() -> void: pause_toggled.emit())
	_sim_row.add_child(pause_btn)

	var step_btn := SiloUITheme.make_btn("STEP +1", SiloUITheme.COL_BORDER_STEEL, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
	step_btn.pressed.connect(func() -> void: step_once_requested.emit())
	_sim_row.add_child(step_btn)

	for spd in [1.0, 4.0, 10.0]:
		var sv := float(spd)
		var sb := SiloUITheme.make_btn("%d×" % int(sv), SiloUITheme.COL_BORDER_STEEL, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
		sb.pressed.connect(func() -> void: speed_selected.emit(sv))
		_sim_row.add_child(sb)

	var pwr_btn := SiloUITheme.make_btn("PWR GRAPH", SiloUITheme.COL_WARN, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
	pwr_btn.pressed.connect(func() -> void: toggle_power_overlay.emit())
	_sim_row.add_child(pwr_btn)

	var air_btn := SiloUITheme.make_btn("AIR OVERLAY", SiloUITheme.COL_OK, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META)
	air_btn.pressed.connect(func() -> void: toggle_air_overlay.emit())
	_sim_row.add_child(air_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.add_child(spacer)

	_test_btn = SiloUITheme.make_btn("▶ TEST RUN", SiloUITheme.COL_OK, SiloUITheme.btn_h(38.0), SiloUITheme.FS_BODY)
	_test_btn.pressed.connect(func() -> void: test_run_toggled.emit())
	tb.add_child(_test_btn)


func set_title(silo_name: String, dirty: bool) -> void:
	if _title_lbl != null:
		_title_lbl.text = "SILO WORKBENCH · %s%s" % [silo_name, " *" if dirty else ""]


func set_test_run_mode(active: bool) -> void:
	if _edit_row != null:
		_edit_row.visible = not active
	if _sim_row != null:
		_sim_row.visible = active
	if _test_btn != null:
		_test_btn.text = "■ STOP -> EDIT" if active else "▶ TEST RUN"


func set_active_tool_visual(tool_id: String) -> void:
	for tid in _tool_btns.keys():
		var b: Button = _tool_btns[tid]
		b.add_theme_stylebox_override("normal", SiloUITheme.panel_style(Color(0.08, 0.14, 0.18, 0.96), SiloUITheme.COL_OK if tid == tool_id else SiloUITheme.COL_BORDER_STEEL, 1, 3, 10, 6))


func set_scenario_drawer_open(is_open: bool) -> void:
	if _scenario_btn != null:
		_scenario_btn.add_theme_stylebox_override("normal", SiloUITheme.panel_style(Color(0.08, 0.16, 0.22, 0.96), SiloUITheme.COL_OK if is_open else SiloUITheme.COL_INTEL, 1, 3, 10, 6))
