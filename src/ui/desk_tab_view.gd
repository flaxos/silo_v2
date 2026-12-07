class_name DeskTabView
extends VBoxContainer
## Sprint 5 IT Operations Ticket Desk Tab (DESK [T]).
## Presents Ticket #01, Live Telemetry & Stat Provenance (2x2), multi-channel evidence verification,
## side-by-side 3-column filing comparison, Visible Consequences Briefing, and Signed IT Reports Ledger.

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_room_requested(room_id: String)
signal open_vault_requested()

var _last_sig: String = ""


func _init() -> void:
	add_theme_constant_override("separation", 6)


func refresh(ws: WorldState) -> void:
	if ws == null:
		return
	var inc := ws.it_ops.active_incident
	var st := str(inc.get("state", ITOperations.STATE_NONE))
	var rid := str(inc.get("room_id", ws.resolve_room_tag("water_reservoir")))
	var comp_rid := str(inc.get("competing_room_id", ws.resolve_room_tag("power_gen")))
	var cctv_on := bool(ws.get_room(rid).get("cctv_online", true))
	var has_feed := ws.it_ops.has_room_visual_feed(ws, rid)
	var l09_cctv := bool(ws.get_room(comp_rid).get("cctv_online", true))
	var l09_feed := ws.it_ops.has_room_visual_feed(ws, comp_rid)
	var inc_def: Dictionary = ws.it_ops.get_active_incident_def()
	var probe := ws.counter_esp.active_probe
	var cc := ws.dynasty.active_cold_case
	var neglect_cnt := ws.it_ops.get_total_neglect_fronts()
	var spoof_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF)
	var cmp := ws.habitat.it_compute
	var hcfg: Dictionary = inc_def.get("honest", {})
	var acfg: Dictionary = inc_def.get("alter", {})
	var afford_mask := (1 if cmp >= float(int(inc_def.get("cctv_repair_compute", 10.0))) else 0) | (2 if cmp >= float(int(inc_def.get("informant_query_compute", 8.0))) else 0) | (4 if cmp >= float(hcfg.get("compute_cost", 10.0)) else 0) | (8 if cmp >= float(acfg.get("compute_cost", 8.0)) else 0) | (16 if cmp >= float(inc_def.get("hold_extension_compute", 4.0)) else 0) | (32 if cmp >= 16.0 else 0) | (64 if cmp >= 14.0 else 0)
	var sig_parts := [
		st, str(inc.get("id", "")), str(inc.get("kind", "")), str(inc.get("choice", "")),
		int(floor(float(inc.get("elapsed_cycles", 0.0)) * 20.0)),
		int(floor(float(inc.get("fallout_timer", 0.0)) * 20.0)),
		int(floor(ws.it_ops.recurring_timer * 10.0)), neglect_cnt,
		"none" if probe.is_empty() else "%d_%d" % [int(probe.get("id", 0)), int(floor(float(probe.get("elapsed", 0.0)) * 20.0))],
		"none" if cc.is_empty() else "%d_%d" % [int(cc.get("id", 0)), int(floor(float(cc.get("elapsed", 0.0)) * 20.0))],
		str(spoof_ok), str(inc.get("camera_badge_checked", false)), str(inc.get("informant_checked", false)),
		str(inc.get("extended", false)), str(ws.it_ops.has_deep_informant(ws)), str(ws.dynasty.get_active_perk(ws)),
		str(cctv_on), str(has_feed), str(l09_cctv), str(l09_feed),
		int(round(float(ws.habitat.machines.get(rid, {}).get("wear", 0.0)))),
		int(round(float(ws.habitat.machines.get(comp_rid, {}).get("wear", 0.0)))),
		int(round(ws.habitat.spare_parts * 10.0)), int(round(cmp)), int(floor(cmp * 10.0)), afford_mask, int(round(ws.habitat.it_suspicion)),
		int(round(float(ws.heads.get_head("engineering").get("loyalty", 0.0)))),
		int(round(float(ws.heads.get_head("council").get("loyalty", 0.0)))),
		int(round(float(ws.heads.get_head("deep_labor").get("loyalty", 0.0)))),
		ws.it_ops.signed_reports.size(),
	]
	var sig_key := "|".join(sig_parts)
	if sig_key == _last_sig:
		return
	_last_sig = sig_key

	for c in get_children():
		remove_child(c)
		c.queue_free()

	add_child(SiloUITheme.make_section_header("▣", "IT Operations Ticket Desk", SiloUITheme.COL_AMBER_HDR))
	_add_rich(self, SiloUITheme.FS_META, "[color=%s]Verify field evidence, counter signature audits, and file department reports.[/color]" % SiloUITheme.HEX_MUTED)

	if neglect_cnt > 0:
		_build_neglect_banner(ws, neglect_cnt)
	if not cc.is_empty():
		_build_cold_case_card(ws, cc)
	if not probe.is_empty():
		_build_audit_probe_card(ws, probe, spoof_ok)

	if inc.is_empty():
		var empty_v := _add_card_vbox(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_CARD, 5, 4)
		var eta := maxf(0.0, ws.it_ops.recurring_timer)
		_add_rich(empty_v, SiloUITheme.FS_BODY, "[color=%s]No open IT field tickets right now (next dispatch check in %.1f cyc).[/color]" % [SiloUITheme.HEX_MUTED, eta])
	else:
		_build_incident_brief_card(ws, inc)
		_build_evidence_card(ws, inc)
		_build_provenance_card(ws, inc)
		if st == ITOperations.STATE_ACTIVE:
			_build_options_comparison(ws, inc)
		_build_outcome_briefing(inc)

	_build_signed_reports_ledger(ws)


