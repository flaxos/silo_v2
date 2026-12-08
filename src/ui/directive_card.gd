class_name DirectiveCard
extends PanelContainer
## Unified Compact Top-Left Directive & Contextual Tip Card (V3-9, ADR-047).
## Eliminates the competing two-banner sandwich by consolidating the live Guided Objective
## and skippable OnboardingHints tip into ONE collapsible, cutaway-friendly card.

signal focus_room_requested(room_id: String)
signal hint_dismissed(hint_id: String)
signal skip_all_requested()
signal action_requested(action_id: String)

const EXPANDED_MIN_W := 496.0
const COLLAPSED_MIN_W := 360.0

var current_hint_id: String = ""
var current_action_id: String = ""
var focus_room_id: String = ""
var collapsed: bool = false
var tip_visible: bool = false
var max_expanded_width: float = EXPANDED_MIN_W

var guide_title_lbl: Label
var guide_body_lbl: Label

var _built: bool = false
var _accent_col: Color = SiloUITheme.COL_AMBER_HDR
var _focus_btn: Button
var _collapse_btn: Button
var _body_box: VBoxContainer
var _tip_sep: HSeparator
var _tip_box: VBoxContainer
var _tip_tag_lbl: Label
var _tip_title_lbl: Label
var _tip_body_lbl: Label
var _tip_action_btn: Button
var _got_it_btn: Button
var _skip_btn: Button


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(EXPANDED_MIN_W, 0.0)
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.048, 0.068, 0.090, 0.94), _accent_col, 2, 5, 12, 9))

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 6)
	add_child(root_v)

	# Compact Header Row (always visible — doubles as the collapsed single-line pill!)
	var hdr := HBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", 8)
	root_v.add_child(hdr)

	guide_title_lbl = Label.new()
	guide_title_lbl.text = "CURRENT DIRECTIVE"
	guide_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	guide_title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	guide_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	hdr.add_child(guide_title_lbl)

	var bh := 48.0 if SiloUITheme.touch_mode else 30.0
	_focus_btn = SiloUITheme.make_btn("FOCUS", SiloUITheme.COL_INTEL, bh, SiloUITheme.FS_META, "Zoom camera straight to the active problem bay.")
	_focus_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_focus_btn.pressed.connect(func() -> void:
		if not focus_room_id.is_empty():
			focus_room_requested.emit(focus_room_id)
	)
	hdr.add_child(_focus_btn)

	_collapse_btn = SiloUITheme.make_btn("−", SiloUITheme.COL_BORDER_STEEL, bh, SiloUITheme.FS_META, "Collapse or expand directive card.")
	_collapse_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_collapse_btn.custom_minimum_size.x = 48.0 if SiloUITheme.touch_mode else 34.0
	_collapse_btn.pressed.connect(func() -> void: set_collapsed(not collapsed))
	hdr.add_child(_collapse_btn)

	# Expandable Body Container
	_body_box = VBoxContainer.new()
	_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 6)
	root_v.add_child(_body_box)

	guide_body_lbl = Label.new()
	guide_body_lbl.text = ""
	guide_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_body_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	guide_body_lbl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
	_body_box.add_child(guide_body_lbl)

	# Inline Contextual Tip Footer (merged cleanly into the same card — NEVER a second floating banner!)
	_tip_sep = HSeparator.new()
	_tip_sep.visible = false
	_body_box.add_child(_tip_sep)

	_tip_box = VBoxContainer.new()
	_tip_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip_box.add_theme_constant_override("separation", 5)
	_tip_box.visible = false
	_body_box.add_child(_tip_box)

	var thdr := HBoxContainer.new()
	thdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thdr.add_theme_constant_override("separation", 8)
	_tip_box.add_child(thdr)

	_tip_tag_lbl = Label.new()
	_tip_tag_lbl.text = "TIP"
	_tip_tag_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_tip_tag_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_tip_tag_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	thdr.add_child(_tip_tag_lbl)

	_tip_title_lbl = Label.new()
	_tip_title_lbl.text = ""
	_tip_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_tip_title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_tip_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	thdr.add_child(_tip_title_lbl)

	_tip_body_lbl = Label.new()
	_tip_body_lbl.text = ""
	_tip_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_body_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_tip_body_lbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	_tip_box.add_child(_tip_body_lbl)

	# Dedicated clean action button row so title & buttons never crowd each other
	var tbtns := HBoxContainer.new()
	tbtns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tbtns.add_theme_constant_override("separation", 6)
	_tip_box.add_child(tbtns)

	var tsp := Control.new()
	tsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tbtns.add_child(tsp)

	_tip_action_btn = SiloUITheme.make_btn("LENS", SiloUITheme.COL_INTEL, bh, SiloUITheme.FS_META)
	_tip_action_btn.visible = false
	_tip_action_btn.pressed.connect(func() -> void:
		if not current_action_id.is_empty():
			action_requested.emit(current_action_id)
	)
	tbtns.add_child(_tip_action_btn)

	_got_it_btn = SiloUITheme.make_btn("GOT IT", SiloUITheme.COL_OK, bh, SiloUITheme.FS_META, "Dismiss this contextual tip.")
	_got_it_btn.pressed.connect(func() -> void:
		if not current_hint_id.is_empty():
			hint_dismissed.emit(current_hint_id)
	)
	tbtns.add_child(_got_it_btn)

	_skip_btn = SiloUITheme.make_btn("SKIP ALL", SiloUITheme.COL_BORDER_STEEL, bh, SiloUITheme.FS_META, "Turn off all contextual tips (re-enable anytime in Menu).")
	_skip_btn.pressed.connect(func() -> void: skip_all_requested.emit())
	tbtns.add_child(_skip_btn)


