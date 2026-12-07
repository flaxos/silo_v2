class_name TutorialOverlay
extends Control
## Non-blocking Live-Cutaway Interactive Tutorial Card & UI Spotlight Layer (V3-10, ADR-048).
## Draws pulsing spotlight brackets around live HUD/Workbench targets without intercepting clicks,
## auto-positions cleanly below EquipmentWorkbenchModal when open, and enforces >=48px Touch & >=12px fonts.

signal focus_room_requested(room_id: String)
signal next_step_requested()
signal skip_step_requested()
signal jump_act_requested(act_num: int)
signal exit_tutorial_requested()
signal launch_silo09_requested()
signal open_scenarios_requested()

const CARD_NORMAL_W := 524.0
const CARD_WORKBENCH_W := 892.0
const CELEBRATION_DURATION := 2.4

var current_step_id: String = ""
var spotlight_rect: Rect2 = Rect2()
var spotlight_color: Color = SiloUITheme.COL_AMBER_HDR

var _built: bool = false
var _elapsed: float = 0.0
var _celeb_timer: float = 0.0
var _focus_room: String = ""
var _docked_for_workbench: bool = false

var _card: PanelContainer
var _act_lbl: Label
var _step_lbl: Label
var _progress_bar: ProgressBar
var _celeb_lbl: Label
var _title_lbl: Label
var _body_lbl: Label
var _move_panel: PanelContainer
var _move_lbl: Label
var _focus_btn: Button
var _next_btn: Button
var _skip_btn: Button
var _exit_btn: Button
var _act_btns: Dictionary = {} # 1|2|3 -> Button
var _grad_row: HBoxContainer
var _normal_row: HBoxContainer
var _act_row: HBoxContainer


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_card = PanelContainer.new()
	_card.name = "TutorialCard"
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.custom_minimum_size = Vector2(CARD_NORMAL_W, 0.0)
	_card.add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.042, 0.062, 0.086, 0.96), SiloUITheme.COL_AMBER_HDR, 2, 6, 14, 10))
	add_child(_card)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	_card.add_child(v)

	# Row 1: Act Pill · Step Counter · Exit
	var top := HBoxContainer.new()
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)

	_act_lbl = Label.new()
	_act_lbl.text = "ACT I · CHIEF ENGINEER"
	_act_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_act_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_act_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	top.add_child(_act_lbl)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)

	_step_lbl = Label.new()
	_step_lbl.text = "STEP 1 / 14"
	_step_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_step_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_step_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	top.add_child(_step_lbl)

	var bh := 48.0 if SiloUITheme.touch_mode else 30.0
	_exit_btn = SiloUITheme.make_btn("EXIT", SiloUITheme.COL_BORDER_STEEL, bh, SiloUITheme.FS_META, "Exit tutorial and continue playing freely.")
	_exit_btn.pressed.connect(func() -> void: exit_tutorial_requested.emit())
	top.add_child(_exit_btn)

	# Slim visual progress bar
	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 1.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0.0, 6.0)
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = Color(0.10, 0.14, 0.18, 1.0)
	pbg.set_corner_radius_all(3)
	var pfill := StyleBoxFlat.new()
	pfill.bg_color = SiloUITheme.COL_AMBER_HDR
	pfill.set_corner_radius_all(3)
	_progress_bar.add_theme_stylebox_override("background", pbg)
	_progress_bar.add_theme_stylebox_override("fill", pfill)
	v.add_child(_progress_bar)

	# Step Completion Celebration Flash
	_celeb_lbl = Label.new()
	_celeb_lbl.text = ""
	_celeb_lbl.visible = false
	_celeb_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_celeb_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_celeb_lbl.add_theme_color_override("font_color", SiloUITheme.COL_OK)
	v.add_child(_celeb_lbl)

	# Headline & Plain-English Explanation
	_title_lbl = Label.new()
	_title_lbl.text = "TUTORIAL"
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_CARD)
	_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	v.add_child(_title_lbl)

	_body_lbl = Label.new()
	_body_lbl.text = ""
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_body_lbl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
	v.add_child(_body_lbl)

	# Highlighted "YOUR MOVE" Action Callout Box
	_move_panel = PanelContainer.new()
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.065, 0.105, 0.135, 0.96)
	msb.border_color = SiloUITheme.COL_INTEL
	msb.border_width_left = 4
	msb.border_width_top = 1
	msb.border_width_right = 1
	msb.border_width_bottom = 1
	msb.set_corner_radius_all(4)
	msb.content_margin_left = 10
	msb.content_margin_right = 10
	msb.content_margin_top = 6
	msb.content_margin_bottom = 6
	_move_panel.add_theme_stylebox_override("panel", msb)
	v.add_child(_move_panel)

	_move_lbl = Label.new()
	_move_lbl.text = ""
	_move_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_move_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_move_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	_move_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL.lightened(0.22))
	_move_panel.add_child(_move_lbl)

	# Standard Action Controls Row
	_normal_row = HBoxContainer.new()
	_normal_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_normal_row.add_theme_constant_override("separation", 6)
	v.add_child(_normal_row)

	_focus_btn = SiloUITheme.make_btn("FOCUS BAY", SiloUITheme.COL_INTEL, bh, SiloUITheme.FS_META, "Zoom camera straight to the active bay.")
	_focus_btn.pressed.connect(func() -> void:
		if not _focus_room.is_empty():
			focus_room_requested.emit(_focus_room)
	)
	_normal_row.add_child(_focus_btn)

	_next_btn = SiloUITheme.make_btn("NEXT STEP", SiloUITheme.COL_OK, bh, SiloUITheme.FS_META)
	_next_btn.pressed.connect(func() -> void: next_step_requested.emit())
	_normal_row.add_child(_next_btn)

	var nsp := Control.new()
	nsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_normal_row.add_child(nsp)

	_skip_btn = SiloUITheme.make_btn("SKIP STEP", SiloUITheme.COL_BORDER_STEEL, bh, SiloUITheme.FS_META, "Skip directly to the next lesson.")
	_skip_btn.pressed.connect(func() -> void: skip_step_requested.emit())
	_normal_row.add_child(_skip_btn)

	# Compact Act Chapter Switcher Row (jump directly to Act I Engineer, Act II IT, Act III Quartermaster!)
	_act_row = HBoxContainer.new()
	_act_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_act_row.add_theme_constant_override("separation", 6)
	v.add_child(_act_row)

	var chap_lbl := Label.new()
	chap_lbl.text = "LESSONS:"
	chap_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	chap_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	chap_lbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	_act_row.add_child(chap_lbl)

	for aspec in [
		[1, "I · ENGINEER"],
		[2, "II · HEAD OF IT"],
		[3, "III · QUARTERMASTER"],
	]:
		var anum := int(aspec[0])
		var ab := SiloUITheme.make_btn(str(aspec[1]), SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Jump to %s lessons." % str(aspec[1]))
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_a := anum
		ab.pressed.connect(func() -> void: jump_act_requested.emit(cap_a))
		_act_row.add_child(ab)
		_act_btns[anum] = ab

	# Graduation Controls Row (Step 14 only!)
	_grad_row = HBoxContainer.new()
	_grad_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grad_row.add_theme_constant_override("separation", 8)
	_grad_row.visible = false
	v.add_child(_grad_row)

	var b_s09 := SiloUITheme.make_btn("PLAY SILO-09 CAMPAIGN", SiloUITheme.COL_AMBER_HDR, 42.0, SiloUITheme.FS_BODY, "Launch the flagship 31-room SILO-09 30-Cycle Campaign!")
	b_s09.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_s09.pressed.connect(func() -> void: launch_silo09_requested.emit())
	_grad_row.add_child(b_s09)

	var b_sc := SiloUITheme.make_btn("SCENARIOS & ROLES", SiloUITheme.COL_INTEL, 42.0, SiloUITheme.FS_META, "Return to Title Screen and pick any Scenario & Role.")
	b_sc.pressed.connect(func() -> void: open_scenarios_requested.emit())
	_grad_row.add_child(b_sc)

	var b_keep := SiloUITheme.make_btn("KEEP PLAYING", SiloUITheme.COL_OK, 42.0, SiloUITheme.FS_META, "Dismiss tutorial and keep playing this Silo.")
	b_keep.pressed.connect(func() -> void: exit_tutorial_requested.emit())
	_grad_row.add_child(b_keep)


func show_celebration(msg: String) -> void:
	if msg.is_empty():
		return
	_celeb_timer = CELEBRATION_DURATION
	if _celeb_lbl != null:
		_celeb_lbl.text = "✓ " + msg
		_celeb_lbl.visible = not _docked_for_workbench


func clear_celebration() -> void:
	_celeb_timer = 0.0
	if _celeb_lbl != null:
		_celeb_lbl.text = ""
		_celeb_lbl.visible = false


func apply_touch_metrics() -> void:
	setup()
	var bh := 48.0 if SiloUITheme.touch_mode else 30.0
	for b in [_focus_btn, _next_btn, _skip_btn, _exit_btn]:
		if b != null:
			(b as Button).custom_minimum_size.y = bh
	for k in _act_btns.keys():
		(_act_btns[k] as Button).custom_minimum_size.y = 48.0 if SiloUITheme.touch_mode else 28.0
	for child in _grad_row.get_children():
		if child is Button:
			(child as Button).custom_minimum_size.y = 48.0 if SiloUITheme.touch_mode else 42.0


func refresh_step(director: TutorialDirector, live_status_suffix: String = "") -> void:
	setup()
	if director == null or not director.active:
		visible = false
		spotlight_rect = Rect2()
		queue_redraw()
		return

	var step := director.get_current_step()
	if step.is_empty():
		visible = false
		return

	visible = true
	current_step_id = str(step.get("id", ""))
	var act_n := int(step.get("act", 1))
	var is_grad := bool(step.get("is_graduation", false))
	var accent := SiloUITheme.COL_OK if is_grad else (
		SiloUITheme.COL_INTEL if act_n == 2 else (
			QuartermasterPanelBuilder.COL_QM_GOLD if act_n == 3 else SiloUITheme.COL_AMBER_HDR
		)
	)
	spotlight_color = accent

	_card.add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.042, 0.062, 0.086, 0.96), accent, 2, 6, 14, 10))
	_act_lbl.text = str(step.get("act_title", "TUTORIAL"))
	_act_lbl.add_theme_color_override("font_color", accent)
	_step_lbl.text = "COMPLETE" if is_grad else "STEP %d / %d" % [director.step_index + 1, director.get_step_count()]
	_progress_bar.value = director.get_progress_ratio()

	_title_lbl.text = SiloUITheme.adapt_copy_for_input(str(step.get("title", "")))
	_title_lbl.add_theme_color_override("font_color", accent)
	_body_lbl.text = SiloUITheme.adapt_copy_for_input(str(step.get("body", "")))
	var mv := SiloUITheme.adapt_copy_for_input(str(step.get("move", "")))
	if not live_status_suffix.is_empty():
		mv += "\n" + SiloUITheme.adapt_copy_for_input(live_status_suffix)
	_move_lbl.text = "YOUR MOVE: " + mv if not is_grad else mv

	_focus_room = str(step.get("focus_room", ""))
	_focus_btn.visible = (not is_grad) and (not _focus_room.is_empty())
	var allow_next := bool(step.get("allow_manual_next", false))
	_next_btn.visible = (not is_grad) and allow_next
	if allow_next:
		_next_btn.text = str(step.get("next_label", "NEXT STEP"))
	_normal_row.visible = not is_grad
	_body_lbl.visible = not _docked_for_workbench
	_act_row.visible = (not is_grad) and (not _docked_for_workbench)
	_grad_row.visible = is_grad

	for k in _act_btns.keys():
		var ab: Button = _act_btns[k]
		var is_cur := int(k) == act_n
		ab.modulate = accent.lightened(0.22) if is_cur else Color(0.72, 0.76, 0.80, 1.0)