func _add_card_vbox(accent: Color, bg: Color = SiloUITheme.COL_BG_CARD, pad_v: int = 5, sep: int = 4) -> VBoxContainer:
	var card := PanelContainer.new()
	var sb := SiloUITheme.panel_style(bg, accent, 1, 3, 9, pad_v)
	sb.border_width_left = 3
	card.add_theme_stylebox_override("panel", sb)
	add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", sep)
	card.add_child(vb)
	return vb


func _add_rich(parent: Control, fs: int, bb: String, expand: bool = false) -> RichTextLabel:
	var rt := SiloUITheme.make_rich(fs)
	if expand:
		rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.text = bb
	parent.add_child(rt)
	return rt


func _build_neglect_banner(ws: WorldState, neglect_cnt: int) -> void:
	var th := int(ws.it_ops._cfg.get("neglect_front_threshold", 2))
	var is_crit := neglect_cnt >= th
	var accent := SiloUITheme.COL_CRIT_BORDER if is_crit else SiloUITheme.COL_WARN
	var v := _add_card_vbox(accent, SiloUITheme.COL_CRIT_BG if is_crit else SiloUITheme.COL_BG_CARD, 4, 3)
	var depts := PackedStringArray()
	for k in ws.it_ops.neglect_fronts.keys():
		depts.append("%s (%d)" % [str(k).to_upper(), int(ws.it_ops.neglect_fronts[k])])
	var hdr := "⚠ MULTI-FRONT OVERSIGHT PRESSURE" if is_crit else "⚑ OPEN NEGLECT COMPLAINT (%d/%d)" % [neglect_cnt, th]
	_add_rich(v, SiloUITheme.FS_META, "[b][color=%s]%s[/color][/b] · [color=%s]%s[/color]\n[color=%s]File an Honest ticket cleanly to clear a neglect front (-1 front/Honest filing).[/color]" % [
		SiloUITheme.HEX_CRIT if is_crit else SiloUITheme.HEX_WARN, hdr, SiloUITheme.HEX_PROSE, ", ".join(depts), SiloUITheme.HEX_MUTED,
	])


func _build_cold_case_card(ws: WorldState, cc: Dictionary) -> void:
	var gcfg: Dictionary = ws.dynasty._cfg.get("generational_memory", {})
	var rem := maxf(0.0, float(cc.get("deadline", 2.0)) - float(cc.get("elapsed", 0.0)))
	var v := _add_card_vbox(SiloUITheme.COL_CRIT_BORDER, SiloUITheme.COL_CRIT_BG, 4, 3)
	v.add_child(SiloUITheme.make_section_header("⚑", "Cold-Case Predecessor Secret #%d" % int(cc.get("id", 0)), SiloUITheme.COL_CRIT_BORDER))
	_add_rich(v, SiloUITheme.FS_META, "%s · [b][color=%s]%.2f Cycles[/color][/b] · [color=%s]%s[/color]\n[color=%s]%s[/color]" % [
		SiloUITheme.bb_badge("GEN %d" % int(cc.get("origin_gen", 1)), SiloUITheme.HEX_WARN), SiloUITheme.HEX_CRIT, rem, SiloUITheme.HEX_PROSE, str(cc.get("title", "")), SiloUITheme.HEX_MUTED, str(cc.get("summary", "")),
	])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	v.add_child(row)
	var sup_c := int(round(float(gcfg.get("suppress_compute", 18.0)) * ws.dynasty.get_vault_cost_mult(ws)))
	var dis_c := int(round(float(gcfg.get("disown_compute", 10.0))))
	for spec in [[DynastyPolitics.CASE_SUPPRESS, "RE-BURY (%d Compute)" % sup_c, SiloUITheme.COL_INTEL, ws.habitat.it_compute < float(sup_c), "Re-seal traces (+4 Suspicion)."], [DynastyPolitics.CASE_DISOWN, "DISOWN (%d Compute)" % dis_c, SiloUITheme.COL_WARN, ws.habitat.it_compute < float(dis_c), "Blame predecessor (+5.5 Unrest, -8 Dept Loyalty)."], [DynastyPolitics.CASE_OWN, "OWN IT (Free)", SiloUITheme.COL_OK, false, "Disclose openly (-4 Unrest, +6 Loyalty, +10 Suspicion)."]]:
		var act: String = spec[0]
		var b := SiloUITheme.make_btn(str(spec[1]), spec[2], 26.0, SiloUITheme.FS_META, str(spec[4]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = bool(spec[3])
		b.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_RESOLVE_COLD_CASE, {"action": act}))
		row.add_child(b)


