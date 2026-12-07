class_name VaultTabView
extends VBoxContainer
## Dedicated Legacy Vault UI tab (Sprint 3 & 4):
## - Live IT-Core Security Audit / Raid Climax, Topside Feed Dilemma & Decryption Tree
## - Smoke & Mirrors Playbook, Blackmail Dossiers & Contraband Relics Locker

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_room_requested(room_id: String)

var _raid_card: PanelContainer
var _raid_body: VBoxContainer
var _topside_card: PanelContainer
var _topside_body: VBoxContainer
var _decrypt_card: PanelContainer
var _decrypt_body: VBoxContainer
var _plays_rt: RichTextLabel
var _dossiers_title_lbl: Label
var _dossiers_box: VBoxContainer
var _relics_title_lbl: Label
var _relics_box: VBoxContainer
var _last_sig: String = ""


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_build_ui()


func _build_ui() -> void:
	var intro := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_INSET)
	add_child(intro)
	_add_rich(intro, "[color=%s]Decrypt forbidden IT protocols, leverage Blackmail Dossiers & manage Contraband/Topside crises.[/color]" % SiloUITheme.HEX_PROSE)

	_raid_card = _card_box(SiloUITheme.COL_CRIT, SiloUITheme.COL_CRIT_BG, 6)
	_raid_card.visible = false
	_raid_body = _raid_card.get_child(0) as VBoxContainer

	_topside_card = _card_box(SiloUITheme.COL_AMBER_HDR, SiloUITheme.COL_BG_CARD, 6)
	_topside_card.visible = false
	_topside_body = _topside_card.get_child(0) as VBoxContainer

	_decrypt_card = _card_box(SiloUITheme.COL_INTEL, SiloUITheme.COL_BG_CARD, 6)
	_decrypt_card.visible = false
	_decrypt_body = _decrypt_card.get_child(0) as VBoxContainer

	var play_card := _card_box(SiloUITheme.COL_OK, SiloUITheme.COL_BG_CARD, 6)
	var play_body := play_card.get_child(0) as VBoxContainer
	_add_framed_hdr(play_body, "❖", "SMOKE & MIRRORS PLAYBOOK", SiloUITheme.COL_OK)
	_plays_rt = _add_rich(play_body, "")
	_plays_rt.tooltip_text = "Multi-Step Smoke & Mirrors Combos grant Smoke Cover (2x Suspicion decay):\n1. Scapegoat Cascade: Wiretap Room -> Leak uncovered Dossier\n2. Phantom Leak: Trigger Fake Hazard on a Striking/High-Grievance room\n3. Contraband Frame-Up: Plant a Relic on a Head -> Coerce or Leak Dossier"

	_dossiers_title_lbl = _add_framed_hdr(self, "⚑", "BLACKMAIL DOSSIERS (0 ACTIVE · 0 BURIED)", SiloUITheme.COL_AMBER_HDR)
	_dossiers_box = VBoxContainer.new()
	_dossiers_box.add_theme_constant_override("separation", 6)
	add_child(_dossiers_box)

	add_child(HSeparator.new())

	_relics_title_lbl = _add_framed_hdr(self, "◆", "CONTRABAND RELICS LOCKER (0 / 5)", SiloUITheme.COL_INTEL)
	_relics_box = VBoxContainer.new()
	_relics_box.add_theme_constant_override("separation", 6)
	add_child(_relics_box)


