class_name SiloUITheme
extends RefCounted
## Shared typography, semantic color palette, and reusable Control builders for SILO v2.
## Enforces >= 12px minimum font floor and bundled DejaVu Sans/Mono loaders with fallback safety.

const FONT_SANS_REG := "res://assets/fonts/DejaVuSans.ttf"
const FONT_SANS_BOLD := "res://assets/fonts/DejaVuSans-Bold.ttf"
const FONT_MONO_REG := "res://assets/fonts/DejaVuSansMono.ttf"
const FONT_MONO_BOLD := "res://assets/fonts/DejaVuSansMono-Bold.ttf"

const FS_TITLE := 17
const FS_H2 := 15
const FS_CARD := 14
const FS_BODY := 13
const FS_META := 12

const HEX_CRIT := "#FF4D4A"
const HEX_WARN := "#F2B449"
const HEX_OK := "#45D68A"
const HEX_INTEL := "#4BC8D6"
const HEX_AMBER_HDR := "#EEB24E"
const HEX_PROSE := "#D6E2E8"
const HEX_MUTED := "#8FA4B0"

const COL_CRIT := Color(HEX_CRIT)
const COL_WARN := Color(HEX_WARN)
const COL_OK := Color(HEX_OK)
const COL_INTEL := Color(HEX_INTEL)
const COL_AMBER_HDR := Color(HEX_AMBER_HDR)
const COL_PROSE := Color(HEX_PROSE)
const COL_MUTED := Color(HEX_MUTED)

const COL_CRIT_BG := Color("#26090B")
const COL_CRIT_BORDER := Color("#E03434")
const COL_CUTAWAY_CRIT := Color("#FF3B36")
const COL_CUTAWAY_CRIT_TEXT := Color("#FF6A66")
const COL_CUTAWAY_CRIT_BG := Color("#1A0608")

const COL_BG_DARK := Color(0.043, 0.063, 0.082, 0.96)
const COL_BG_CARD := Color(0.063, 0.090, 0.118, 0.97)
const COL_BG_INSET := Color(0.031, 0.047, 0.063, 0.95)
const COL_BORDER_STEEL := Color("#344554")
const COL_RIVET_STEEL := Color("#536878")

static var touch_mode: bool = false
static var ui_scale: float = 1.0
static var _icon_cache: Dictionary = {}

const MOBILE_UI_SCALE := 1.25
const MOBILE_AMBIENT_BOOST := 1.18
const TOUCH_HITBOX_SCREEN_PX := 56.0


static func is_mobile_device() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android")


static func compute_responsive_ui_scale(owner_node: Node, requested_scale: float = -1.0) -> float:
	if requested_scale > 0.5:
		return clampf(requested_scale, 1.0, 1.50)
	if not touch_mode:
		return 1.0
	var win_w := 1600.0
	if owner_node != null and owner_node.is_inside_tree() and owner_node.get_window() != null:
		var wsz := owner_node.get_window().size
		if wsz.x > 100:
			win_w = float(wsz.x)
	if win_w >= 1500.0:
		return MOBILE_UI_SCALE
	if win_w >= 1200.0:
		return 1.12
	return 1.0


static func apply_mobile_display_settings(owner_node: Node, ambient: CanvasModulate = null, base_ambient_color: Color = Color.WHITE, requested_scale: float = -1.0) -> void:
	if is_mobile_device():
		touch_mode = true
	ui_scale = compute_responsive_ui_scale(owner_node, requested_scale)
	if owner_node != null and owner_node.is_inside_tree() and owner_node.get_viewport() == owner_node.get_tree().root and owner_node.get_window() != null:
		owner_node.get_window().content_scale_factor = ui_scale
	if ambient != null:
		if touch_mode:
			ambient.color = Color(
				minf(base_ambient_color.r * MOBILE_AMBIENT_BOOST, 1.0),
				minf(base_ambient_color.g * MOBILE_AMBIENT_BOOST, 1.0),
				minf(base_ambient_color.b * MOBILE_AMBIENT_BOOST, 1.0),
				base_ambient_color.a
			)
		else:
			ambient.color = base_ambient_color


static func label_for_input(desktop_label: String, touch_label: String) -> String:
	return touch_label if touch_mode else desktop_label


static func adapt_copy_for_input(txt: String) -> String:
	if not touch_mode or txt.is_empty():
		return txt
	var out := txt
	for tok in [" [ESC]", " [Tab]", " [Hotkey: Tab]", " (Space)", " [F1]", " [F2]", " [F3]", " [F4]", " [F5]", " [F6]"]:
		out = out.replace(tok, "")
	for k in range(1, 7):
		out = out.replace("[F%d]" % k, "")
	out = out.replace("Right-click", "Pinch or drag").replace("right-click", "pinch or drag")
	out = out.replace("Click ", "Tap ").replace(" click ", " tap ")
	return out.strip_edges()