func _build_audit_probe_card(ws: WorldState, probe: Dictionary, spoof_ok: bool) -> void:
	var cesp_cfg: Dictionary = ws.counter_esp._cfg
	var rem := maxf(0.0, float(probe.get("deadline", 1.5)) - float(probe.get("elapsed", 0.0)))
	var v := _add_card_vbox(SiloUITheme.COL_CRIT_BORDER, SiloUITheme.COL_CRIT_BG, 5, 4)
	v.add_child(SiloUITheme.make_section_header("⚑", "Rival Signature Audit Probe #%d" % int(probe.get("id", 0)), SiloUITheme.COL_CRIT_BORDER))
	_add_rich(v, SiloUITheme.FS_META, "%s · [b][color=%s]%.2f Cycles[/color][/b] before default exposure\n[color=%s]%s[/color]" % [
		SiloUITheme.bb_badge(str(probe.get("probing_head", "SECURITY")), SiloUITheme.HEX_CRIT),
		SiloUITheme.HEX_CRIT, rem, SiloUITheme.HEX_PROSE, str(probe.get("summary", "")),
	])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	v.add_child(row)
	var wire_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_WIRETAP)
	var scrub_c := int(round(float(cesp_cfg.get("scrub_compute", 16.0)) * ws.dynasty.get_vault_cost_mult(ws)))
	var defl_c := int(round(float(cesp_cfg.get("deflect_compute", 14.0))))
	var b_scrub := SiloUITheme.make_btn("SCRUB (%d Compute)" % scrub_c if spoof_ok else "SCRUB [LOCK]", SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META, "Erase altered ledger hashes (Vault Layer 1 Spoof: +3.5 Suspicion, spares Head loyalty).")
	b_scrub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_scrub.disabled = (not spoof_ok) or ws.habitat.it_compute < float(scrub_c)
	b_scrub.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_COUNTER_AUDIT_PROBE, {"action": CounterEspionage.ACTION_SCRUB}))
	row.add_child(b_scrub)
	var b_def := SiloUITheme.make_btn("DEFLECT (%d Compute)" % defl_c if wire_ok else "DEFLECT [LOCK]", SiloUITheme.COL_WARN, 28.0, SiloUITheme.FS_META, "Blame field relays (Vault Layer 1 Wiretap: +2.0 Suspicion, -12 Head loyalty).")
	b_def.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_def.disabled = (not wire_ok) or ws.habitat.it_compute < float(defl_c)
	b_def.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_COUNTER_AUDIT_PROBE, {"action": CounterEspionage.ACTION_DEFLECT}))
	row.add_child(b_def)
	var b_adm := SiloUITheme.make_btn("ADMIT (Free)", SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Admit reporting drift (+9.0 Suspicion, -12 Dept loyalty).")
	b_adm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_adm.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_COUNTER_AUDIT_PROBE, {"action": CounterEspionage.ACTION_ADMIT}))
	row.add_child(b_adm)