func refresh(ws: WorldState) -> void:
	if ws == null:
		return
	var v := ws.vault
	var c := ws.campaign
	var sh_vault := (not ws.network.it_shadow.is_empty() and str(ws.network.it_shadow.get("task", "")) == ShadowNetwork.TASK_VAULT)
	var decrypt_ok_mask := 0
	var protos := c.get_protocols()
	for idx in range(protos.size()):
		var pid := str(protos[idx].get("id", ""))
		if bool(c.can_decrypt_protocol(ws, pid).get("ok", false)):
			decrypt_ok_mask |= (1 << idx)
	var dos_parts := PackedStringArray()
	for d in v.dossiers:
		dos_parts.append("%d:%s" % [int(d.get("id", 0)), str(d.get("status", ""))])
	var rel_parts := PackedStringArray()
	for r in v.relics:
		rel_parts.append(str(int(r.get("id", 0))))
	var it_rid := ws.resolve_room_tag("it_core")
	var sig := "%s_%d_%s_%s_%d_%d_%s_%s_%d_%d_%d_%s_%d_%d_%s" % [
		str(v.audit_active), int(round(v.audit_progress)), str(ws.is_room_door_locked(it_rid)),
		str(v.active_topside_dilemma.get("id", "")), v.completed_plays.size(), int(round(v.smoke_cover_cycles * 10.0)),
		",".join(dos_parts), ",".join(rel_parts), v.wiretaps.size(),
		int(floor(ws.habitat.it_compute * 10.0)), decrypt_ok_mask,
		str(c.unlock_all_protocols), c.current_act, c.unlocked_protocols.size(), str(sh_vault),
	]
	if sig == _last_sig:
		return
	_last_sig = sig

	_rebuild_raid_card(ws)
	_rebuild_topside_card(ws)
	_rebuild_decrypt_card(ws)
	_refresh_playbook_strip(ws)
	_rebuild_dossiers(ws)
	_rebuild_relics(ws)


func _rebuild_decrypt_card(ws: WorldState) -> void:
	_clear(_decrypt_body)
	var c := ws.campaign
	var protos := c.get_protocols()
	if c.unlock_all_protocols or protos.is_empty() or c.unlocked_protocols.size() >= protos.size():
		_decrypt_card.visible = false
		return

	_decrypt_card.visible = true
	_add_framed_hdr(_decrypt_body, "▣", "VAULT PROTOCOL DECRYPTION (%d / %d)" % [c.unlocked_protocols.size(), protos.size()], SiloUITheme.COL_INTEL)

	for p in protos:
		var pid := str(p["id"])
		var unlocked := c.is_protocol_unlocked(pid)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_decrypt_body.add_child(row)

		var info_col := VBoxContainer.new()
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_col.add_theme_constant_override("separation", 1)
		row.add_child(info_col)

		if unlocked:
			_add_rich(info_col, "[b][color=%s]L%d · %s[/color][/b]" % [SiloUITheme.HEX_OK, int(p["layer"]), str(p["name"])])
			row.add_child(SiloUITheme.make_pill("ACTIVE", SiloUITheme.COL_OK, Color(0.06, 0.16, 0.11, 0.95), SiloUITheme.COL_OK, SiloUITheme.FS_META))
		else:
			var chk := c.can_decrypt_protocol(ws, pid)
			var ok := bool(chk["ok"])
			var cost := int(ceil(float(chk["cost"])))
			var disc := bool(chk["discounted"])
			_add_rich(info_col, "[b][color=%s]L%d · %s[/color][/b]" % [SiloUITheme.HEX_PROSE if ok else SiloUITheme.HEX_MUTED, int(p["layer"]), str(p["name"])])
			var cost_str := "[b][color=%s]%d CMP[/color][/b]" % [SiloUITheme.HEX_INTEL, cost]
			if disc:
				cost_str += " [b][color=%s]-35%% VAULT STUDY[/color][/b]" % SiloUITheme.HEX_OK
			if not ok:
				var lock_hex := SiloUITheme.HEX_CRIT if str(chk["reason"]).begins_with("Requires") else SiloUITheme.HEX_WARN
				cost_str += "  %s [color=%s]%s[/color]" % [SiloUITheme.bb_badge("LOCKED", lock_hex), lock_hex, str(chk["reason"])]
			_add_rich(info_col, cost_str, SiloUITheme.FS_META)

			var tip := "%s\nStatus: %s\nTip: Assign your IT Shadow to VAULT study for -35%% Compute cost!" % [str(p["summary"]), str(chk["reason"])]
			var btn := SiloUITheme.make_btn("DECRYPT (%dC%s)" % [cost, " -35%" if disc else ""], SiloUITheme.COL_INTEL, 30.0, SiloUITheme.FS_META, tip)
			btn.disabled = not ok
			btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_DECRYPT_PROTOCOL, {"protocol_id": pid}))
			row.add_child(btn)


