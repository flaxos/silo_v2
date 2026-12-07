class_name InspectTabView
extends VBoxContainer
## INSP [I] Dossier View for selected Room or Citizen.
## Uses SiloUITheme >= 12px typography, 3 framed section cards, and high-contrast semantic BBCode.

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_room_requested(room_id: String)
signal open_desk_requested()

var _ins_title: Label
var _ins_sub: Label
var _status_card: PanelContainer
var _ins_status_rt: RichTextLabel
var _telemetry_hdr_lbl: Label
var _ins_stats: RichTextLabel
var _ins_actions_box: VBoxContainer
var _last_inspected_key: String = ""


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_build_ui()


func _build_ui() -> void:
	var intro := _make_lbl("Inspect selected room or citizen — verify CCTV & Informants, tap comms, or run Spoofs & Overrides.", SiloUITheme.sans_regular(), SiloUITheme.FS_META, SiloUITheme.COL_MUTED)
	add_child(intro)
	_ins_title = _make_lbl("SELECT A ROOM OR CITIZEN", SiloUITheme.sans_bold(), SiloUITheme.FS_TITLE, SiloUITheme.COL_AMBER_HDR)
	add_child(_ins_title)
	_ins_sub = _make_lbl("Left-click any worker, Porter, or room bay in the cutaway.", SiloUITheme.mono_regular(), SiloUITheme.FS_META, SiloUITheme.COL_MUTED)
	add_child(_ins_sub)

	_status_card = SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_CARD)
	add_child(_status_card)
	var st_v := _card_vbox(_status_card, 5)
	st_v.add_child(SiloUITheme.make_section_header("◈", "Status & Feed", SiloUITheme.COL_INTEL))
	_ins_status_rt = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	st_v.add_child(_ins_status_rt)

	var tel_card := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_CARD)
	add_child(tel_card)
	var tel_v := _card_vbox(tel_card, 5)
	var tel_hdr := SiloUITheme.make_section_header("▤", "Telemetry & Workforce", SiloUITheme.COL_AMBER_HDR)
	_telemetry_hdr_lbl = tel_hdr.get_child(1) as Label
	tel_v.add_child(tel_hdr)
	_ins_stats = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	tel_v.add_child(_ins_stats)

	var act_card := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_CARD)
	add_child(act_card)
	var act_v := _card_vbox(act_card, 6)
	act_v.add_child(SiloUITheme.make_section_header("⚡", "Interventions", SiloUITheme.COL_OK))
	_ins_actions_box = VBoxContainer.new()
	_ins_actions_box.add_theme_constant_override("separation", 6)
	act_v.add_child(_ins_actions_box)


