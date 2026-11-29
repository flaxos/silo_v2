class_name StageHUD
extends CanvasLayer
## Minimal diegetic industrial Stage Control Bar for Sprint 0 visual & lighting verification.
## Strictly read-only UI: emits signals for SiloStage to dispatch via CommandBus.

signal speed_requested(speed: float)
signal pause_toggled()
signal bulk_power_requested(power_state: String)
signal full_silo_view_requested()
signal level_jump_requested(level_num: int)

const PORTRAIT_IDS: Array[Dictionary] = [
	{"id": "portrait_it_director", "label": "IT DIRECTOR"},
	{"id": "portrait_head_engineering", "label": "CHIEF ENG."},
	{"id": "portrait_head_security", "label": "SECURITY"},
	{"id": "portrait_head_medical", "label": "MEDICAL"},
	{"id": "portrait_head_council", "label": "COUNCIL"},
	{"id": "portrait_head_deep_labor", "label": "DEEP LABOR"},
	{"id": "portrait_shadow_candidate_a", "label": "SHADOW A"},
	{"id": "portrait_shadow_candidate_b", "label": "SHADOW B"},
	{"id": "portrait_shadow_candidate_c", "label": "SHADOW C"},
]

var _clock_label: Label
var _phase_bar: ProgressBar
var _fps_label: Label
var _room_status_label: Label
var _counts_label: Label
var _pause_btn: Button
var _portraits_panel: PanelContainer
var _speed_buttons: Dictionary = {}


