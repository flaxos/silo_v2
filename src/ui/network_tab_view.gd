class_name NetworkTabView
extends VBoxContainer
## Modular UI tab for Sprint 2 Covert Shadow Faction (Informant Network)
## and Emergent Flashpoint Characters (Agitators & Whistleblowers).

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_dweller_requested(dweller_id: int)

var _flash_header: Label
var _flash_box: VBoxContainer
var _inf_header: Label
var _inf_box: VBoxContainer

var _last_sig: String = ""
var _portrait_cache: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_build_ui()


func _build_ui() -> void:
	_flash_header = Label.new()
	_flash_header.text = "EMERGENT AGITATORS & WHISTLEBLOWERS (0 / 5)"
	_flash_header.add_theme_font_size_override("font_size", 11)
	_flash_header.add_theme_color_override("font_color", Color(0.94, 0.36, 0.30, 1.0))
	add_child(_flash_header)

	_flash_box = VBoxContainer.new()
	_flash_box.add_theme_constant_override("separation", 6)
	add_child(_flash_box)

	add_child(HSeparator.new())

	_inf_header = Label.new()
	_inf_header.text = "COVERT INFORMANT NETWORK (0 / 8)"
	_inf_header.add_theme_font_size_override("font_size", 11)
	_inf_header.add_theme_color_override("font_color", Color(0.32, 0.86, 0.92, 1.0))
	add_child(_inf_header)

	var tip := Label.new()
	tip.text = "Click any citizen on the cutaway -> INSPECT to recruit via Ration Perk, Favor, or Leverage."
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 10)
	tip.add_theme_color_override("font_color", Color(0.62, 0.72, 0.76, 1.0))
	add_child(tip)

	_inf_box = VBoxContainer.new()
	_inf_box.add_theme_constant_override("separation", 6)
	add_child(_inf_box)


func refresh(ws: WorldState) -> void:
	var sig := _compute_sig(ws)
	if sig == _last_sig:
		return
	_last_sig = sig

	var ags := ws.network.agitators
	var infs := ws.network.informants
	_flash_header.text = "EMERGENT AGITATORS & WHISTLEBLOWERS (%d / 5)" % ags.size()
	_inf_header.text = "COVERT INFORMANT NETWORK (%d / 8)" % infs.size()

	_rebuild_flashpoints(ags)
	_rebuild_informants(infs)


func _compute_sig(ws: WorldState) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for k in ws.network.agitators.keys():
		var ag: Dictionary = ws.network.agitators[k]
		parts.append("a%d:%d" % [int(k), int(round(float(ag["momentum"])))])
	for k in ws.network.informants.keys():
		var inf: Dictionary = ws.network.informants[k]
		parts.append("i%d:%s:%s:%d" % [
			int(k),
			str(inf["order"]),
			str(inf["watched_dept"]),
			1 if float(inf["cooldown_cycles"]) > 0.0 else 0,
		])
	return "|".join(parts)