func _rebuild_raid_card(ws: WorldState) -> void:
	_clear(_raid_body)
	var v := ws.vault
	_raid_card.visible = v.audit_active
	if not v.audit_active:
		return

	_add_framed_hdr(_raid_body, "⚠", "SECURITY AUDIT RAID ON IT CORE", SiloUITheme.COL_CRIT)
	var it_rid := ws.resolve_room_tag("it_core")
	var locked := ws.is_room_door_locked(it_rid)
	_add_rich(_raid_body, "%s   %s\n[color=%s]IT Suspicion breached [b][color=%s]85%%[/color][/b]! Stop the breach before [b][color=%s]100%%[/color][/b]: Coerce Security Chief Graves below, Leak a scandal, Seal IT Core doors to stall, or trigger Emergency Shadow Handover![/color]" % [
		SiloUITheme.bb_kv("RAID PROGRESS", "%d%%" % int(round(v.audit_progress)), SiloUITheme.metric_hex(v.audit_progress, false)),
		SiloUITheme.bb_kv("IT DOORS", "SEALED" if locked else "OPEN", SiloUITheme.HEX_OK if locked else SiloUITheme.HEX_WARN),
		SiloUITheme.HEX_PROSE, SiloUITheme.HEX_CRIT, SiloUITheme.HEX_CRIT,
	])

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_raid_body.add_child(row)

	var b_lock := SiloUITheme.make_btn(
		"IT DOORS SEALED" if locked else "SEAL IT CORE DOORS (14C)", SiloUITheme.COL_CRIT, 30.0, SiloUITheme.FS_BODY,
		"Slam IT Core blast doors shut to slow Security Raid progress by 65% while you blackmail or leak your way out!"
	)
	b_lock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_lock.disabled = locked
	b_lock.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": it_rid}))
	row.add_child(b_lock)

	var b_haz := SiloUITheme.make_btn(
		"FAKE GAS ALARM (22C)", SiloUITheme.COL_WARN, 30.0, SiloUITheme.FS_BODY,
		"Trigger a fake coolant leak in IT Core to stall the Security raid by 65% for 2 Cycles."
	)
	b_haz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_haz.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SPOOF_FAKE_HAZARD, {"room_id": it_rid}))
	row.add_child(b_haz)


