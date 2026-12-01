class_name NetworkTabView
extends VBoxContainer
## Modular UI tab for Sprint 2 Covert Shadow Faction (Informant Network)
## and Emergent Flashpoint Characters (Agitators & Whistleblowers).

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_dweller_requested(dweller_id: int)

var _flash_title_lbl: Label
var _flash_box: VBoxContainer
var _inf_title_lbl: Label
var _inf_box: VBoxContainer

var _last_sig: String = ""
var _portrait_cache: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_build_ui()


func _build_ui() -> void:
	var intro_card := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_INSET)
	add_child(intro_card)
	var intro_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	intro_rt.text = "[color=%s]Track emergent Agitators/Whistleblowers and direct your covert Informant network.[/color]" % SiloUITheme.HEX_PROSE
	intro_card.add_child(intro_rt)

	_flash_title_lbl = _add_framed_hdr(self, "⚠", "EMERGENT AGITATORS & WHISTLEBLOWERS (0 / 5)", SiloUITheme.COL_CRIT)
	_flash_box = VBoxContainer.new()
	_flash_box.add_theme_constant_override("separation", 6)
	add_child(_flash_box)

	add_child(HSeparator.new())

	_inf_title_lbl = _add_framed_hdr(self, "◈", "COVERT INFORMANT NETWORK (0 / 8)", SiloUITheme.COL_INTEL)
	var tip_rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
	tip_rt.text = "[color=%s]Click any citizen on the cutaway -> INSPECT to recruit via Ration Perk, Favor, or Leverage.[/color]" % SiloUITheme.HEX_MUTED
	add_child(tip_rt)

	_inf_box = VBoxContainer.new()
	_inf_box.add_theme_constant_override("separation", 6)
	add_child(_inf_box)


func refresh(ws: WorldState) -> void:
	if ws == null:
		return
	var sig := _compute_sig(ws)
	if sig == _last_sig:
		return
	_last_sig = sig

	_flash_title_lbl.text = "EMERGENT AGITATORS & WHISTLEBLOWERS (%d / 5)" % ws.network.agitators.size()
	_inf_title_lbl.text = "COVERT INFORMANT NETWORK (%d / 8)" % ws.network.informants.size()

	_rebuild_flashpoints(ws)
	_rebuild_informants(ws)


func _compute_sig(ws: WorldState) -> String:
	var parts: PackedStringArray = PackedStringArray(["sc%d" % int(round(ws.vault.smoke_cover_cycles * 10.0))])
	for k in ws.network.agitators.keys():
		var did := int(k)
		var ag: Dictionary = ws.network.agitators[k]
		var rev := 1 if (did >= 0 and did < ws.dwellers.count and (ws.dwellers.badge_flags[did] & DwellerStore.BADGE_REVOKED) != 0) else 0
		parts.append("a%d:%d:%d:%s:%s" % [
			did, int(round(float(ag["momentum"]))), rev, str(ag.get("current_room", "")), str(ag.get("status", ""))
		])
	for k in ws.network.informants.keys():
		var did := int(k)
		var inf: Dictionary = ws.network.informants[k]
		var cur_idx := ws.dwellers.current_room_idx[did] if (did >= 0 and did < ws.dwellers.count) else -1
		var tgt_idx := ws.dwellers.target_room_idx[did] if (did >= 0 and did < ws.dwellers.count) else -1
		var trust_i := int(round(ws.dwellers.trust_in_it[did])) if (did >= 0 and did < ws.dwellers.count) else 0
		var cur_rid := ws.dwellers.room_ids[cur_idx] if (cur_idx >= 0 and cur_idx < ws.dwellers.room_ids.size()) else ""
		var cctv_on := 1 if bool(ws.get_room(cur_rid).get("cctv_online", true)) else 0
		parts.append("i%d:%s:%s:%d:%d:%d:%d:%d:%d:%d:%d:%d" % [
			did, str(inf["order"]), str(inf["watched_dept"]),
			1 if float(inf["cooldown_cycles"]) > 0.0 else 0,
			cur_idx, tgt_idx, trust_i, cctv_on,
			1 if bool(inf.get("owed_favor", false)) else 0,
			1 if bool(inf.get("mole_checked", false)) else 0,
			1 if bool(inf.get("mole_exposed", false)) else 0,
			int(ws.habitat.it_compute >= 8.0),
		])
	return "|".join(parts)