func _ready() -> void:
	layer = 10
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- TOP BAR ---
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_bottom = 52.0
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.095, 0.94), Color(0.24, 0.30, 0.34, 1.0)))
	root.add_child(top_panel)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 14)
	top_margin.add_theme_constant_override("margin_right", 14)
	top_margin.add_theme_constant_override("margin_top", 6)
	top_margin.add_theme_constant_override("margin_bottom", 6)
	top_panel.add_child(top_margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	top_margin.add_child(hbox)

	var title := Label.new()
	title.text = "SILO-09 // CUTAWAY STAGE"
	title.add_theme_color_override("font_color", Color(0.91, 0.64, 0.29, 1.0))
	title.add_theme_font_size_override("font_size", 15)
	hbox.add_child(title)

	hbox.add_child(_make_vsep())

	# Clock + shift phase bar
	var clock_box := VBoxContainer.new()
	clock_box.custom_minimum_size = Vector2(275.0, 0.0)
	clock_box.add_theme_constant_override("separation", 2)
	hbox.add_child(clock_box)

	_clock_label = Label.new()
	_clock_label.text = "YR 142 · CYCLE 01 · WORK SHIFT"
	_clock_label.add_theme_color_override("font_color", Color(0.27, 0.84, 0.54, 1.0))
	_clock_label.add_theme_font_size_override("font_size", 13)
	clock_box.add_child(_clock_label)

	_phase_bar = ProgressBar.new()
	_phase_bar.min_value = 0.0
	_phase_bar.max_value = 1.0
	_phase_bar.show_percentage = false
	_phase_bar.custom_minimum_size = Vector2(260.0, 6.0)
	clock_box.add_child(_phase_bar)

	# Speed buttons
	_pause_btn = _make_btn("PAUSE", Color(0.24, 0.28, 0.32, 1.0))
	_pause_btn.custom_minimum_size = Vector2(78.0, 0.0)
	_pause_btn.pressed.connect(func() -> void: pause_toggled.emit())
	hbox.add_child(_pause_btn)

	for spd in [0.5, 1.0, 2.0, 4.0]:
		var label_s := "%.1fx" % spd if spd < 1.0 else "%dx" % int(spd)
		var b := _make_btn(label_s, Color(0.16, 0.21, 0.25, 1.0))
		b.pressed.connect(func() -> void: speed_requested.emit(spd))
		_speed_buttons[spd] = b
		hbox.add_child(b)

	hbox.add_child(_make_vsep())

	# Bulk lighting demo toggles
	var b_pow := _make_btn("ALL POWER", Color(0.15, 0.34, 0.24, 1.0))
	b_pow.pressed.connect(func() -> void: bulk_power_requested.emit(WorldState.POWER_POWERED))
	hbox.add_child(b_pow)

	var b_brn := _make_btn("BROWNOUT", Color(0.42, 0.28, 0.12, 1.0))
	b_brn.pressed.connect(func() -> void: bulk_power_requested.emit(WorldState.POWER_BROWNOUT))
	hbox.add_child(b_brn)

	var b_blk := _make_btn("BLACKOUT", Color(0.12, 0.26, 0.32, 1.0))
	b_blk.pressed.connect(func() -> void: bulk_power_requested.emit(WorldState.POWER_BLACKOUT))
	hbox.add_child(b_blk)

	var b_red := _make_btn("EMERGENCY", Color(0.45, 0.14, 0.14, 1.0))
	b_red.pressed.connect(func() -> void: bulk_power_requested.emit(WorldState.POWER_EMERGENCY))
	hbox.add_child(b_red)

	hbox.add_child(_make_vsep())

	var b_full := _make_btn("FULL SILO [0]", Color(0.18, 0.22, 0.26, 1.0))
	b_full.pressed.connect(func() -> void: full_silo_view_requested.emit())
	hbox.add_child(b_full)

	var b_doss := _make_btn("DOSSIERS [P]", Color(0.18, 0.24, 0.26, 1.0))
	b_doss.pressed.connect(_toggle_portraits_drawer)
	hbox.add_child(b_doss)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	_fps_label = Label.new()
	_fps_label.text = "60 FPS"
	_fps_label.add_theme_color_override("font_color", Color(0.70, 0.78, 0.82, 1.0))
	_fps_label.add_theme_font_size_override("font_size", 13)
	hbox.add_child(_fps_label)

	# --- RIGHT LEVEL QUICK-JUMP RAIL (L1-L10) ---
	var level_panel := PanelContainer.new()
	level_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	level_panel.offset_left = -62.0
	level_panel.offset_right = -10.0
	level_panel.offset_top = -196.0
	level_panel.offset_bottom = 196.0
	level_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.095, 0.88), Color(0.24, 0.30, 0.34, 1.0)))
	root.add_child(level_panel)

	var lvl_vbox := VBoxContainer.new()
	lvl_vbox.add_theme_constant_override("separation", 4)
	level_panel.add_child(lvl_vbox)
	for lvl in range(1, 11):
		var lb := _make_btn("L%d" % lvl, Color(0.14, 0.18, 0.22, 1.0))
		lb.custom_minimum_size = Vector2(40.0, 32.0)
		lb.pressed.connect(func() -> void: level_jump_requested.emit(lvl))
		lvl_vbox.add_child(lb)

	# --- PORTRAIT QA DRAWER (Hidden until toggled via [DOSSIERS]) ---
	_portraits_panel = PanelContainer.new()
	_portraits_panel.visible = false
	_portraits_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_portraits_panel.offset_left = -360.0
	_portraits_panel.offset_right = -68.0
	_portraits_panel.offset_top = 62.0
	_portraits_panel.offset_bottom = 445.0
	_portraits_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.072, 0.088, 0.96), Color(0.27, 0.84, 0.54, 0.75)))
	root.add_child(_portraits_panel)

	var p_margin := MarginContainer.new()
	p_margin.add_theme_constant_override("margin_left", 10)
	p_margin.add_theme_constant_override("margin_right", 10)
	p_margin.add_theme_constant_override("margin_top", 8)
	p_margin.add_theme_constant_override("margin_bottom", 8)
	_portraits_panel.add_child(p_margin)

	var p_vbox := VBoxContainer.new()
	p_vbox.add_theme_constant_override("separation", 6)
	p_margin.add_child(p_vbox)

	var p_title := Label.new()
	p_title.text = "IT PERSONNEL DOSSIERS (ART PACK 1)"
	p_title.add_theme_color_override("font_color", Color(0.27, 0.84, 0.54, 1.0))
	p_title.add_theme_font_size_override("font_size", 12)
	p_vbox.add_child(p_title)

	var p_grid := GridContainer.new()
	p_grid.columns = 3
	p_grid.add_theme_constant_override("h_separation", 8)
	p_grid.add_theme_constant_override("v_separation", 8)
	p_vbox.add_child(p_grid)

	for item in PORTRAIT_IDS:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		var tex_rect := TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(82.0, 82.0)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var p_path := "res://assets/portraits/%s.png" % item["id"]
		if ResourceLoader.exists(p_path):
			tex_rect.texture = load(p_path)
		cell.add_child(tex_rect)

		var lbl := Label.new()
		lbl.text = item["label"]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", Color(0.84, 0.87, 0.89, 1.0))
		cell.add_child(lbl)
		p_grid.add_child(cell)

	# --- BOTTOM TELEMETRY STRIP ---
	var bot_panel := PanelContainer.new()
	bot_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_panel.offset_top = -38.0
	bot_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.072, 0.086, 0.94), Color(0.22, 0.28, 0.32, 1.0)))
	root.add_child(bot_panel)

	var bot_margin := MarginContainer.new()
	bot_margin.add_theme_constant_override("margin_left", 14)
	bot_margin.add_theme_constant_override("margin_right", 14)
	bot_margin.add_theme_constant_override("margin_top", 6)
	bot_margin.add_theme_constant_override("margin_bottom", 6)
	bot_panel.add_child(bot_margin)

	var bot_hbox := HBoxContainer.new()
	bot_hbox.add_theme_constant_override("separation", 16)
	bot_margin.add_child(bot_hbox)

	_room_status_label = Label.new()
	_room_status_label.text = "CLICK ANY ROOM TO CYCLE POWER STATE (POWERED → BROWNOUT → BLACKOUT → EMERGENCY)"
	_room_status_label.add_theme_color_override("font_color", Color(0.90, 0.92, 0.94, 1.0))
	_room_status_label.add_theme_font_size_override("font_size", 12)
	bot_hbox.add_child(_room_status_label)

	var bot_spacer := Control.new()
	bot_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_hbox.add_child(bot_spacer)

	_counts_label = Label.new()
	_counts_label.text = "PWR: 16 | BRN: 0 | BLK: 0 | EMG: 0"
	_counts_label.add_theme_color_override("font_color", Color(0.88, 0.72, 0.46, 1.0))
	_counts_label.add_theme_font_size_override("font_size", 12)
	bot_hbox.add_child(_counts_label)

	var hint_lbl := Label.new()
	hint_lbl.text = "WASD/RMB: Pan · Wheel: Zoom · 1-9/G: Tiers · 0: Full · Space: Pause"
	hint_lbl.add_theme_color_override("font_color", Color(0.58, 0.65, 0.70, 1.0))
	hint_lbl.add_theme_font_size_override("font_size", 11)
	bot_hbox.add_child(hint_lbl)