func _rebuild_topside_card(ws: WorldState) -> void:
	_clear(_topside_body)
	var dil := ws.vault.active_topside_dilemma
	_topside_card.visible = not dil.is_empty()
	if dil.is_empty():
		return

	var hdr_row := _add_framed_hdr_row(_topside_body, "◈", str(dil.get("title", "TOPSIDE FEED ANOMALY")), SiloUITheme.COL_AMBER_HDR)
	var rid := str(dil.get("room_id", ws.resolve_room_tag("crown_cafeteria", ws.resolve_room_tag("canteen"))))
	var go_b := SiloUITheme.make_btn("GO", SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META, "Fly camera to the Crown Cafeteria / Topside Feed viewscreen.")
	go_b.pressed.connect(func() -> void: focus_room_requested.emit(rid))
	hdr_row.add_child(go_b)

	_add_rich(_topside_body, "[color=%s]%s[/color] ([b][color=%s]+2.4 Unrest/Cycle[/color][/b] until resolved!)" % [
		SiloUITheme.HEX_PROSE, str(dil.get("summary", "")), SiloUITheme.HEX_CRIT
	])

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_topside_body.add_child(row)

	var bf := SiloUITheme.make_btn("FILTER (14C)", SiloUITheme.COL_INTEL, 30.0, SiloUITheme.FS_META, "Quietly scrub external camera telemetry (-6 Unrest · +3.0 Susp). Clean, low-profile fix.")
	bf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bf.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "filter"}))
	row.add_child(bf)

	var spin_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_RIGGING)
	var bs := SiloUITheme.make_btn(
		"SPIN STORM (18C)" if spin_ok else "SPIN [LOCKED]", SiloUITheme.COL_AMBER_HDR, 30.0, SiloUITheme.FS_META,
		"Doctored toxic-storm warning turns fear into obedience (-11 Unrest · +10 Council Loyalty · +1.5 Cyc Smoke Cover · +4.5 Susp)." if spin_ok else "LOCKED: Decrypt Layer 2 'Aptitude Ledger Rigging' below inside VAULT [V]."
	)
	bs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bs.disabled = not spin_ok
	bs.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "spin"}))
	row.add_child(bs)

	var bc := SiloUITheme.make_btn("CENSOR (8C)", SiloUITheme.COL_CRIT, 30.0, SiloUITheme.FS_META, "Black out the Crown viewscreen immediately (cheap 8 CMP · -4 Unrest · loud +9.5 Susp).")
	bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bc.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "censor"}))
	row.add_child(bc)


func _refresh_playbook_strip(ws: WorldState) -> void:
	var v := ws.vault
	var p1 := _play_tag(v.has_completed_play("scapegoat_cascade"), "Scapegoat Cascade")
	var p2 := _play_tag(v.has_completed_play("phantom_leak"), "Phantom Leak")
	var p3 := _play_tag(v.has_completed_play("contraband_frame"), "Contraband Frame-Up")
	var cover_val := "%.1f CYC (2x Susp Decay)" % v.smoke_cover_cycles if v.smoke_cover_cycles > 0.0 else "INACTIVE"
	_plays_rt.text = "%s   %s\n%s  %s  %s" % [
		SiloUITheme.bb_kv("PLAYS", "%d / 3" % v.completed_plays.size(), SiloUITheme.HEX_OK if v.completed_plays.size() > 0 else SiloUITheme.HEX_PROSE),
		SiloUITheme.bb_kv("SMOKE COVER", cover_val, SiloUITheme.HEX_INTEL if v.smoke_cover_cycles > 0.0 else SiloUITheme.HEX_MUTED),
		p1, p2, p3,
	]


func _play_tag(done: bool, title: String) -> String:
	return "[b][color=%s][✓] %s[/color][/b]" % [SiloUITheme.HEX_OK, title] if done else "[color=%s][ ] %s[/color]" % [SiloUITheme.HEX_MUTED, title]