func _rebuild_flashpoints(ags: Dictionary) -> void:
	for c in _flash_box.get_children():
		c.queue_free()

	if ags.is_empty():
		var empty := Label.new()
		empty.text = "No active flashpoints. Severe tier grievance (>=68%) or high IT Suspicion (>=42%) organically spawns named Agitators & Whistleblowers."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 10)
		empty.add_theme_color_override("font_color", Color(0.64, 0.72, 0.76, 1.0))
		_flash_box.add_child(empty)
		return

	for k in ags.keys():
		var did := int(k)
		var ag: Dictionary = ags[k]
		var is_wb := str(ag["kind"]) == "whistleblower"
		var border := Color(0.90, 0.64, 0.24, 0.9) if is_wb else Color(0.92, 0.28, 0.26, 0.9)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _panel_style(Color(0.11, 0.075, 0.08, 0.96), border))
		_flash_box.add_child(card)
		var m := _margin(7, 5)
		card.add_child(m)

		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 5)
		m.add_child(v)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		v.add_child(top)

		var p := TextureRect.new()
		p.custom_minimum_size = Vector2(48.0, 48.0)
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p.texture = _load_tex(str(ag.get("portrait", "")))
		top.add_child(p)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 2)
		top.add_child(tv)

		var hrow := HBoxContainer.new()
		tv.add_child(hrow)
		var nm := Label.new()
		nm.text = "%s [%s]" % [str(ag["name"]).to_upper(), "WHISTLEBLOWER" if is_wb else "AGITATOR"]
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 10)
		nm.add_theme_color_override("font_color", border.lightened(0.15))
		hrow.add_child(nm)

		var loc := _make_btn("GO", Color(0.18, 0.22, 0.26, 1.0), "Fly camera directly to this flashpoint citizen on the cutaway.")
		loc.pressed.connect(func() -> void: focus_dweller_requested.emit(did))
		hrow.add_child(loc)

		var meta := Label.new()
		meta.text = "%s · MOMENTUM %d%%" % [str(ag["stratum"]), int(round(float(ag["momentum"])))]
		meta.add_theme_font_size_override("font_size", 10)
		meta.add_theme_color_override("font_color", Color(0.92, 0.80, 0.56, 1.0))
		tv.add_child(meta)

		var agenda := Label.new()
		agenda.text = str(ag["agenda"])
		agenda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		agenda.add_theme_font_size_override("font_size", 10)
		agenda.add_theme_color_override("font_color", Color(0.76, 0.80, 0.84, 1.0))
		tv.add_child(agenda)

		var acts := HBoxContainer.new()
		acts.add_theme_constant_override("separation", 4)
		v.add_child(acts)

		var b_disc := _make_btn("DISCREDIT (18C)", Color(0.28, 0.20, 0.14, 1.0), "Leak fabricated dirt to slash Momentum by 55% (18 CMP · +4.0 Susp). Neutralized at 0%.")
		b_disc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_disc.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": did, "action": "discredit"})
		)
		acts.add_child(b_disc)

		var b_coop := _make_btn("CO-OPT (20C)", Color(0.16, 0.28, 0.22, 1.0), "Quietly pacify and neutralize this Agitator/Whistleblower with covert perks (20 CMP · -2.0 Rations · +2.5 Susp).")
		b_coop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_coop.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": did, "action": "coopt"})
		)
		acts.add_child(b_coop)

		var b_rev := _make_btn("REVOKE", Color(0.42, 0.14, 0.16, 1.0), "Hard Override: revoke Silo badge to suppress Momentum rapidly at higher Suspicion cost (12 CMP · +7.5 Susp).")
		b_rev.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_TOGGLE_BADGE, {"dweller_id": did})
		)
		acts.add_child(b_rev)