func update_layout_and_spotlight(delta: float, top_bar_bottom: float, level_rail_visible: bool, workbench_open: bool, target_rect: Rect2) -> void:
	if not visible:
		return
	_elapsed += delta
	if _celeb_timer > 0.0:
		_celeb_timer = maxf(0.0, _celeb_timer - delta)
		if _celeb_timer <= 0.0 and _celeb_lbl != null:
			_celeb_lbl.visible = false

	spotlight_rect = target_rect
	_docked_for_workbench = workbench_open

	var vp := get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		vp = Vector2(1600.0, 900.0)

	if workbench_open:
		# Dock cleanly as a slim bar below EquipmentWorkbenchModal without exceeding compact viewports
		var w := clampf(vp.x - 48.0, 380.0, CARD_WORKBENCH_W)
		_card.custom_minimum_size.x = w
		_body_lbl.visible = false
		_act_row.visible = false
		_celeb_lbl.visible = false
		_title_lbl.visible = false
		_card.reset_size()
		var ch := _card.get_combined_minimum_size().y
		var dock_x := clampf((vp.x - w) * 0.5, 14.0, maxf(14.0, vp.x - w - 14.0)) if (SiloUITheme.touch_mode or vp.x < 1420.0) else 48.0
		_card.position = Vector2(dock_x, maxf(top_bar_bottom + 8.0, vp.y - ch - 12.0))
		_card.size = Vector2(w, ch)
	else:
		var left_x := 126.0 if (level_rail_visible and (SiloUITheme.touch_mode or vp.y < 760.0)) else (74.0 if level_rail_visible else 14.0)
		var w := clampf(vp.x - left_x - 456.0, 320.0, CARD_NORMAL_W)
		_card.custom_minimum_size.x = w
		_title_lbl.visible = true
		_body_lbl.visible = true
		_celeb_lbl.visible = _celeb_timer > 0.0
		_act_row.visible = not _grad_row.visible
		_card.reset_size()
		var ch := _card.get_combined_minimum_size().y
		_card.position = Vector2(left_x, top_bar_bottom + 10.0)
		_card.size = Vector2(w, ch)

	queue_redraw()


