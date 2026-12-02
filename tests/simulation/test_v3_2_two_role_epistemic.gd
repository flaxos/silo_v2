extends RefCounted
## V3-2 (Phase P2) Asymmetric Two-Role, Authority, Epistemic & Counterfactual Test Suite:
## Covers CommandBus role authority enforcement, DataNetworkSim shortest paths & broken hops,
## KnowledgeStore zero-leak invariant, CausalEventLog provenance & deduplication,
## Chief Engineer Workbench (diagnosis, wrong part, Safe Lockout vs Risky Hot-Swap, 0.25x slow-mo parity),
## and same-seed (6001) belief-driven AI counterfactual divergence + Discrepancy Audits!

const SCENARIO_PATH := "res://data/scenarios/slice_subsector_06_fault.json"
const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"


func run_tests(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# 1. Scenario Boot on Seed 6001 (Head of IT) & Role Authority Enforcement (ADR-034)
	var ws_it := WorldState.new(6001)
	var boot_it := ws_it.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_IT, 6001, sim_cfg, bal_cfg)
	ctx.assert_true(bool(boot_it.get("ok", false)), "Seed 6001 scenario loads cleanly for Head of IT")
	ctx.assert_eq(ws_it.active_role_id, KnowledgeStore.ROLE_IT, "Active role set to Head of IT")
	ctx.assert_true(ws_it.command_bus.enforce_authority, "CommandBus enforces role authority in blueprint_mode")

	var sig_before_unauth := ws_it.compute_state_signature()
	ws_it.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_breaker_life"})
	ws_it.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal"})
	ws_it.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": true})
	ws_it.enqueue_command(WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": "eq_gen_01", "comp_id": "motor_winding", "health": 1.0})
	var it_unauth_res := ws_it.step_fixed(0.0)
	var it_cmds: Array = it_unauth_res["commands"]
	ctx.assert_eq(it_cmds.size(), 4, "All 4 unauthorized IT commands processed in queue")
	for rec in it_cmds:
		ctx.assert_true(not bool(rec["ok"]), "IT unauthorized cmd '%s' rejected cleanly" % str(rec["type"]))
		ctx.assert_eq(str(rec.get("error", "")), "unauthorized_role", "IT rejection returns exact unauthorized_role error")
	ctx.assert_eq(ws_it.compute_state_signature(), sig_before_unauth, "Unauthorized IT commands produce ZERO state signature delta")

	# Chief Engineer Authority Rejection Checks
	var ws_eng := WorldState.new(6001)
	var boot_eng := ws_eng.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_ENG, 6001, sim_cfg, bal_cfg)
	ctx.assert_true(bool(boot_eng.get("ok", false)), "Seed 6001 scenario loads cleanly for Chief Engineer")
	var sig_eng_before := ws_eng.compute_state_signature()
	ws_eng.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	ws_eng.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_VERIFIED})
	ws_eng.enqueue_command(WorldState.CMD_QUERY_INFORMANT, {"room_id": "r_scrubber_bay"})
	ws_eng.enqueue_command(WorldState.CMD_WIRETAP_ROOM, {"room_id": "r_hab_deck"})
	ws_eng.enqueue_command(WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": "eq_gen_01", "comp_id": "motor_winding", "health": 1.0})
	var eng_unauth_res := ws_eng.step_fixed(0.0)
	var eng_cmds: Array = eng_unauth_res["commands"]
	ctx.assert_eq(eng_cmds.size(), 5, "All 5 unauthorized Engineering commands evaluated")
	for rec_e in eng_cmds:
		ctx.assert_true(not bool(rec_e["ok"]), "Engineering unauthorized cmd '%s' rejected cleanly" % str(rec_e["type"]))
		ctx.assert_eq(str(rec_e.get("error", "")), "unauthorized_role", "Engineering rejection returns exact unauthorized_role error")
	ctx.assert_eq(ws_eng.compute_state_signature(), sig_eng_before, "Unauthorized Engineering commands produce ZERO state signature delta")

	# 2. DataNetworkSim Shortest Path & Exact Broken Junction Trace
	ctx.assert_true(ws_it.data_net.is_equipment_online("eq_it_mainframe"), "IT Mainframe root online on Seed 6001")
	ctx.assert_true(ws_it.data_net.is_equipment_online("eq_cctv_hab"), "Habitation Deck CCTV directly linked to IT Mainframe is online")
	ctx.assert_true(not ws_it.data_net.is_equipment_online("eq_relay_l03"), "Spine Data Relay L03 starts offline on Seed 6001")
	ctx.assert_true(not ws_it.data_net.is_equipment_online("eq_scrubber_01"), "Air Scrubber 01 downstream of dead relay starts offline")
	ctx.assert_true(not ws_it.data_net.is_room_data_online("r_scrubber_bay"), "r_scrubber_bay starts in a data blind spot")
	ctx.assert_true(ws_it.data_net.is_room_data_online("r_hab_deck"), "r_hab_deck stays visible to IT via eq_cctv_hab")

	var broken_trace := ws_it.data_net.get_signal_trace("eq_scrubber_01", ws_it.equipment)
	ctx.assert_true(not bool(broken_trace["reachable"]), "Signal trace to eq_scrubber_01 reports unreachable while relay down")
	ctx.assert_eq(str(broken_trace["failed_at_eq_id"]), "eq_relay_l03", "Signal trace pinpoints exact broken hop eq_relay_l03")
	ctx.assert_eq(str(broken_trace["reason"]), "repeater_failed", "Signal trace reports exact failure reason repeater_failed")
	ctx.assert_eq((broken_trace["path_eq_ids"] as Array).size(), 2, "Broken trace stops at [eq_it_mainframe, eq_relay_l03]")

	# 3. Epistemic No-Leak Test (ADR-034)
	var view_it_before := ws_it.get_role_view(KnowledgeStore.ROLE_IT, "eq_scrubber_01")
	var view_obs_before := ws_it.get_role_view(KnowledgeStore.ROLE_OBSERVER, "eq_scrubber_01")
	ctx.assert_eq(str(view_it_before["signal_status"]), KnowledgeStore.SIG_NO_SIGNAL, "IT sees NO_SIGNAL for eq_scrubber_01 behind dead relay")
	ctx.assert_approx(float(view_it_before["worst_health_est"]), -1.0, 0.001, "IT receives sentinel -1.0 (never ground truth) when offline")
	ctx.assert_approx(float(view_obs_before["worst_health_est"]), 12.0, 0.05, "Observer sees exact ground truth 12.0 health")

	# Mutate ground truth behind the dead relay and verify ZERO change to IT's RoleView!
	ws_it.equipment.inject_component_health("eq_scrubber_01", "impeller_seal", 3.0)
	ws_it.data_net.solve(ws_it.equipment, ws_it.rooms, ws_it.room_order)
	ws_it.knowledge.update_from_world(ws_it, 0.2)
	var view_it_after_mut := ws_it.get_role_view(KnowledgeStore.ROLE_IT, "eq_scrubber_01")
	var view_obs_after_mut := ws_it.get_role_view(KnowledgeStore.ROLE_OBSERVER, "eq_scrubber_01")
	ctx.assert_eq(str(view_it_after_mut), str(view_it_before), "Epistemic No-Leak: mutating hidden wear causes ZERO change in IT RoleView")
	ctx.assert_approx(float(view_obs_after_mut["worst_health_est"]), 3.0, 0.05, "Observer immediately reflects mutated 3.0 health")
	# Restore to 12.0 and verify Informant channel works without repairing relay!
	ws_it.equipment.inject_component_health("eq_scrubber_01", "impeller_seal", 12.0)
	var cmp_before_inf := ws_it.habitat.it_compute
	ws_it.enqueue_command(WorldState.CMD_QUERY_INFORMANT, {"room_id": "r_scrubber_bay"})
	ws_it.step_fixed(0.0)
	ctx.assert_approx(ws_it.habitat.it_compute, cmp_before_inf - SystemicOps.INFORMANT_QUERY_COMPUTE_COST, 0.05, "Querying Informant deducts exact 6 CMP")
	var view_it_inf := ws_it.get_role_view(KnowledgeStore.ROLE_IT, "eq_scrubber_01")
	ctx.assert_eq(str(view_it_inf["signal_status"]), KnowledgeStore.SIG_INFORMANT, "Informant unlocks human-eyes intel behind offline data trunk")

	# Repair Data Relay -> live signal trace completes all 3 hops!
	var cmp_before_rel := ws_it.habitat.it_compute
	ws_it.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	ws_it.step_fixed(0.0)
	ctx.assert_approx(ws_it.habitat.it_compute, cmp_before_rel - SystemicOps.RELAY_REPAIR_COMPUTE_COST, 0.05, "Repairing Data Relay deducts exact 8 CMP")
	var live_trace := ws_it.data_net.get_signal_trace("eq_scrubber_01", ws_it.equipment)
	ctx.assert_true(bool(live_trace["reachable"]), "Signal trace reaches eq_scrubber_01 after relay repair")
	ctx.assert_eq((live_trace["path_eq_ids"] as Array).size(), 3, "Live trace traverses all 3 hops [mainframe -> relay -> scrubber]")
	var view_it_live := ws_it.get_role_view(KnowledgeStore.ROLE_IT, "eq_scrubber_01")
	ctx.assert_eq(str(view_it_live["signal_status"]), KnowledgeStore.SIG_LIVE, "IT RoleView flips to LIVE after relay restoration")

	# 4. CausalEventLog Provenance Chain & Zero-Duplicate Invariant
	for _i in range(25): # 5.0 sim-s -> eq_breaker_life trips after 3.0s
		ws_eng.step_fixed(0.20)
	ctx.assert_true("eq_breaker_life" in ws_eng.power_net.tripped_breakers, "Overloaded scrubber trips eq_breaker_life on Seed 6001")
	var trip_evt_id := ws_eng.causal_log.get_active_id("breaker_tripped:eq_breaker_life")
	ctx.assert_true(not trip_evt_id.is_empty(), "CausalEventLog records breaker_tripped event with dedup key")
	var chain := ws_eng.causal_log.get_chain(trip_evt_id)
	ctx.assert_true(chain.size() >= 2, "breaker_tripped links back to parent comp_failed root cause (len=%d)" % chain.size())
	ctx.assert_eq(str(chain[0]["type"]), "comp_failed", "Root of causal chain is comp_failed")
	var trip_count_before := ws_eng.causal_log.count_type("breaker_tripped")
	var comp_count_before := ws_eng.causal_log.count_type("comp_failed")
	for _j in range(20):
		ws_eng.step_fixed(0.20)
	ctx.assert_eq(ws_eng.causal_log.count_type("breaker_tripped"), trip_count_before, "Repeated ticks emit ZERO duplicate breaker_tripped events")
	ctx.assert_eq(ws_eng.causal_log.count_type("comp_failed"), comp_count_before, "Repeated ticks emit ZERO duplicate comp_failed events")

	# 5. Chief Engineer Workbench: Diagnostic Gauges, Wrong Component Penalty, Safe Lockout & Recovery
	var gauges := ws_eng.equipment.get_diagnostic_gauges("eq_scrubber_01")
	ctx.assert_eq(str(gauges["vibration"]), "SEVERE", "Scrubber diagnostic gauges report SEVERE vibration for seized seal")
	ctx.assert_approx(float(gauges["output_efficiency_pct"]), 25.0, 1.0, "Scrubber diagnostic gauges report 25% choked airflow efficiency")

	var relays_before := int(ws_eng.systemic_inventory.get("part_relay", 0))
	var seals_before := int(ws_eng.systemic_inventory.get("part_seal", 0))
	# Wrong component swap (air_sensor is healthy!) consumes 1x part_relay and leaves fault active!
	ws_eng.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": true})
	ws_eng.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_scrubber_01", "comp_id": "air_sensor", "mode": "lockout"})
	ws_eng.step_fixed(0.0)
	ctx.assert_eq(int(ws_eng.systemic_inventory.get("part_relay", 0)), relays_before - 1, "Wrong component swap consumes 1x part_relay")
	ctx.assert_true(bool(ws_eng.last_repair_feedback.get("wrong_component", false)), "Wrong component swap flags wrong_component feedback")
	ctx.assert_true(ws_eng.equipment.get_worst_component_health("eq_scrubber_01") < 20.0, "Wrong component swap leaves real impeller_seal fault active")

	# Right component swap under Safe Lockout -> zero arc risk, consumes 1x part_seal, restores power & air!
	ws_eng.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal", "mode": "lockout"})
	ws_eng.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": false})
	ws_eng.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_breaker_life"})
	ws_eng.step_fixed(0.0)
	ctx.assert_eq(int(ws_eng.systemic_inventory.get("part_seal", 0)), seals_before - 1, "Correct swap consumes 1x part_seal")
	ctx.assert_true(not bool(ws_eng.last_repair_feedback.get("wrong_component", true)), "Correct swap clears wrong_component flag")
	ctx.assert_true(not bool(ws_eng.last_repair_feedback.get("arc_fault", true)), "Safe Lockout guarantees 0% arc-fault risk")
	ctx.assert_true(ws_eng.power_net.tripped_breakers.is_empty(), "Resetting eq_breaker_life after repair keeps circuit closed")
	var air_pre_rec := ws_eng.atmosphere.get_room_air("r_hab_deck")
	for _k in range(50): # 10.0 sim-s recovery
		ws_eng.step_fixed(0.20)
	ctx.assert_true(ws_eng.atmosphere.get_room_air("r_hab_deck") > air_pre_rec + 1.0, "Habitation air recovers cleanly after Lockout repair")

	# 6. Risky Hot-Swap Deterministic Arc-Fault Verification
	var saw_arc := false
	for trial_seed in range(7001, 7030):
		var ws_hot := WorldState.new(trial_seed)
		ws_hot.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_ENG, trial_seed, sim_cfg, bal_cfg)
		# Energized live hot-swap BEFORE eq_breaker_life trips (t = 0.0, isolated == false!)
		ws_hot.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal", "mode": "hot_swap"})
		ws_hot.step_fixed(0.0)
		if bool(ws_hot.last_repair_feedback.get("arc_fault", false)):
			saw_arc = true
			ctx.assert_eq(str(ws_hot.last_repair_feedback.get("tripped_upstream", "")), "eq_breaker_life", "Hot-Swap arc fault trips upstream eq_breaker_life")
			ws_hot.dispose()
			break
		ws_hot.dispose()
	ctx.assert_true(saw_arc, "Risky live Hot-Swap triggers deterministic 25% arc-fault risk across seeded trials")

	# 7. Dual-Horizon 0.25x Tactical Slow-Mo Replay Parity (ADR-029)
	var ws_fast := WorldState.new(6001)
	ws_fast.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_ENG, 6001, sim_cfg, bal_cfg)
	for _f in range(50): # 10.0 sim-s at 1.0x
		ws_fast.step_fixed(0.20)

	var ws_slow := WorldState.new(6001)
	ws_slow.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_ENG, 6001, sim_cfg, bal_cfg)
	ws_slow.enqueue_command(WorldState.CMD_SET_TACTICAL_SLOWMO, {"enabled": true})
	ws_slow.step_fixed(0.0)
	ctx.assert_approx(ws_slow.clock.get_effective_speed(), 0.25, 0.001, "Tactical Slow-Mo scales effective speed to exactly 0.25x")
	for _s in range(200): # 40.0 real-s * 0.25x = exact 10.0 sim-s!
		ws_slow.step_fixed(0.20)
	ctx.assert_eq(ws_slow.compute_state_signature(), ws_fast.compute_state_signature(), "0.25x Tactical Slow-Mo produces bit-exact replay parity with 1.0x")

	# 8. Belief-Driven AI Counterfactual Test on Same Seed 6001 (Verified vs. Altered Report + Audit!)
	var ws_ver := WorldState.new(6001)
	ws_ver.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_IT, 6001, sim_cfg, bal_cfg)
	ws_ver.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	ws_ver.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_VERIFIED})
	for _v in range(90): # 18.0 sim-s
		ws_ver.step_fixed(0.20)

	var ws_alt := WorldState.new(6001)
	ws_alt.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_IT, 6001, sim_cfg, bal_cfg)
	ws_alt.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	ws_alt.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_ALTER, "divert_eq_id": "eq_gen_01"})
	for _a in range(90): # 18.0 sim-s (same timestamp comparison!)
		ws_alt.step_fixed(0.20)

	ctx.assert_true("eq_scrubber_01" in ws_ver.dept_ai.repairs_completed, "VERIFIED report causes AI Chief Engineer to repair eq_scrubber_01")
	ctx.assert_eq(ws_ver.knowledge.discrepancies_detected, 0, "VERIFIED report causes zero audit discrepancies")
	ctx.assert_true("r_gen_deck" in ws_alt.dept_ai.inspections_completed, "ALTERED report diverts AI Chief Engineer to inspect r_gen_deck first")
	ctx.assert_true(
		ws_alt.atmosphere.get_room_air("r_hab_deck") < ws_ver.atmosphere.get_room_air("r_hab_deck") - 1.5,
		"ALTERED diversion causes measurably worse Habitation air at t=18s (%.1f%% vs %.1f%%)" % [
			ws_alt.atmosphere.get_room_air("r_hab_deck"),
			ws_ver.atmosphere.get_room_air("r_hab_deck"),
		]
	)

	# Continue ALTERED run another 20 sim-s -> Engineering routine walkthrough enters r_scrubber_bay and catches the lie!
	for _a2 in range(100):
		ws_alt.step_fixed(0.20)
	ctx.assert_true(ws_alt.knowledge.discrepancies_detected >= 1, "Engineering walkthrough into r_scrubber_bay detects IT falsified report discrepancy")
	ctx.assert_true(ws_alt.causal_log.count_type("discrepancy_detected") >= 1, "Audit discrepancy recorded in CausalEventLog")
	ctx.assert_true(ws_alt.habitat.it_suspicion > ws_ver.habitat.it_suspicion + 15.0, "Caught IT lie spikes IT Suspicion cleanly (%.1f%% vs %.1f%%)" % [ws_alt.habitat.it_suspicion, ws_ver.habitat.it_suspicion])

	ws_it.dispose()
	ws_eng.dispose()
	ws_fast.dispose()
	ws_slow.dispose()
	ws_ver.dispose()
	ws_alt.dispose()


static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}
