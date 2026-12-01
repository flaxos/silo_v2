class_name HeadsTabView
extends VBoxContainer
## HEADS [H] Department Heads & Rival Shadows Tab.
## Uses SiloUITheme >= 12px typography, semantic Loyalty/Suspicion/Ideology colors, and Rig Ledger controls.

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_room_requested(room_id: String)

var _cards_box: VBoxContainer
var _last_heads_sig: String = ""
var _portrait_cache: Dictionary = {}


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_build_ui()


func _build_ui() -> void:
	add_child(SiloUITheme.make_section_header("♛", "Department Heads & Rival Shadows", SiloUITheme.COL_AMBER_HDR))
	var intro := Label.new()
	intro.text = "Track Head Loyalty & Suspicion, and rig Aptitude Ledgers to flip who inherits each department."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_override("font", SiloUITheme.sans_regular())
	intro.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	intro.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	add_child(intro)

	_cards_box = VBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 8)
	add_child(_cards_box)


func refresh(ws: WorldState) -> void:
	if ws == null:
		return
	var rig_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_RIGGING)
	var coal := ws.dynasty.active_coalition
	var coal_sig := "none" if coal.is_empty() else "%s_%d_%d" % [str(coal.get("id", "")), int(floor(float(coal.get("elapsed", 0.0)) * 10.0)), int(ws.habitat.it_compute >= 14.0)]
	var parts: PackedStringArray = PackedStringArray([coal_sig])
	for hid in ws.heads.head_order:
		var h: Dictionary = ws.heads.get_head(hid)
		var cands: Array = h.get("shadow_candidates", [])
		var s0 := int(round(float(cands[0]["aptitude_score"]))) if cands.size() > 0 else 0
		var s1 := int(round(float(cands[1]["aptitude_score"]))) if cands.size() > 1 else 0
		parts.append("%s:%s:%d:%d:%d:%s:%d:%d:%d:%s:%s" % [
			hid, str(h["name"]), int(h["age"]),
			int(round(float(h["loyalty"]))), int(round(float(h["suspicion"]))),
			str(h.get("directive", "")), int(h.get("shadow_dweller_id", -1)),
			s0, s1, str(ws.network.has_informant_watching_dept(hid)), str(rig_ok),
		])
	var sig := "|".join(parts)
	if sig == _last_heads_sig:
		return
	_last_heads_sig = sig

	for c in _cards_box.get_children():
		_cards_box.remove_child(c)
		c.queue_free()
	if not coal.is_empty():
		_add_coalition_card(ws, coal)
	for hid in ws.heads.head_order:
		_add_head_card(ws, hid, rig_ok)


func _add_coalition_card(ws: WorldState, coal: Dictionary) -> void:
	var ccfg: Dictionary = ws.dynasty._cfg.get("coalitions", {})
	var rem := maxf(0.0, float(coal.get("deadline", 2.2)) - float(coal.get("elapsed", 0.0)))
	var card := SiloUITheme.make_card(SiloUITheme.COL_CRIT_BORDER, SiloUITheme.COL_CRIT_BG)
	_cards_box.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	v.add_child(SiloUITheme.make_section_header("⚑", "COALITION: %s" % str(coal.get("label", "BLOC")), SiloUITheme.COL_CRIT_BORDER))
	var rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
	rt.text = "%s · [b][color=%s]%.1f Cycles[/color][/b]\n[color=%s]%s[/color]" % [
		SiloUITheme.bb_badge(" / ".join(PackedStringArray(coal.get("depts", []))).to_upper(), SiloUITheme.HEX_WARN),
		SiloUITheme.HEX_CRIT, rem, SiloUITheme.HEX_PROSE, str(coal.get("demand", "")),
	]
	v.add_child(rt)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	v.add_child(row)
	var bc := float(ccfg.get("broker_compute", 14.0))
	var sc := float(ccfg.get("splinter_compute", 18.0))
	for spec in [
		[DynastyPolitics.COAL_BROKER, "BROKER (%d Comp · %d Rat)" % [int(bc), int(ccfg.get("broker_rations", 3.0))], SiloUITheme.COL_OK, ws.habitat.it_compute < bc or ws.habitat.rations_pct < 8.0, "Settle bloc demands (+14 Loyalty to both Heads)."],
		[DynastyPolitics.COAL_SPLINTER, "SPLINTER (%d Compute)" % int(sc), SiloUITheme.COL_WARN, ws.habitat.it_compute < sc, "Leak divisive wedge (+5.5 Suspicion, breaks bloc)."],
		[DynastyPolitics.COAL_CONCEDE, "CONCEDE (Free)", SiloUITheme.COL_BORDER_STEEL, false, "Yield concessions (+8.5 Suspicion, +6 Unrest)."],
	]:
		var act: String = spec[0]
		var b := SiloUITheme.make_btn(str(spec[1]), spec[2], 28.0, SiloUITheme.FS_META, str(spec[4]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = bool(spec[3])
		b.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RESOLVE_COALITION, {"action": act}))
		row.add_child(b)