func set_collapsed(val: bool) -> void:
	collapsed = val
	if _body_box != null:
		_body_box.visible = not collapsed
	if _collapse_btn != null:
		_collapse_btn.text = "+" if collapsed else "−"
	if guide_title_lbl != null:
		if collapsed:
			guide_title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
			guide_title_lbl.clip_text = true
			guide_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			guide_title_lbl.clip_text = false
			guide_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_width_bounds()


func _apply_width_bounds() -> void:
	var max_w := maxf(COLLAPSED_MIN_W, max_expanded_width)
	var target_w := minf(COLLAPSED_MIN_W, max_w) if collapsed else minf(EXPANDED_MIN_W, max_w)
	custom_minimum_size.x = target_w
	offset_right = offset_left + target_w
	reset_size()
	if size.x < target_w:
		size.x = target_w


func set_available_width(max_w: float) -> void:
	max_expanded_width = maxf(320.0, max_w)
	_apply_width_bounds()


func apply_touch_metrics() -> void:
	setup()
	var bh := 48.0 if SiloUITheme.touch_mode else 30.0
	for b in [_focus_btn, _collapse_btn, _tip_action_btn, _got_it_btn, _skip_btn]:
		if b != null:
			(b as Button).custom_minimum_size.y = bh
	if _collapse_btn != null:
		_collapse_btn.custom_minimum_size.x = 48.0 if SiloUITheme.touch_mode else 34.0
	_apply_width_bounds()


func refresh_directive(objective: Dictionary, hint: Dictionary) -> void:
	setup()
	var head := str(objective.get("headline", ""))
	var body := str(objective.get("next_step", ""))
	focus_room_id = str(objective.get("focus_room_id", ""))
	var sev := str(objective.get("severity", "info"))

	var has_obj := not head.is_empty()
	var has_hint := not hint.is_empty() and not str(hint.get("id", "")).is_empty()
	current_hint_id = str(hint.get("id", "")) if has_hint else ""
	current_action_id = str(hint.get("action_id", "")) if has_hint else ""

	if not has_obj and not has_hint:
		tip_visible = false
		visible = false
		return

	visible = true
	if has_obj:
		guide_title_lbl.text = SiloUITheme.adapt_copy_for_input(head)
		guide_body_lbl.text = SiloUITheme.adapt_copy_for_input(body)
		guide_body_lbl.visible = not body.is_empty()
		_focus_btn.visible = not focus_room_id.is_empty()
		_accent_col = SiloUITheme.COL_CRIT if sev == "crit" else (
			SiloUITheme.COL_AMBER_HDR if sev == "warn" else (
				SiloUITheme.COL_INTEL if sev == "intel" else SiloUITheme.COL_OK
			)
		)
	else:
		guide_title_lbl.text = "TIP · %s" % str(hint.get("title", "GUIDANCE")).to_upper()
		guide_body_lbl.text = ""
		guide_body_lbl.visible = false
		_focus_btn.visible = false
		_accent_col = SiloUITheme.COL_INTEL

	guide_title_lbl.add_theme_color_override("font_color", _accent_col)
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.048, 0.068, 0.090, 0.94), _accent_col, 2, 5, 12, 9))

	tip_visible = has_hint
	_tip_box.visible = has_hint
	_tip_sep.visible = has_hint and has_obj
	if has_hint:
		_tip_tag_lbl.text = "TIP · %s" % str(hint.get("tag", "GUIDE")).to_upper()
		_tip_title_lbl.text = SiloUITheme.adapt_copy_for_input(str(hint.get("title", "")))
		_tip_body_lbl.text = SiloUITheme.adapt_copy_for_input(str(hint.get("body", "")))
		var act_lbl := SiloUITheme.adapt_copy_for_input(str(hint.get("action_label", "")))
		_tip_action_btn.visible = not act_lbl.is_empty() and not current_action_id.is_empty()
		_tip_action_btn.text = act_lbl

	_body_box.visible = not collapsed
	_apply_width_bounds()


func get_title_text() -> String:
	return guide_title_lbl.text if guide_title_lbl != null else ""