static func icon(key: String) -> Texture2D:
	if _icon_cache.has(key):
		return _icon_cache[key] as Texture2D
	var path := "res://assets/icons/icon_%s.png" % key
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			_icon_cache[key] = tex
			return tex
	return null


static func bb_icon(key: String, px: int = 16, hex: String = "") -> String:
	var path := "res://assets/icons/icon_%s.png" % key
	if not ResourceLoader.exists(path):
		return ""
	var tag := "[img=%dx%d]%s[/img]" % [px, px, path]
	return "[color=%s]%s[/color]" % [hex, tag] if not hex.is_empty() else tag


static func btn_h(base_h: float) -> float:
	return maxf(base_h, 48.0) if touch_mode else base_h


static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var loaded: Font = load(path) as Font
		if loaded != null:
			return loaded
	return ThemeDB.fallback_font


static func sans_regular() -> Font:
	return _load_font(FONT_SANS_REG)


static func sans_bold() -> Font:
	return _load_font(FONT_SANS_BOLD)


static func mono_regular() -> Font:
	return _load_font(FONT_MONO_REG)


static func mono_bold() -> Font:
	return _load_font(FONT_MONO_BOLD)


static func build_theme() -> Theme:
	var th := Theme.new()
	var f_reg := sans_regular()
	var f_bold := sans_bold()
	var f_mono := mono_regular()
	th.default_font = f_reg
	th.default_font_size = FS_BODY

	var tip_sb := panel_style(COL_BG_DARK, Color(COL_AMBER_HDR, 0.92), 1, 3, 10, 7)
	th.set_stylebox("panel", "TooltipPanel", tip_sb)
	th.set_font("font", "TooltipLabel", f_reg)
	th.set_font_size("font_size", "TooltipLabel", FS_BODY)
	th.set_color("font_color", "TooltipLabel", COL_PROSE)

	th.set_font("font", "Label", f_reg)
	th.set_font_size("font_size", "Label", FS_BODY)
	th.set_color("font_color", "Label", COL_PROSE)

	th.set_font("normal_font", "RichTextLabel", f_reg)
	th.set_font("bold_font", "RichTextLabel", f_bold)
	th.set_font("mono_font", "RichTextLabel", f_mono)
	th.set_font_size("normal_font_size", "RichTextLabel", FS_BODY)
	th.set_font_size("bold_font_size", "RichTextLabel", FS_BODY)
	th.set_font_size("mono_font_size", "RichTextLabel", FS_BODY)
	th.set_color("default_color", "RichTextLabel", COL_PROSE)

	th.set_font("font", "Button", f_bold)
	th.set_font_size("font_size", "Button", FS_BODY)
	th.set_color("font_color", "Button", COL_PROSE)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", COL_OK)
	th.set_color("font_disabled_color", "Button", COL_MUTED)

	th.set_stylebox("background", "ProgressBar", panel_style(COL_BG_INSET, COL_BORDER_STEEL, 1, 2))
	th.set_stylebox("fill", "ProgressBar", panel_style(COL_OK, COL_OK, 0, 2))

	var h_line := StyleBoxLine.new()
	h_line.color = COL_BORDER_STEEL
	h_line.thickness = 1
	th.set_stylebox("separator", "HSeparator", h_line)
	var v_line := StyleBoxLine.new()
	v_line.color = COL_BORDER_STEEL
	v_line.thickness = 1
	v_line.vertical = true
	th.set_stylebox("separator", "VSeparator", v_line)
	return th


