extends RefCounted
## Sprint 6 Verification Suite:
## - Non-reset Succession Baggage & Director Perks (Ghost Archivist, Field Handler, Systems Architect)
## - Generational Cold-Case Resurfacing (Buried Dossiers & Falsified Reports) & Suppression/Disown/Own
## - Department Coalitions (Deep Compact, Order Bloc, Civic Front) & Broker/Splinter/Concede
## - Shadow Disloyalty (Reassure / Purge / Whistleblower Defection)
## - Informant Owed Favors, Security Mole Flip, Badge Audit & Disinfo Sting
## - Difficulty Presets (500/800/1200 Pop, Custom Seeds), Atomic Save/Load & 30-Cycle Director Balance

func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")
	var chains_cfg := _load_json("res://data/event_chains.json")
	var camp_cfg := _load_json("res://data/campaign_config.json")
	var inc_cfg := _load_json("res://data/it_incidents.json")

	# 1. Non-Reset Succession Baggage & Ghost Archivist Perk
	var ws := WorldState.new(6001)
	ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg, "director", 800)
	ws.habitat.it_compute = 120.0
	ws.habitat.rations_pct = 85.0
	ws.habitat.it_suspicion = 58.0
	ws.habitat.machines["l06_water_reservoir_tanks"]["wear"] = 62.0

	# Falsify Ticket #01, bury a Vault dossier, recruit informant w/ owed favor, groom Vault Shadow
	ws.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_ALTER})
	ws.step_fixed(0.20)
	ctx.assert_true(ws.it_ops.signed_reports.size() >= 1 and bool(ws.it_ops.signed_reports[0].get("falsified", false)), "Ticket #01 ALTER creates falsified signed report")

	var did := ws.vault._add_dossier("Council Ration Bribe", "council", "l01_council_gallery", "graft", "wiretap", "Intercepted ration ledger payoff.", ws.clock.total_cycles)
	ws.enqueue_command(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": did, "action": "bury"})
	ws.step_fixed(0.20)
	ctx.assert_eq(ws.dynasty.buried_archive.size(), 1, "Burying dossier archives secret into generational memory")
	ctx.assert_eq(str(ws.dynasty.buried_archive[0].get("detail", "")), "Intercepted ration ledger payoff.", "Archived secret preserves dossier summary text")

	var cand := _pick_non_role_dweller(ws, 0)
	ws.enqueue_command(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": cand})
	ws.step_fixed(0.20)
	ctx.assert_true(ws.network.informants.has(cand), "Informant candidate recruited cleanly")
	if ws.network.informants.has(cand):
		ws.network.informants[cand]["owed_favor"] = true

	var sh_id := _pick_non_role_dweller(ws, 1)
	ws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": sh_id})
	ws.enqueue_command(WorldState.CMD_GRANT_VAULT_ACCESS, {})
	ws.step_fixed(0.20)
	ws.network.it_shadow["readiness"] = 85.0
	ws.network.it_shadow["xp_vault"] = 2.0
	ws.network.it_shadow["perk"] = "ghost_archivist"

	ws.enqueue_command(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "voluntary"})
	ws.step_fixed(0.20)
	ctx.assert_eq(int(ws.heads.player_director.get("generation", 1)), 2, "Voluntary succession advances to Gen 2")
	ctx.assert_eq(str(ws.heads.player_director.get("perk", "")), "ghost_archivist", "Gen 2 inherits Ghost Archivist perk from Vault-trained Shadow")
	var ho := ws.network.pending_handover
	var bag: Dictionary = ho.get("inherited_baggage", {})
	ctx.assert_eq(int(bag.get("falsified_reports", 0)), 1, "Handover baggage counts inherited falsified report")
	ctx.assert_eq(int(bag.get("buried_secrets", 0)), 1, "Handover baggage counts inherited buried secret")
	ctx.assert_eq(int(bag.get("owed_favors", 0)), 1, "Handover baggage counts inherited owed favor")
	ctx.assert_true(int(bag.get("worn_machines", 0)) >= 1, "Handover baggage counts worn machines")
	ctx.assert_true(ws.habitat.machines["l06_water_reservoir_tanks"]["wear"] >= 50.0, "Hardware wear persists across succession")
	ctx.assert_true(ws.habitat.it_suspicion < 45.0, "Personal IT suspicion still drops on succession")
	ctx.assert_true(absf(ws.dynasty.get_vault_cost_mult(ws) - 0.75) < 0.01, "Ghost Archivist cuts Vault action cost multiplier to 0.75")
	ws.enqueue_command(WorldState.CMD_ACK_HANDOVER, {})
	ws.step_fixed(0.20)

	# 2. Cold-Case Resurfacing (Buried Dossier -> SUPPRESS, Falsified Report -> OWN / DISOWN)
	ws.clock.set_speed(4.0)
	ws.habitat.it_compute = 120.0
	for _t in range(480):
		ws.habitat.civil_unrest = minf(ws.habitat.civil_unrest, 50.0)
		ws.habitat.it_suspicion = minf(ws.habitat.it_suspicion, 50.0)
		ws.step_fixed(0.20)
		if not ws.dynasty.active_cold_case.is_empty():
			break
	ctx.assert_true(not ws.dynasty.active_cold_case.is_empty(), "Gen 1 buried dossier resurfaces as Cold Case in Gen 2")
	ctx.assert_eq(str(ws.dynasty.active_cold_case.get("source_kind", "")), "buried_dossier", "First resurfacing Cold Case is buried_dossier")
	var cmp_before := ws.habitat.it_compute
	ws.enqueue_command(WorldState.CMD_RESOLVE_COLD_CASE, {"action": DynastyPolitics.CASE_SUPPRESS})
	ws.step_fixed(0.20)
	ctx.assert_true(ws.dynasty.active_cold_case.is_empty(), "CASE_SUPPRESS clears active Cold Case")
	ctx.assert_eq(ws.dynasty.cold_cases_resolved, 1, "Cold cases resolved increments to 1")
	ctx.assert_true((cmp_before - ws.habitat.it_compute) < 16.0, "Ghost Archivist discounts Cold Case SUPPRESS cost (< 18 CMP)")

	# Wait cooldown (~3.5 cyc = 420 steps @ 4x) for Gen 1 falsified report to resurface
	for _t in range(480):
		ws.habitat.civil_unrest = minf(ws.habitat.civil_unrest, 50.0)
		ws.habitat.it_suspicion = minf(ws.habitat.it_suspicion, 50.0)
		ws.step_fixed(0.20)
		if not ws.dynasty.active_cold_case.is_empty():
			break
	ctx.assert_eq(str(ws.dynasty.active_cold_case.get("source_kind", "")), "falsified_report", "Gen 1 falsified report resurfaces as Cold Case in Gen 2")
	var unr_pre_own := ws.habitat.civil_unrest
	ws.enqueue_command(WorldState.CMD_RESOLVE_COLD_CASE, {"action": DynastyPolitics.CASE_OWN})
	ws.step_fixed(0.20)
	ctx.assert_true(ws.habitat.civil_unrest < unr_pre_own, "CASE_OWN reduces civil unrest via transparent disclosure")
	ctx.assert_eq(ws.dynasty.cold_cases_resolved, 2, "Cold cases resolved increments to 2")

	# 3. Department Coalitions (Deep Compact + Order Bloc)
	ws.dynasty.active_coalition.clear()
	var coal_pre := ws.dynasty.coalitions_resolved
	ws.heads.heads["engineering"]["loyalty"] = 40.0
	ws.heads.heads["deep_labor"]["loyalty"] = 40.0
	ws.dynasty._coalition_cooldown = 0.0
	ws.habitat.it_compute = 100.0
	ws.habitat.rations_pct = 80.0
	ws.step_fixed(0.20)
	ctx.assert_eq(str(ws.dynasty.active_coalition.get("id", "")), "deep_compact", "Low Engineering + Deep Labor loyalty triggers Deep Compact coalition")
	ws.enqueue_command(WorldState.CMD_RESOLVE_COALITION, {"action": DynastyPolitics.COAL_BROKER})
	ws.step_fixed(0.20)
	ctx.assert_true(ws.dynasty.active_coalition.is_empty(), "COAL_BROKER clears active coalition")
	ctx.assert_true(float(ws.heads.get_head("engineering").get("loyalty", 0.0)) >= 50.0, "COAL_BROKER raises Engineering loyalty")
	ctx.assert_eq(ws.dynasty.coalitions_resolved, coal_pre + 1, "Coalitions resolved increments to +1")

	ws.heads.heads["security"]["suspicion"] = 65.0
	ws.heads.heads["council"]["loyalty"] = 42.0
	ws.dynasty._coalition_cooldown = 0.0
	ws.step_fixed(0.20)
	ctx.assert_eq(str(ws.dynasty.active_coalition.get("id", "")), "order_bloc", "High Security suspicion + low Council loyalty triggers Order Bloc coalition")
	ws.enqueue_command(WorldState.CMD_RESOLVE_COALITION, {"action": DynastyPolitics.COAL_SPLINTER})
	ws.step_fixed(0.20)
	ctx.assert_true(ws.dynasty.active_coalition.is_empty(), "COAL_SPLINTER breaks rival coalition")
	ctx.assert_eq(ws.dynasty.coalitions_resolved, coal_pre + 2, "Coalitions resolved increments to +2")

	# 4. Shadow Betrayal Risk, Reassure, Whistleblower Defection & Purge
	var sh2 := _pick_non_role_dweller(ws, 2)
	ws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": sh2})
	ws.step_fixed(0.20)
	ws.network.it_shadow["trust"] = 30.0
	ws.network.it_shadow["ambition"] = 85
	for _t in range(320):
		ws.step_fixed(0.20)
		if float(ws.network.it_shadow.get("betrayal_risk", 0.0)) >= 40.0:
			break
	ctx.assert_true(float(ws.network.it_shadow.get("betrayal_risk", 0.0)) >= 40.0, "Alienated ambitious Shadow accumulates >= 40% betrayal risk")
	ws.enqueue_command(WorldState.CMD_MANAGE_SHADOW_LOYALTY, {"action": DynastyPolitics.SHAD_REASSURE})
	ws.step_fixed(0.20)
	ctx.assert_true(float(ws.network.it_shadow.get("betrayal_risk", 100.0)) < 25.0, "SHAD_REASSURE drops Shadow betrayal risk cleanly")

	# Force defection at 100%
	ws.network.it_shadow["trust"] = 18.0
	ws.network.it_shadow["betrayal_risk"] = 96.0
	var ag_before := ws.network.agitators.size()
	for _t in range(60):
		ws.step_fixed(0.20)
		if ws.network.it_shadow.is_empty():
			break
	ctx.assert_true(ws.network.it_shadow.is_empty(), "100% betrayal risk causes IT Shadow to defect")
	ctx.assert_true(ws.network.agitators.size() > ag_before, "Defected Shadow becomes active Whistleblower agitator")

	# Purge disloyal Shadow preemptively
	var sh3 := _pick_non_role_dweller(ws, 3)
	ws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": sh3})
	ws.step_fixed(0.20)
	ws.enqueue_command(WorldState.CMD_MANAGE_SHADOW_LOYALTY, {"action": DynastyPolitics.SHAD_PURGE})
	ws.step_fixed(0.20)
	ctx.assert_true(ws.network.it_shadow.is_empty(), "SHAD_PURGE removes disloyal Shadow cleanly")

	# 5. Informant Owed Favor, Security Mole Halved Counter-Rumor, Audit & Sting
	ws.habitat.it_compute = 120.0
	ws.habitat.rations_pct = 85.0
	if ws.network.informants.has(cand):
		ws.network.informants[cand]["owed_favor"] = true
		ws.enqueue_command(WorldState.CMD_FULFILL_INFORMANT_FAVOR, {"dweller_id": cand})
		ws.step_fixed(0.20)
		ctx.assert_true(not bool(ws.network.informants[cand].get("owed_favor", true)), "CMD_FULFILL_INFORMANT_FAVOR clears owed_favor flag")

	# Recruit loyal vs mole informants and compare counter-rumor potency
	var loyal_id := _pick_non_role_dweller(ws, 4)
	var mole_id := _pick_non_role_dweller(ws, 5)
	ws.enqueue_command(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": loyal_id})
	ws.enqueue_command(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": mole_id})
	ws.step_fixed(0.20)
	ctx.assert_true(ws.network.informants.has(loyal_id) and ws.network.informants.has(mole_id), "Both loyal and mole test informants recruited cleanly")
	ws.network.informants[mole_id]["is_mole"] = true
	ws.habitat.civil_unrest = 60.0
	ws.enqueue_command(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": mole_id, "order": ShadowNetwork.ORDER_COUNTER_RUMOR})
	ws.step_fixed(0.20)
	var drop_mole := 60.0 - ws.habitat.civil_unrest
	ws.habitat.civil_unrest = 60.0
	ws.enqueue_command(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": loyal_id, "order": ShadowNetwork.ORDER_COUNTER_RUMOR})
	ws.step_fixed(0.20)
	var drop_loyal := 60.0 - ws.habitat.civil_unrest
	ctx.assert_true(drop_mole > 0.0 and drop_mole < drop_loyal, "Compromised Security mole delivers halved counter-rumor relief")

	ws.enqueue_command(WorldState.CMD_AUDIT_INFORMANT, {"dweller_id": mole_id})
	ws.step_fixed(0.20)
	ctx.assert_true(bool(ws.network.informants[mole_id].get("mole_exposed", false)), "CMD_AUDIT_INFORMANT exposes compromised mole")

	var susp_pre_sting := ws.habitat.it_suspicion
	ws.enqueue_command(WorldState.CMD_STING_MOLE, {"dweller_id": mole_id})
	ws.step_fixed(0.20)
	ctx.assert_true(not ws.network.informants.has(mole_id), "CMD_STING_MOLE purges exposed mole from informant roster")
	ctx.assert_eq(ws.dynasty.moles_stung, 1, "moles_stung counter increments to 1")
	ctx.assert_true(ws.habitat.it_suspicion < susp_pre_sting, "Disinfo Sting lowers Global IT Suspicion")

	# 6. Difficulty/Population Presets, Seed Determinism, Atomic Save/Load & 30-Cycle Director Balance
	var ws_arch := WorldState.new(7777)
	ws_arch.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg, "archivist", 500)
	var ws_pup := WorldState.new(7777)
	ws_pup.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg, "puppetmaster", 1200)
	ctx.assert_eq(ws_arch.dwellers.count, 500, "Population preset 500 spawns exact 500 dwellers")
	ctx.assert_eq(ws_pup.dwellers.count, 1200, "Population preset 1200 spawns exact 1200 dwellers")
	ctx.assert_true(ws_arch.campaign.get_suspicion_multiplier(ws_arch) < ws_pup.campaign.get_suspicion_multiplier(ws_pup), "Archivist susp_mult < Puppetmaster susp_mult")
	ws_arch.dispose()
	ws_pup.dispose()

	# Seed determinism check
	var ws_d1 := WorldState.new(7777)
	ws_d1.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg, "director", 800)
	var ws_d2 := WorldState.new(7777)
	ws_d2.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg, "director", 800)
	for _t in range(40):
		ws_d1.step_fixed(0.20)
		ws_d2.step_fixed(0.20)
	ctx.assert_eq(ws_d1.compute_state_signature(), ws_d2.compute_state_signature(), "Custom seed 7777 produces bit-exact deterministic state signature")
	ws_d1.dispose()
	ws_d2.dispose()

	# Atomic Save/Load preservation for Sprint 6 state
	var save_path := "user://test_sprint6_save.json"
	ctx.assert_true(SaveManager.save_to_file(ws, save_path), "Sprint 6 atomic save succeeds")
	var loaded := WorldState.new(1)
	loaded.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	ctx.assert_true(SaveManager.load_from_file(loaded, save_path), "Sprint 6 save loads cleanly")
	ctx.assert_eq(loaded.compute_state_signature(), ws.compute_state_signature(), "Save/Load preserves exact Sprint 6 state signature")
	ctx.assert_eq(loaded.dynasty.cold_cases_resolved, ws.dynasty.cold_cases_resolved, "Save/Load preserves cold_cases_resolved")
	ctx.assert_eq(loaded.dynasty.coalitions_resolved, ws.dynasty.coalitions_resolved, "Save/Load preserves coalitions_resolved")
	ctx.assert_eq(loaded.dynasty.moles_stung, ws.dynasty.moles_stung, "Save/Load preserves moles_stung")
	loaded.dispose()
	ws.dispose()

	# 30-Cycle First Watch Campaign win check under Director preset
	var ws_win := WorldState.new(8088)
	ws_win.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg, "director", 800)
	ws_win.clock.set_speed(4.0)
	var active_ticks := 0
	while ws_win.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and ws_win.clock.total_cycles < 30 and active_ticks < 4500:
		if active_ticks % 8 == 0:
			_drive_active_s6_player(ws_win)
		ws_win.step_fixed(0.25)
		active_ticks += 1
	ctx.assert_eq(ws_win.habitat.outcome, HabitatSim.OUTCOME_VICTORY, "Active Director play wins 30-Cycle First Watch Campaign cleanly")
	ws_win.dispose()


func _drive_active_s6_player(ws: WorldState) -> void:
	var cmp := ws.habitat.it_compute
	if str(ws.it_ops.active_incident.get("state", "")) == ITOperations.STATE_ACTIVE and cmp >= 12.0:
		ws.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_HONEST})
		return
	if not ws.dynasty.active_coalition.is_empty() and cmp >= 16.0 and ws.habitat.rations_pct >= 12.0:
		ws.enqueue_command(WorldState.CMD_RESOLVE_COALITION, {"action": DynastyPolitics.COAL_BROKER})
		return
	if not ws.dynasty.active_cold_case.is_empty():
		ws.enqueue_command(WorldState.CMD_RESOLVE_COLD_CASE, {"action": DynastyPolitics.CASE_OWN})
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


func _pick_non_role_dweller(ws: WorldState, skip: int) -> int:
	var seen := 0
	for i in range(ws.dwellers.count):
		if ws.dwellers.role_flags[i] != DwellerStore.ROLE_NONE:
			continue
		if seen == skip:
			return i
		seen += 1
	return 10 + skip


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())