func _build_incident_brief_card(ws: WorldState, inc: Dictionary) -> void:
	var inc_def: Dictionary = ws.it_ops.get_active_incident_def()
	var is_primary := str(inc.get("kind", ITOperations.KIND_PRIMARY)) == ITOperations.KIND_PRIMARY
	var st := str(inc.get("state", ITOperations.STATE_NONE))
	var rid := str(inc.get("room_id", ws.resolve_room_tag("water_reservoir")))
	var lvl := int(ws.get_room(rid).get("level", 6))
	var border := SiloUITheme.COL_WARN if st == ITOperations.STATE_ACTIVE else (
		SiloUITheme.COL_CRIT_BORDER if st == ITOperations.STATE_AWAITING_FALLOUT else SiloUITheme.COL_OK
	)

	var v := _add_card_vbox(border, SiloUITheme.COL_BG_CARD, 5, 4)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	v.add_child(top_row)
	var t_lbl := Label.new()
	t_lbl.text = str(inc.get("title", "TICKET #01 — CONTESTED SPARE-PARTS SHIPMENT"))
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	t_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	t_lbl.add_theme_color_override("font_color", border.lightened(0.15))
	top_row.add_child(t_lbl)
	var go_btn := SiloUITheme.make_btn("GO L%02d" % lvl, SiloUITheme.COL_INTEL, 26.0, SiloUITheme.FS_META, "Fly camera directly to L%02d." % lvl)
	go_btn.pressed.connect(func() -> void: focus_room_requested.emit(rid))
	top_row.add_child(go_btn)
	var deadline := maxf(float(inc.get("deadline_cycles", 1.65)), 0.1)
	var elapsed := float(inc.get("elapsed_cycles", 0.0))
	var rem := maxf(0.0, deadline - elapsed)
	var st_rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
	v.add_child(st_rt)
	if st == ITOperations.STATE_ACTIVE:
		st_rt.text = "%s · [b][color=%s]%.2f Cycles[/color][/b] %s" % [
			SiloUITheme.bb_badge("AWAITING REPORT", SiloUITheme.HEX_WARN),
			SiloUITheme.HEX_AMBER_HDR, rem,
			"until staged parts lock to L09" if is_primary else "before neglect escalation",
		]
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = deadline
		bar.value = rem
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0.0, 5.0)
		v.add_child(bar)
	elif st == ITOperations.STATE_AWAITING_FALLOUT:
		st_rt.text = "%s · %s in [b][color=%s]%.2f cyc[/color][/b]..." % [
			SiloUITheme.bb_badge("PARTS SENT TO L09" if is_primary else "ALTERED FILING SENT", SiloUITheme.HEX_CRIT),
			"L06 aftermath hits" if is_primary else "Downstream fallout hits",
			SiloUITheme.HEX_CRIT, float(inc.get("fallout_timer", 0.0)),
		]
	else:
		st_rt.text = "%s · Filing: [b][color=%s]%s[/color][/b]" % [SiloUITheme.bb_badge("RESOLVED", SiloUITheme.HEX_OK), SiloUITheme.HEX_PROSE, str(inc.get("choice", "")).to_upper()]
	_add_rich(v, SiloUITheme.FS_META, "[b][color=%s]⚑ THREE WATCHING DEPARTMENTS[/color][/b]" % SiloUITheme.HEX_AMBER_HDR)
	var stakes: Dictionary = inc_def.get("stakeholders", {})
	_add_rich(v, SiloUITheme.FS_META, "• %s\n• %s\n• %s" % [
		_highlight_dept_prefix(str(stakes.get("engineering", "")), SiloUITheme.HEX_AMBER_HDR),
		_highlight_dept_prefix(str(stakes.get("deep_labor", "")), SiloUITheme.HEX_INTEL),
		_highlight_dept_prefix(str(stakes.get("council", "")), SiloUITheme.HEX_WARN),
	])