static func panel_style(bg: Color, border: Color, border_w: int = 1, radius: int = 3, pad_h: int = 0, pad_v: int = 0, shadow_px: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	if shadow_px > 0:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
		sb.shadow_size = shadow_px
		sb.shadow_offset = Vector2(0.0, 2.0)
	if pad_h > 0:
		sb.content_margin_left = pad_h
		sb.content_margin_right = pad_h
	if pad_v > 0:
		sb.content_margin_top = pad_v
		sb.content_margin_bottom = pad_v
	return sb


static func make_card(accent_col: Color = COL_BORDER_STEEL, bg_col: Color = COL_BG_CARD) -> PanelContainer:
	var card := PanelContainer.new()
	var sb := panel_style(bg_col, accent_col, 1, 3, 10, 8, 2)
	sb.border_width_left = 4
	sb.border_width_top = 2
	card.add_theme_stylebox_override("panel", sb)
	return card


static func make_section_header(icon_txt: String, title: String, accent: Color = COL_AMBER_HDR, icon_key: String = "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	var tex := icon(icon_key) if not icon_key.is_empty() else null
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(18.0, 18.0)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.modulate = accent
		row.add_child(tr)
	else:
		var icon_lbl := Label.new()
		icon_lbl.text = icon_txt
		icon_lbl.add_theme_font_override("font", sans_bold())
		icon_lbl.add_theme_font_size_override("font_size", FS_H2)
		icon_lbl.add_theme_color_override("font_color", accent)
		row.add_child(icon_lbl)
	var title_lbl := Label.new()
	title_lbl.text = title.to_upper()
	title_lbl.clip_text = true
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.add_theme_font_override("font", sans_bold())
	title_lbl.add_theme_font_size_override("font_size", FS_H2)
	title_lbl.add_theme_color_override("font_color", accent)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_lbl)
	return row


static func make_btn(text_label: String, accent: Color, min_h: float = 30.0, font_size: int = FS_BODY, tip: String = "", icon_key: String = "") -> Button:
	var btn := Button.new()
	btn.text = text_label
	btn.focus_mode = Control.FOCUS_NONE
	var h := btn_h(min_h)
	btn.custom_minimum_size = Vector2(0.0, h)
	if not tip.is_empty():
		btn.tooltip_text = adapt_copy_for_input(tip)
	if not icon_key.is_empty():
		var tx := icon(icon_key)
		if tx != null:
			btn.icon = tx
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", 20 if touch_mode else 16)
	btn.add_theme_font_override("font", sans_bold())
	btn.add_theme_font_size_override("font_size", maxi(font_size, FS_META))
	btn.add_theme_color_override("font_color", COL_PROSE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_OK)
	btn.add_theme_color_override("font_disabled_color", COL_MUTED)
	var is_bright := accent.get_luminance() > 0.14
	var bg_norm := Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.24, 0.96) if is_bright else accent
	var bd_norm := accent if is_bright else accent.lightened(0.28)
	var sb_norm := panel_style(bg_norm, bd_norm, 1, 3, 10, 6, 2)
	sb_norm.border_width_top = 2
	var sb_hov := panel_style(bg_norm.lightened(0.14), COL_AMBER_HDR, 1, 3, 10, 6, 2)
	sb_hov.border_width_top = 2
	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("pressed", panel_style(bg_norm.darkened(0.15), COL_OK, 2, 3, 10, 6))
	btn.add_theme_stylebox_override("disabled", panel_style(COL_BG_INSET, Color(COL_BORDER_STEEL, 0.55), 1, 3, 10, 6))
	return btn


static func make_rich(font_size: int = FS_BODY) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.mouse_filter = Control.MOUSE_FILTER_PASS
	var fs := maxi(font_size, FS_META)
	rt.add_theme_font_override("normal_font", sans_regular())
	rt.add_theme_font_override("bold_font", sans_bold())
	rt.add_theme_font_override("mono_font", mono_regular())
	rt.add_theme_font_size_override("normal_font_size", fs)
	rt.add_theme_font_size_override("bold_font_size", fs)
	rt.add_theme_font_size_override("mono_font_size", fs)
	rt.add_theme_color_override("default_color", COL_PROSE)
	return rt


static func make_pill(text: String, fg: Color, bg: Color, border: Color, font_size: int = FS_META) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_PASS
	pill.add_theme_stylebox_override("panel", panel_style(bg, border, 1, 3, 8, 3))
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	lbl.add_theme_font_override("font", mono_bold())
	lbl.add_theme_font_size_override("font_size", maxi(font_size, FS_META))
	lbl.add_theme_color_override("font_color", fg)
	pill.add_child(lbl)
	return pill


static func metric_color(val: float, higher_is_good: bool) -> Color:
	var good := val if higher_is_good else (100.0 - val)
	if good >= 65.0:
		return COL_OK
	if good >= 35.0:
		return COL_WARN
	return COL_CRIT


static func metric_hex(val: float, higher_is_good: bool) -> String:
	var good := val if higher_is_good else (100.0 - val)
	if good >= 65.0:
		return HEX_OK
	if good >= 35.0:
		return HEX_WARN
	return HEX_CRIT


static func bb_badge(text: String, hex: String) -> String:
	return "[b][color=%s][%s][/color][/b]" % [hex, text]


static func bb_kv(label: String, val_text: String, val_hex: String = HEX_PROSE) -> String:
	return "[color=%s]%s:[/color] [b][color=%s]%s[/color][/b]" % [HEX_MUTED, label, val_hex, val_text]