func _rebuild_informants(infs: Dictionary) -> void:
	for c in _inf_box.get_children():
		c.queue_free()

	if infs.is_empty():
		var empty := Label.new()
		empty.text = "No covert assets active. Recruit citizens across Crown, Mids, or Deep to whisper counter-rumors and tail rival Department Heads."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 10)
		empty.add_theme_color_override("font_color", Color(0.64, 0.72, 0.76, 1.0))
		_inf_box.add_child(empty)
		return

	for k in infs.keys():
		var did := int(k)
		var inf: Dictionary = infs[k]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _panel_style(Color(0.065, 0.105, 0.125, 0.96), Color(0.24, 0.72, 0.80, 0.85)))
		_inf_box.add_child(card)
		var m := _margin(7, 5)
		card.add_child(m)

		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 5)
		m.add_child(v)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		v.add_child(top)

		var p := TextureRect.new()
		p.custom_minimum_size = Vector2(44.0, 44.0)
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p.texture = _load_tex(str(inf.get("portrait", "")))
		top.add_child(p)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 2)
		top.add_child(tv)

		var hrow := HBoxContainer.new()
		tv.add_child(hrow)
		var nm := Label.new()
		nm.text = "%s · %s" % [str(inf["name"]).to_upper(), str(inf["stratum"])]
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 10)
		nm.add_theme_color_override("font_color", Color(0.36, 0.92, 0.98, 1.0))
		hrow.add_child(nm)

		var loc := _make_btn("GO", Color(0.14, 0.21, 0.25, 1.0), "Fly camera directly to this Informant on the cutaway.")
		loc.pressed.connect(func() -> void: focus_dweller_requested.emit(did))
		hrow.add_child(loc)

		var status_txt := "WATCHING DECK (-0.35 Susp/Cyc)"
		if str(inf["order"]) == ShadowNetwork.ORDER_WATCH_HEAD:
			status_txt = "TAILING %s HEAD (-40%% Rig Cost)" % str(inf["watched_dept"]).to_upper()
		var sub := Label.new()
		sub.text = "%s · %s" % [str(inf["department"]).to_upper(), status_txt]
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 10)
		sub.add_theme_color_override("font_color", Color(0.74, 0.84, 0.88, 1.0))
		tv.add_child(sub)

		var acts := HBoxContainer.new()
		acts.add_theme_constant_override("separation", 4)
		v.add_child(acts)

		var b_rum := _make_btn(
			"WHISPER (10C)",
			Color(0.14, 0.28, 0.28, 1.0),
			"Seed calming counter-rumors across %s (-4.8 Civil Unrest · -4.5 stratum grievance · 10 CMP · +1.5 Susp · 1.0 Cycle cooldown)." % str(inf["stratum"])
		)
		b_rum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_rum.disabled = float(inf.get("cooldown_cycles", 0.0)) > 0.0
		b_rum.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": did, "order": ShadowNetwork.ORDER_COUNTER_RUMOR})
		)
		acts.add_child(b_rum)

		var target_dept := str(inf["department"])
		if target_dept == "it":
			target_dept = "security"
		var b_tail := _make_btn(
			"TAIL %s" % target_dept.left(3).to_upper(),
			Color(0.20, 0.24, 0.32, 1.0),
			"Assign informant to watch the %s Head (12 CMP · +2.0 Susp).\nCuts Aptitude Ledger rigging cost & Suspicion for %s by 40%% in HEADS [H]!" % [target_dept.to_upper(), target_dept.to_upper()]
		)
		b_tail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_tail.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": did, "order": ShadowNetwork.ORDER_WATCH_HEAD, "target_dept": target_dept})
		)
		acts.add_child(b_tail)

		var b_cut := _make_btn("CUT", Color(0.32, 0.15, 0.16, 1.0), "Sever covert communications and dismiss this Informant cleanly.")
		b_cut.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_DISMISS_INFORMANT, {"dweller_id": did})
		)
		acts.add_child(b_cut)


func _load_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _portrait_cache.has(path):
		return _portrait_cache[path]
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		_portrait_cache[path] = tex
		return tex
	return null


func _margin(h: int, v: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", h)
	m.add_theme_constant_override("margin_right", h)
	m.add_theme_constant_override("margin_top", v)
	m.add_theme_constant_override("margin_bottom", v)
	return m


func _make_btn(text_label: String, bg_col: Color, tip: String = "") -> Button:
	var btn := Button.new()
	btn.text = text_label
	btn.focus_mode = Control.FOCUS_NONE
	if not tip.is_empty():
		btn.tooltip_text = tip
	btn.add_theme_font_size_override("font_size", 10)
	btn.add_theme_color_override("font_color", Color(0.92, 0.95, 0.96, 1.0))
	var sb := _panel_style(bg_col, bg_col.lightened(0.26))
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", _panel_style(bg_col.lightened(0.14), Color(0.91, 0.64, 0.29, 0.9)))
	return btn


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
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