func _rebuild_dossiers(ws: WorldState) -> void:
	_clear(_dossiers_box)
	var v := ws.vault
	var active_n := v.get_active_dossier_count()
	_dossiers_title_lbl.text = "BLACKMAIL DOSSIERS (%d ACTIVE · %d BURIED)" % [active_n, v.get_buried_dossier_count()]

	if active_n == 0:
		var has_tap := v.wiretaps.size() > 0
		var empty_card := SiloUITheme.make_card(SiloUITheme.COL_INTEL if has_tap else SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_INSET)
		_dossiers_box.add_child(empty_card)
		_add_rich(empty_card, (
			"[b][color=%s]WIRETAP ACTIVE (%d room tapped)[/color][/b] [color=%s]— decoding comms! Secret dossier arrives within ~0.55 Cycles.[/color]" % [SiloUITheme.HEX_INTEL, v.wiretaps.size(), SiloUITheme.HEX_PROSE]
			if has_tap else
			"[color=%s]No active Blackmail Dossiers yet. Inspect any rival room -> WIRETAP ROOM, or Plant a Contraband Relic below.[/color]" % SiloUITheme.HEX_MUTED
		))
		return

	var bm_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_BLACKMAIL)
	for d in v.dossiers:
		if str(d.get("status", "")) != "active":
			continue
		var did := int(d["id"])
		var tdept := str(d["target_dept"])
		var card := SiloUITheme.make_card(SiloUITheme.COL_AMBER_HDR, SiloUITheme.COL_BG_CARD)
		_dossiers_box.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		card.add_child(vb)

		var dept_hex := SiloUITheme.HEX_CRIT if (tdept == "security" and v.audit_active) else SiloUITheme.HEX_WARN
		_add_rich(vb, "[b][color=%s]%s[/color][/b] %s\n[color=%s]%s[/color]" % [
			SiloUITheme.HEX_AMBER_HDR, str(d["title"]).to_upper(), SiloUITheme.bb_badge(tdept.to_upper(), dept_hex),
			SiloUITheme.HEX_PROSE, str(d["summary"]),
		])

		var acts := HBoxContainer.new()
		acts.add_theme_constant_override("separation", 6)
		vb.add_child(acts)

		var c_tip := "Blackmail %s Head (+26 Loyalty, -24 Head Suspicion · 12 CMP · +3.5 Susp)." % tdept.to_upper()
		if tdept == "security":
			c_tip += "\nCRISIS COUNTER: Aborts an active Security Raid on IT Core and drops IT Suspicion by -22%!"
		if not bm_ok:
			c_tip = "LOCKED: Decrypt Layer 3 'Vault Blackmail Protocols' above inside VAULT [V]."
		var bc := SiloUITheme.make_btn("COERCE (12 Compute)" if bm_ok else "COERCE [LOCK]", SiloUITheme.COL_AMBER_HDR, 30.0, SiloUITheme.FS_META, c_tip, "vault")
		bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bc.disabled = not bm_ok
		bc.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": did, "action": "coerce"}))
		acts.add_child(bc)

		var l_tip := ("Drop secret publicly onto %s (-14 Unrest · +2.5 Cycles Smoke Cover · 14 Compute · +2.5 Suspicion).\nCompletes Scapegoat Cascade / Contraband Frame-Up & slashes Security Raid progress by -35%%!" % tdept.to_upper()) if bm_ok else "LOCKED: Decrypt Layer 3 'Vault Blackmail Protocols' above inside VAULT [V]."
		var bl := SiloUITheme.make_btn("LEAK (14 Compute)" if bm_ok else "LEAK [LOCK]", SiloUITheme.COL_INTEL, 30.0, SiloUITheme.FS_META, l_tip)
		bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bl.disabled = not bm_ok
		bl.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": did, "action": "leak"}))
		acts.add_child(bl)

		var bb := SiloUITheme.make_btn("BURY (4 Compute)", SiloUITheme.COL_OK, 30.0, SiloUITheme.FS_META, "Seal air-gapped inside the Legacy Vault archive for future generations (-2.5 IT Suspicion · 4 Compute).")
		bb.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": did, "action": "bury"}))
		acts.add_child(bb)


