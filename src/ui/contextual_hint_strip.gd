class_name ContextualHintStrip
extends PanelContainer
## V3-8 Compact Cutaway-First Contextual Hint Card (Desktop & Android Touch >=48px, >=12px fonts).
## Non-blocking, plain-English, 1-tap GOT IT & SKIP ALL controls (ADR-028, ADR-046).

signal hint_dismissed(hint_id: String)
signal skip_all_requested
signal action_requested(action_id: String)

var current_hint_id: String = ""
var current_action_id: String = ""

var _tag_lbl: Label
var _title_lbl: Label
var _body_lbl: Label
var _action_btn: Button
var _got_it_btn: Button
var _skip_btn: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.11, 0.94)
	sb.border_color = SiloUITheme.COL_INTEL
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	add_theme_stylebox_override("panel", sb)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 5)
	add_child(root_v)

	var hdr := HBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", 8)
	root_v.add_child(hdr)

	_tag_lbl = Label.new()
	_tag_lbl.text = "TIP"
	_tag_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_tag_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL.lightened(0.18))
	hdr.add_child(_tag_lbl)

	_title_lbl = Label.new()
	_title_lbl.text = ""
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.clip_text = true
	_title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_CARD)
	_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	hdr.add_child(_title_lbl)

	var btn_h := 48.0 if SiloUITheme.touch_mode else 32.0
	_action_btn = SiloUITheme.make_btn("OPEN LENS", SiloUITheme.COL_INTEL, btn_h, SiloUITheme.FS_META)
	_action_btn.visible = false
	_action_btn.pressed.connect(func() -> void:
		if not current_action_id.is_empty():
			action_requested.emit(current_action_id)
	)
	hdr.add_child(_action_btn)

	_got_it_btn = SiloUITheme.make_btn("GOT IT", SiloUITheme.COL_OK, btn_h, SiloUITheme.FS_META, "Dismiss this tip and continue.")
	_got_it_btn.pressed.connect(func() -> void:
		if not current_hint_id.is_empty():
			hint_dismissed.emit(current_hint_id)
	)
	hdr.add_child(_got_it_btn)

	_skip_btn = SiloUITheme.make_btn("SKIP ALL", SiloUITheme.COL_BORDER_STEEL, btn_h, SiloUITheme.FS_META, "Turn off all contextual tips (re-enable anytime via HINTS).")
	_skip_btn.pressed.connect(func() -> void:
		skip_all_requested.emit()
	)
	hdr.add_child(_skip_btn)

	_body_lbl = Label.new()
	_body_lbl.text = ""
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_body_lbl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
	root_v.add_child(_body_lbl)


func apply_touch_metrics() -> void:
	var btn_h := 48.0 if SiloUITheme.touch_mode else 32.0
	for b in [_action_btn, _got_it_btn, _skip_btn]:
		if b != null:
			(b as Button).custom_minimum_size.y = btn_h


func show_hint(hint: Dictionary) -> void:
	if hint.is_empty():
		current_hint_id = ""
		current_action_id = ""
		visible = false
		return
	var hid := str(hint.get("id", ""))
	if hid == current_hint_id and visible:
		return
	current_hint_id = hid
	current_action_id = str(hint.get("action_id", ""))
	_tag_lbl.text = "TIP · %s" % str(hint.get("tag", "GUIDE")).to_upper()
	_title_lbl.text = str(hint.get("title", ""))
	_body_lbl.text = str(hint.get("body", ""))
	var act_lbl := str(hint.get("action_label", ""))
	_action_btn.visible = not act_lbl.is_empty() and not current_action_id.is_empty()
	if _action_btn.visible:
		_action_btn.text = act_lbl
	apply_touch_metrics()
	visible = true
