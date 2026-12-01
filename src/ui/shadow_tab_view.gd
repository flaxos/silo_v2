class_name ShadowTabView
extends VBoxContainer
## Modular UI tab for IT Director status, IT Shadow training/Vault access,
## real-population Shadow Candidate Browser, and Generational Succession Handover.

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_dweller_requested(dweller_id: int)

var _filter_mode: String = "balanced"
var _filter_buttons: Dictionary = {}
var _dir_portrait: TextureRect
var _dir_title: Label
var _dir_body: RichTextLabel

var _shadow_card: PanelContainer
var _shadow_body: VBoxContainer
var _candidates_box: VBoxContainer
var _log_box: VBoxContainer

var _last_dir_sig: String = ""
var _last_shadow_sig: String = ""
var _last_cand_sig: String = ""
var _last_log_sig: String = ""
var _portrait_cache: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_build_ui()


func _build_ui() -> void:
	var intro_card := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_INSET)
	add_child(intro_card)
	var intro_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	intro_rt.text = "[color=%s]Recruit & train your IT apprentice to inherit IT Core when you retire or get purged.[/color]" % SiloUITheme.HEX_PROSE
	intro_card.add_child(intro_rt)

	# 1. Active IT Director Header Card
	_add_framed_hdr(self, "◆", "ACTIVE IT DIRECTOR", SiloUITheme.COL_OK)
	var dir_card := SiloUITheme.make_card(SiloUITheme.COL_OK, SiloUITheme.COL_BG_CARD)
	add_child(dir_card)
	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 8)
	dir_card.add_child(dh)

	_dir_portrait = TextureRect.new()
	_dir_portrait.custom_minimum_size = Vector2(52.0, 52.0)
	_dir_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dir_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dh.add_child(_dir_portrait)

	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 3)
	dh.add_child(dv)
	_dir_title = Label.new()
	_dir_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dir_title.add_theme_font_override("font", SiloUITheme.sans_bold())
	_dir_title.add_theme_font_size_override("font_size", SiloUITheme.FS_CARD)
	_dir_title.add_theme_color_override("font_color", SiloUITheme.COL_OK)
	dv.add_child(_dir_title)
	_dir_body = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	dv.add_child(_dir_body)

	# 2. Active IT Shadow Card
	_add_framed_hdr(self, "◈", "DESIGNATED IT SHADOW", SiloUITheme.COL_INTEL)
	_shadow_card = SiloUITheme.make_card(SiloUITheme.COL_INTEL, SiloUITheme.COL_BG_CARD)
	add_child(_shadow_card)
	_shadow_body = VBoxContainer.new()
	_shadow_body.add_theme_constant_override("separation", 6)
	_shadow_card.add_child(_shadow_body)

	# 3. Real-Population Shadow Candidate Browser
	_add_framed_hdr(self, "◉", "IT SHADOW CANDIDATE BROWSER (800+)", SiloUITheme.COL_AMBER_HDR)

	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 6)
	add_child(frow)
	for pair in [
		["balanced", "ALL", "Rank all 800+ eligible citizens by overall balanced IT Shadow aptitude."],
		["tech", "TECH", "Prioritize highest Technical Skill (boosts starting Readiness)."],
		["discretion", "DISC", "Prioritize highest Discretion (larger Suspicion drop on Succession & Field Runs)."],
		["loyalty", "TRUST", "Prioritize highest Trust in IT & lower Ambition (safer Legacy Vault access)."],
	]:
		var fkey: String = pair[0]
		var fb := SiloUITheme.make_btn(pair[1], SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, pair[2])
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.pressed.connect(func() -> void:
			_filter_mode = fkey
			_last_cand_sig = ""
		)
		_filter_buttons[fkey] = fb
		frow.add_child(fb)

	_candidates_box = VBoxContainer.new()
	_candidates_box.add_theme_constant_override("separation", 6)
	add_child(_candidates_box)

	# 4. Generational Legacy Vault Handover Log
	_log_box = VBoxContainer.new()
	_log_box.add_theme_constant_override("separation", 6)
	add_child(_log_box)


