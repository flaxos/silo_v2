class_name VaultTabView
extends VBoxContainer
## Dedicated Legacy Vault UI tab (Sprint 3):
## - Live IT-Core Security Audit / Raid Climax panel (when IT Suspicion >= 85%)
## - Active Topside Feed (Surface Lens) Dilemma resolution (Filter / Spin / Censor)
## - Smoke & Mirrors Multi-Step Playbook tracker & Smoke Cover window
## - Uncovered Blackmail Dossiers (Coerce Head / Leak Distraction / Bury in Vault)
## - Pre-Silo Contraband Relics Locker (Plant on Head / Barter / Suppress)

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_room_requested(room_id: String)

var _raid_card: PanelContainer
var _raid_body: VBoxContainer
var _topside_card: PanelContainer
var _topside_body: VBoxContainer
var _plays_lbl: Label
var _dossiers_hdr: Label
var _dossiers_box: VBoxContainer
var _relics_hdr: Label
var _relics_box: VBoxContainer

var _last_sig: String = ""


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_build_ui()


func _build_ui() -> void:
	# 1. Security Raid Crisis Banner (only visible during >= 85% Suspicion Audit!)
	_raid_card = PanelContainer.new()
	_raid_card.visible = false
	_raid_card.add_theme_stylebox_override("panel", _panel_style(Color(0.16, 0.04, 0.05, 0.98), Color(0.96, 0.24, 0.22, 1.0)))
	add_child(_raid_card)
	var rm := _margin(8, 6)
	_raid_card.add_child(rm)
	_raid_body = VBoxContainer.new()
	_raid_body.add_theme_constant_override("separation", 5)
	rm.add_child(_raid_body)

	# 2. Topside Feed (Surface Lens) Dilemma Card
	_topside_card = PanelContainer.new()
	_topside_card.visible = false
	_topside_card.add_theme_stylebox_override("panel", _panel_style(Color(0.11, 0.09, 0.06, 0.96), Color(0.92, 0.68, 0.28, 0.95)))
	add_child(_topside_card)
	var tm := _margin(8, 6)
	_topside_card.add_child(tm)
	_topside_body = VBoxContainer.new()
	_topside_body.add_theme_constant_override("separation", 5)
	tm.add_child(_topside_body)

	# 3. Smoke & Mirrors Playbook Strip
	var play_card := PanelContainer.new()
	play_card.add_theme_stylebox_override("panel", _panel_style(Color(0.065, 0.10, 0.11, 0.96), Color(0.28, 0.82, 0.62, 0.85)))
	add_child(play_card)
	var pm := _margin(8, 5)
	play_card.add_child(pm)
	_plays_lbl = Label.new()
	_plays_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_plays_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_plays_lbl.tooltip_text = "Multi-Step Smoke & Mirrors Combos grant Smoke Cover (2x Suspicion decay):\n1. Scapegoat Cascade: Wiretap Room -> Leak uncovered Dossier\n2. Phantom Leak: Trigger Fake Hazard on a Striking/High-Grievance room\n3. Contraband Frame-Up: Plant a Relic on a Head -> Coerce or Leak Dossier"
	_plays_lbl.add_theme_font_size_override("font_size", 10)
	_plays_lbl.add_theme_color_override("font_color", Color(0.76, 0.92, 0.86, 1.0))
	pm.add_child(_plays_lbl)

	# 4. Blackmail Dossiers Section
	_dossiers_hdr = Label.new()
	_dossiers_hdr.text = "LEGACY VAULT BLACKMAIL DOSSIERS (0 ACTIVE · 0 BURIED)"
	_dossiers_hdr.add_theme_font_size_override("font_size", 11)
	_dossiers_hdr.add_theme_color_override("font_color", Color(0.92, 0.70, 0.34, 1.0))
	add_child(_dossiers_hdr)

	_dossiers_box = VBoxContainer.new()
	_dossiers_box.add_theme_constant_override("separation", 6)
	add_child(_dossiers_box)

	add_child(HSeparator.new())

	# 5. Pre-Silo Contraband Relics Locker
	_relics_hdr = Label.new()
	_relics_hdr.text = "CONTRABAND RELICS LOCKER (0 / 5)"
	_relics_hdr.add_theme_font_size_override("font_size", 11)
	_relics_hdr.add_theme_color_override("font_color", Color(0.36, 0.86, 0.92, 1.0))
	add_child(_relics_hdr)

	_relics_box = VBoxContainer.new()
	_relics_box.add_theme_constant_override("separation", 6)
	add_child(_relics_box)


