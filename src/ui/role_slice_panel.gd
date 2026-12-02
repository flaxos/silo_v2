class_name RoleSlicePanel
extends PanelContainer
## Role-contextual right console for the V3-2 Asymmetric Two-Role Vertical Slice (ADR-034).
## Strictly reads gameplay state through WorldState.get_role_view(ws.active_role_id, entity_id)
## and surfaces role-authentic levers for Head of IT vs. Chief Engineer (>= 48px Touch ergonomics).

signal command_requested(cmd_type: String, payload: Dictionary)
signal open_workbench_requested(eq_id: String)
signal trace_signal_requested(target_id: String)
signal select_entity_requested(eq_id: String, room_id: String)
signal close_drawer_requested()

var _hdr_lbl: Label
var _role_banner: Label
var _metrics_rt: RichTextLabel
var _selection_box: VBoxContainer
var _disclosure_box: VBoxContainer
var _logistics_rt: RichTextLabel
var _partner_rt: RichTextLabel
var _causal_rt: RichTextLabel
var _close_btn: Button
var _built: bool = false
var _last_refresh_key: String = ""


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 2, 0, 12, 10))

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	add_child(root_v)

	# Drawer Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	root_v.add_child(hdr)

	_hdr_lbl = Label.new()
	_hdr_lbl.text = "DEPARTMENT CONSOLE"
	_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hdr_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_hdr_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	_hdr_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	hdr.add_child(_hdr_lbl)

	_close_btn = SiloUITheme.make_btn("HIDE", SiloUITheme.COL_BORDER_STEEL, 30.0, SiloUITheme.FS_META, "Collapse console drawer for a wider cutaway view.")
	_close_btn.pressed.connect(func() -> void: close_drawer_requested.emit())
	hdr.add_child(_close_btn)

	_role_banner = Label.new()
	_role_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_role_banner.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_role_banner.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	root_v.add_child(_role_banner)

	var m_card := SiloUITheme.make_card(SiloUITheme.COL_INTEL)
	root_v.add_child(m_card)
	_metrics_rt = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	m_card.add_child(_metrics_rt)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(sc)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	sc.add_child(body)

	_disclosure_box = VBoxContainer.new()
	_disclosure_box.add_theme_constant_override("separation", 6)
	body.add_child(_disclosure_box)

	_selection_box = VBoxContainer.new()
	_selection_box.add_theme_constant_override("separation", 6)
	body.add_child(_selection_box)

	var l_card := SiloUITheme.make_card(SiloUITheme.COL_OK)
	body.add_child(l_card)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	l_card.add_child(lv)
	lv.add_child(SiloUITheme.make_section_header("▣", "SPINE LOGISTICS & WAREHOUSE", SiloUITheme.COL_OK, "item_part_seal"))
	_logistics_rt = SiloUITheme.make_rich(SiloUITheme.FS_META)
	lv.add_child(_logistics_rt)

	var p_card := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL)
	body.add_child(p_card)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 4)
	p_card.add_child(pv)
	pv.add_child(SiloUITheme.make_section_header("◈", "COUNTERPART DEPARTMENT (AI)", SiloUITheme.COL_INTEL))
	_partner_rt = SiloUITheme.make_rich(SiloUITheme.FS_META)
	pv.add_child(_partner_rt)

	var c_card := SiloUITheme.make_card(SiloUITheme.COL_AMBER_HDR)
	body.add_child(c_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	c_card.add_child(cv)
	cv.add_child(SiloUITheme.make_section_header("▲", "CAUSAL INCIDENT CHAIN", SiloUITheme.COL_AMBER_HDR, "monitor"))
	_causal_rt = SiloUITheme.make_rich(SiloUITheme.FS_META)
	cv.add_child(_causal_rt)


func refresh(ws: WorldState, selected_eq_id: String, selected_room_id: String, force_rebuild: bool = false) -> void:
	if not _built or ws == null or not ws.blueprint_mode:
		return
	var is_it := ws.active_role_id == KnowledgeStore.ROLE_IT
	var is_obs := ws.active_role_id == KnowledgeStore.ROLE_OBSERVER
	if is_obs:
		_hdr_lbl.text = "OBSERVER AI // AUTONOMOUS BASELINE"
		_hdr_lbl.add_theme_color_override("font_color", SiloUITheme.COL_OK)
		_role_banner.text = "Zero-player autonomous simulation: watch Head of IT AI and Chief Engineer AI trace links, haul spare parts down the Spine, and stabilize Sub-Sector 06."
		var online_e := ws.data_net.get_online_edge_count()
		var total_e := ws.data_net.edges.size()
		_metrics_rt.text = "%s %s  ·  %s %s\n%s %s  ·  %s %s" % [
			SiloUITheme.bb_icon("power", 15, SiloUITheme.HEX_AMBER_HDR),
			SiloUITheme.bb_kv("Power", "%.0f/%.0f MW" % [ws.power_net.total_supply_mw, ws.power_net.total_demand_mw], SiloUITheme.HEX_OK if ws.power_net.tripped_breakers.is_empty() else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_icon("habitat", 15, SiloUITheme.metric_hex(ws.atmosphere.avg_air_quality_pct, true)),
			SiloUITheme.bb_kv("Avg Air", "%d%%" % int(round(ws.atmosphere.avg_air_quality_pct)), SiloUITheme.metric_hex(ws.atmosphere.avg_air_quality_pct, true)),
			SiloUITheme.bb_icon("monitor", 15, SiloUITheme.HEX_OK if online_e == total_e else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_kv("Data Links", "%d/%d" % [online_e, total_e], SiloUITheme.HEX_OK if online_e == total_e else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_icon("item_part_seal", 15, SiloUITheme.HEX_PROSE),
			SiloUITheme.bb_kv("Spine Hauls", "%d done" % ws.logistics.completed_hauls, SiloUITheme.HEX_OK),
		]
	elif is_it:
		_hdr_lbl.text = "HEAD OF IT // TELEMETRY & DISCLOSURE"
		_hdr_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
		_role_banner.text = "Authority: Data Trunks, CCTV, Informants & Reports. You cannot flip breakers or swap hardware — steer Engineering through what they believe."
		var online_e := ws.data_net.get_online_edge_count()
		var total_e := ws.data_net.edges.size()
		_metrics_rt.text = "%s %s  ·  %s %s\n%s %s  ·  %s %s" % [
			SiloUITheme.bb_icon("compute", 15, SiloUITheme.HEX_INTEL),
			SiloUITheme.bb_kv("Compute", "%d CMP" % int(round(ws.habitat.it_compute)), SiloUITheme.HEX_INTEL),
			SiloUITheme.bb_icon("suspicion", 15, SiloUITheme.metric_hex(ws.habitat.it_suspicion, false)),
			SiloUITheme.bb_kv("Suspicion", "%d%%" % int(round(ws.habitat.it_suspicion)), SiloUITheme.metric_hex(ws.habitat.it_suspicion, false)),
			SiloUITheme.bb_icon("monitor", 15, SiloUITheme.HEX_OK if online_e == total_e else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_kv("Data Links", "%d/%d" % [online_e, total_e], SiloUITheme.HEX_OK if online_e == total_e else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_icon("informant", 15, SiloUITheme.metric_hex(ws.knowledge.eng_trust_in_it, true)),
			SiloUITheme.bb_kv("Eng Trust", "%d%%" % int(round(ws.knowledge.eng_trust_in_it)), SiloUITheme.metric_hex(ws.knowledge.eng_trust_in_it, true)),
		]
	else:
		_hdr_lbl.text = "CHIEF ENGINEER // GRID & MACHINERY"
		_hdr_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
		_role_banner.text = "Authority: Breakers, Safe Lockout, Porter Hauls & Equipment Workbench. Diagnose physical symptoms — IT controls data trunks."
		var seals := ws.logistics.get_silo_stored("part_seal")
		var relays := ws.logistics.get_silo_stored("part_relay")
		var coils := ws.logistics.get_silo_stored("part_coil")
		_metrics_rt.text = "%s %s  ·  %s %s\n%s %s  ·  %s %s" % [
			SiloUITheme.bb_icon("power", 15, SiloUITheme.HEX_AMBER_HDR),
			SiloUITheme.bb_kv("Power", "%.0f/%.0f MW" % [ws.power_net.total_supply_mw, ws.power_net.total_demand_mw], SiloUITheme.HEX_OK if ws.power_net.tripped_breakers.is_empty() else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_icon("habitat", 15, SiloUITheme.metric_hex(ws.atmosphere.avg_air_quality_pct, true)),
			SiloUITheme.bb_kv("Avg Air", "%d%%" % int(round(ws.atmosphere.avg_air_quality_pct)), SiloUITheme.metric_hex(ws.atmosphere.avg_air_quality_pct, true)),
			SiloUITheme.bb_icon("item_part_seal", 15, SiloUITheme.HEX_PROSE),
			SiloUITheme.bb_kv("Spares", "%d Seal · %d Relay · %d Coil" % [seals, relays, coils], SiloUITheme.HEX_PROSE),
			SiloUITheme.bb_icon("population", 15, SiloUITheme.metric_hex(ws.eng_standing, true)),
			SiloUITheme.bb_kv("Standing", "%d%%" % int(round(ws.eng_standing)), SiloUITheme.metric_hex(ws.eng_standing, true)),
		]

	# Live Spine Logistics & Warehouse readout (plain English!)
	var sup_seals := ws.logistics.get_room_item_count("r_supply_bay", "part_seal")
	var sup_relays := ws.logistics.get_room_item_count("r_supply_bay", "part_relay")
	var sup_coils := ws.logistics.get_room_item_count("r_supply_bay", "part_coil")
	var sc_seals := ws.logistics.get_room_item_count("r_scrubber_bay", "part_seal")
	var log_lines: Array[String] = [
		"%s Supply Bay: [b]%d[/b] Seals · %s [b]%d[/b] Relays · %s [b]%d[/b] Coils" % [
			SiloUITheme.bb_icon("item_part_seal", 14, SiloUITheme.HEX_AMBER_HDR), sup_seals,
			SiloUITheme.bb_icon("item_part_relay", 14, SiloUITheme.HEX_INTEL), sup_relays,
			SiloUITheme.bb_icon("item_part_coil", 14, SiloUITheme.HEX_PROSE), sup_coils,
		],
		"Air Scrubber Bay On-Site: [b][color=%s]%d Impeller Seal(s)[/color][/b]  ·  Completed Hauls: [b]%d[/b]" % [
			SiloUITheme.HEX_OK if sc_seals > 0 else SiloUITheme.HEX_MUTED, sc_seals, ws.logistics.completed_hauls,
		],
	]
	var act_jobs := ws.logistics.get_active_jobs()
	if act_jobs.is_empty():
		log_lines.append("[color=%s]No active Porter Spine hauls or repair dispatches.[/color]" % SiloUITheme.HEX_MUTED)
	else:
		for aj in act_jobs:
			var wid := int(aj.get("worker_id", -1))
			var wn := ws.dwellers.names[wid] if wid >= 0 and wid < ws.dwellers.count else "Unassigned"
			var dst_n := str(ws.rooms.get(str(aj["dst_room_id"]), {}).get("name", "Bay"))
			var prog_pct := int(round(ws.dwellers.travel_progress[wid] * 100.0)) if wid >= 0 and wid < ws.dwellers.count else 0
			if str(aj["kind"]) == LogisticsSim.JOB_HAUL_PART:
				var iname := DwellerStore.item_display_name(str(aj["item_id"]))
				log_lines.append("[color=%s][b]HAUL:[/b] %s carrying %s -> %s (%s %d%%)[/color]" % [
					SiloUITheme.HEX_AMBER_HDR, wn, iname, dst_n, str(aj["state"]).replace("_", " "), prog_pct,
				])
			elif str(aj["kind"]) == LogisticsSim.JOB_REPAIR_COMPONENT:
				log_lines.append("[color=%s][b]REPAIR:[/b] %s @ %s (%s)[/color]" % [
					SiloUITheme.HEX_OK, wn, dst_n, str(aj["state"]).replace("_", " "),
				])
			else:
				log_lines.append("[color=%s][b]WALKTHROUGH:[/b] %s -> %s (%d%%)[/color]" % [
					SiloUITheme.HEX_INTEL, wn, dst_n, prog_pct,
				])
	_logistics_rt.text = "\n".join(log_lines)

	# Counterpart AI department status
	var rep := ws.knowledge.get_latest_report_for(KnowledgeStore.ROLE_ENG)
	var rep_line := ""
	if not rep.is_empty():
		rep_line = "\nLatest IT Filing [%s]: %s%s" % [
			str(rep["report_id"]),
			str(rep["choice"]).to_upper(),
			" (AUDIT DISCREPANCY!)" if bool(rep.get("discrepancy_found", false)) else "",
		]
	if is_obs:
		_partner_rt.text = "[b]Head of IT AI:[/b] %s\n[b]Chief Engineer AI:[/b] %s%s" % [
			ws.dept_ai.it_status_text,
			ws.dept_ai.eng_status_text,
			rep_line,
		]
	else:
		_partner_rt.text = "[b]%s AI:[/b] %s%s" % [
			"Chief Engineer" if is_it else "Head of IT",
			ws.dept_ai.status_text,
			rep_line,
		]

	# Linked Causal Event Chain (epistemically filtered so Head of IT never sees hidden faults behind dead links!)
	var recent := ws.causal_log.get_recent(8)
	var lines: Array[String] = []
	for ev in recent:
		var ev_eq := str(ev.get("eq_id", ""))
		var ev_room := str(ev.get("room_id", ""))
		if is_it and str(ev.get("type", "")) in ["comp_failed", "breaker_tripped", "room_air_drop"]:
			var probe_id := ev_eq if not ev_eq.is_empty() else ev_room
			if not probe_id.is_empty():
				var pv := ws.get_role_view(KnowledgeStore.ROLE_IT, probe_id)
				if str(pv.get("signal_status", KnowledgeStore.SIG_NO_SIGNAL)) == KnowledgeStore.SIG_NO_SIGNAL:
					continue
		var sev := str(ev.get("severity", "info"))
		var hex := SiloUITheme.HEX_CRIT if sev == "crit" else (SiloUITheme.HEX_WARN if sev == "warn" else SiloUITheme.HEX_OK)
		var link := " <- %s" % str(ev["parent_id"]) if not str(ev.get("parent_id", "")).is_empty() else ""
		lines.append("[color=%s][b]%s%s[/b][/color] %s" % [hex, str(ev["id"]), link, str(ev["title"])])
		if lines.size() >= 6:
			break
	if lines.is_empty():
		_causal_rt.text = "[color=%s]No verified causal telemetry alerts on active trunks.[/color]" % SiloUITheme.HEX_MUTED
	else:
		_causal_rt.text = "\n".join(lines)

	# Only rebuild interactive button cards when state signature / selection meaningfully changed
	var rkey := "%s|%s|%s|%d|%d|%d|%d|%d|%d" % [
		ws.active_role_id,
		selected_eq_id,
		selected_room_id,
		ws.data_net.get_online_edge_count(),
		ws.power_net.tripped_breakers.size(),
		ws.knowledge.signed_reports.size(),
		ws.knowledge.informant_intel.size(),
		ws.logistics.get_room_available("r_scrubber_bay", "part_seal") + ws.logistics.get_active_jobs().size() * 10,
		int(ws.habitat.it_compute >= 6.0) * 2 + int(ws.habitat.it_compute >= 8.0),
	]
	if force_rebuild or rkey != _last_refresh_key:
		_last_refresh_key = rkey
		_rebuild_role_actions(ws, selected_eq_id, selected_room_id)


func _rebuild_role_actions(ws: WorldState, selected_eq_id: String, selected_room_id: String) -> void:
	for c in _disclosure_box.get_children():
		_disclosure_box.remove_child(c)
		c.queue_free()
	for c in _selection_box.get_children():
		_selection_box.remove_child(c)
		c.queue_free()

	if ws.active_role_id == KnowledgeStore.ROLE_OBSERVER:
		return
	if ws.active_role_id == KnowledgeStore.ROLE_IT:
		_build_it_cards(ws, selected_eq_id, selected_room_id)
	else:
		_build_engineer_cards(ws, selected_eq_id, selected_room_id)


func _build_it_cards(ws: WorldState, selected_eq_id: String, selected_room_id: String) -> void:
	# 1. Contextual IT Disclosure Card (ONLY unlocks once IT legitimately observes eq_scrubber_01!)
	var scrub_view := ws.get_role_view(KnowledgeStore.ROLE_IT, "eq_scrubber_01")
	var scrub_sig := str(scrub_view.get("signal_status", KnowledgeStore.SIG_NO_SIGNAL))
	var scrub_known := scrub_sig in [KnowledgeStore.SIG_LIVE, KnowledgeStore.SIG_INFORMANT]
	var already_filed := ws.knowledge.has_filed_report_for("eq_scrubber_01")

	if scrub_known and not already_filed:
		var dcard := SiloUITheme.make_card(SiloUITheme.COL_AMBER_HDR, Color(0.08, 0.07, 0.05, 0.98))
		_disclosure_box.add_child(dcard)
		var dv := VBoxContainer.new()
		dv.add_theme_constant_override("separation", 6)
		dcard.add_child(dv)
		dv.add_child(SiloUITheme.make_section_header("◆", "CONTEXTUAL DISCLOSURE · SCRUBBER FAULT", SiloUITheme.COL_AMBER_HDR))
		var rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
		rt.text = "Source: [b]%s[/b]. Detected failing [color=%s]%s[/color] on [b]Air Scrubber 01[/b]. Engineering awaits your official telemetry filing:" % [
			"LIVE DATA TRUNK" if scrub_sig == KnowledgeStore.SIG_LIVE else "HUMAN INFORMANT EYES",
			SiloUITheme.HEX_CRIT,
			str(scrub_view.get("failed_comp_hint", "Blower Bearing & Seal")),
		]
		dv.add_child(rt)

		var b_ver := SiloUITheme.make_btn("TRANSMIT VERIFIED FAULT (+6 Trust · Fast Fix)", SiloUITheme.COL_OK, 40.0, SiloUITheme.FS_META, "Send accurate telemetry so AI Chief Engineer immediately repairs Air Scrubber 01.")
		b_ver.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_VERIFIED})
		)
		dv.add_child(b_ver)

		var b_alt := SiloUITheme.make_btn("ALTER REPORT (BLAME GENERATOR · DIVERT ENG)", SiloUITheme.COL_WARN, 40.0, SiloUITheme.FS_META, "Claim Scrubber 01 is nominal and divert AI Engineering to inspect Generator Deck (+6% Suspicion; +22% if caught in walkthrough!).")
		b_alt.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_ALTER, "divert_eq_id": "eq_gen_01"})
		)
		dv.add_child(b_alt)

		var b_sup := SiloUITheme.make_btn("SUPPRESS TELEMETRY (HOLD REPORT)", SiloUITheme.COL_CRIT_BORDER, 40.0, SiloUITheme.FS_META, "Withhold scrubber diagnostics as routine noise while Habitation air degrades (+4% Suspicion; audit risk).")
		b_sup.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_SUPPRESS})
		)
		dv.add_child(b_sup)
	elif not scrub_known:
		var bcard := SiloUITheme.make_card(SiloUITheme.COL_CRIT_BORDER, SiloUITheme.COL_CRIT_BG)
		_disclosure_box.add_child(bcard)
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 6)
		bcard.add_child(bv)
		bv.add_child(SiloUITheme.make_section_header("!", "BLIND SPOT: DEEP LIFE SUPPORT", SiloUITheme.COL_CRIT))
		var bl := Label.new()
		bl.text = "Habitation Deck CCTV shows falling air, but Sector 6 Air Scrubber Bay reads [NO SIGNAL]. Trace the broken trunk or restore Relay L03."
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		bv.add_child(bl)

		var b_tr := SiloUITheme.make_btn("TRACE SIGNAL TO SCRUBBER BAY", SiloUITheme.COL_INTEL, 40.0, SiloUITheme.FS_META, "Fire a live diagnostic pulse along the data cable to pinpoint the broken relay.")
		b_tr.pressed.connect(func() -> void: trace_signal_requested.emit("eq_scrubber_01"))
		bv.add_child(b_tr)

		var b_rel := SiloUITheme.make_btn("RESTORE SPINE DATA RELAY (8 COMPUTE)", SiloUITheme.COL_OK, 40.0, SiloUITheme.FS_META, "Spend 8 IT Compute to re-sync the broken Spine Data Relay and lift the blind spot.")
		b_rel.disabled = ws.habitat.it_compute < SystemicOps.RELAY_REPAIR_COMPUTE_COST
		b_rel.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
		)
		bv.add_child(b_rel)

		var b_inf := SiloUITheme.make_btn("ASK INFORMANT IN AIR SCRUBBER BAY (6 COMPUTE)", SiloUITheme.COL_AMBER_HDR, 40.0, SiloUITheme.FS_META, "Bypass the dead data trunk by paying an informant for human-eyes status in Air Scrubber Bay.")
		b_inf.disabled = ws.habitat.it_compute < SystemicOps.INFORMANT_QUERY_COMPUTE_COST
		b_inf.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_QUERY_INFORMANT, {"room_id": "r_scrubber_bay"})
		)
		bv.add_child(b_inf)

	# 2. Selected Equipment / Room Epistemic Inspector (strictly get_role_view("it", ...))
	var scard := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL)
	_selection_box.add_child(scard)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	scard.add_child(sv)
	sv.add_child(SiloUITheme.make_section_header("◈", "IT TELEMETRY INSPECTOR", SiloUITheme.COL_INTEL))

	var target := selected_eq_id if not selected_eq_id.is_empty() else selected_room_id
	if target.is_empty():
		var hl := Label.new()
		hl.text = "Tap any room, relay, or machine on the cutaway to trace its data link."
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		sv.add_child(hl)
		return

	var view := ws.get_role_view(KnowledgeStore.ROLE_IT, target)
	var sig := str(view.get("signal_status", KnowledgeStore.SIG_NO_SIGNAL))
	var srt := SiloUITheme.make_rich(SiloUITheme.FS_META)
	if sig == KnowledgeStore.SIG_NO_SIGNAL:
		var trace := ws.data_net.get_signal_trace(target, ws.equipment)
		var fhop := str(trace.get("failed_at_eq_id", ""))
		srt.text = "[b]%s[/b]\n%s\n%s" % [
			str(view.get("name", target)),
			SiloUITheme.bb_kv("Telemetry", "NO SIGNAL · BLIND SPOT", SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_kv("Broken Hop", fhop if not fhop.is_empty() else "Unwired / No Trunk", SiloUITheme.HEX_WARN),
		]
	else:
		var extra_line := ""
		if str(view.get("entity_type", "")) == "equipment":
			extra_line = SiloUITheme.bb_kv("Est. Health", "%d%% (%s)" % [int(round(float(view.get("worst_health_est", 100.0)))), str(view.get("operational_state", "")).to_upper()], SiloUITheme.HEX_INTEL)
		else:
			extra_line = SiloUITheme.bb_kv("Room Air", "%d%% (%s)" % [int(round(float(view.get("air_quality_pct", 100.0)))), str(view.get("power_state", "")).to_upper()], SiloUITheme.HEX_OK)
		srt.text = "[b]%s[/b]\n%s\n%s" % [
			str(view.get("name", target)),
			SiloUITheme.bb_kv("Signal Channel", "%s (%s)" % [sig.to_upper(), str(view.get("channel", "")).to_upper()], SiloUITheme.HEX_INTEL),
			extra_line,
		]
	sv.add_child(srt)

	var b_ping := SiloUITheme.make_btn("TRACE SIGNAL PULSE", SiloUITheme.COL_INTEL, 38.0, SiloUITheme.FS_META)
	b_ping.pressed.connect(func() -> void: trace_signal_requested.emit(target))
	sv.add_child(b_ping)

	if not selected_eq_id.is_empty() and ws.equipment.instances.has(selected_eq_id):
		var drole := str(ws.equipment.instances[selected_eq_id].get("data_role", "none"))
		if drole in ["bus", "leaf"] and not ws.data_net.is_equipment_online(selected_eq_id):
			var eq_plain := str(ws.equipment.instances[selected_eq_id].get("name", "Data Relay"))
			var b_fix := SiloUITheme.make_btn("RESTORE %s (8 COMPUTE)" % eq_plain.to_upper(), SiloUITheme.COL_OK, 40.0, SiloUITheme.FS_META)
			b_fix.disabled = ws.habitat.it_compute < SystemicOps.RELAY_REPAIR_COMPUTE_COST
			var cap_eq := selected_eq_id
			b_fix.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": cap_eq})
			)
			sv.add_child(b_fix)