func refresh(ws: WorldState) -> void:
	if ws == null:
		return
	var pd := ws.heads.player_director
	var susp := ws.habitat.it_suspicion
	var d_perk := str(pd.get("perk", ""))
	var d_sig := "%d_%d_%s_%d_%s" % [
		int(pd.get("generation", 1)),
		int(pd.get("age", 42)),
		str(pd.get("name", "")),
		int(round(susp)),
		d_perk,
	]
	if d_sig != _last_dir_sig:
		_last_dir_sig = d_sig
		_dir_portrait.texture = _load_tex(str(pd.get("portrait", "")))
		_dir_title.text = "GEN %d DIRECTOR: %s" % [int(pd.get("generation", 1)), str(pd.get("name", "Rowan Mercer")).to_upper()]
		var perk_line := "\n%s" % SiloUITheme.bb_kv("PERK", ws.dynasty.get_perk_label(d_perk), SiloUITheme.HEX_INTEL) if not d_perk.is_empty() else ""
		_dir_body.text = "%s   %s\n%s   %s%s" % [
			SiloUITheme.bb_kv("AGE", "%d / Ret %d" % [int(pd.get("age", 42)), int(pd.get("retirement_age", 62))], SiloUITheme.HEX_PROSE),
			SiloUITheme.bb_kv("IT SUSP", "%d%%" % int(round(susp)), SiloUITheme.metric_hex(susp, false)),
			SiloUITheme.bb_kv("TECH", "%d" % int(pd.get("tech_skill", 78)), SiloUITheme.HEX_INTEL),
			SiloUITheme.bb_kv("DISC", "%d" % int(pd.get("discretion", 74)), SiloUITheme.HEX_OK),
			perk_line,
		]

	for k in _filter_buttons.keys():
		(_filter_buttons[k] as Button).modulate = Color(0.55, 1.0, 0.78, 1.0) if k == _filter_mode else Color.WHITE

	var sh := ws.network.it_shadow
	var s_sig := "none"
	if not sh.is_empty():
		s_sig = "%d_%d_%d_%d_%s_%s_%s_%d_%d_%d" % [
			int(sh["dweller_id"]),
			int(sh["age"]),
			int(floor(float(sh["readiness"]))),
			int(floor(float(sh["trust"]))),
			str(sh["task"]),
			str(sh["vault_access"]),
			str(sh.get("perk", "")),
			int(floor(float(sh.get("betrayal_risk", 0.0)))),
			int(ws.habitat.it_compute >= 16.0),
			int(ws.network.can_voluntary_succession()),
		]
	if s_sig != _last_shadow_sig:
		_last_shadow_sig = s_sig
		_rebuild_shadow_card(ws, sh)

	var cand_sig := "%s_%d_%d_%d" % [_filter_mode, int(sh.get("dweller_id", -1)), ws.clock.total_cycles, ws.dwellers.count]
	if cand_sig != _last_cand_sig:
		_last_cand_sig = cand_sig
		_rebuild_candidates(ws)

	var log_parts := PackedStringArray([str(ws.network.vault_handover_log.size())])
	for rec in ws.network.vault_handover_log:
		log_parts.append("%s>%s@%s:%s:%s" % [str(rec.get("outgoing_gen", 1)), str(rec.get("outgoing_name", "")), str(rec.get("incoming_gen", 2)), str(rec.get("incoming_name", "")), str(rec.get("cycle", ""))])
	var log_sig := "|".join(log_parts)
	if log_sig != _last_log_sig:
		_last_log_sig = log_sig
		_rebuild_log(ws)