func _build_provenance_card(ws: WorldState, inc: Dictionary) -> void:
	var inc_def: Dictionary = ws.it_ops.get_active_incident_def()
	var rid := str(inc.get("room_id", ws.resolve_room_tag("water_reservoir")))
	var lvl := int(ws.get_room(rid).get("level", 6))
	var comp_rid := str(inc.get("competing_room_id", ws.resolve_room_tag("power_gen")))
	var cctv_on := bool(ws.get_room(rid).get("cctv_online", true))
	var has_feed := ws.it_ops.has_room_visual_feed(ws, rid)
	var l06_wear := float(ws.habitat.machines.get(rid, {}).get("wear", 0.0))
	var l09_wear := float(ws.habitat.machines.get(comp_rid, {}).get("wear", 0.0))
	var l09_cctv := bool(ws.get_room(comp_rid).get("cctv_online", true))
	var l09_feed := ws.it_ops.has_room_visual_feed(ws, comp_rid)
	var staged_val := float(inc_def.get("shipment_parts_value", 8.0))
	var reserve := ws.habitat.spare_parts
	var cmp := ws.habitat.it_compute
	var susp := ws.habitat.it_suspicion
	var eng_loy := float(ws.heads.get_head("engineering").get("loyalty", 0.0))
	var cn_loy := float(ws.heads.get_head("council").get("loyalty", 0.0))
	var dl_loy := float(ws.heads.get_head("deep_labor").get("loyalty", 0.0))

	var v := _add_card_vbox(SiloUITheme.COL_INTEL, SiloUITheme.COL_BG_INSET, 5, 4)
	v.add_child(SiloUITheme.make_section_header("◈", "Live Telemetry & Stat Provenance", SiloUITheme.COL_INTEL))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	var l06_feed_bb := SiloUITheme.bb_badge("CCTV LIVE", SiloUITheme.HEX_OK) if cctv_on else (SiloUITheme.bb_badge("HUMAN EYES · INF", SiloUITheme.HEX_INTEL) if has_feed else SiloUITheme.bb_badge("CCTV OFFLINE", SiloUITheme.HEX_CRIT))
	var l06_wear_bb := "[b][color=%s]%d%%[/color][/b]" % [SiloUITheme.metric_hex(l06_wear, false), int(round(l06_wear))] if has_feed else "[b][color=%s][UNVERIFIED · ~±18%%][/color][/b]" % SiloUITheme.HEX_WARN
	_add_rich(grid, SiloUITheme.FS_META, "[b][color=%s][ROOM L%02d][/color][/b]\nWear: %s\nFeed: %s" % [SiloUITheme.HEX_INTEL, lvl, l06_wear_bb, l06_feed_bb], true)

	# Quadrant 2: ROOM L09
	var l09_feed_bb := SiloUITheme.bb_badge("CCTV LIVE", SiloUITheme.HEX_OK) if l09_cctv else (
		SiloUITheme.bb_badge("HUMAN EYES · INF", SiloUITheme.HEX_INTEL) if l09_feed else SiloUITheme.bb_badge("CCTV OFFLINE", SiloUITheme.HEX_CRIT)
	)
	_add_rich(grid, SiloUITheme.FS_META, "[b][color=%s][ROOM L09][/color][/b]\nGen Wear: [b][color=%s]%d%%[/color][/b]\nFeed: %s" % [
		SiloUITheme.HEX_INTEL, SiloUITheme.metric_hex(l09_wear, false), int(round(l09_wear)), l09_feed_bb,
	], true)

	# Quadrant 3: TOP BAR · GLOBAL
	var res_hex := SiloUITheme.HEX_OK if reserve >= staged_val else (SiloUITheme.HEX_WARN if reserve >= 4.0 else SiloUITheme.HEX_CRIT)
	var cmp_hex := SiloUITheme.HEX_WARN if cmp < 10.0 else SiloUITheme.HEX_INTEL
	_add_rich(grid, SiloUITheme.FS_META, "[b][color=%s][TOP BAR · GLOBAL][/color][/b]\nStaged: [b][color=%s]%.1f[/color][/b] vs Reserve: [b][color=%s]%.1f Parts[/color][/b]\nIT Compute: [b][color=%s]%d[/color][/b] · IT Susp: [b][color=%s]%d%%[/color][/b]" % [
		SiloUITheme.HEX_AMBER_HDR, SiloUITheme.HEX_WARN, staged_val, res_hex, reserve,
		cmp_hex, int(round(cmp)), SiloUITheme.metric_hex(susp, false), int(round(susp)),
	], true)

	# Quadrant 4: DEPT · HEADS [H]
	_add_rich(grid, SiloUITheme.FS_META, "[b][color=%s][DEPT · HEADS [H]][/color][/b]\nEng (Vance): [b][color=%s]%d%%[/color][/b] · Council (Thorne): [b][color=%s]%d%%[/color][/b]\nDeep Labor (Korv): [b][color=%s]%d%%[/color][/b]" % [
		SiloUITheme.HEX_AMBER_HDR,
		SiloUITheme.metric_hex(eng_loy, true), int(round(eng_loy)),
		SiloUITheme.metric_hex(cn_loy, true), int(round(cn_loy)),
		SiloUITheme.metric_hex(dl_loy, true), int(round(dl_loy)),
	], true)