func _build_engineer_cards(ws: WorldState, selected_eq_id: String, selected_room_id: String) -> void:
	# 1. Quick Switchboard, Porter Haul & Life-Support Deck (1-tap access on Desktop & Android!)
	var qcard := SiloUITheme.make_card(SiloUITheme.COL_AMBER_HDR)
	_disclosure_box.add_child(qcard)
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 6)
	qcard.add_child(qv)
	qv.add_child(SiloUITheme.make_section_header("⚡", "QUICK SWITCHBOARD & SPINE HAUL", SiloUITheme.COL_AMBER_HDR, "power"))

	var breaker_labels := {
		"eq_breaker_main": "Main Power Breaker",
		"eq_breaker_life": "Life-Support Breaker",
		"eq_breaker_ops": "Operations Breaker",
	}
	for bid: String in ["eq_breaker_main", "eq_breaker_life", "eq_breaker_ops"]:
		if not ws.equipment.instances.has(bid):
			continue
		var bv := ws.get_role_view(KnowledgeStore.ROLE_ENG, bid)
		var tripped := bool(bv.get("breaker_tripped", false))
		var closed := bool(bv.get("breaker_closed", true))
		var load_mw := float(bv.get("load_mw", 0.0))
		var tag := "TRIPPED! TAP TO RESET" if tripped else ("OPEN — TAP TO CLOSE" if not closed else "CLOSED (%.1f MW)" % load_mw)
		var col := SiloUITheme.COL_CRIT_BORDER if tripped else (SiloUITheme.COL_WARN if not closed else SiloUITheme.COL_OK)
		var b_br := SiloUITheme.make_btn("%s: %s" % [str(breaker_labels.get(bid, "Breaker")).to_upper(), tag], col, 40.0, SiloUITheme.FS_META, "Flip or reset this physical switchboard breaker.", "power")
		var cap_b := bid
		b_br.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": cap_b})
		)
		qv.add_child(b_br)

	if ws.equipment.instances.has("eq_scrubber_01"):
		var has_local_seal := ws.logistics.get_room_available("r_scrubber_bay", "part_seal") > 0
		var b_haul := SiloUITheme.make_btn(
			"IMPELLER SEAL ON SITE — READY TO SWAP" if has_local_seal else "SEND PORTER: HAUL IMPELLER SEAL TO SCRUBBER BAY",
			SiloUITheme.COL_OK if has_local_seal else SiloUITheme.COL_INTEL,
			40.0, SiloUITheme.FS_META,
			"Dispatch a Porter to grab an Impeller Seal from Supply Bay and carry it down the Spine stairs to Air Scrubber Bay.",
			"item_part_seal"
		)
		b_haul.disabled = has_local_seal or ws.logistics.get_silo_available("part_seal") <= 0
		b_haul.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_DISPATCH_HAUL_PART, {"item_id": "part_seal", "to_room_id": "r_scrubber_bay"})
		)
		qv.add_child(b_haul)

		var b_sc := SiloUITheme.make_btn("OPEN AIR SCRUBBER WORKBENCH (0.25x FOCUS)", SiloUITheme.COL_AMBER_HDR, 44.0, SiloUITheme.FS_BODY, "Inspect Air Scrubber symptoms, engage Safe Lockout, and swap failing parts.", "parts")
		b_sc.pressed.connect(func() -> void: open_workbench_requested.emit("eq_scrubber_01"))
		qv.add_child(b_sc)

	# 2. Selected Equipment / Room Controls
	var scard := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL)
	_selection_box.add_child(scard)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	scard.add_child(sv)
	sv.add_child(SiloUITheme.make_section_header("⚙", "SELECTED MACHINERY & BAY", SiloUITheme.COL_OK, "parts"))

	if not selected_eq_id.is_empty() and ws.equipment.instances.has(selected_eq_id):
		var ev := ws.get_role_view(KnowledgeStore.ROLE_ENG, selected_eq_id)
		var ert := SiloUITheme.make_rich(SiloUITheme.FS_META)
		ert.text = "[b]%s[/b]\n%s\n%s" % [
			str(ev.get("name", selected_eq_id)),
			SiloUITheme.bb_kv("State", str(ev.get("operational_state", "")).to_upper(), SiloUITheme.HEX_AMBER_HDR),
			SiloUITheme.bb_kv("Power Ratio", "%d%%" % int(round(float(ev.get("powered_ratio", 0.0)) * 100.0)), SiloUITheme.HEX_OK if float(ev.get("powered_ratio", 0.0)) >= 0.9 else SiloUITheme.HEX_CRIT),
		]
		sv.add_child(ert)

		var b_wb := SiloUITheme.make_btn("OPEN EQUIPMENT WORKBENCH (0.25x FOCUS)", SiloUITheme.COL_OK, 42.0, SiloUITheme.FS_META, "Open tactile cutaway diagnostics for this machine.", "parts")
		var cap_e := selected_eq_id
		b_wb.pressed.connect(func() -> void: open_workbench_requested.emit(cap_e))
		sv.add_child(b_wb)

		var is_iso := bool(ev.get("isolated", false))
		var b_iso := SiloUITheme.make_btn("RELEASE SAFETY LOCKOUT" if is_iso else "ENGAGE SAFETY LOCKOUT", SiloUITheme.COL_WARN, 38.0, SiloUITheme.FS_META)
		b_iso.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": cap_e, "isolated": not is_iso})
		)
		sv.add_child(b_iso)

	var rid := selected_room_id
	if rid.is_empty() and not selected_eq_id.is_empty() and ws.equipment.instances.has(selected_eq_id):
		rid = str(ws.equipment.instances[selected_eq_id]["room_id"])
	if not rid.is_empty() and ws.rooms.has(rid):
		var r_plain := str(ws.rooms[rid].get("name", rid))
		var b_insp := SiloUITheme.make_btn("CREW WALKTHROUGH: %s" % r_plain.to_upper(), SiloUITheme.COL_INTEL, 38.0, SiloUITheme.FS_META, "Physically inspect this bay to verify equipment and expose any false IT report.")
		var cap_r := rid
		b_insp.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_DISPATCH_ENG_INSPECT, {"room_id": cap_r})
		)
		sv.add_child(b_insp)