func _rebuild_shadow_card(ws: WorldState, sh: Dictionary) -> void:
	for c in _shadow_body.get_children():
		_shadow_body.remove_child(c)
		c.queue_free()

	if sh.is_empty():
		var empty_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
		empty_rt.text = "[b][color=%s]NO IT SHADOW DESIGNATED[/color][/b]\n[color=%s]Pick an apprentice below (14 CMP) to train inside IT Core and carry your Legacy Vault into the next generation.[/color]" % [
			SiloUITheme.HEX_WARN, SiloUITheme.HEX_PROSE
		]
		_shadow_body.add_child(empty_rt)
		return

	var sid := int(sh["dweller_id"])
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	_shadow_body.add_child(hdr)

	var p := TextureRect.new()
	p.custom_minimum_size = Vector2(54.0, 54.0)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.texture = _load_tex(str(sh.get("portrait", "")))
	hdr.add_child(p)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	hdr.add_child(info)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	info.add_child(top)

	var nm_rt := SiloUITheme.make_rich(SiloUITheme.FS_CARD)
	nm_rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm_rt.text = "[b][color=%s]IT SHADOW: %s[/color][/b]" % [SiloUITheme.HEX_OK, str(sh["name"]).to_upper()]
	top.add_child(nm_rt)

	var loc := SiloUITheme.make_btn("LOCATE", SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META, "Fly camera directly to your IT Shadow on the cutaway and track them.")
	loc.pressed.connect(func() -> void: focus_dweller_requested.emit(sid))
	top.add_child(loc)

	var ready := float(sh["readiness"])
	var trust := float(sh["trust"])
	var st_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	st_rt.text = "%s · %s · %s · %s\n%s   %s" % [
		SiloUITheme.bb_kv("AGE", str(int(sh["age"])), SiloUITheme.HEX_PROSE),
		SiloUITheme.bb_kv("TECH", str(int(sh["tech_skill"])), SiloUITheme.HEX_INTEL),
		SiloUITheme.bb_kv("DISC", str(int(sh["discretion"])), SiloUITheme.HEX_OK),
		SiloUITheme.bb_kv("AMB", str(int(sh["ambition"])), SiloUITheme.HEX_WARN),
		SiloUITheme.bb_kv("READINESS", "%d%%" % int(floor(ready)), SiloUITheme.metric_hex(ready, true)),
		SiloUITheme.bb_kv("TRUST", "%d%%" % int(floor(trust)), SiloUITheme.metric_hex(trust, true)),
	]
	info.add_child(st_rt)

	var vault_row := HBoxContainer.new()
	vault_row.add_theme_constant_override("separation", 6)
	info.add_child(vault_row)
	if bool(sh["vault_access"]):
		vault_row.add_child(SiloUITheme.make_pill("VAULT: GRANTED", SiloUITheme.COL_OK, Color(0.06, 0.16, 0.11, 0.95), SiloUITheme.COL_OK, SiloUITheme.FS_META))
	else:
		vault_row.add_child(SiloUITheme.make_pill("VAULT: SEALED", SiloUITheme.COL_CRIT, SiloUITheme.COL_CRIT_BG, SiloUITheme.COL_CRIT_BORDER, SiloUITheme.FS_META))
	var s_perk := str(sh.get("perk", ""))
	vault_row.add_child(SiloUITheme.make_pill("SPEC: %s" % ws.dynasty.get_perk_label(s_perk), SiloUITheme.COL_INTEL if not s_perk.is_empty() else SiloUITheme.COL_MUTED, SiloUITheme.COL_BG_INSET, SiloUITheme.COL_INTEL if not s_perk.is_empty() else SiloUITheme.COL_BORDER_STEEL, SiloUITheme.FS_META))

	var b_risk := float(sh.get("betrayal_risk", 0.0))
	if b_risk >= float(ws.dynasty._cfg.get("shadow_betrayal", {}).get("warn_threshold", 40.0)):
		var bcfg: Dictionary = ws.dynasty._cfg.get("shadow_betrayal", {})
		var risk_rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
		risk_rt.text = "[b][color=%s]⚠ DISLOYALTY / BETRAYAL RISK: %d%%[/color][/b] [color=%s](Low trust or ambitious neglect)[/color]" % [SiloUITheme.HEX_CRIT, int(round(b_risk)), SiloUITheme.HEX_MUTED]
		_shadow_body.add_child(risk_rt)
		var lrow := HBoxContainer.new()
		lrow.add_theme_constant_override("separation", 6)
		_shadow_body.add_child(lrow)
		var rc := int(round(float(bcfg.get("reassure_compute", 12.0))))
		var pc := int(round(float(bcfg.get("purge_compute", 8.0))))
		var b_reas := SiloUITheme.make_btn("REASSURE (%d Compute)" % rc, SiloUITheme.COL_OK, 28.0, SiloUITheme.FS_META, "Boost Shadow Trust (+18) & cut betrayal risk (-45%).", "shadow")
		b_reas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_reas.disabled = ws.habitat.it_compute < float(rc)
		b_reas.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_MANAGE_SHADOW_LOYALTY, {"action": DynastyPolitics.SHAD_REASSURE}))
		lrow.add_child(b_reas)
		var b_prg := SiloUITheme.make_btn("PURGE SHADOW (%d Compute)" % pc, SiloUITheme.COL_CRIT_BORDER, 28.0, SiloUITheme.FS_META, "Dismiss heir cleanly before defection (+4.5 Suspicion).")
		b_prg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_prg.disabled = ws.habitat.it_compute < float(pc)
		b_prg.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_MANAGE_SHADOW_LOYALTY, {"action": DynastyPolitics.SHAD_PURGE}))
		lrow.add_child(b_prg)

	# Shadowing Task Buttons
	var task_lbl := Label.new()
	task_lbl.text = "ACTIVE TRAINING ASSIGNMENT:"
	task_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	task_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	task_lbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	_shadow_body.add_child(task_lbl)

	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	_shadow_body.add_child(trow)
	var cur_task := str(sh.get("task", ShadowNetwork.TASK_IDLE))
	for pair in [
		[ShadowNetwork.TASK_IDLE, "IDLE", "Passive observation: +3.5 Readiness/Cycle, +1.0 Trust/Cycle, 0 Compute drain."],
		[ShadowNetwork.TASK_TELEMETRY, "TELEM", "Telemetry Drills: +12 Readiness/Cycle, +3.5 Trust/Cycle (drains 5 CMP/Cycle)."],
		[ShadowNetwork.TASK_VAULT, "VAULT", "Legacy Vault Study (requires Vault Access): fastest +16 Readiness & +8.5 Trust/Cycle (4 CMP/Cycle)."],
		[ShadowNetwork.TASK_FIELD, "FIELD", "Covert Field Runs: +10.5 Readiness/Cycle and actively lowers IT Suspicion (-1.4/Cycle scaled by Discretion; 6 CMP/Cycle)."],
	]:
		var tid: String = pair[0]
		var accent := SiloUITheme.COL_OK if tid == cur_task else SiloUITheme.COL_BORDER_STEEL
		var tb := SiloUITheme.make_btn(pair[1], accent, 28.0, SiloUITheme.FS_META, pair[2])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.disabled = (tid == ShadowNetwork.TASK_VAULT and not bool(sh["vault_access"]))
		if tid == cur_task:
			tb.modulate = Color(0.65, 1.0, 0.80, 1.0)
		tb.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_SET_SHADOW_TASK, {"task": tid})
		)
		trow.add_child(tb)

	if not bool(sh["vault_access"]):
		var vb := SiloUITheme.make_btn(
			"GRANT LEGACY VAULT ACCESS (16 CMP · +3.5 SUSP)",
			SiloUITheme.COL_INTEL, 30.0, SiloUITheme.FS_BODY,
			"Share the air-gapped Vault key with your Shadow (+14 Trust, +12 Readiness, unlocks VAULT training & Emergency Purge Handover)."
		)
		vb.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_GRANT_VAULT_ACCESS, {}))
		_shadow_body.add_child(vb)

	var can_succ := ws.network.can_voluntary_succession()
	var succ_txt := "STEP DOWN & PLAY AS SHADOW (-SUSP)" if can_succ else "HANDOVER LOCKED (NEED 50% READINESS)"
	var succ_tip := "Retire your current Director and assume command as your IT Shadow (Gen +1, inherits portrait & traits, resets IT Suspicion)." if can_succ else "Train your IT Shadow using TELEM, VAULT, or FIELD tasks until Readiness reaches 50% to unlock voluntary succession."
	var sb := SiloUITheme.make_btn(succ_txt, SiloUITheme.COL_AMBER_HDR if can_succ else SiloUITheme.COL_BORDER_STEEL, 30.0, SiloUITheme.FS_BODY, succ_tip)
	sb.disabled = not can_succ
	sb.pressed.connect(func() -> void:
		command_requested.emit(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "voluntary"})
	)
	_shadow_body.add_child(sb)