func _rebuild_flashpoints(ws: WorldState) -> void:
	for c in _flash_box.get_children():
		_flash_box.remove_child(c)
		c.queue_free()

	var ags := ws.network.agitators
	if ags.is_empty():
		var empty_card := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_INSET)
		_flash_box.add_child(empty_card)
		var empty_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
		empty_rt.text = "[color=%s]No active flashpoints. Severe tier grievance (>=68%%) or high IT Suspicion (>=42%%) organically spawns named Agitators & Whistleblowers.[/color]" % SiloUITheme.HEX_MUTED
		empty_card.add_child(empty_rt)
		return

	for k in ags.keys():
		var did := int(k)
		var ag: Dictionary = ags[k]
		var is_wb := str(ag["kind"]) == "whistleblower"
		var revoked := did >= 0 and did < ws.dwellers.count and (ws.dwellers.badge_flags[did] & DwellerStore.BADGE_REVOKED) != 0
		var coopted := str(ag.get("status", "")) == "coopted"
		var accent := SiloUITheme.COL_OK if coopted else (SiloUITheme.COL_WARN if (is_wb or revoked) else SiloUITheme.COL_CRIT)
		var bg := SiloUITheme.COL_CRIT_BG if (not is_wb and not revoked and not coopted) else SiloUITheme.COL_BG_CARD

		var card := SiloUITheme.make_card(accent, bg)
		_flash_box.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)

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
		tv.add_theme_constant_override("separation", 3)
		top.add_child(tv)

		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 6)
		tv.add_child(hrow)
		var nm_rt := SiloUITheme.make_rich(SiloUITheme.FS_CARD)
		nm_rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var kind_txt := "WHISTLEBLOWER" if is_wb else "AGITATOR"
		var kind_hex := SiloUITheme.HEX_WARN if is_wb else SiloUITheme.HEX_CRIT
		nm_rt.text = "[b][color=%s]%s[/color][/b] %s" % [SiloUITheme.HEX_PROSE, str(ag["name"]).to_upper(), SiloUITheme.bb_badge(kind_txt, kind_hex)]
		hrow.add_child(nm_rt)

		var loc := SiloUITheme.make_btn("GO", SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Fly camera directly to this flashpoint citizen on the cutaway.")
		loc.pressed.connect(func() -> void: focus_dweller_requested.emit(did))
		hrow.add_child(loc)

		var mom := float(ag["momentum"])
		var st_badge := SiloUITheme.bb_badge("CO-OPTED", SiloUITheme.HEX_OK) if coopted else (SiloUITheme.bb_badge("SUPPRESSED", SiloUITheme.HEX_WARN) if revoked else SiloUITheme.bb_badge("ACTIVE", SiloUITheme.HEX_CRIT))
		var cur_rid := str(ag.get("current_room", ""))
		var rname := str(ws.get_room(cur_rid).get("name", cur_rid)) if not cur_rid.is_empty() else "Unknown"
		var meta_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
		meta_rt.text = "%s  %s  %s\n%s\n[color=%s]%s[/color]" % [
			st_badge,
			SiloUITheme.bb_kv("MOMENTUM", "%d%%" % int(round(mom)), SiloUITheme.metric_hex(mom, false)),
			SiloUITheme.bb_kv("STRATUM", str(ag["stratum"]), SiloUITheme.HEX_PROSE),
			SiloUITheme.bb_kv("ROOM", rname, SiloUITheme.HEX_PROSE),
			SiloUITheme.HEX_MUTED if revoked else SiloUITheme.HEX_PROSE, str(ag["agenda"]),
		]
		tv.add_child(meta_rt)

		var acts := HBoxContainer.new()
		acts.add_theme_constant_override("separation", 6)
		v.add_child(acts)

		var b_disc := SiloUITheme.make_btn("DISCREDIT (18C)", SiloUITheme.COL_AMBER_HDR, 28.0, SiloUITheme.FS_META, "Leak fabricated dirt to slash Momentum by 55% (18 CMP · +4.0 Susp). Neutralized at 0%.")
		b_disc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_disc.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": did, "action": "discredit"})
		)
		acts.add_child(b_disc)

		var b_coop := SiloUITheme.make_btn("CO-OPT (20C)", SiloUITheme.COL_OK, 28.0, SiloUITheme.FS_META, "Quietly pacify and neutralize this Agitator/Whistleblower with covert perks (20 CMP · -2.0 Rations · +2.5 Susp).")
		b_coop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_coop.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": did, "action": "coopt"})
		)
		acts.add_child(b_coop)

		var b_rev := SiloUITheme.make_btn(
			"RESTORE (12C)" if revoked else "REVOKE",
			SiloUITheme.COL_INTEL if revoked else SiloUITheme.COL_CRIT, 28.0, SiloUITheme.FS_META,
			"Reinstate this citizen's Silo badge clearance (12 CMP)." if revoked else "Hard Override: revoke Silo badge to suppress Momentum rapidly at higher Suspicion cost (12 CMP · +7.5 Susp)."
		)
		b_rev.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_TOGGLE_BADGE, {"dweller_id": did})
		)
		acts.add_child(b_rev)