func _add_head_card(ws: WorldState, hid: String, rig_ok: bool) -> void:
	var h: Dictionary = ws.heads.get_head(hid)
	var watched := ws.network.has_informant_watching_dept(hid)
	var loy := float(h["loyalty"])
	var susp := float(h["suspicion"])
	var border := SiloUITheme.COL_INTEL if watched else (
		SiloUITheme.COL_CRIT_BORDER if (susp >= 65.0 or loy < 35.0) else SiloUITheme.COL_BORDER_STEEL
	)
	var card := SiloUITheme.make_card(border, SiloUITheme.COL_BG_CARD)
	_cards_box.add_child(card)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	card.add_child(outer)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	outer.add_child(hbox)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(56.0, 56.0)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = _load_tex(str(h.get("portrait", "")))
	hbox.add_child(portrait)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 3)
	hbox.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	vbox.add_child(top_row)

	var n_lbl := Label.new()
	n_lbl.text = "%s (%d) · %s" % [str(h["name"]), int(h["age"]), str(h["title"]).to_upper()]
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	n_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_CARD)
	n_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	top_row.add_child(n_lbl)

	if watched:
		top_row.add_child(SiloUITheme.make_pill("INF TAIL -40%", SiloUITheme.COL_INTEL, SiloUITheme.COL_BG_INSET, SiloUITheme.COL_INTEL, SiloUITheme.FS_META))

	var office_rid := str(h.get("office_room", ""))
	var loc_btn := SiloUITheme.make_btn("GO", SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META, "Fly camera directly to this Department Head's office.")
	loc_btn.pressed.connect(func() -> void: focus_room_requested.emit(office_rid))
	top_row.add_child(loc_btn)

	var stat_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	stat_rt.text = "%s  ·  %s  ·  %s" % [
		SiloUITheme.bb_kv("LOYALTY", "%d%%" % int(round(loy)), SiloUITheme.metric_hex(loy, true)),
		SiloUITheme.bb_kv("SUSPICION", "%d%%" % int(round(susp)), SiloUITheme.metric_hex(susp, false)),
		SiloUITheme.bb_kv("RETIRES", "Age %d" % int(h.get("retirement_age", 65)), SiloUITheme.HEX_PROSE),
	]
	vbox.add_child(stat_rt)

	var dir_lbl := Label.new()
	dir_lbl.text = str(h.get("directive", ""))
	dir_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dir_lbl.add_theme_font_override("font", SiloUITheme.sans_regular())
	dir_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	dir_lbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	vbox.add_child(dir_lbl)

	outer.add_child(HSeparator.new())

	var cost_txt := "9.6 Compute [INFORMANT -40%]" if watched else "16 Compute · +4.5 Suspicion"
	var sh_hdr := Label.new()
	sh_hdr.text = "SHADOW SHORTLIST · RIG LEDGER (%s)" % cost_txt
	sh_hdr.add_theme_font_override("font", SiloUITheme.sans_bold())
	sh_hdr.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	sh_hdr.add_theme_color_override("font_color", SiloUITheme.COL_INTEL if watched else SiloUITheme.COL_AMBER_HDR)
	outer.add_child(sh_hdr)

	var cands: Array = h.get("shadow_candidates", [])
	var active_sid := int(h.get("shadow_dweller_id", -1))
	for idx in range(cands.size()):
		var c: Dictionary = cands[idx]
		var is_lead := int(c["dweller_id"]) == active_sid
		var arch := str(c.get("archetype", "")).to_upper()
		var is_pliant := arch == "PLIANT"
		var arch_hex := SiloUITheme.HEX_OK if is_pliant else SiloUITheme.HEX_CRIT
		var aff := float(c.get("it_affinity", 50.0))

		var crow := HBoxContainer.new()
		crow.add_theme_constant_override("separation", 5)
		outer.add_child(crow)

		var clbl := SiloUITheme.make_rich(SiloUITheme.FS_META)
		clbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var star_bb := "[b][color=%s]★ [/color][/b]" % SiloUITheme.HEX_OK if is_lead else "[color=%s]· [/color]" % SiloUITheme.HEX_MUTED
		clbl.text = "%s[b][color=%s]%s[/color][/b] %s · APT:[b]%d[/b] · AFF:[b][color=%s]%d[/color][/b]" % [
			star_bb,
			SiloUITheme.HEX_OK if is_lead else SiloUITheme.HEX_PROSE,
			str(c["name"]),
			SiloUITheme.bb_badge(arch, arch_hex),
			int(round(float(c["aptitude_score"]))),
			SiloUITheme.metric_hex(aff, true),
			int(round(aff)),
		]
		crow.add_child(clbl)

		var c_idx := idx
		var cost_note := "9.6 CMP · +2.7 Susp (Informant 40% discount active!)" if watched else "16 CMP · +4.5 Susp (Tip: Tail this Head with an Informant in NET for -40% cost)"
		var b_up := SiloUITheme.make_btn(
			"+BOOST" if rig_ok else "+LOCK",
			SiloUITheme.COL_OK, 28.0, SiloUITheme.FS_META,
			("Doctor Silo aptitude exams (+24 APT) to push %s toward the ★ leading Shadow slot.\nCost: %s" % [str(c["name"]), cost_note]) if rig_ok else "LOCKED: Decrypt Layer 2 'Aptitude Ledger Rigging' inside VAULT [V]."
		)
		b_up.disabled = not rig_ok
		b_up.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RIG_RIVAL_APTITUDE, {"department": hid, "candidate_idx": c_idx, "boost": true}))
		crow.add_child(b_up)

		var b_dn := SiloUITheme.make_btn(
			"-SINK" if rig_ok else "-LOCK",
			SiloUITheme.COL_CRIT_BORDER, 28.0, SiloUITheme.FS_META,
			("Sabotage Silo aptitude exams (-24 APT) to drop %s out of the ★ leading Shadow slot.\nCost: %s" % [str(c["name"]), cost_note]) if rig_ok else "LOCKED: Decrypt Layer 2 'Aptitude Ledger Rigging' inside VAULT [V]."
		)
		b_dn.disabled = not rig_ok
		b_dn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RIG_RIVAL_APTITUDE, {"department": hid, "candidate_idx": c_idx, "boost": false}))
		crow.add_child(b_dn)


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
