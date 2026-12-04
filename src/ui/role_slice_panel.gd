class_name RoleSlicePanel
extends PanelContainer
## Role-contextual right console for Systemic Silo play (Sub-Sector 06 & full 31-room SILO-09, ADR-034/042).
## Strictly reads gameplay state through WorldState.get_role_view(ws.active_role_id, entity_id),
## zero hardcoded room/equipment IDs, plain everyday English labels, and >= 48px Touch ergonomics.

signal command_requested(cmd_type: String, payload: Dictionary)
signal open_workbench_requested(eq_id: String)
signal trace_signal_requested(target_id: String)
signal select_entity_requested(eq_id: String, room_id: String)
signal focus_room_requested(room_id: String)
signal focus_haul_route_requested(src_room_id: String, dst_room_id: String)
signal close_drawer_requested()

var _hdr_lbl: Label
var _role_banner: Label
var _metrics_rt: RichTextLabel
var _disclosure_box: VBoxContainer
var _policy_box: VBoxContainer
var _selection_box: VBoxContainer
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
	clip_contents = true
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 2, 0, 12, 10))

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	_disclosure_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_disclosure_box.add_theme_constant_override("separation", 6)
	body.add_child(_disclosure_box)

	_policy_box = VBoxContainer.new()
	_policy_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_policy_box.add_theme_constant_override("separation", 6)
	body.add_child(_policy_box)

	_selection_box = VBoxContainer.new()
	_selection_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	var is_qm := ws.active_role_id == KnowledgeStore.ROLE_QM
	var is_obs := ws.active_role_id == KnowledgeStore.ROLE_OBSERVER
	var camp_line := ""
	if ws.sys_campaign.enabled:
		var t01_tag := " · TICKET #01 RESOLVED" if ws.sys_campaign.ticket_01_resolved else (" · TICKET #01 ACTIVE" if not ws.sys_campaign.ticket_01.is_empty() else "")
		camp_line = "\n[b][color=%s]CYCLE %d/%d · %s%s[/color][/b]" % [
			SiloUITheme.HEX_AMBER_HDR,
			mini(ws.clock.total_cycles + 1, ws.sys_campaign.target_cycles),
			ws.sys_campaign.target_cycles,
			ws.sys_campaign.get_act_label(ws),
			t01_tag,
		]

	if is_obs:
		_hdr_lbl.text = "OBSERVER AI // AUTONOMOUS BASELINE"
		_hdr_lbl.add_theme_color_override("font_color", SiloUITheme.COL_OK)
		_role_banner.text = "Zero-player autonomous simulation: watch Head of IT AI and Chief Engineer AI trace links, haul spare parts down the Spine, and keep %s alive." % ws.silo_name
		var online_e := ws.data_net.get_online_edge_count()
		var total_e := ws.data_net.edges.size()
		_metrics_rt.text = "%s %s  ·  %s %s\n%s %s  ·  %s %s%s" % [
			SiloUITheme.bb_icon("power", 15, SiloUITheme.HEX_AMBER_HDR),
			SiloUITheme.bb_kv("Power", "%.0f/%.0f MW" % [ws.power_net.total_supply_mw, ws.power_net.total_demand_mw], SiloUITheme.HEX_OK if ws.power_net.tripped_breakers.is_empty() else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_icon("habitat", 15, SiloUITheme.metric_hex(ws.atmosphere.avg_air_quality_pct, true)),
			SiloUITheme.bb_kv("Avg Air", "%d%%" % int(round(ws.atmosphere.avg_air_quality_pct)), SiloUITheme.metric_hex(ws.atmosphere.avg_air_quality_pct, true)),
			SiloUITheme.bb_icon("monitor", 15, SiloUITheme.HEX_OK if online_e == total_e else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_kv("Data Links", "%d/%d" % [online_e, total_e], SiloUITheme.HEX_OK if online_e == total_e else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_icon("item_part_seal", 15, SiloUITheme.HEX_PROSE),
			SiloUITheme.bb_kv("Spine Hauls", "%d done" % ws.logistics.completed_hauls, SiloUITheme.HEX_OK),
			camp_line,
		]
	elif is_it:
		_hdr_lbl.text = "HEAD OF IT // TELEMETRY & DISCLOSURE"
		_hdr_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
		_role_banner.text = "Your Job: Restore blind-spot Data Relays, read real sensors, and decide what to tell Engineering. You cannot flip breakers or swap parts."
		var online_e := ws.data_net.get_online_edge_count()
		var total_e := ws.data_net.edges.size()
		_metrics_rt.text = "%s %s  ·  %s %s\n%s %s  ·  %s %s%s" % [
			SiloUITheme.bb_icon("compute", 15, SiloUITheme.HEX_INTEL),
			SiloUITheme.bb_kv("Compute", "%d CMP" % int(round(ws.habitat.it_compute)), SiloUITheme.HEX_INTEL),
			SiloUITheme.bb_icon("suspicion", 15, SiloUITheme.metric_hex(ws.habitat.it_suspicion, false)),
			SiloUITheme.bb_kv("Suspicion", "%d%%" % int(round(ws.habitat.it_suspicion)), SiloUITheme.metric_hex(ws.habitat.it_suspicion, false)),
			SiloUITheme.bb_icon("monitor", 15, SiloUITheme.HEX_OK if online_e == total_e else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_kv("Data Links", "%d/%d" % [online_e, total_e], SiloUITheme.HEX_OK if online_e == total_e else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_icon("informant", 15, SiloUITheme.metric_hex(ws.knowledge.eng_trust_in_it, true)),
			SiloUITheme.bb_kv("Eng Trust", "%d%%" % int(round(ws.knowledge.eng_trust_in_it)), SiloUITheme.metric_hex(ws.knowledge.eng_trust_in_it, true)),
			camp_line,
		]
	elif is_qm:
		_hdr_lbl.text = "QUARTERMASTER // SUPPLY & LOGISTICS"
		_hdr_lbl.add_theme_color_override("font_color", QuartermasterPanelBuilder.COL_QM_GOLD)
		_role_banner.text = "Your Job: Keep Spine Porter squads moving, fabricate spare parts from Scrap Stock, fulfill Engineering requisitions, and prevent shortages."
		var qseals := ws.logistics.get_silo_stored("part_seal")
		var qrelays := ws.logistics.get_silo_stored("part_relay")
		var qcoils := ws.logistics.get_silo_stored("part_coil")
		var qscrap := ws.logistics.get_silo_stored("scrap_stock")
		_metrics_rt.text = "%s %s  ·  %s %s\n%s %s  ·  %s %s%s" % [
			SiloUITheme.bb_icon("item_part_seal", 15, QuartermasterPanelBuilder.HEX_QM_GOLD),
			SiloUITheme.bb_kv("Spares", "%dS · %dR · %dC" % [qseals, qrelays, qcoils], SiloUITheme.HEX_PROSE),
			SiloUITheme.bb_icon("item_scrap_stock", 15, QuartermasterPanelBuilder.HEX_QM_GOLD),
			SiloUITheme.bb_kv("Scrap", "%d" % qscrap, QuartermasterPanelBuilder.HEX_QM_GOLD),
			SiloUITheme.bb_icon("rations", 15, SiloUITheme.metric_hex(ws.habitat.rations_pct, true)),
			SiloUITheme.bb_kv("Rations", "%d%%" % int(round(ws.habitat.rations_pct)), SiloUITheme.metric_hex(ws.habitat.rations_pct, true)),
			SiloUITheme.bb_icon("population", 15, SiloUITheme.metric_hex(ws.quartermaster.qm_standing, true)),
			SiloUITheme.bb_kv("Standing", "%d%%" % int(round(ws.quartermaster.qm_standing)), SiloUITheme.metric_hex(ws.quartermaster.qm_standing, true)),
			camp_line,
		]
	else:
		_hdr_lbl.text = "CHIEF ENGINEER // GRID & MACHINERY"
		_hdr_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
		_role_banner.text = "Your Job: Send Porters down the Spine with spare parts, fix broken machines in the Workbench, reset tripped breakers, or isolate leaking water valves."
		var seals := ws.logistics.get_silo_stored("part_seal")
		var relays := ws.logistics.get_silo_stored("part_relay")
		var coils := ws.logistics.get_silo_stored("part_coil")
		var env_extra := " · H2O %d%% · %.0f°C" % [int(round(ws.fluid_net.avg_water_pressure_pct)), ws.atmosphere.max_temp_c] if ws.fluid_net.has_water_network else " · %.0f°C" % ws.atmosphere.max_temp_c
		_metrics_rt.text = "%s %s  ·  %s %s\n%s %s  ·  %s %s%s" % [
			SiloUITheme.bb_icon("power", 15, SiloUITheme.HEX_AMBER_HDR),
			SiloUITheme.bb_kv("Power", "%.0f/%.0f MW" % [ws.power_net.total_supply_mw, ws.power_net.total_demand_mw], SiloUITheme.HEX_OK if ws.power_net.tripped_breakers.is_empty() else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_icon("habitat", 15, SiloUITheme.metric_hex(ws.atmosphere.avg_air_quality_pct, true)),
			SiloUITheme.bb_kv("Env", "%d%%%s" % [int(round(ws.atmosphere.avg_air_quality_pct)), env_extra], SiloUITheme.metric_hex(ws.atmosphere.avg_air_quality_pct, true)),
			SiloUITheme.bb_icon("item_part_seal", 15, SiloUITheme.HEX_PROSE),
			SiloUITheme.bb_kv("Spares", "%d Seal · %d Relay · %d Coil" % [seals, relays, coils], SiloUITheme.HEX_PROSE),
			SiloUITheme.bb_icon("population", 15, SiloUITheme.metric_hex(ws.eng_standing, true)),
			SiloUITheme.bb_kv("Standing", "%d%%" % int(round(ws.eng_standing)), SiloUITheme.metric_hex(ws.eng_standing, true)),
			camp_line,
		]

	# Dynamic Warehouse & Focal Bay Logistics Readout (zero hardcoded room IDs!)
	var wh_rid := ws.get_primary_warehouse_room()
	var wh_name := str(ws.rooms.get(wh_rid, {}).get("name", "Supply Warehouse"))
	var sup_seals := ws.logistics.get_room_item_count(wh_rid, "part_seal")
	var sup_relays := ws.logistics.get_room_item_count(wh_rid, "part_relay")
	var sup_coils := ws.logistics.get_room_item_count(wh_rid, "part_coil")
	var fault_eq := ws.get_primary_fault_target()
	var fault_rid := str(ws.equipment.get_instance(fault_eq).get("room_id", ""))
	var fault_rname := str(ws.rooms.get(fault_rid, {}).get("name", "Equipment Bay"))
	var needed_part := SystemicCampaign._find_needed_part(ws, fault_eq)
	if needed_part.is_empty():
		needed_part = "part_seal"
	var on_site_qty := ws.logistics.get_room_item_count(fault_rid, needed_part)
	var log_lines: Array[String] = [
		"%s %s: [b]%d[/b] Seals · %s [b]%d[/b] Relays · %s [b]%d[/b] Coils" % [
			SiloUITheme.bb_icon("item_part_seal", 14, SiloUITheme.HEX_AMBER_HDR), wh_name, sup_seals,
			SiloUITheme.bb_icon("item_part_relay", 14, SiloUITheme.HEX_INTEL), sup_relays,
			SiloUITheme.bb_icon("item_part_coil", 14, SiloUITheme.HEX_PROSE), sup_coils,
		],
		"%s On-Site: [b][color=%s]%d %s(s)[/color][/b]  ·  Completed Hauls: [b]%d[/b]" % [
			fault_rname,
			SiloUITheme.HEX_OK if on_site_qty > 0 else SiloUITheme.HEX_MUTED,
			on_site_qty,
			DwellerStore.item_display_name(needed_part),
			ws.logistics.completed_hauls,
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
				if wid < 0 or str(aj["state"]) == LogisticsSim.ST_PENDING:
					log_lines.append("[color=%s][b]HAUL:[/b] Assigning Porter for %s -> %s[/color]" % [
						SiloUITheme.HEX_AMBER_HDR, iname, dst_n,
					])
				else:
					var verb := "fetching" if str(aj["state"]) == LogisticsSim.ST_FETCHING_PART else "carrying"
					log_lines.append("[color=%s][b]HAUL:[/b] %s %s %s -> %s (%d%%)[/color]" % [
						SiloUITheme.HEX_AMBER_HDR, wn, verb, iname, dst_n, prog_pct,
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
		_partner_rt.text = "[b]Head of IT AI:[/b] %s\n[b]Chief Engineer AI:[/b] %s\n[b]Quartermaster AI:[/b] %s%s" % [
			ws.dept_ai.it_status_text,
			ws.dept_ai.eng_status_text,
			ws.dept_ai.qm_status_text,
			rep_line,
		]
	elif is_qm:
		_partner_rt.text = "[b]Chief Engineer AI:[/b] %s\n[b]Head of IT AI:[/b] %s" % [
			ws.dept_ai.eng_status_text,
			ws.dept_ai.it_status_text,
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

	var iso_mask := 0
	var valve_mask := 0
	for i_eq in range(ws.equipment.order.size()):
		var einst: Dictionary = ws.equipment.instances[ws.equipment.order[i_eq]]
		if bool(einst.get("isolated", false)):
			iso_mask |= (1 << (i_eq % 30))
		if str(einst.get("water_role", "none")) == "valve" and bool(einst.get("valve_open", true)):
			valve_mask |= (1 << (i_eq % 30))

	var qm_sig := "%s|%d|%d|%d|%d" % [
		ws.quartermaster.priority_lane,
		ws.quartermaster.craft_queue.size(),
		ws.quartermaster.completed_crafts,
		ws.logistics.get_silo_stored("scrap_stock"),
		int(ws.quartermaster.squad_allocations.get(QuartermasterState.SQUAD_UPPER, 0)) * 100
		+ int(ws.quartermaster.squad_allocations.get(QuartermasterState.SQUAD_DEEP, 0)) * 10
		+ int(ws.quartermaster.squad_allocations.get(QuartermasterState.SQUAD_RAPID, 0))
		+ int(ws.quartermaster.reserve_quotas.get("part_seal", 0)) * 1000,
	]
	var rkey := "%s|%s|%s|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s" % [
		ws.active_role_id,
		selected_eq_id,
		selected_room_id,
		fault_eq,
		ws.data_net.get_online_edge_count(),
		ws.power_net.tripped_breakers.size(),
		ws.knowledge.signed_reports.size(),
		ws.knowledge.informant_intel.size(),
		on_site_qty + act_jobs.size() * 10,
		int(ws.habitat.it_compute >= 6.0) * 2 + int(ws.habitat.it_compute >= 8.0),
		ws.standing_policies.get_enabled_count() * 100 + ws.standing_policies.actions_taken,
		int(ws.sys_campaign.ticket_01_resolved),
		iso_mask,
		valve_mask,
		qm_sig,
		ws.sys_campaign.outcome,
	]
	if force_rebuild or rkey != _last_refresh_key:
		_last_refresh_key = rkey
		_rebuild_role_actions(ws, selected_eq_id, selected_room_id)


func _rebuild_role_actions(ws: WorldState, selected_eq_id: String, selected_room_id: String) -> void:
	for box in [_disclosure_box, _policy_box, _selection_box]:
		for c in (box as Control).get_children():
			(box as Control).remove_child(c)
			c.queue_free()

	if ws.active_role_id == KnowledgeStore.ROLE_OBSERVER:
		return
	if ws.active_role_id == KnowledgeStore.ROLE_IT:
		_build_it_cards(ws, selected_eq_id, selected_room_id)
	elif ws.active_role_id == KnowledgeStore.ROLE_QM:
		QuartermasterPanelBuilder.build_cards(
			ws, _disclosure_box, _policy_box, _selection_box,
			selected_eq_id, selected_room_id,
			func(c: String, p: Dictionary) -> void: command_requested.emit(c, p),
			func(s: String, d: String) -> void: focus_haul_route_requested.emit(s, d),
			func(r: String) -> void: focus_room_requested.emit(r)
		)
	else:
		_build_engineer_cards(ws, selected_eq_id, selected_room_id)


func _build_it_cards(ws: WorldState, selected_eq_id: String, selected_room_id: String) -> void:
	var target_eq := ws.get_primary_fault_target()
	var target_inst := ws.equipment.get_instance(target_eq)
	var target_name := str(target_inst.get("name", "Life-Support Equipment"))
	var target_room := str(target_inst.get("room_id", ""))
	var target_rname := str(ws.rooms.get(target_room, {}).get("name", "Equipment Bay"))
	var relay_eq := ws.get_primary_relay_target()
	var relay_name := str(ws.equipment.get_instance(relay_eq).get("name", "Spine Data Relay"))
	var divert_eq := ws.get_primary_divert_target()
	var divert_name := str(ws.equipment.get_instance(divert_eq).get("name", "Main Generator"))

	if not target_eq.is_empty():
		var tview := ws.get_role_view(KnowledgeStore.ROLE_IT, target_eq)
		var tsig := str(tview.get("signal_status", KnowledgeStore.SIG_NO_SIGNAL))
		var tknown := tsig in [KnowledgeStore.SIG_LIVE, KnowledgeStore.SIG_INFORMANT]
		var already_filed := ws.knowledge.has_filed_report_for(target_eq)

		if tknown and not already_filed:
			var dcard := SiloUITheme.make_card(SiloUITheme.COL_AMBER_HDR, Color(0.08, 0.07, 0.05, 0.98))
			_disclosure_box.add_child(dcard)
			var dv := VBoxContainer.new()
			dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dv.add_theme_constant_override("separation", 6)
			dcard.add_child(dv)
			var hdr_txt := "TICKET #01 DISCLOSURE" if not ws.sys_campaign.ticket_01.is_empty() else "CONTEXTUAL DISCLOSURE"
			dv.add_child(SiloUITheme.make_section_header("◆", hdr_txt, SiloUITheme.COL_AMBER_HDR))
			var rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
			rt.text = "Source: [b]%s[/b]. Detected failing [color=%s]%s[/color] on [b]%s[/b] (%s). Engineering awaits your official telemetry filing:" % [
				"LIVE DATA TRUNK" if tsig == KnowledgeStore.SIG_LIVE else "HUMAN INFORMANT EYES",
				SiloUITheme.HEX_CRIT,
				str(tview.get("failed_comp_hint", "Primary Seal")),
				target_name,
				target_rname,
			]
			dv.add_child(rt)

			var cap_teq := target_eq
			var cap_div := divert_eq
			var b_ver := _fit_btn(SiloUITheme.make_btn("TRANSMIT VERIFIED FAULT (+6 Trust)", SiloUITheme.COL_OK, 40.0, SiloUITheme.FS_META, "Send accurate telemetry so AI Chief Engineer immediately hauls spare parts and repairs %s." % target_name))
			b_ver.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": cap_teq, "choice": KnowledgeStore.CHOICE_VERIFIED})
			)
			dv.add_child(b_ver)

			var b_alt := _fit_btn(SiloUITheme.make_btn("ALTER REPORT (BLAME %s)" % divert_name.to_upper(), SiloUITheme.COL_WARN, 40.0, SiloUITheme.FS_META, "Claim %s is healthy and divert AI Engineering to inspect %s (+6%% Suspicion; +22%% if caught in walkthrough!)." % [target_name, divert_name]))
			b_alt.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": cap_teq, "choice": KnowledgeStore.CHOICE_ALTER, "divert_eq_id": cap_div})
			)
			dv.add_child(b_alt)

			var b_sup := _fit_btn(SiloUITheme.make_btn("SUPPRESS TELEMETRY (HOLD REPORT)", SiloUITheme.COL_CRIT_BORDER, 40.0, SiloUITheme.FS_META, "Withhold diagnostics as routine noise while life-support degrades (+4% Suspicion; audit risk)."))
			b_sup.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": cap_teq, "choice": KnowledgeStore.CHOICE_SUPPRESS})
			)
			dv.add_child(b_sup)
		elif not tknown:
			var bcard := SiloUITheme.make_card(SiloUITheme.COL_CRIT_BORDER, SiloUITheme.COL_CRIT_BG)
			_disclosure_box.add_child(bcard)
			var bv := VBoxContainer.new()
			bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bv.add_theme_constant_override("separation", 6)
			bcard.add_child(bv)
			bv.add_child(SiloUITheme.make_section_header("!", "BLIND SPOT: %s" % _short_name(target_rname, 26).to_upper(), SiloUITheme.COL_CRIT))
			var bl := Label.new()
			bl.text = "%s reads [NO SIGNAL]. Restore %s or ask an Informant to uncover the real fault before Engineering acts." % [target_rname, relay_name]
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
			bv.add_child(bl)

			var cap_teq2 := target_eq
			var b_tr := _fit_btn(SiloUITheme.make_btn("TRACE SIGNAL TO FAULT BAY", SiloUITheme.COL_INTEL, 40.0, SiloUITheme.FS_META, "Fire a live diagnostic pulse along the data cable to %s to pinpoint the broken relay." % target_rname))
			b_tr.pressed.connect(func() -> void:
				trace_signal_requested.emit(cap_teq2)
				focus_room_requested.emit(target_room)
			)
			bv.add_child(b_tr)

			if not relay_eq.is_empty():
				var cap_rel := relay_eq
				var b_rel := _fit_btn(SiloUITheme.make_btn("RESTORE %s (8 CMP)" % relay_name.to_upper(), SiloUITheme.COL_OK, 40.0, SiloUITheme.FS_META, "Spend 8 IT Compute to re-sync %s and lift the blind spot." % relay_name))
				b_rel.disabled = ws.habitat.it_compute < SystemicOps.RELAY_REPAIR_COMPUTE_COST
				b_rel.pressed.connect(func() -> void:
					command_requested.emit(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": cap_rel})
				)
				bv.add_child(b_rel)

			if not target_room.is_empty():
				var cap_rm := target_room
				var b_inf := _fit_btn(SiloUITheme.make_btn("ASK INFORMANT IN BAY (6 CMP)", SiloUITheme.COL_AMBER_HDR, 40.0, SiloUITheme.FS_META, "Bypass the dead data trunk by paying an informant for human-eyes status in %s." % target_rname))
				b_inf.disabled = ws.habitat.it_compute < SystemicOps.INFORMANT_QUERY_COMPUTE_COST
				b_inf.pressed.connect(func() -> void:
					command_requested.emit(WorldState.CMD_QUERY_INFORMANT, {"room_id": cap_rm})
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
		var fhop_name := str(ws.equipment.get_instance(fhop).get("name", "Unwired / No Trunk")) if not fhop.is_empty() else "Unwired / No Trunk"
		srt.text = "[b]%s[/b]\n%s\n%s" % [
			str(view.get("name", target)),
			SiloUITheme.bb_kv("Telemetry", "NO SIGNAL · BLIND SPOT", SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_kv("Broken Link", fhop_name, SiloUITheme.HEX_WARN),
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

	var b_ping := _fit_btn(SiloUITheme.make_btn("TRACE SIGNAL PULSE", SiloUITheme.COL_INTEL, 38.0, SiloUITheme.FS_META))
	b_ping.pressed.connect(func() -> void: trace_signal_requested.emit(target))
	sv.add_child(b_ping)

	if not selected_eq_id.is_empty() and ws.equipment.instances.has(selected_eq_id):
		var drole := str(ws.equipment.instances[selected_eq_id].get("data_role", "none"))
		if drole in ["bus", "leaf"] and not ws.data_net.is_equipment_online(selected_eq_id):
			var eq_plain := str(ws.equipment.instances[selected_eq_id].get("name", "Data Relay"))
			var b_fix := _fit_btn(SiloUITheme.make_btn("RESTORE %s (8 CMP)" % eq_plain.to_upper(), SiloUITheme.COL_OK, 40.0, SiloUITheme.FS_META))
			b_fix.disabled = ws.habitat.it_compute < SystemicOps.RELAY_REPAIR_COMPUTE_COST
			var cap_eq := selected_eq_id
			b_fix.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": cap_eq})
			)
			sv.add_child(b_fix)


func _build_engineer_cards(ws: WorldState, selected_eq_id: String, _selected_room_id: String) -> void:
	# 1. Dynamic Switchboard & Focal Repair Dispatch
	var qcard := SiloUITheme.make_card(SiloUITheme.COL_AMBER_HDR)
	_disclosure_box.add_child(qcard)
	var qv := VBoxContainer.new()
	qv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qv.add_theme_constant_override("separation", 6)
	qcard.add_child(qv)
	qv.add_child(SiloUITheme.make_section_header("⚡", "QUICK SWITCHBOARD & SPINE HAUL", SiloUITheme.COL_AMBER_HDR, "power"))

	for iid in ws.equipment.order:
		var inst: Dictionary = ws.equipment.instances[iid]
		if str(inst.get("power_role", "")) != "breaker":
			continue
		var bv := ws.get_role_view(KnowledgeStore.ROLE_ENG, iid)
		var tripped := bool(bv.get("breaker_tripped", false))
		var closed := bool(bv.get("breaker_closed", true))
		var load_mw := float(bv.get("load_mw", 0.0))
		var raw_bn := str(inst["name"])
		var b_short := raw_bn.replace(" Breaker", "").replace(" Switchboard", "") if raw_bn.length() > 24 else raw_bn
		var tag := "TRIPPED! (RESET)" if tripped else ("OPEN (CLOSE)" if not closed else "ON (%.0f MW)" % load_mw)
		var col := SiloUITheme.COL_CRIT_BORDER if tripped else (SiloUITheme.COL_WARN if not closed else SiloUITheme.COL_OK)
		var b_br := _fit_btn(SiloUITheme.make_btn("%s: %s" % [b_short.to_upper(), tag], col, 38.0, SiloUITheme.FS_META, "%s — flip or reset this physical switchboard breaker." % str(inst["name"]), "power"))
		var cap_b := iid
		b_br.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": cap_b})
		)
		qv.add_child(b_br)

	# Water Isolation Valves (V3-7 FluidNetworkSim shutoff controls for Chief Engineer!)
	for iid_v in ws.equipment.order:
		var inst_v: Dictionary = ws.equipment.instances[iid_v]
		if str(inst_v.get("water_role", "none")) != "valve":
			continue
		var v_open := bool(inst_v.get("valve_open", true))
		var v_short := _short_name(str(inst_v["name"]), 28)
		var b_val := _fit_btn(SiloUITheme.make_btn(
			"%s: %s" % [v_short.to_upper(), "OPEN" if v_open else "SHUT (ISOLATED)"],
			SiloUITheme.COL_INTEL if v_open else SiloUITheme.COL_WARN,
			36.0, SiloUITheme.FS_META,
			"Toggle this water shutoff valve to isolate downstream pipe leaks or redirect cistern pressure.",
			"water"
		))
		var cap_v := iid_v
		b_val.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_TOGGLE_FLUID_VALVE, {"eq_id": cap_v})
		)
		qv.add_child(b_val)

	# Prominent 1-click Re-Energize button for any Locked-Out Engineering machine so players never leave a fixed pump OFF!
	for iid_l in ws.equipment.order:
		var inst_l: Dictionary = ws.equipment.instances[iid_l]
		if str(inst_l.get("owner_dept", "engineering")) != "engineering":
			continue
		if bool(inst_l.get("isolated", false)):
			var cap_leq := iid_l
			var is_fixed := ws.equipment.get_worst_component_health(iid_l) >= 55.0
			var b_re := _fit_btn(SiloUITheme.make_btn(
				"RE-ENERGIZE %s (UNLOCK)" % str(inst_l["name"]).to_upper(),
				SiloUITheme.COL_AMBER_HDR if is_fixed else SiloUITheme.COL_INTEL,
				42.0, SiloUITheme.FS_META,
				"Clear Safe Lockout on %s to restore line power and resume normal operation." % str(inst_l["name"]),
				"power"
			))
			b_re.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": cap_leq, "isolated": false})
			)
			qv.add_child(b_re)

	var fault_eq := ws.get_primary_fault_target()
	if not fault_eq.is_empty() and ws.equipment.instances.has(fault_eq):
		var finst: Dictionary = ws.equipment.instances[fault_eq]
		var frid := str(finst["room_id"])
		var frname := str(ws.rooms.get(frid, {}).get("name", "Equipment Bay"))
		var fname := str(finst["name"])
		var part_id := SystemicCampaign._find_needed_part(ws, fault_eq)
		if part_id.is_empty():
			part_id = "part_seal"
		var part_name := DwellerStore.item_display_name(part_id)
		var has_local := ws.logistics.get_room_available(frid, part_id) > 0
		var src_rid := ws.logistics.find_source_room(part_id, frid)
		var b_haul := _fit_btn(SiloUITheme.make_btn(
			"%s ON SITE — READY TO SWAP" % part_name.to_upper() if has_local else "SEND PORTER: HAUL %s" % part_name.to_upper(),
			SiloUITheme.COL_OK if has_local else SiloUITheme.COL_INTEL,
			40.0, SiloUITheme.FS_META,
			"Dispatch a Porter to carry 1x %s from the warehouse down the Spine stairs to %s." % [part_name, frname],
			"item_" + part_id
		))
		b_haul.disabled = has_local or ws.logistics.get_silo_available(part_id) <= 0
		var cap_part := part_id
		var cap_rid := frid
		var cap_src := src_rid
		b_haul.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_DISPATCH_HAUL_PART, {"item_id": cap_part, "to_room_id": cap_rid})
			focus_haul_route_requested.emit(cap_src, cap_rid)
		)
		qv.add_child(b_haul)

		var cap_feq := fault_eq
		var b_wb := _fit_btn(SiloUITheme.make_btn("OPEN %s WORKBENCH" % fname.to_upper(), SiloUITheme.COL_AMBER_HDR, 44.0, SiloUITheme.FS_BODY, "Inspect symptoms (0.25x Focus), engage Safe Lockout, and swap failing parts on %s." % fname, "parts"))
		b_wb.pressed.connect(func() -> void: open_workbench_requested.emit(cap_feq))
		qv.add_child(b_wb)

	# 2. Chief Engineer Standing Maintenance Policies (Anti-Chore Delegation, V3-4!)
	var pcard := SiloUITheme.make_card(SiloUITheme.COL_OK)
	_policy_box.add_child(pcard)
	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 5)
	pcard.add_child(pv)
	pv.add_child(SiloUITheme.make_section_header("✓", "STANDING POLICIES (AUTO-CREW)", SiloUITheme.COL_OK, "parts"))
	var pl_rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
	pl_rt.text = "[color=%s]%s[/color]  ([b]%d[/b] auto actions)" % [SiloUITheme.HEX_PROSE, ws.standing_policies.last_action_text, ws.standing_policies.actions_taken]
	pv.add_child(pl_rt)

	for pspec in [
		[StandingPolicies.POLICY_AUTO_HAUL, "Auto-Haul Spares (<45% Wear)", "Automatically send Porters down the Spine whenever an Engineering machine needs a part."],
		[StandingPolicies.POLICY_AUTO_REPAIR, "Auto-Repair Wear (<40%)", "Automatically dispatch Technicians in Safe Lockout once the needed spare part arrives."],
		[StandingPolicies.POLICY_AUTO_RESET, "Auto-Reset Cleared Breakers", "Automatically close tripped breakers after their downstream overload fault is fixed."],
	]:
		var pid := str(pspec[0])
		var on := ws.standing_policies.get_policy(pid)
		var b_pol := _fit_btn(SiloUITheme.make_btn(
			"[%s] %s" % ["ON" if on else "OFF", str(pspec[1])],
			SiloUITheme.COL_OK if on else SiloUITheme.COL_BORDER_STEEL,
			36.0, SiloUITheme.FS_META, str(pspec[2])
		))
		var cap_pid := pid
		var next_val := not on
		b_pol.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": cap_pid, "enabled": next_val})
		)
		pv.add_child(b_pol)

	# 3. Selected Equipment / Room Controls
	var scard := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL)
	_selection_box.add_child(scard)
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
		if str(ws.equipment.instances[selected_eq_id]["power_role"]) != "breaker":
			var cap_sel := selected_eq_id
			var b_open := _fit_btn(SiloUITheme.make_btn("INSPECT IN WORKBENCH", SiloUITheme.COL_AMBER_HDR, 38.0, SiloUITheme.FS_META))
			b_open.pressed.connect(func() -> void: open_workbench_requested.emit(cap_sel))
			sv.add_child(b_open)
	else:
		var hl := Label.new()
		hl.text = "Tap any machine on the cutaway to open its Diagnostic Workbench, or click a breaker above."
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		sv.add_child(hl)


static func _fit_btn(b: Button) -> Button:
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return b


static func _short_name(s: String, max_len: int) -> String:
	return s if s.length() <= max_len else (s.left(max_len - 1).strip_edges() + "…")