func _build_evidence_card(ws: WorldState, inc: Dictionary) -> void:
	var ops := ws.it_ops
	var inc_def: Dictionary = ops.get_active_incident_def()
	var st := str(inc.get("state", ITOperations.STATE_NONE))
	var rid := str(inc.get("room_id", ws.resolve_room_tag("water_reservoir")))
	var cam_ok := bool(inc.get("camera_badge_checked", false))
	var inf_ok := bool(inc.get("informant_checked", false))
	var cctv_on := bool(ws.get_room(rid).get("cctv_online", true))
	var ch: Dictionary = inc_def.get("channels", {})

	var v := _add_card_vbox(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_CARD, 5, 4)
	v.add_child(SiloUITheme.make_section_header("◉", "Evidence Channels (Check Before Filing)", SiloUITheme.COL_INTEL))

	_add_rich(v, SiloUITheme.FS_META, _format_channel_line("1)", SiloUITheme.bb_badge("NOISY ~±18%", SiloUITheme.HEX_WARN), str(ch.get("sensor", ""))))
	var cam_badge := SiloUITheme.bb_badge("VERIFIED", SiloUITheme.HEX_OK) if cam_ok else (SiloUITheme.bb_badge("CCTV OFFLINE", SiloUITheme.HEX_CRIT) if not cctv_on else SiloUITheme.bb_badge("LOG READY", SiloUITheme.HEX_INTEL))
	var cam_txt := str(ch.get("camera_badges_verified", "")) if cam_ok else str(ch.get("camera_badges_offline", ch.get("camera_badges_verified", "")))
	_add_rich(v, SiloUITheme.FS_META, _format_channel_line("2)", cam_badge, cam_txt))
	_add_rich(v, SiloUITheme.FS_META, _format_channel_line("3)",
		SiloUITheme.bb_badge("VERIFIED", SiloUITheme.HEX_OK) if inf_ok else SiloUITheme.bb_badge("UNCHECKED", SiloUITheme.HEX_INTEL),
		str(ch.get("informant_verified", "")) if inf_ok else str(ch.get("informant_unverified", ch.get("informant_verified", ""))),
	))

	if st == ITOperations.STATE_ACTIVE:
		var ev_row := HBoxContainer.new()
		ev_row.add_theme_constant_override("separation", 6)
		v.add_child(ev_row)

		var cam_cost := int(inc_def.get("cctv_repair_compute", 10.0))
		var cam_lbl := "CCTV VERIFIED ✓" if cam_ok else ("LOG BADGES (Free)" if cctv_on else "REPAIR CCTV & BADGES (%d Compute)" % cam_cost)
		var b_cam := SiloUITheme.make_btn(cam_lbl, SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META, "Bring L06 CCTV relay online (%d Compute, or Free if online) to verify real pump wear and crew badge swipe logs." % cam_cost)
		b_cam.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_cam.disabled = cam_ok or ((not cctv_on) and ws.habitat.it_compute < float(cam_cost))
		b_cam.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_INCIDENT_CHECK_EVIDENCE, {"channel": ITOperations.CHANNEL_CAMERA_BADGES}))
		ev_row.add_child(b_cam)

		var inf_cost := 0 if ops.has_deep_informant(ws) else int(inc_def.get("informant_query_compute", 8.0))
		var b_inf := SiloUITheme.make_btn("WORD VERIFIED ✓" if inf_ok else "CHECK DEEP WORD (%d Compute)" % inf_cost, SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META, "Query Deep Labor sentiment (8 Compute, or Free with a Deep Informant): lets you forewarn stewards and cut Labor backlash if filing honestly.", "informant")
		b_inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_inf.disabled = inf_ok or ws.habitat.it_compute < float(inf_cost)
		b_inf.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_INCIDENT_CHECK_EVIDENCE, {"channel": ITOperations.CHANNEL_INFORMANT}))
		ev_row.add_child(b_inf)