func get_card_rect() -> Rect2:
	return _card.get_global_rect() if (_card != null and visible) else Rect2()


func _draw() -> void:
	if not visible or spotlight_rect.size.x <= 4.0 or spotlight_rect.size.y <= 4.0:
		return
	var pulse := 0.5 + 0.5 * sin(_elapsed * 5.2)
	var pad := 4.0 + pulse * 4.0
	var r := spotlight_rect.grow(pad)
	var col := spotlight_color.lightened(0.18 * pulse)

	# Outer soft glow border + crisp corner brackets
	draw_rect(r.grow(3.0), Color(col.r, col.g, col.b, 0.22 + 0.16 * pulse), false, 5.0)
	draw_rect(r, Color(col.r, col.g, col.b, 0.92), false, 2.5)

	var blen := minf(18.0, minf(r.size.x, r.size.y) * 0.35)
	var ccol := Color(1.0, 0.96, 0.80, 0.95)
	# Top-left bracket
	draw_line(r.position, r.position + Vector2(blen, 0.0), ccol, 3.0)
	draw_line(r.position, r.position + Vector2(0.0, blen), ccol, 3.0)
	# Top-right bracket
	var tr := Vector2(r.end.x, r.position.y)
	draw_line(tr, tr + Vector2(-blen, 0.0), ccol, 3.0)
	draw_line(tr, tr + Vector2(0.0, blen), ccol, 3.0)
	# Bottom-left bracket
	var bl := Vector2(r.position.x, r.end.y)
	draw_line(bl, bl + Vector2(blen, 0.0), ccol, 3.0)
	draw_line(bl, bl + Vector2(0.0, -blen), ccol, 3.0)
	# Bottom-right bracket
	draw_line(r.end, r.end + Vector2(-blen, 0.0), ccol, 3.0)
	draw_line(r.end, r.end + Vector2(0.0, -blen), ccol, 3.0)