func update_telemetry(ws: WorldState, hovered_room: Dictionary, fps: int) -> void:
	_clock_label.text = ws.clock.format_label()
	_phase_bar.value = ws.clock.phase
	_fps_label.text = "%d FPS" % fps
	_pause_btn.text = "RESUME" if ws.clock.paused else "PAUSE"

	for spd in _speed_buttons.keys():
		var btn: Button = _speed_buttons[spd]
		var active := (not ws.clock.paused) and is_equal_approx(ws.clock.speed_multiplier, float(spd))
		btn.modulate = Color(0.55, 1.0, 0.75, 1.0) if active else Color.WHITE

	var counts := ws.count_rooms_by_power()
	_counts_label.text = "PWR: %d | BRN: %d | BLK: %d | EMG: %d" % [
		counts[WorldState.POWER_POWERED],
		counts[WorldState.POWER_BROWNOUT],
		counts[WorldState.POWER_BLACKOUT],
		counts[WorldState.POWER_EMERGENCY],
	]

	if not hovered_room.is_empty():
		_room_status_label.text = "L%02d · %s (%s) — STATE: %s  [Left-Click to cycle power]" % [
			int(hovered_room.get("level", 1)),
			str(hovered_room.get("name", "")).to_upper(),
			str(hovered_room.get("department", "")).to_upper(),
			str(hovered_room.get("power_state", "")).to_upper(),
		]
	else:
		_room_status_label.text = "CLICK ANY ROOM TO CYCLE POWER STATE (POWERED → BROWNOUT → BLACKOUT → EMERGENCY)"


func toggle_portraits() -> void:
	_toggle_portraits_drawer()


func _toggle_portraits_drawer() -> void:
	if _portraits_panel != null:
		_portraits_panel.visible = not _portraits_panel.visible


func _make_btn(text_label: String, bg_col: Color) -> Button:
	var btn := Button.new()
	btn.text = text_label
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Color(0.92, 0.95, 0.96, 1.0))
	var sb := _make_panel_style(bg_col, bg_col.lightened(0.28))
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", _make_panel_style(bg_col.lightened(0.14), Color(0.91, 0.64, 0.29, 0.9)))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(bg_col.darkened(0.15), Color(0.27, 0.84, 0.54, 1.0)))
	return btn


func _make_panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	return sb


func _make_vsep() -> VSeparator:
	var sep := VSeparator.new()
	sep.modulate = Color(0.35, 0.42, 0.48, 0.6)
	return sep