func _build_options_comparison(ws: WorldState, inc: Dictionary) -> void:
	var inc_def: Dictionary = ws.it_ops.get_active_incident_def()
	var is_primary := str(inc.get("kind", ITOperations.KIND_PRIMARY)) == ITOperations.KIND_PRIMARY
	var hcfg: Dictionary = inc_def.get("honest", {})
	var acfg: Dictionary = inc_def.get("alter", {})
	var ecfg: Dictionary = inc_def.get("expire", {})
	var inf_ok := bool(inc.get("informant_checked", false))
	var ext_done := bool(inc.get("extended", false))

	var h_cost := float(hcfg.get("compute_cost", 10.0))
	var a_cost := float(acfg.get("compute_cost", 8.0))
	var hold_cost := float(inc_def.get("hold_extension_compute", ws.it_ops._cfg.get("contested_parts_shipment", {}).get("hold_extension_compute", 4.0)))
	var hold_bonus := float(inc_def.get("hold_extension_cycles", ws.it_ops._cfg.get("contested_parts_shipment", {}).get("hold_extension_cycles", 0.55)))

	add_child(SiloUITheme.make_section_header("⚖", "Choose What Departments Learn (Side-by-Side)", SiloUITheme.COL_AMBER_HDR))
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 6)
	add_child(cols)

	var h_for := PackedStringArray(["L06 Wear -%d%% (water safe)" % int(round(float(hcfg.get("target_wear_drop", 34.0)))), "Eng +%d Loy · %d Susp" % [int(round(float(hcfg.get("eng_loyalty", 14.0)))), int(round(float(hcfg.get("global_susp", -4.0))))]]) if is_primary else PackedStringArray([str(hcfg.get("parts_note", "Honest dispatch calibration")), "Clears 1 Neglect front · %d Susp" % int(round(float(hcfg.get("global_susp", -2.0))))])
	var h_risk := PackedStringArray(["Council %d Loy (+%d Susp)" % [int(round(float(hcfg.get("council_loyalty", -12.0)))), int(round(float(hcfg.get("council_susp", 8.0))))], "Deep +%d%% griev (buffered)" % int(round(float(hcfg.get("deep_grievance_buffered", 4.0)))) if inf_ok else "Deep +%d%% griev (+%d%% w/ Word)" % [int(round(float(hcfg.get("deep_grievance_shock", 9.0)))), int(round(float(hcfg.get("deep_grievance_buffered", 4.0))))]]) if is_primary else PackedStringArray([str(hcfg.get("trust_note", "Exposes operational tradeoff"))])

	var a_for := PackedStringArray(["L09 Gen Wear -%d%%" % int(round(float(acfg.get("competing_wear_drop", 26.0)))), "Council +%d Loy · Calm shift" % int(round(float(acfg.get("council_loyalty", 12.0))))]) if is_primary else PackedStringArray([str(acfg.get("parts_note", "Calms immediate pressure"))])
	var a_risk := PackedStringArray(["L06 crashes in %.2fc (-%d%% H2O)" % [float(inc_def.get("alter_fallout_delay_cycles", 0.55)), int(round(float(acfg.get("water_drop", 14.0))))], "[FALSIFIED] IT sig · Eng %d" % int(round(float(acfg.get("eng_loyalty", -16.0))))]) if is_primary else PackedStringArray([str(acfg.get("trust_note", "Leaves falsified IT signature (+Probe risk)")), "[FALSIFIED] +%d Susp now" % int(round(float(acfg.get("immediate_susp", 3.0))))])

	var e_risk := PackedStringArray(["Expiry defaults → L09", "-%d%% H2O · Eng %d & Council %d" % [int(round(float(ecfg.get("water_drop", 10.0)))), int(round(float(ecfg.get("eng_loyalty", -10.0)))), int(round(float(ecfg.get("council_loyalty", -8.0))))]]) if is_primary else PackedStringArray([str(ecfg.get("service_note", "Opens Multi-Front Neglect complaint")), str(ecfg.get("trust_note", "Trust penalty across watching depts"))])

	cols.add_child(_make_option_card("FILE HONESTLY", SiloUITheme.COL_OK, "[b][color=%s]%d Compute[/color][/b] · [b][color=%s]%s[/color][/b]" % [SiloUITheme.HEX_INTEL, int(h_cost), SiloUITheme.HEX_OK, "PARTS → L06" if is_primary else "TRANSPARENT"], h_for, h_risk, "FILE HONESTLY\n(%d Compute)" % int(h_cost), str(hcfg.get("parts_note", "Send verified honest report cleanly.")), ws.habitat.it_compute < h_cost, func() -> void: command_requested.emit(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_HONEST})))
	cols.add_child(_make_option_card("ALTER REPORT", SiloUITheme.COL_WARN, "[b][color=%s]%d Compute[/color][/b] · [b][color=%s]%s[/color][/b]" % [SiloUITheme.HEX_INTEL, int(a_cost), SiloUITheme.HEX_WARN, "PARTS → L09" if is_primary else "FALSIFIED SIG"], a_for, a_risk, "ALTER REPORT\n(%d Compute)" % int(a_cost), str(acfg.get("trust_note", "Alter telemetry to buy a quiet shift at Audit Probe risk.")), ws.habitat.it_compute < a_cost, func() -> void: command_requested.emit(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_ALTER})))
	cols.add_child(_make_option_card("HOLD & STALL", SiloUITheme.COL_INTEL, "[b][color=%s]%d Compute[/color][/b] · [b][color=%s]+%.2f Cycles[/color][/b]" % [SiloUITheme.HEX_INTEL, int(hold_cost), SiloUITheme.HEX_INTEL, hold_bonus], PackedStringArray(["+%.2f Cycles to verify" % hold_bonus, "Delays cutoff"]), e_risk, "WINDOW\nEXTENDED ✓" if ext_done else "HOLD & STALL\n(+%.2f Cycles · %d Comp)" % [hold_bonus, int(hold_cost)], "Buy +%.2f Cycles to verify evidence channels before deadline expires." % hold_bonus, ext_done or ws.habitat.it_compute < hold_cost, func() -> void: command_requested.emit(WorldState.CMD_INCIDENT_HOLD, {"extend": true})))


func _make_option_card(title: String, accent: Color, meta_bb: String, for_lines: PackedStringArray, risk_lines: PackedStringArray, btn_text: String, btn_tip: String, disabled: bool, on_press: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	var sb := SiloUITheme.panel_style(SiloUITheme.COL_BG_CARD, accent, 1, 3, 7, 5)
	sb.border_width_top = 3
	card.add_theme_stylebox_override("panel", sb)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	card.add_child(vb)

	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	t_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	t_lbl.add_theme_color_override("font_color", accent)
	vb.add_child(t_lbl)

	var m_rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
	m_rt.text = meta_bb
	vb.add_child(m_rt)
	vb.add_child(HSeparator.new())

	var for_rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
	for_rt.text = "[b][color=%s]CASE FOR[/color][/b]\n• %s" % [SiloUITheme.HEX_OK, "\n• ".join(for_lines)]
	vb.add_child(for_rt)

	var risk_rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
	risk_rt.text = "[b][color=%s]RISKS[/color][/b]\n• %s" % [SiloUITheme.HEX_CRIT, "\n• ".join(risk_lines)]
	vb.add_child(risk_rt)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp)

	var btn := SiloUITheme.make_btn(btn_text, accent, 36.0, SiloUITheme.FS_META, btn_tip)
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.disabled = disabled
	btn.pressed.connect(on_press)
	vb.add_child(btn)
	return card