func refresh(ws: WorldState) -> void:
	var v := ws.vault
	var sig := "%s_%d_%s_%s_%d_%d_%d_%d_%d_%d_%d" % [
		str(v.audit_active),
		int(round(v.audit_progress)),
		str(ws.is_room_door_locked("l03_it_core")),
		str(v.active_topside_dilemma.get("id", "")),
		v.completed_plays.size(),
		int(round(v.smoke_cover_cycles * 10.0)),
		v.get_active_dossier_count(),
		v.get_buried_dossier_count(),
		v.relics.size(),
		v.wiretaps.size(),
		int(floor(ws.habitat.it_compute / 2.0)),
	]
	if sig == _last_sig:
		return
	_last_sig = sig

	_rebuild_raid_card(ws)
	_rebuild_topside_card(ws)
	_refresh_playbook_strip(ws)
	_rebuild_dossiers(ws)
	_rebuild_relics(ws)


func _rebuild_raid_card(ws: WorldState) -> void:
	for c in _raid_body.get_children():
		c.queue_free()
	var v := ws.vault
	_raid_card.visible = v.audit_active
	if not v.audit_active:
		return

	var hdr := Label.new()
	hdr.text = "⚠ SECURITY AUDIT RAID ON IT CORE: %d%%" % int(round(v.audit_progress))
	hdr.add_theme_font_size_override("font_size", 12)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.36, 0.32, 1.0))
	_raid_body.add_child(hdr)

	var desc := Label.new()
	desc.text = "IT Suspicion breached 85%! Stop the breach before 100%: Coerce Security Chief Graves below, Leak a scandal, Seal IT Core doors to stall, or trigger Emergency Shadow Handover!"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 10)
	desc.add_theme_color_override("font_color", Color(0.95, 0.85, 0.85, 1.0))
	_raid_body.add_child(desc)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_raid_body.add_child(row)

	var locked := ws.is_room_door_locked("l03_it_core")
	var b_lock := _make_btn(
		"IT DOORS SEALED" if locked else "SEAL IT CORE DOORS (14C)",
		Color(0.42, 0.14, 0.16, 1.0),
		"Slam IT Core blast doors shut to slow Security Raid progress by 65% while you blackmail or leak your way out!"
	)
	b_lock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_lock.disabled = locked
	b_lock.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "l03_it_core"}))
	row.add_child(b_lock)

	var b_haz := _make_btn(
		"FAKE GAS ALARM (22C)",
		Color(0.32, 0.22, 0.12, 1.0),
		"Trigger a fake coolant leak in IT Core to stall the Security raid by 65% for 2 Cycles."
	)
	b_haz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_haz.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SPOOF_FAKE_HAZARD, {"room_id": "l03_it_core"}))
	row.add_child(b_haz)


func _rebuild_topside_card(ws: WorldState) -> void:
	for c in _topside_body.get_children():
		c.queue_free()
	var dil := ws.vault.active_topside_dilemma
	_topside_card.visible = not dil.is_empty()
	if dil.is_empty():
		return

	var top := HBoxContainer.new()
	_topside_body.add_child(top)
	var title := Label.new()
	title.text = str(dil.get("title", "TOPSIDE FEED ANOMALY"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(0.98, 0.76, 0.34, 1.0))
	top.add_child(title)

	var rid := str(dil.get("room_id", "l01_crown_cafeteria"))
	var go_b := _make_btn("GO", Color(0.18, 0.22, 0.26, 1.0), "Fly camera to the Crown Cafeteria / Topside Feed viewscreen.")
	go_b.pressed.connect(func() -> void: focus_room_requested.emit(rid))
	top.add_child(go_b)

	var desc := Label.new()
	desc.text = str(dil.get("summary", "")) + " (+2.4 Unrest/Cycle until resolved!)"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 10)
	desc.add_theme_color_override("font_color", Color(0.90, 0.88, 0.82, 1.0))
	_topside_body.add_child(desc)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_topside_body.add_child(row)

	var bf := _make_btn("FILTER (14C)", Color(0.14, 0.26, 0.26, 1.0), "Quietly scrub external camera telemetry (-6 Unrest · +3.0 Susp). Clean, low-profile fix.")
	bf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bf.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "filter"}))
	row.add_child(bf)

	var bs := _make_btn("SPIN STORM (18C)", Color(0.28, 0.22, 0.12, 1.0), "Doctored toxic-storm warning turns fear into obedience (-11 Unrest · +10 Council Loyalty · +1.5 Cyc Smoke Cover · +4.5 Susp).")
	bs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bs.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "spin"}))
	row.add_child(bs)

	var bc := _make_btn("CENSOR (8C)", Color(0.40, 0.15, 0.16, 1.0), "Black out the Crown viewscreen immediately (cheap 8 CMP · -4 Unrest · loud +9.5 Susp).")
	bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bc.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "censor"}))
	row.add_child(bc)