func _rebuild_candidates(ws: WorldState) -> void:
	for c in _candidates_box.get_children():
		_candidates_box.remove_child(c)
		c.queue_free()

	var cands := ws.dwellers.find_shadow_candidates(_filter_mode, 6)
	for cand in cands:
		var cid := int(cand["id"])
		var row := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_CARD)
		_candidates_box.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		row.add_child(hb)

		var cand_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
		cand_rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tr := float(cand["trust_in_it"])
		cand_rt.text = "[b][color=%s]%s[/color][/b] [color=%s](%d) · %s %s[/color]\n%s · %s · %s · %s" % [
			SiloUITheme.HEX_PROSE, str(cand["name"]),
			SiloUITheme.HEX_AMBER_HDR, int(cand["age"]), str(cand["stratum"]), str(cand["department"]).to_upper(),
			SiloUITheme.bb_kv("TECH", str(int(cand["tech_skill"])), SiloUITheme.HEX_INTEL),
			SiloUITheme.bb_kv("DISC", str(int(cand["discretion"])), SiloUITheme.HEX_OK),
			SiloUITheme.bb_kv("AMB", str(int(cand["ambition"])), SiloUITheme.HEX_WARN),
			SiloUITheme.bb_kv("TRUST", "%d%%" % int(round(tr)), SiloUITheme.metric_hex(tr, true)),
		]
		hb.add_child(cand_rt)

		var go_b := SiloUITheme.make_btn("GO", SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Fly camera directly to this citizen in the cutaway and inspect their dossier.")
		go_b.pressed.connect(func() -> void: focus_dweller_requested.emit(cid))
		hb.add_child(go_b)

		var pick_b := SiloUITheme.make_btn("PICK", SiloUITheme.COL_OK, 28.0, SiloUITheme.FS_META, "Designate %s as your IT Shadow (14 CMP).\nReassigns them to IT Core to train Readiness & inherit leadership." % str(cand["name"]))
		pick_b.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": cid})
		)
		hb.add_child(pick_b)