func _build_outcome_briefing(inc: Dictionary) -> void:
	var out: Dictionary = inc.get("outcome_summary", {})
	if out.is_empty():
		return
	var st := str(inc.get("state", ITOperations.STATE_NONE))
	var choice := str(inc.get("choice", ""))
	var is_bad := (choice == ITOperations.CHOICE_EXPIRED) or (choice == ITOperations.CHOICE_ALTER and st == ITOperations.STATE_RESOLVED)
	var accent := SiloUITheme.COL_CRIT_BORDER if is_bad else SiloUITheme.COL_INTEL

	var v := _add_card_vbox(accent, SiloUITheme.COL_BG_CARD, 5, 4)
	v.add_child(SiloUITheme.make_section_header("▤", "Visible Consequences Briefing", accent))

	var body := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	var txt := "• %s\n• %s\n• %s" % [
		SiloUITheme.bb_kv("WHO GOT PARTS", str(out.get("who_got_parts", "")), SiloUITheme.HEX_PROSE),
		SiloUITheme.bb_kv("WATER SERVICE", str(out.get("water_impact", "")), SiloUITheme.HEX_CRIT if is_bad else SiloUITheme.HEX_OK),
		SiloUITheme.bb_kv("WHO TRUSTS IT LESS", str(out.get("trust_impact", "")), SiloUITheme.HEX_WARN),
	]
	var vhook := str(out.get("vault_hook", ""))
	if not vhook.is_empty():
		txt += "\n[b][color=%s]%s[/color][/b]" % [SiloUITheme.HEX_INTEL, vhook]
	body.text = txt
	v.add_child(body)

	if not vhook.is_empty():
		var b_v := SiloUITheme.make_btn("OPEN LEGACY VAULT [V] -> DECRYPT ANSWER", SiloUITheme.COL_INTEL, 32.0, SiloUITheme.FS_META, "Open Legacy Vault protocol decryption to respond to fallout.")
		b_v.pressed.connect(func() -> void: open_vault_requested.emit())
		v.add_child(b_v)


func _build_signed_reports_ledger(ws: WorldState) -> void:
	add_child(SiloUITheme.make_section_header("✎", "Signed IT Reports Ledger", SiloUITheme.COL_AMBER_HDR))
	if ws.it_ops.signed_reports.is_empty():
		var empty_rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
		empty_rt.text = "[color=%s]No IT Director reports signed yet.[/color]" % SiloUITheme.HEX_MUTED
		add_child(empty_rt)
		return
	for sr in ws.it_ops.signed_reports:
		var fals := bool(sr.get("falsified", false))
		var badge := SiloUITheme.bb_badge("FALSIFIED", SiloUITheme.HEX_CRIT) if fals else SiloUITheme.bb_badge("VERIFIED", SiloUITheme.HEX_OK)
		var card := SiloUITheme.make_card(SiloUITheme.COL_CRIT_BORDER if fals else SiloUITheme.COL_OK, SiloUITheme.COL_BG_INSET)
		add_child(card)
		var rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
		rt.text = "#%d %s · [b]%s[/b] (Gen %d) · C%02d\n[color=%s]%s[/color]" % [
			int(sr["id"]), badge, str(sr["director_name"]), int(sr["generation"]),
			int(sr["cycle"]) + 1, SiloUITheme.HEX_PROSE, str(sr["summary"]),
		]
		card.add_child(rt)


func _format_channel_line(num: String, badge: String, raw: String) -> String:
	var idx := raw.find(":")
	if idx <= 0:
		return "%s %s %s" % [num, badge, raw]
	var head := raw.substr(0, idx)
	var paren := head.find(" (")
	if paren > 0:
		head = head.substr(0, paren)
	return "%s %s [b]%s:[/b]%s" % [num, badge, head, raw.substr(idx + 1)]


func _highlight_dept_prefix(line: String, hex: String) -> String:
	var idx := line.find(":")
	if idx <= 0:
		return line
	return "[b][color=%s]%s[/color][/b]%s" % [hex, line.substr(0, idx + 1), line.substr(idx + 1)]