func _make_lbl(txt: String, fnt: Font, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", fnt)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l


func _card_vbox(card: PanelContainer, sep: int) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", sep)
	card.add_child(vb)
	return vb


func refresh(ws: WorldState, selected_room_id: String, selected_dweller_id: int) -> void:
	if ws == null:
		return
	if selected_dweller_id >= 0 and selected_dweller_id < ws.dwellers.count:
		_refresh_citizen_dossier(ws, selected_dweller_id)
		return
	if not selected_room_id.is_empty() and ws.rooms.has(selected_room_id):
		_refresh_room_dossier(ws, selected_room_id)


func _refresh_citizen_dossier(ws: WorldState, cid: int) -> void:
	var dos := ws.dwellers.get_citizen_dossier(cid, ws.shadow_ops.get_rumor_lookup())
	var role_tag := ""
	if bool(dos["is_it_shadow"]):
		role_tag = " [IT SHADOW]"
	elif bool(dos["is_agitator"]):
		role_tag = " [FLASHPOINT]"
	elif bool(dos["is_informant"]):
		role_tag = " [INFORMANT]"
	elif bool(dos["is_rival_shadow"]):
		role_tag = " [RIVAL SHADOW]"
	elif bool(dos["is_porter"]):
		role_tag = " [PORTER]"

	_ins_title.text = "%s%s" % [str(dos["name"]).to_upper(), role_tag]
	_ins_sub.text = "ID #%04d · AGE %d · %s · %s" % [
		int(dos["id"]), int(dos["age"]), str(dos["stratum"]), str(dos["department"]).to_upper(),
	]
	_telemetry_hdr_lbl.text = "VITALS & ASSIGNMENT"

	var badge_rev := bool(dos["badge_revoked"])
	var badge_txt := SiloUITheme.bb_badge("REVOKED", SiloUITheme.HEX_CRIT) if badge_rev else SiloUITheme.bb_badge("ACTIVE", SiloUITheme.HEX_OK)
	var cur_rid_vis := str(dos["current_room"])
	var has_cur_feed := ws.it_ops.has_room_visual_feed(ws, cur_rid_vis)
	var in_transit := bool(dos["in_transit"])
	var transit_txt := "In transit -> %s" % _room_name(ws, str(dos["target_room"])) if in_transit else (
		"Inside %s" % _room_name(ws, cur_rid_vis) if has_cur_feed else "[b][color=%s]CCTV OFFLINE[/color][/b] [color=%s](Badge logged in %s)[/color]" % [
			SiloUITheme.HEX_CRIT, SiloUITheme.HEX_MUTED, _room_name(ws, cur_rid_vis),
		]
	)
	_set_status_card_style(badge_rev or (not in_transit and not has_cur_feed), false)
	_ins_status_rt.text = "%s\n%s  [color=%s](Last swipe: %s · C%d)[/color]" % [
		SiloUITheme.bb_kv("STATUS", transit_txt, SiloUITheme.HEX_PROSE),
		SiloUITheme.bb_kv("BADGE", badge_txt, SiloUITheme.HEX_PROSE),
		SiloUITheme.HEX_MUTED, _room_name(ws, str(dos["last_badge_room"])), int(dos["last_badge_cycle"]),
	]

	var hlth := float(dos["health"])
	var mor := float(dos["morale"])
	var grv := float(dos["grievance"])
	var trst := float(dos["trust_in_it"])
	var rumor_disp := "[i][color=%s]\"%s\"[/color][/i]" % [SiloUITheme.HEX_INTEL, str(dos["rumor_text"])] if has_cur_feed else (
		"[b][color=%s][REDACTED — CCTV OFFLINE][/color][/b] [color=%s](Check Informant or repair CCTV)[/color]" % [SiloUITheme.HEX_CRIT, SiloUITheme.HEX_MUTED]
	)
	_ins_stats.text = (
		"%s   %s\n"
		+ "%s   %s\n"
		+ "%s\n"
		+ "%s\n"
		+ "%s\n"
		+ "%s"
	) % [
		SiloUITheme.bb_kv("HEALTH", "%d%%" % int(round(hlth)), SiloUITheme.metric_hex(hlth, true)),
		SiloUITheme.bb_kv("MORALE", "%d%%" % int(round(mor)), SiloUITheme.metric_hex(mor, true)),
		SiloUITheme.bb_kv("GRIEVANCE", "%d%%" % int(round(grv)), SiloUITheme.metric_hex(grv, false)),
		SiloUITheme.bb_kv("IT TRUST", "%d%%" % int(round(trst)), SiloUITheme.metric_hex(trst, true)),
		SiloUITheme.bb_kv("TRAITS", "TECH %d · DISC %d · AMB %d" % [int(dos["tech_skill"]), int(dos["discretion"]), int(dos["ambition"])]),
		SiloUITheme.bb_kv("HOME", _room_name(ws, str(dos["home_room"]))),
		SiloUITheme.bb_kv("WORK", _room_name(ws, str(dos["work_room"]))),
		"[color=%s]RUMOR:[/color] %s" % [SiloUITheme.HEX_MUTED, rumor_disp],
	]

	var key := "cit_%d_%s_%d_%d_%s" % [cid, str(badge_rev), int(dos["role_flags"]), ws.campaign.unlocked_protocols.size() + (100 if ws.campaign.unlock_all_protocols else 0), cur_rid_vis]
	if key == _last_inspected_key:
		return
	_last_inspected_key = key
	_clear_actions()

	if bool(dos["is_agitator"]):
		_add_action_btn("DISCREDIT FLASHPOINT (18 Compute · +4 Susp)", SiloUITheme.COL_WARN, 30.0, SiloUITheme.FS_BODY, "Leak fabricated dirt to slash this flashpoint's Momentum by 55% (neutralized at 0%).", func() -> void: command_requested.emit(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": cid, "action": "discredit"}))
		_add_action_btn("CO-OPT / PACIFY (20 Comp · -2 Rat · +2.5 Susp)", SiloUITheme.COL_OK, 30.0, SiloUITheme.FS_BODY, "Quietly buy off and neutralize this Agitator/Whistleblower with covert ration perks.", func() -> void: command_requested.emit(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": cid, "action": "coopt"}))
	elif not bool(dos["is_informant"]) and not bool(dos["is_it_shadow"]):
		_ins_actions_box.add_child(_make_lbl("COVERT RECRUITMENT & SUCCESSION:", SiloUITheme.sans_bold(), SiloUITheme.FS_META, SiloUITheme.COL_INTEL))
		var rrow := HBoxContainer.new()
		rrow.add_theme_constant_override("separation", 5)
		_ins_actions_box.add_child(rrow)
		var inf_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_INFORMANTS)
		for pair in [
			[ShadowNetwork.RECRUIT_RATION, "RATION (14 Comp)", "Recruit as a Covert Informant via quiet ration perks (14 Compute · -1.5 Rations · +2.5 Suspicion).\nBoosts trust and lets you order Whispers & Rival Head tailing in NET [N]."],
			[ShadowNetwork.RECRUIT_FAVOR, "FAVOR (18 Comp)", "Recruit as a Covert Informant via a shift/career favor (18 Compute · +3.0 Suspicion).\nNo ration cost; unlocks Informant orders in NET [N]."],
			[ShadowNetwork.RECRUIT_LEVERAGE, "LEVERAGE (12 Comp)", "Coerce into becoming a Covert Informant using badge logs (12 Compute · +5.5 Suspicion).\nCheapest Compute cost, higher Suspicion footprint."],
		]:
			var meth: String = pair[0]
			var rb := SiloUITheme.make_btn(pair[1] if inf_ok else "%s [LOCK]" % pair[1].split(" ")[0], SiloUITheme.COL_INTEL, 30.0, SiloUITheme.FS_META, pair[2] if inf_ok else "LOCKED: Decrypt Layer 2 'Covert Informant Network' inside VAULT [V].", "informant")
			rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rb.disabled = not inf_ok
			rb.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": cid, "method": meth}))
			rrow.add_child(rb)

		if not bool(dos["is_rival_shadow"]):
			_add_action_btn("DESIGNATE AS IT SHADOW (14 Compute)", SiloUITheme.COL_OK, 30.0, SiloUITheme.FS_BODY, "Appoint this citizen as your apprentice IT Shadow (14 Compute).\nMoves them into IT Core to train Readiness & inherit your seat on succession.", func() -> void: command_requested.emit(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": cid}))

	var b_lbl := "OVERRIDE: RESTORE BADGE (12 Compute)" if badge_rev else "OVERRIDE: REVOKE BADGE (12 Comp · +7.5 Susp)"
	var b_tip := "Reinstate this citizen's Silo work badge clearance (12 Compute)." if badge_rev else "Hard-revoke badge access: locks citizen out of work terminals and rapidly suppresses Agitators/Whistleblowers (12 Compute · +7.5 Suspicion)."
	_add_action_btn(b_lbl, SiloUITheme.COL_CRIT_BORDER, 30.0, SiloUITheme.FS_BODY, b_tip, func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_BADGE, {"dweller_id": cid}))

	var cur_rid := str(dos["current_room"])
	var b_cur_room := _add_action_btn("INSPECT ROOM: %s" % _room_name(ws, cur_rid).to_upper(), SiloUITheme.COL_INTEL, 30.0, SiloUITheme.FS_BODY, "Switch inspector to %s so you can Wiretap, Spoof, Lock Doors, or Cut Breaker on this room." % _room_name(ws, cur_rid), func() -> void: focus_room_requested.emit(cur_rid))
	b_cur_room.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var h_rid := str(dos["home_room"])
	_add_action_btn("LOCATE HOME DECK", SiloUITheme.COL_BORDER_STEEL, 30.0, SiloUITheme.FS_BODY, "Fly camera directly to this citizen's residential bay.", func() -> void: focus_room_requested.emit(h_rid))


func _refresh_room_dossier(ws: WorldState, rid: String) -> void:
	var r: Dictionary = ws.rooms[rid]
	var occ := ws.dwellers.get_room_occupant_count(rid)
	var staff := ws.dwellers.get_room_staff_count(rid)
	var avg_g := ws.dwellers.get_room_avg_grievance(rid)
	var locked := bool(r.get("door_locked", false))
	var cut := bool(r.get("breaker_cut", false))
	var mask_t := float(r.get("spoof_mask_cycles", 0.0))
	var haz_t := float(r.get("fake_hazard_cycles", 0.0))
	var tap_t := float(r.get("wiretap_cycles", 0.0))
	var crisis := str(r.get("crisis_state", VaultAndCrises.CRISIS_NONE))
	var cctv_on := bool(r.get("cctv_online", true))
	var has_feed := ws.it_ops.has_room_visual_feed(ws, rid)
	var inc_rid := str(ws.it_ops.active_incident.get("room_id", ""))
	var inc_st := str(ws.it_ops.active_incident.get("state", ITOperations.STATE_NONE))
	var wt_info: Dictionary = ws.vault.wiretaps.get(rid, {})
	var canary_risk := float(wt_info.get("canary_risk", 0.0))
	var canary_th := float(ws.counter_esp._cfg.get("canary_wiretap_suspicion_threshold", 55.0))
	var high_canary_susp := tap_t > 0.0 and (ws.habitat.it_suspicion >= canary_th or canary_risk > 0.01)

	_ins_title.text = str(r["name"]).to_upper()
	_ins_sub.text = "LEVEL %02d · %s · %s" % [int(r["level"]), str(r["tier"]).to_upper(), str(r["department"]).to_upper()]
	_telemetry_hdr_lbl.text = "TELEMETRY & WORKFORCE"

	var feed_str := "[b][color=%s]CCTV LIVE[/color][/b]" % SiloUITheme.HEX_OK if cctv_on else (
		"[b][color=%s]BLIND SPOT (HUMAN EYES: INFORMANT)[/color][/b]" % SiloUITheme.HEX_INTEL if has_feed else "[b][color=%s]BLIND SPOT (CCTV OFFLINE)[/color][/b]" % SiloUITheme.HEX_CRIT
	)
	var pwr_up := str(r["power_state"]).to_upper()
	var pwr_hex := SiloUITheme.HEX_OK if pwr_up == "POWERED" else (SiloUITheme.HEX_WARN if pwr_up == "BROWNOUT" else SiloUITheme.HEX_CRIT)
	var door_str := "[b][color=%s]SEALED[/color][/b]" % SiloUITheme.HEX_CRIT if locked else "[b][color=%s]OPEN[/color][/b]" % SiloUITheme.HEX_OK

	_set_status_card_style((not has_feed) or (crisis != VaultAndCrises.CRISIS_NONE), (not cctv_on) and has_feed)
	var st_lines := "%s\n%s   %s" % [
		SiloUITheme.bb_kv("FEED", feed_str, SiloUITheme.HEX_PROSE),
		SiloUITheme.bb_kv("POWER", pwr_up, pwr_hex),
		SiloUITheme.bb_kv("DOORS", door_str, SiloUITheme.HEX_PROSE),
	]
	if mask_t > 0.0:
		st_lines += "\n[b][color=%s]● TELEMETRY MASK ACTIVE (%.1f cyc)[/color][/b]" % [SiloUITheme.HEX_INTEL, mask_t]
	if haz_t > 0.0:
		st_lines += "\n[b][color=%s]● FAKE HAZARD ALARM ACTIVE (%.1f cyc)[/color][/b]" % [SiloUITheme.HEX_WARN, haz_t]
	if tap_t > 0.0:
		st_lines += "\n[b][color=%s]● COVERT WIRETAP ACTIVE (%.1f cyc)[/color][/b]" % [SiloUITheme.HEX_INTEL, tap_t]
	if high_canary_susp:
		st_lines += "\n[b][color=%s]⚠ CANARY WIRETAP RISK: %d%% (PULL BEFORE 100%%!)[/color][/b]" % [SiloUITheme.HEX_CRIT, int(round(canary_risk * 100.0))]
	if crisis != VaultAndCrises.CRISIS_NONE:
		st_lines += "\n[b][color=%s]⚠ ACTIVE CRISIS: %s[/color][/b]" % [SiloUITheme.HEX_CRIT, crisis.to_upper()]
	_ins_status_rt.text = st_lines

	var occ_str := "[b][color=%s]%d[/color][/b]" % [SiloUITheme.HEX_PROSE, occ] if has_feed else "[b][color=%s][NO CCTV SIGNAL][/color][/b]" % SiloUITheme.HEX_CRIT
	var griev_str := "[b][color=%s]%d%%[/color][/b]" % [SiloUITheme.metric_hex(avg_g, false), int(round(avg_g))] if has_feed else "[b][color=%s][REDACTED][/color][/b]" % SiloUITheme.HEX_CRIT
	var lines := "%s   %s" % [
		SiloUITheme.bb_kv("OCCUPANTS", occ_str, SiloUITheme.HEX_PROSE),
		SiloUITheme.bb_kv("AVG GRIEVANCE", griev_str, SiloUITheme.HEX_PROSE),
	]
	if ws.habitat.machines.has(rid):
		var m: Dictionary = ws.habitat.machines[rid]
		var wear := float(m["wear"])
		if has_feed:
			var needed := int(m["staff_needed"])
			var staff_hex := SiloUITheme.HEX_OK if staff >= needed else (SiloUITheme.HEX_WARN if staff > 0 else SiloUITheme.HEX_CRIT)
			lines += "\n%s  [color=%s](EFF: %d%%)[/color]\n%s" % [
				SiloUITheme.bb_kv("MACHINE WEAR", "%d%%" % int(round(wear)), SiloUITheme.metric_hex(wear, false)),
				SiloUITheme.HEX_MUTED, int(round(float(m["efficiency"]) * 100.0)),
				SiloUITheme.bb_kv("ACTIVE CREW", "%d / %d" % [staff, needed], staff_hex),
			]
		else:
			lines += "\n%s\n%s" % [
				SiloUITheme.bb_kv("SENSOR TREND", "PRESSURE FALLING (~±18%% UNVERIFIED)", SiloUITheme.HEX_WARN),
				SiloUITheme.bb_kv("MACHINE WEAR", "[UNVERIFIED — REPAIR CCTV OR SEND INFORMANT]", SiloUITheme.HEX_CRIT),
			]
	_ins_stats.text = lines

	var key := "room_%s_%s_%s_%s_%s_%s_%s_%s_%d" % [rid, str(locked), str(cut), str(tap_t > 0.0), str(high_canary_susp), str(cctv_on), str(has_feed), inc_st, ws.campaign.unlocked_protocols.size() + (100 if ws.campaign.unlock_all_protocols else 0)]
	if key == _last_inspected_key:
		return
	_last_inspected_key = key
	_clear_actions()

	if not cctv_on:
		_add_action_btn("REPAIR CCTV / PULL BADGE LOGS (10 Compute)", SiloUITheme.COL_INTEL, 32.0, SiloUITheme.FS_BODY, "Restore this room's wired CCTV relay (10 Compute) to verify exact machine wear and crew badge swipes.", func() -> void: command_requested.emit(WorldState.CMD_REPAIR_CCTV_RELAY, {"room_id": rid}))

	if rid == inc_rid and inc_st != ITOperations.STATE_NONE:
		_add_action_btn("OPEN TICKET DESK [T] — %s" % str(ws.it_ops.active_incident.get("id", "ACTIVE TICKET")).to_upper(), SiloUITheme.COL_AMBER_HDR, 32.0, SiloUITheme.FS_BODY, "Open active IT Ticket inside DESK [T] to verify evidence and file your report.", func() -> void: open_desk_requested.emit())

	if high_canary_susp:
		var pull_cost := int(round(float(ws.counter_esp._cfg.get("cancel_wiretap_compute", 2.0))))
		_add_action_btn("PULL WIRETAP SAFELY (%d Compute)" % pull_cost, SiloUITheme.COL_CRIT_BORDER, 32.0, SiloUITheme.FS_BODY, "Extract compromised covert wiretap cleanly before rivals trip the canary decoy (+8.5% Suspicion).", func() -> void: command_requested.emit(WorldState.CMD_CANCEL_WIRETAP, {"room_id": rid}))

	var tap_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_WIRETAP)
	var b_tap := _add_action_btn(
		"WIRETAP ACTIVE" if tap_t > 0.0 else ("SURVEILLANCE: WIRETAP ROOM (14 Compute · +2.5 Susp)" if tap_ok else "WIRETAP ROOM [LOCKED — VAULT L1]"),
		SiloUITheme.COL_INTEL, 30.0, SiloUITheme.FS_BODY,
		"Tap room CCTV & comms for 3 Cycles to uncover a Blackmail Dossier on this department's Head inside VAULT [V] (Scapegoat Cascade Step 1)." if tap_ok else "LOCKED: Decrypt Layer 1 'Comms Wiretap & Framing' inside VAULT [V].",
		func() -> void: command_requested.emit(WorldState.CMD_WIRETAP_ROOM, {"room_id": rid})
	)
	b_tap.disabled = (tap_t > 0.0) or (not tap_ok)

	var spoof_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF)
	var b_mask := _add_action_btn(
		"SPOOF: MASK FAULT (18 CMP · +5 SUSP)" if spoof_ok else "SPOOF: MASK FAULT [LOCKED — VAULT L1]",
		SiloUITheme.COL_INTEL, 30.0, SiloUITheme.FS_BODY,
		"Hide machine wear in this room from Council & Engineering for 2.5 Cycles.\nStops critical wear from spiking Unrest, but pauses Engineering repairs here." if spoof_ok else "LOCKED: Decrypt Layer 1 'Telemetry Spoofing' inside VAULT [V].",
		func() -> void: command_requested.emit(WorldState.CMD_SPOOF_MASK_FAULT, {"room_id": rid})
	)
	b_mask.disabled = not spoof_ok

	var b_haz := _add_action_btn(
		"SPOOF: FAKE HAZARD ALARM (22 CMP · +7 SUSP)" if spoof_ok else "SPOOF: FAKE HAZARD [LOCKED — VAULT L1]",
		SiloUITheme.COL_WARN, 30.0, SiloUITheme.FS_BODY,
		"Broadcast a false gas/coolant alarm for 2 Cycles.\nFlashes red emergency strobes, evacuates occupants, and cuts Unrest by 6.5%." if spoof_ok else "LOCKED: Decrypt Layer 1 'Telemetry Spoofing' inside VAULT [V].",
		func() -> void: command_requested.emit(WorldState.CMD_SPOOF_FAKE_HAZARD, {"room_id": rid})
	)
	b_haz.disabled = not spoof_ok

	_add_action_btn(
		"OVERRIDE: UNLOCK DOORS (4 CMP)" if locked else "OVERRIDE: LOCK BLAST DOORS (14 CMP · +11.5 SUSP)",
		SiloUITheme.COL_CRIT_BORDER, 30.0, SiloUITheme.FS_BODY,
		"Release sealed steel blast doors so citizens and Porters can pass again (4 CMP)." if locked else "Slam side-on steel blast doors shut, blocking all entry/exit.\nSpikes +11.5 Suspicion immediately and adds +2.2 Susp/Cycle while held!",
		func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": rid})
	)

	_add_action_btn(
		"OVERRIDE: RESTORE BREAKER (2 CMP)" if cut else "OVERRIDE: CUT BREAKER (10 CMP · +8.5 SUSP)",
		SiloUITheme.COL_CRIT_BORDER, 30.0, SiloUITheme.FS_BODY,
		"Re-energize this room's electrical breaker (2 CMP)." if cut else "Kill power to this room to shed grid MW load and prevent wider blackouts.\nPlunges room into darkness (+8.5 Suspicion + 1.6 Susp/Cycle while cut).",
		func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_BREAKER, {"room_id": rid})
	)


func _add_action_btn(txt: String, accent: Color, min_h: float, fs: int, tip: String, on_press: Callable) -> Button:
	var b := SiloUITheme.make_btn(txt, accent, min_h, fs, tip)
	b.pressed.connect(on_press)
	_ins_actions_box.add_child(b)
	return b


func _set_status_card_style(is_crit: bool, is_intel: bool) -> void:
	var border := SiloUITheme.COL_CRIT_BORDER if is_crit else (SiloUITheme.COL_INTEL if is_intel else SiloUITheme.COL_BORDER_STEEL)
	var bg := SiloUITheme.COL_CRIT_BG if is_crit else SiloUITheme.COL_BG_CARD
	var sb := SiloUITheme.panel_style(bg, border, 1, 3, 10, 8)
	sb.border_width_left = 3
	_status_card.add_theme_stylebox_override("panel", sb)


func _clear_actions() -> void:
	for c in _ins_actions_box.get_children():
		_ins_actions_box.remove_child(c)
		c.queue_free()


func _room_name(ws: WorldState, rid: String) -> String:
	return str(ws.get_room(rid).get("name", rid))