func _rebuild_relics(ws: WorldState) -> void:
	_clear(_relics_box)
	var rels := ws.vault.relics
	_relics_title_lbl.text = "CONTRABAND RELICS LOCKER (%d / 5)" % rels.size()

	if rels.is_empty():
		var empty_card := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_INSET)
		_relics_box.add_child(empty_card)
		_add_rich(empty_card, "[color=%s]No confiscated pre-Silo relics in locker. Relics surface periodically from black-market & warehouse logs.[/color]" % SiloUITheme.HEX_MUTED)
		return

	var plant_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_CONTRABAND)
	var lock_tip := "LOCKED: Decrypt Layer 3 'Contraband & Emergency Handover' above inside VAULT [V]."
	for rel in rels:
		var rel_id := int(rel["id"])
		var card := SiloUITheme.make_card(SiloUITheme.COL_INTEL, SiloUITheme.COL_BG_CARD)
		_relics_box.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		card.add_child(vb)

		_add_rich(vb, "[b][color=%s]%s[/color][/b]\n[color=%s]%s[/color]" % [
			SiloUITheme.HEX_INTEL, str(rel["name"]).to_upper(), SiloUITheme.HEX_PROSE, str(rel["description"])
		])

		var acts := GridContainer.new()
		acts.columns = 2
		acts.add_theme_constant_override("h_separation", 6)
		acts.add_theme_constant_override("v_separation", 5)
		vb.add_child(acts)

		var b_psec := SiloUITheme.make_btn(
			"PLANT SEC (16 Compute)" if plant_ok else "PLANT SEC [LOCK]", SiloUITheme.COL_CRIT, 30.0, SiloUITheme.FS_META,
			"Plant contraband in Security Chief Graves's locker -> creates a Vault Blackmail Dossier on Security (16 Compute · +3.5 Suspicion)!" if plant_ok else lock_tip
		)
		b_psec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_psec.disabled = not plant_ok
		b_psec.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RELIC_ACTION, {"relic_id": rel_id, "action": "plant", "target_dept": "security"}))
		acts.add_child(b_psec)

		var b_pcn := SiloUITheme.make_btn(
			"PLANT CNL (16 Compute)" if plant_ok else "PLANT CNL [LOCK]", SiloUITheme.COL_AMBER_HDR, 30.0, SiloUITheme.FS_META,
			"Plant contraband in Mayor Thorne's office -> creates a Vault Blackmail Dossier on Council (16 Compute · +3.5 Suspicion)!" if plant_ok else lock_tip
		)
		b_pcn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_pcn.disabled = not plant_ok
		b_pcn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RELIC_ACTION, {"relic_id": rel_id, "action": "plant", "target_dept": "council"}))
		acts.add_child(b_pcn)

		var b_bar := SiloUITheme.make_btn("BARTER (+16 Compute)", SiloUITheme.COL_OK, 30.0, SiloUITheme.FS_META, "Trade relic underground for favors (+16 IT Compute · -8 Civil Unrest · 0 Suspicion).")
		b_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_bar.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RELIC_ACTION, {"relic_id": rel_id, "action": "barter"}))
		acts.add_child(b_bar)

		var b_sup := SiloUITheme.make_btn("SUPPRESS (6 Compute)", SiloUITheme.COL_BORDER_STEEL, 30.0, SiloUITheme.FS_META, "Seal contraband in the Vault to stop rumors (-4.5 IT Suspicion · 6 Compute).")
		b_sup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_sup.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RELIC_ACTION, {"relic_id": rel_id, "action": "suppress"}))
		acts.add_child(b_sup)


func _clear(box: Control) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _add_rich(parent: Control, text: String, fs: int = SiloUITheme.FS_BODY) -> RichTextLabel:
	var rt := SiloUITheme.make_rich(fs)
	rt.text = text
	parent.add_child(rt)
	return rt


func _card_box(accent: Color, bg: Color, sep: int) -> PanelContainer:
	var card := SiloUITheme.make_card(accent, bg)
	add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", sep)
	card.add_child(vb)
	return card


func _add_framed_hdr(parent: Control, icon: String, title: String, accent: Color) -> Label:
	return _add_framed_hdr_row(parent, icon, title, accent).get_child(1) as Label


func _add_framed_hdr_row(parent: Control, icon: String, title: String, accent: Color) -> HBoxContainer:
	var panel := PanelContainer.new()
	var sb := SiloUITheme.panel_style(SiloUITheme.COL_BG_INSET, Color(accent, 0.72), 1, 3, 8, 5)
	sb.border_width_left = 3
	panel.add_theme_stylebox_override("panel", sb)
	parent.add_child(panel)
	var row := SiloUITheme.make_section_header(icon, title, accent)
	panel.add_child(row)
	return row
