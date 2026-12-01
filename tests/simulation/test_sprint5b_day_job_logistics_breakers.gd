extends RefCounted
## Sprint 5B Verification Suite:
## - Recurring multi-department IT tickets & Multi-Front Oversight Neglect pressure
## - Spine Congestion, Porter Fatigue & BIAS_REST stand-down recovery
## - Sub-Sector Tier Power Breakers & IT Core Overclock MW coupling
## - Rival Signature Audit Probes (Scrub / Deflect / Admit) & Canary Wiretap Traps
## - Atomic Save/Load preservation & 30-cycle First Watch active-vs-passive gate

func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")
	var chains_cfg := _load_json("res://data/event_chains.json")
	var camp_cfg := _load_json("res://data/campaign_config.json")
	var inc_cfg := _load_json("res://data/it_incidents.json")

	# 1. Recurring Day-Job Cadence (2.6 cycles @ 4x = ~312 steps), Multi-Front Neglect Pressure & Honest Clearance
	var ws := WorldState.new(551)
	ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	ws.habitat.it_compute = 100.0
	ws.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_HONEST})
	ws.step_fixed(0.20)
	ctx.assert_eq(str(ws.it_ops.active_incident.get("state", "")), ITOperations.STATE_RESOLVED, "Ticket #01 resolves cleanly before recurring cadence begins")

	ws.clock.set_speed(4.0)
	for _t in range(380):
		ws.step_fixed(0.20)
		if str(ws.it_ops.active_incident.get("kind", "")) == ITOperations.KIND_RECURRING:
			break
	ctx.assert_eq(str(ws.it_ops.active_incident.get("kind", "")), ITOperations.KIND_RECURRING, "Recurring IT ticket spawns cleanly on configured cadence")
	ctx.assert_eq(str(ws.it_ops.active_incident.get("id", "")), "badge_ration_sync", "First recurring ticket opens Badge & Ration Sync")

	# Let 2 distinct departments expire to trigger Multi-Front Oversight Pressure (~8.8 cycles @ 4x = ~1060 steps)
	# Keep baseline water calm while testing recurring ticket neglect specifically
	for _t in range(1400):
		ws.habitat.machines["l06_water_reservoir_tanks"]["wear"] = 20.0
		ws.habitat.civil_unrest = minf(ws.habitat.civil_unrest, 55.0)
		ws.step_fixed(0.20)
		if ws.it_ops.get_total_neglect_fronts() >= 2:
			break
	ctx.assert_true(ws.it_ops.get_total_neglect_fronts() >= 2, "Ignoring 2 recurring tickets opens >= 2 departmental neglect fronts")

	var susp_neg := ws.habitat.it_suspicion
	var unr_neg := ws.habitat.civil_unrest
	for _t in range(60):
		ws.habitat.civil_unrest = minf(ws.habitat.civil_unrest, 85.0)
		ws.step_fixed(0.20)
	ctx.assert_true(ws.habitat.it_suspicion > susp_neg or ws.habitat.civil_unrest > unr_neg, "Multi-front neglect pressure actively escalates Suspicion/Unrest")

	# Spawn next recurring ticket and file Honestly to clear a neglect front
	for _t in range(420):
		ws.habitat.machines["l06_water_reservoir_tanks"]["wear"] = 20.0
		ws.habitat.civil_unrest = minf(ws.habitat.civil_unrest, 55.0)
		if str(ws.it_ops.active_incident.get("kind", "")) == ITOperations.KIND_RECURRING and str(ws.it_ops.active_incident.get("state", "")) == ITOperations.STATE_ACTIVE:
			break
		ws.step_fixed(0.20)
	var fronts_before := ws.it_ops.get_total_neglect_fronts()
	ws.habitat.it_compute = 100.0
	ws.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_HONEST})
	ws.step_fixed(0.20)
	ctx.assert_true(ws.it_ops.recurring_resolved_count >= 1 and ws.it_ops.get_total_neglect_fronts() < fronts_before, "Honest recurring filing clears an active neglect front cleanly")
	ws.dispose()

	# 2. Spine Congestion, Porter Fatigue & BIAS_REST Recovery (0 Suspicion)
	var lws := WorldState.new(552)
	lws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg)
	lws.clock.set_speed(4.0)
	lws.habitat.it_compute = 100.0
	lws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_A})
	for _t in range(360): # 3.0 cycles
		lws.step_fixed(0.20)
	ctx.assert_true(lws.habitat.spine_congestion_pct > 0.0, "Cross-floor commuters drive live Spine congestion percentage")
	ctx.assert_true(lws.habitat.porter_fatigue_pct > 25.0, "Heavy Porter bias steadily builds Porter Fatigue")

	lws.habitat.porter_fatigue_pct = 72.0
	var susp_pre_rest := lws.habitat.it_suspicion
	lws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_REST})
	lws.step_fixed(0.20)
	ctx.assert_eq(lws.habitat.porter_bias, HabitatSim.BIAS_REST, "CMD_SET_ALGO_BIAS accepts BIAS_REST (mode 3) for Porters cleanly")
	ctx.assert_true(lws.habitat.it_suspicion <= susp_pre_rest + 0.01, "Setting Porters to BIAS_REST adds 0 upfront Suspicion")
	for _t in range(150): # 1.25 cycles -> -22.5% recovery
		lws.step_fixed(0.20)
	ctx.assert_true(lws.habitat.porter_fatigue_pct < 55.0, "BIAS_REST rapidly recovers Porter Fatigue on The Spine")
	lws.dispose()

	# 3. Sub-Sector Tier Breakers & 4. IT Core Overclock
	var pws := WorldState.new(553)
	pws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg)
	pws.step_fixed(0.20) # Compute true Cycle-1 MW baseline (108.55 MW)
	pws.habitat.it_compute = 100.0
	var dem_before := pws.habitat.power_demand_mw
	var cn_loy_before := float(pws.heads.get_head("council")["loyalty"])
	pws.enqueue_command(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": "crown_nonessential"})
	pws.step_fixed(0.20)
	ctx.assert_true(bool(pws.habitat.tier_breakers_cut.get("crown_nonessential", false)), "Tier Breaker cut records crown_nonessential active")
	ctx.assert_eq(pws.get_room_power_state("l01_crown_cafeteria"), WorldState.POWER_BLACKOUT, "Tier Breaker plunges target tier rooms into POWER_BLACKOUT")
	ctx.assert_true(pws.habitat.power_demand_mw < dem_before - 2.0, "Tier Breaker lowers global Silo MW demand")

	pws.clock.set_speed(4.0)
	for _t in range(80): # ~0.67 cycles -> drains ~2.3% Council Loyalty
		pws.step_fixed(0.20)
	ctx.assert_true(float(pws.heads.get_head("council")["loyalty"]) < cn_loy_before - 1.5, "Sustained Crown tier blackout drains Council Loyalty")

	# Restore tier breaker cleanly, then confirm coupled Tier Breaker + Overclock flow!
	pws.habitat.it_compute = 100.0
	pws.enqueue_command(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": "crown_nonessential"})
	pws.step_fixed(0.20)
	ctx.assert_true(not bool(pws.habitat.tier_breakers_cut.get("crown_nonessential", false)), "Second tier breaker toggle clears blackout cleanly")
	ctx.assert_eq(pws.get_room_power_state("l01_crown_cafeteria"), WorldState.POWER_POWERED, "Restored tier returns Crown rooms to POWER_POWERED")

	# Advance to Work Shift so Generator crew reaches stations, then cut 2 non-essential Tier Breakers -> >= 6.0 MW surplus!
	for _t in range(40):
		pws.step_fixed(0.20)
	pws.habitat.machines["l09_main_generator_cavern"]["wear"] = 0.0
	pws.habitat.it_compute = 30.0
	pws.enqueue_command(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": "crown_nonessential"})
	pws.enqueue_command(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": "mid_hab"})
	pws.enqueue_command(WorldState.CMD_TOGGLE_IT_OVERCLOCK, {})
	var it_wear0 := float(pws.habitat.machines["l03_it_core"]["wear"])
	var saw_overclock_active := false
	for _t in range(120): # 1.0 full cycle under Overclock
		pws.step_fixed(0.20)
		if pws.habitat.overclock_active_now:
			saw_overclock_active = true
	ctx.assert_true(saw_overclock_active, "IT Core Overclock activates once Tier Breakers free >= 6.0 MW surplus")
	var it_wear_oc := float(pws.habitat.machines["l03_it_core"]["wear"])
	ctx.assert_true(it_wear_oc > it_wear0 + 2.0, "Overclock noticeably accelerates wear on l03_it_core")
	pws.enqueue_command(WorldState.CMD_TOGGLE_IT_OVERCLOCK, {})
	pws.step_fixed(0.20)
	ctx.assert_true(not pws.habitat.it_overclock_enabled and not pws.habitat.overclock_active_now, "Overclock disengages cleanly")
	pws.dispose()

	# 5. Rival Signature Audit Probes (Scrub / Deflect / Admit)
	var cws := WorldState.new(554)
	cws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	cws.habitat.it_compute = 100.0
	cws.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_ALTER})
	cws.step_fixed(0.20)
	cws.habitat.it_suspicion = 38.0
	cws.step_fixed(0.20)
	ctx.assert_true(not cws.counter_esp.active_probe.is_empty(), "Falsified report + >=32% Suspicion launches Signature Audit Probe")

	ctx.assert_true(not cws.counter_esp.resolve_probe(cws, CounterEspionage.ACTION_SCRUB), "SCRUB TRAIL is locked until Vault Layer 1 Spoof protocol is decrypted")
	cws.campaign.unlocked_protocols[CampaignDirector.PROTO_SPOOF] = true
	var p_dept := str(cws.counter_esp.active_probe.get("probing_dept", "engineering"))
	var loy_pre_scrub := float(cws.heads.get_head(p_dept)["loyalty"])
	var susp_pre_scrub := cws.habitat.it_suspicion
	cws.enqueue_command(WorldState.CMD_COUNTER_AUDIT_PROBE, {"action": CounterEspionage.ACTION_SCRUB})
	cws.step_fixed(0.20)
	ctx.assert_true(cws.counter_esp.active_probe.is_empty() and cws.counter_esp.probes_resolved == 1, "CMD_COUNTER_AUDIT_PROBE scrub clears probe cleanly")
	ctx.assert_true(cws.habitat.it_suspicion > susp_pre_scrub + 2.0 and float(cws.heads.get_head(p_dept)["loyalty"]) >= loy_pre_scrub - 0.5, "Scrubbing audit trail spares Head loyalty at +3.5 Suspicion cost")

	cws.campaign.unlocked_protocols[CampaignDirector.PROTO_WIRETAP] = true
	cws.counter_esp._probe_cooldown = 0.0
	cws.habitat.it_suspicion = 56.0
	cws.step_fixed(0.20)
	ctx.assert_true(not cws.counter_esp.active_probe.is_empty(), "High Suspicion >=50% launches spot Signature Audit Probe")
	var def_dept := str(cws.counter_esp.active_probe.get("probing_dept", "security"))
	var loy_pre_def := float(cws.heads.get_head(def_dept)["loyalty"])
	cws.enqueue_command(WorldState.CMD_COUNTER_AUDIT_PROBE, {"action": CounterEspionage.ACTION_DEFLECT})
	cws.step_fixed(0.20)
	ctx.assert_true(cws.counter_esp.active_probe.is_empty() and float(cws.heads.get_head(def_dept)["loyalty"]) < loy_pre_def - 8.0, "DEFLECT clears probe at probing Head loyalty cost (-12)")

	cws.counter_esp._probe_cooldown = 0.0
	cws.habitat.it_suspicion = 56.0
	cws.step_fixed(0.20)
	var susp_pre_adm := cws.habitat.it_suspicion
	cws.enqueue_command(WorldState.CMD_COUNTER_AUDIT_PROBE, {"action": CounterEspionage.ACTION_ADMIT})
	cws.step_fixed(0.20)
	ctx.assert_true(cws.counter_esp.active_probe.is_empty() and cws.habitat.it_suspicion > susp_pre_adm + 6.0, "ADMIT DRIFT clears probe cleanly at +9.0 Suspicion slap")

	# 6. Canary Wiretap Trap + Safe Pull (CMD_CANCEL_WIRETAP)
	cws.habitat.it_compute = 100.0
	cws.habitat.it_suspicion = 62.0
	cws.enqueue_command(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l02_security_hq"})
	cws.step_fixed(0.20)
	ctx.assert_true(cws.vault.wiretaps.has("l02_security_hq"), "Wiretap installs on l02_security_hq")
	cws.clock.set_speed(4.0)
	for _t in range(25): # ~0.21 cycles -> ~0.13 canary risk
		cws.step_fixed(0.20)
	ctx.assert_true(float(cws.vault.wiretaps["l02_security_hq"].get("canary_risk", 0.0)) > 0.05, "High suspicion accumulates Canary Wiretap risk")
	cws.enqueue_command(WorldState.CMD_CANCEL_WIRETAP, {"room_id": "l02_security_hq"})
	cws.step_fixed(0.20)
	ctx.assert_true(not cws.vault.wiretaps.has("l02_security_hq") and cws.counter_esp.canary_trips == 0, "CMD_CANCEL_WIRETAP pulls compromised tap safely before canary trips")

	cws.enqueue_command(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l01_crown_cafeteria"})
	for _t in range(240): # 2.0 cycles -> 0.65/cyc hits 100% risk
		cws.step_fixed(0.20)
		if cws.counter_esp.canary_trips > 0:
			break
	ctx.assert_true(cws.counter_esp.canary_trips >= 1 and not cws.vault.wiretaps.has("l01_crown_cafeteria"), "Unpulled compromised wiretap trips rival canary decoy cleanly")

	# 7. Atomic Save/Load preservation across all Sprint 5B fields
	cws.habitat.porter_fatigue_pct = 44.5
	cws.habitat.it_compute = 100.0
	cws.enqueue_command(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": "deep_dorms"})
	cws.enqueue_command(WorldState.CMD_TOGGLE_IT_OVERCLOCK, {})
	cws.step_fixed(0.20)
	var s5b_path := "user://saves/test_sprint5b_state.json"
	ctx.assert_true(SaveManager.save_to_file(cws, s5b_path), "SaveManager saves Sprint 5B state atomically")
	var cws_copy := WorldState.new(111)
	cws_copy.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg)
	ctx.assert_true(SaveManager.load_from_file(cws_copy, s5b_path), "SaveManager loads Sprint 5B snapshot cleanly")
	ctx.assert_eq(cws_copy.compute_state_signature(), cws.compute_state_signature(), "Save/Load preserves full Sprint 5B signature bit-exact")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s5b_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s5b_path + ".bak"))
	cws.dispose()
	cws_copy.dispose()

	# 8. 30-Cycle First Watch Active Strategy vs Passive Neglect Contrast
	var passive_ws := WorldState.new(556)
	passive_ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	passive_ws.clock.set_speed(4.0)
	for _t in range(4200):
		passive_ws.step_fixed(0.25)
		if passive_ws.habitat.outcome != HabitatSim.OUTCOME_ACTIVE or passive_ws.clock.total_cycles >= 30:
			break
	ctx.assert_true(passive_ws.habitat.outcome != HabitatSim.OUTCOME_VICTORY, "Completely passive play with neglected IT tickets does not coast to victory")
	passive_ws.dispose()

	var active_ws := WorldState.new(557)
	active_ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	active_ws.clock.set_speed(4.0)
	var active_ticks := 0
	while active_ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and active_ws.clock.total_cycles < 30 and active_ticks < 4500:
		if active_ticks % 8 == 0:
			_drive_active_5b_player(active_ws)
		active_ws.step_fixed(0.25)
		active_ticks += 1
	ctx.assert_eq(active_ws.habitat.outcome, HabitatSim.OUTCOME_VICTORY, "Active IT counterplay + honest day-job handling wins First Watch Cycle 30 campaign")
	active_ws.dispose()


func _drive_active_5b_player(ws: WorldState) -> void:
	var cmp := ws.habitat.it_compute
	if str(ws.it_ops.active_incident.get("state", "")) == ITOperations.STATE_ACTIVE and cmp >= 12.0:
		ws.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_HONEST})
		return
	if not ws.counter_esp.active_probe.is_empty():
		ws.enqueue_command(WorldState.CMD_COUNTER_AUDIT_PROBE, {"action": CounterEspionage.ACTION_SCRUB if (ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF) and cmp >= 16.0) else CounterEspionage.ACTION_ADMIT})
		return
	if ws.habitat.porter_fatigue_pct >= 62.0 and ws.habitat.porter_bias != HabitatSim.BIAS_REST:
		ws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_REST})
		return
	if ws.habitat.porter_fatigue_pct <= 15.0 and ws.clock.total_cycles >= 8 and ws.habitat.porter_bias != HabitatSim.BIAS_A and cmp >= 12.0:
		ws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_A})
		return
	if not ws.vault.active_topside_dilemma.is_empty() and cmp >= 14.0:
		ws.enqueue_command(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "filter"})
		return
	if not ws.network.agitators.is_empty() and cmp >= 20.0:
		var ag_id: int = int(ws.network.agitators.keys()[0])
		ws.enqueue_command(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": ag_id, "action": "coopt"})
		return
	if not ws.vault.relics.is_empty() and cmp >= 8.0:
		ws.enqueue_command(WorldState.CMD_RELIC_ACTION, {"relic_id": int(ws.vault.relics[0]["id"]), "action": "barter" if ws.habitat.civil_unrest >= 25.0 else "suppress"})


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}