func _rebuild_log(ws: WorldState) -> void:
	for c in _log_box.get_children():
		_log_box.remove_child(c)
		c.queue_free()
	if ws.network.vault_handover_log.is_empty():
		return
	_add_framed_hdr(_log_box, "⚑", "LEGACY VAULT HANDOVER ARCHIVE", SiloUITheme.COL_OK)
	var card := SiloUITheme.make_card(SiloUITheme.COL_OK, SiloUITheme.COL_BG_INSET)
	_log_box.add_child(card)
	var lines: PackedStringArray = PackedStringArray()
	for rec in ws.network.vault_handover_log:
		if rec.is_empty():
			continue
		var bag_txt := str(rec.get("inherited_baggage", {}).get("summary", ""))
		var bag_line := "\n  [color=%s]Baggage: %s[/color]" % [SiloUITheme.HEX_MUTED, bag_txt] if not bag_txt.is_empty() else ""
		lines.append("[color=%s]▸[/color] [b]Gen %d %s[/b] -> [b][color=%s]Gen %d %s[/color][/b] [color=%s](%s)[/color]%s" % [
			SiloUITheme.HEX_OK, int(rec.get("outgoing_gen", 1)), str(rec.get("outgoing_name", "Unknown")),
			SiloUITheme.HEX_OK, int(rec.get("incoming_gen", 2)), str(rec.get("incoming_name", "Unknown")),
			SiloUITheme.HEX_MUTED, str(rec.get("cycle", "")), bag_line,
		])
	var log_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	log_rt.text = "\n".join(lines)
	card.add_child(log_rt)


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