func _refresh_playbook_strip(ws: WorldState) -> void:
	var v := ws.vault
	var p1 := "[✓]" if v.has_completed_play("scapegoat_cascade") else "[ ]"
	var p2 := "[✓]" if v.has_completed_play("phantom_leak") else "[ ]"
	var p3 := "[✓]" if v.has_completed_play("contraband_frame") else "[ ]"
	var cover := " · SMOKE COVER %.1f CYC (2x Susp Decay!)" % v.smoke_cover_cycles if v.smoke_cover_cycles > 0.0 else ""
	_plays_lbl.text = "SMOKE & MIRRORS PLAYS (%d)%s\n%s Scapegoat Cascade  %s Phantom Leak  %s Contraband Frame-Up" % [
		v.completed_plays.size(), cover, p1, p2, p3
	]


func _rebuild_dossiers(ws: WorldState) -> void:
	for c in _dossiers_box.get_children():
		c.queue_free()
	var v := ws.vault
	var active_n := v.get_active_dossier_count()
	var buried_n := v.get_buried_dossier_count()
	_dossiers_hdr.text = "LEGACY VAULT DOSSIERS (%d ACTIVE · %d BURIED)" % [active_n, buried_n]

	if active_n == 0:
		var empty := Label.new()
		if v.wiretaps.size() > 0:
			empty.text = "WIRETAP ACTIVE (%d room tapped) — decoding comms! Secret dossier arrives within ~0.55 Cycles." % v.wiretaps.size()
			empty.add_theme_color_override("font_color", Color(0.38, 0.92, 0.96, 1.0))
		else:
			empty.text = "No active Blackmail Dossiers yet.\nClick any rival room (Council, Security, Engineering, Deep) -> INSPECT [I] -> WIRETAP ROOM, or Plant a Contraband Relic below!"
			empty.add_theme_color_override("font_color", Color(0.64, 0.72, 0.76, 1.0))
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 10)
		_dossiers_box.add_child(empty)
		return

	for d in v.dossiers:
		if str(d.get("status", "")) != "active":
			continue
		var did := int(d["id"])
		var tdept := str(d["target_dept"])
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _panel_style(Color(0.085, 0.105, 0.125, 0.96), Color(0.86, 0.62, 0.28, 0.85)))
		_dossiers_box.add_child(card)
		var m := _margin(7, 5)
		card.add_child(m)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		m.add_child(vb)

		var nm := Label.new()
		nm.text = "%s [%s]" % [str(d["title"]).to_upper(), tdept.to_upper()]
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.add_theme_font_size_override("font_size", 10)
		nm.add_theme_color_override("font_color", Color(0.95, 0.74, 0.38, 1.0))
		vb.add_child(nm)

		var desc := Label.new()
		desc.text = str(d["summary"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 10)
		desc.add_theme_color_override("font_color", Color(0.76, 0.82, 0.86, 1.0))
		vb.add_child(desc)

		var acts := HBoxContainer.new()
		acts.add_theme_constant_override("separation", 4)
		vb.add_child(acts)

		var c_tip := "Blackmail %s Head (+26 Loyalty, -24 Head Suspicion · 12 CMP · +3.5 Susp)." % tdept.to_upper()
		if tdept == "security":
			c_tip += "\nCRISIS COUNTER: Aborts an active Security Raid on IT Core and drops IT Suspicion by -22%!"
		var bc := _make_btn("COERCE (12C)", Color(0.28, 0.18, 0.14, 1.0), c_tip)
		bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bc.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": did, "action": "coerce"}))
		acts.add_child(bc)

		var bl := _make_btn(
			"LEAK (14C)",
			Color(0.14, 0.27, 0.28, 1.0),
			"Drop secret publicly onto %s (-14 Unrest · +2.5 Cyc Smoke Cover · 14 CMP · +2.5 Susp).\nCompletes Scapegoat Cascade / Contraband Frame-Up & slashes Security Raid progress by -35%%!" % tdept.to_upper()
		)
		bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bl.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": did, "action": "leak"}))
		acts.add_child(bl)

		var bb := _make_btn(
			"BURY (4C)",
			Color(0.16, 0.22, 0.20, 1.0),
			"Seal air-gapped inside the Legacy Vault archive for future generations (-2.5 IT Suspicion · 4 CMP)."
		)
		bb.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": did, "action": "bury"}))
		acts.add_child(bb)


func _rebuild_relics(ws: WorldState) -> void:
	for c in _relics_box.get_children():
		c.queue_free()
	var rels := ws.vault.relics
	_relics_hdr.text = "CONTRABAND RELICS LOCKER (%d / 5)" % rels.size()

	if rels.is_empty():
		var empty := Label.new()
		empty.text = "No confiscated pre-Silo relics in locker. Relics surface periodically from black-market & warehouse logs."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 10)
		empty.add_theme_color_override("font_color", Color(0.64, 0.72, 0.76, 1.0))
		_relics_box.add_child(empty)
		return

	for rel in rels:
		var rel_id := int(rel["id"])
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _panel_style(Color(0.065, 0.10, 0.12, 0.96), Color(0.28, 0.76, 0.84, 0.85)))
		_relics_box.add_child(card)
		var m := _margin(7, 5)
		card.add_child(m)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		m.add_child(vb)

		var nm := Label.new()
		nm.text = str(rel["name"]).to_upper()
		nm.add_theme_font_size_override("font_size", 10)
		nm.add_theme_color_override("font_color", Color(0.40, 0.92, 0.96, 1.0))
		vb.add_child(nm)

		var desc := Label.new()
		desc.text = str(rel["description"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 10)
		desc.add_theme_color_override("font_color", Color(0.74, 0.82, 0.86, 1.0))
		vb.add_child(desc)

		var acts := HBoxContainer.new()
		acts.add_theme_constant_override("separation", 4)
		vb.add_child(acts)

		var b_psec := _make_btn("PLANT SEC (16C)", Color(0.32, 0.18, 0.16, 1.0), "Plant contraband in Security Chief Graves's locker -> creates a Vault Blackmail Dossier on Security (16 CMP · +3.5 Susp)!")
		b_psec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_psec.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RELIC_ACTION, {"relic_id": rel_id, "action": "plant", "target_dept": "security"}))
		acts.add_child(b_psec)

		var b_pcn := _make_btn("PLANT CNL (16C)", Color(0.28, 0.20, 0.14, 1.0), "Plant contraband in Mayor Thorne's office -> creates a Vault Blackmail Dossier on Council (16 CMP · +3.5 Susp)!")
		b_pcn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_pcn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RELIC_ACTION, {"relic_id": rel_id, "action": "plant", "target_dept": "council"}))
		acts.add_child(b_pcn)

		var b_bar := _make_btn("BARTER", Color(0.16, 0.28, 0.22, 1.0), "Trade relic underground for favors (+16 IT Compute · -8 Civil Unrest · 0 Suspicion).")
		b_bar.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RELIC_ACTION, {"relic_id": rel_id, "action": "barter"}))
		acts.add_child(b_bar)

		var b_sup := _make_btn("SUPPRESS", Color(0.16, 0.20, 0.26, 1.0), "Seal contraband in the Vault to stop rumors (-4.5 IT Suspicion · 6 CMP).")
		b_sup.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RELIC_ACTION, {"relic_id": rel_id, "action": "suppress"}))
		acts.add_child(b_sup)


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