func _rebuild_informants(ws: WorldState) -> void:
	for c in _inf_box.get_children():
		_inf_box.remove_child(c)
		c.queue_free()

	var infs := ws.network.informants
	if infs.is_empty():
		var empty_card := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_INSET)
		_inf_box.add_child(empty_card)
		var empty_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
		empty_rt.text = "[color=%s]No covert assets active. Recruit citizens across Crown, Mids, or Deep to whisper counter-rumors and tail rival Department Heads.[/color]" % SiloUITheme.HEX_MUTED
		empty_card.add_child(empty_rt)
		return

	var smoke := ws.vault.smoke_cover_cycles
	for k in infs.keys():
		var did := int(k)
		var inf: Dictionary = infs[k]
		var card := SiloUITheme.make_card(SiloUITheme.COL_INTEL, SiloUITheme.COL_BG_CARD)
		_inf_box.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)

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
		tv.add_theme_constant_override("separation", 3)
		top.add_child(tv)

		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 6)
		tv.add_child(hrow)
		var nm_rt := SiloUITheme.make_rich(SiloUITheme.FS_CARD)
		nm_rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_rt.text = "[b][color=%s]%s[/color][/b] [color=%s]· %s (%s)[/color]" % [
			SiloUITheme.HEX_INTEL, str(inf["name"]).to_upper(),
			SiloUITheme.HEX_PROSE, str(inf["stratum"]), str(inf["department"]).to_upper(),
		]
		hrow.add_child(nm_rt)

		var loc := SiloUITheme.make_btn("GO", SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META, "Fly camera directly to this Informant on the cutaway.")
		loc.pressed.connect(func() -> void: focus_dweller_requested.emit(did))
		hrow.add_child(loc)

		var valid_d := did >= 0 and did < ws.dwellers.count
		var cur_idx := ws.dwellers.current_room_idx[did] if valid_d else -1
		var in_transit := valid_d and (cur_idx != ws.dwellers.target_room_idx[did])
		var cur_rid := ws.dwellers.room_ids[cur_idx] if (cur_idx >= 0 and cur_idx < ws.dwellers.room_ids.size()) else str(inf.get("work_room", ""))
		var rname := str(ws.get_room(cur_rid).get("name", cur_rid)) if not cur_rid.is_empty() else "Unknown"
		var cctv_on := bool(ws.get_room(cur_rid).get("cctv_online", true)) if not cur_rid.is_empty() else true
		var trust := float(ws.dwellers.trust_in_it[did]) if valid_d else 65.0
		var is_tail := str(inf["order"]) == ShadowNetwork.ORDER_WATCH_HEAD
		var owed := bool(inf.get("owed_favor", false))
		var m_chk := bool(inf.get("mole_checked", false))
		var m_exp := bool(inf.get("mole_exposed", false))
		var order_txt := "TAILING %s (-40%% Rig)" % str(inf["watched_dept"]).to_upper() if is_tail else "WATCHING DECK (-0.35 Susp/Cyc)"
		var s6_tags := ""
		if owed:
			s6_tags += "  %s" % SiloUITheme.bb_badge("FAVOR OWED", SiloUITheme.HEX_WARN)
		if m_exp:
			s6_tags += "  %s" % SiloUITheme.bb_badge("MOLE EXPOSED!", SiloUITheme.HEX_CRIT)
		elif m_chk:
			s6_tags += "  %s" % SiloUITheme.bb_badge("AUDIT CLEAN", SiloUITheme.HEX_OK)

		var sub_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
		sub_rt.text = "%s  %s\n%s  %s\n%s%s" % [
			SiloUITheme.bb_kv("ROOM", rname + (" (TRANSIT)" if in_transit else ""), SiloUITheme.HEX_PROSE),
			SiloUITheme.bb_kv("EYES", "CCTV COVERED" if cctv_on else "HUMAN EYES (BLIND SPOT)", SiloUITheme.HEX_OK if cctv_on else SiloUITheme.HEX_INTEL),
			SiloUITheme.bb_kv("TRUST", "%d%%" % int(round(trust)), SiloUITheme.metric_hex(trust, true)),
			SiloUITheme.bb_kv("SMOKE COVER", "%.1f cyc (2x Decay)" % smoke if smoke > 0.0 else "INACTIVE", SiloUITheme.HEX_INTEL if smoke > 0.0 else SiloUITheme.HEX_MUTED),
			SiloUITheme.bb_kv("ORDER", order_txt, SiloUITheme.HEX_INTEL if is_tail else SiloUITheme.HEX_OK),
			s6_tags,
		]
		tv.add_child(sub_rt)

		var acts := HBoxContainer.new()
		acts.add_theme_constant_override("separation", 6)
		v.add_child(acts)

		var b_rum := SiloUITheme.make_btn(
			"WHISPER (10C)", SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META,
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
		var dept_codes := {
			"deep_labor": "DEEP",
			"engineering": "ENG",
			"security": "SEC",
			"council": "CNCL",
			"medical": "MED",
		}
		var d_code := str(dept_codes.get(target_dept, target_dept.left(4).to_upper()))
		var b_tail := SiloUITheme.make_btn(
			"TAIL %s" % d_code, SiloUITheme.COL_AMBER_HDR, 28.0, SiloUITheme.FS_META,
			"Assign informant to watch the %s Head (12 CMP · +2.0 Susp).\nCuts Aptitude Ledger rigging cost & Suspicion for %s by 40%% in HEADS [H]!" % [target_dept.to_upper(), target_dept.to_upper()]
		)
		b_tail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_tail.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": did, "order": ShadowNetwork.ORDER_WATCH_HEAD, "target_dept": target_dept})
		)
		acts.add_child(b_tail)

		var b_cut := SiloUITheme.make_btn("CUT", SiloUITheme.COL_CRIT, 28.0, SiloUITheme.FS_META, "Sever covert communications and dismiss this Informant cleanly.")
		b_cut.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_DISMISS_INFORMANT, {"dweller_id": did})
		)
		acts.add_child(b_cut)

		var ci_row := HBoxContainer.new()
		ci_row.add_theme_constant_override("separation", 5)
		v.add_child(ci_row)
		var b_aud := SiloUITheme.make_btn("AUDIT (8 Compute)", SiloUITheme.COL_INTEL, 26.0, SiloUITheme.FS_META, "Cross-check Security badge pings to verify whether this Informant is a double-agent mole.", "suspicion")
		b_aud.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_aud.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_AUDIT_INFORMANT, {"dweller_id": did}))
		ci_row.add_child(b_aud)
		if owed:
			var b_fav := SiloUITheme.make_btn("PAY FAVOR (8 Comp · 2 Rat)", SiloUITheme.COL_WARN, 26.0, SiloUITheme.FS_META, "Settle owed favor (+18 Trust, -60% Mole flip risk).", "rations")
			b_fav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_fav.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_FULFILL_INFORMANT_FAVOR, {"dweller_id": did}))
			ci_row.add_child(b_fav)
		if m_exp:
			var b_stg := SiloUITheme.make_btn("STING MOLE (14 Compute)", SiloUITheme.COL_CRIT_BORDER, 26.0, SiloUITheme.FS_META, "Feed false dossier through exposed mole (-7.5 Global Suspicion, -12 Security Suspicion).", "informant")
			b_stg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_stg.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_STING_MOLE, {"dweller_id": did}))
			ci_row.add_child(b_stg)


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


func _add_framed_hdr(parent: Control, icon: String, title: String, accent: Color) -> Label:
	var panel := PanelContainer.new()
	var sb := SiloUITheme.panel_style(SiloUITheme.COL_BG_INSET, Color(accent, 0.72), 1, 3, 8, 5)
	sb.border_width_left = 3
	panel.add_theme_stylebox_override("panel", sb)
	parent.add_child(panel)
	var row := SiloUITheme.make_section_header(icon, title, accent)
	panel.add_child(row)
	return row.get_child(1) as Label
