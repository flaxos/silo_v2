extends RefCounted
## Sprint V3-4 (Phase P4A) Full Canonical SILO-09 Systemic Migration & Engine Convergence Test Suite.
## Verifies:
## 1. Canonical 31-room silo_09_canonical.json schema, zero lifts, zero errors/warnings & byte-identical round-trip.
## 2. Semantic BlueprintResolver tag resolution across BOTH 31-room SILO-09 and 7-room Sub-Sector 06.
## 3. Canonical Ticket #01 (L06 Reservoir Pump + L06 Data Relay + L04 Warehouse part_seal) physical causality & IT blind spot.
## 4. Zero timer-spam recurring tickets in systemic mode + counterfactual Verified vs. Altered Discrepancy Audit on SILO-09.
## 5. Chief Engineer Standing Maintenance Policies (authority guard, autonomous haul/repair/reset, conservation & Save v2 parity).
## 6. Full 30-Cycle Systemic Campaign Victory on 31-room SILO-09 for BOTH Chief Engineer and Head of IT (Foundry manufacturing + 100% conservation + zero NaNs).
## 7. Plain-English Guided Objective Banner (zero raw internal IDs) across all states.
## 8. 1,200-Dweller Full 31-Room Systemic SILO-09 Performance Budget (< 2.500 ms per step_fixed(0.20)).

const SILO09_BP_PATH := "res://data/blueprints/silo_09_canonical.json"
const SILO09_SCENARIO_PATH := "res://data/scenarios/silo_09_campaign.json"
const SUB06_BP_PATH := "res://data/blueprints/testbed_subsector_06.json"
const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"
const TEST_SAVE_PATH := "user://saves/test_v3_4_silo09_mid_campaign.json"


func run_tests(ctx) -> void:
	_test_canonical_silo09_blueprint_and_roundtrip(ctx)
	_test_semantic_tag_resolution_both_blueprints(ctx)
	_test_ticket_01_physical_hardware_and_epistemic_separation(ctx)
	_test_standing_policies_authority_delegation_and_save_v2(ctx)
	_test_full_30_cycle_campaign_both_roles_and_conservation(ctx)
	_test_guided_objective_plain_english(ctx)
	_test_1200_dweller_31_room_systemic_performance(ctx)


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}


func _test_canonical_silo09_blueprint_and_roundtrip(ctx) -> void:
	var cat := EquipmentCatalog.load_from_file()
	var svc := BlueprintService.new(cat)
	var lr := svc.load_from_file(SILO09_BP_PATH)
	ctx.assert_true(bool(lr.get("ok", false)), "silo_09_canonical.json loads cleanly via BlueprintService")

	var val := svc.validate(true)
	ctx.assert_true(bool(val.get("ok", false)), "silo_09_canonical.json passes TopologyValidator")
	ctx.assert_eq(int(val.get("error_count", -1)), 0, "silo_09_canonical.json has 0 validation errors")
	ctx.assert_eq(int(val.get("warning_count", -1)), 0, "silo_09_canonical.json has 0 validation warnings")

	var bp: Dictionary = svc.blueprint
	ctx.assert_eq((bp.get("rooms", []) as Array).size(), 31, "Canonical SILO-09 has all 31 rooms")
	ctx.assert_eq((bp.get("equipment", []) as Array).size(), 18, "Canonical SILO-09 wires all 18 core machines")
	ctx.assert_true(not bool((bp.get("rules", {}) as Dictionary).get("allow_lifts", true)), "Canonical SILO-09 enforces allow_lifts == false (ADR-007/038)")

	var res := BlueprintResolver.new()
	res.bind(bp)
	ctx.assert_eq(res.level_count, 10, "Canonical SILO-09 resolves 10 levels")
	ctx.assert_eq(res.get_spine_reachable_rooms().size(), 31, "All 31 canonical SILO-09 rooms are Spine-reachable")

	# Byte-identical canonical save -> reload -> re-export round-trip!
	var tmp_a := "user://saves/test_v3_4_silo09_rt_a.json"
	var tmp_b := "user://saves/test_v3_4_silo09_rt_b.json"
	var sr_a := svc.save_to_file(tmp_a, true)
	ctx.assert_true(bool(sr_a.get("ok", false)), "Canonical SILO-09 exports cleanly")
	var svc2 := BlueprintService.new(cat)
	var lr2 := svc2.load_from_file(tmp_a)
	ctx.assert_true(bool(lr2.get("ok", false)), "Re-exported canonical SILO-09 reloads cleanly")
	svc2.save_to_file(tmp_b, true)
	var fa := FileAccess.open(tmp_a, FileAccess.READ)
	var fb := FileAccess.open(tmp_b, FileAccess.READ)
	var txt_a := fa.get_as_text() if fa != null else ""
	var txt_b := fb.get_as_text() if fb != null else ""
	if fa != null:
		fa.close()
	if fb != null:
		fb.close()
	ctx.assert_true(not txt_a.is_empty() and txt_a == txt_b, "Canonical SILO-09 save -> reload -> re-export is byte-identical")
	ctx.assert_eq(svc.get_hash(), svc2.get_hash(), "Canonical SILO-09 SHA-256 hash matches across round-trip")
	SaveManager.delete_slot(tmp_a)
	SaveManager.delete_slot(tmp_b)


func _test_semantic_tag_resolution_both_blueprints(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# 1. Full 31-room SILO-09
	var ws9 := WorldState.new(9001)
	var r9 := ws9.load_scenario(SILO09_SCENARIO_PATH, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)
	ctx.assert_true(bool(r9.get("ok", false)), "SILO-09 systemic campaign loads via load_scenario")
	ctx.assert_eq(ws9.room_order.size(), 31, "SILO-09 campaign mounts 31 rooms")
	ctx.assert_eq(ws9.dwellers.count, 800, "SILO-09 campaign spawns 800 dwellers")
	ctx.assert_eq(ws9.resolve_room_tag("it_core"), "l03_it_core", "Semantic tag 'it_core' resolves L03 IT Core")
	ctx.assert_eq(ws9.resolve_room_tag("water_reservoir"), "l06_water_reservoir_tanks", "Semantic tag 'water_reservoir' resolves L06 Reservoir")
	ctx.assert_eq(ws9.resolve_room_tag("supply_warehouse"), "l04_supply_warehouse", "Semantic tag 'supply_warehouse' resolves L04 Warehouse")
	ctx.assert_eq(ws9.resolve_room_tag("power_gen"), "l09_main_generator_cavern", "Semantic tag 'power_gen' resolves L09 Generator Cavern")
	ctx.assert_eq(ws9.get_primary_fault_target(), "eq_pump_l06", "Primary fault target on SILO-09 resolves Ticket #01 eq_pump_l06")
	ctx.assert_eq(ws9.get_primary_relay_target(), "eq_relay_l06", "Primary offline relay resolves eq_relay_l06")
	ctx.assert_eq(ws9.get_primary_divert_target(), "eq_gen_main", "Primary divert target resolves eq_gen_main")
	ctx.assert_eq(ws9.get_primary_warehouse_room(), "l04_supply_warehouse", "Primary warehouse resolves l04_supply_warehouse")
	ws9.dispose()

	# 2. Compact 7-room Sub-Sector 06
	var ws6 := WorldState.new(6001)
	var bp6 := _load_json(SUB06_BP_PATH)
	ws6.load_blueprint(bp6, null, sim_cfg, bal_cfg, 48, false, KnowledgeStore.ROLE_ENG)
	ctx.assert_eq(ws6.resolve_room_tag("it_core"), "r_it_relay", "Semantic tag 'it_core' resolves r_it_relay on Sub-Sector 06")
	ctx.assert_eq(ws6.resolve_room_tag("supply_warehouse"), "r_supply_bay", "Semantic tag 'supply_warehouse' resolves r_supply_bay on Sub-Sector 06")
	ctx.assert_eq(ws6.resolve_room_tag("air_scrubber"), "r_scrubber_bay", "Semantic tag 'air_scrubber' resolves r_scrubber_bay on Sub-Sector 06")
	ctx.assert_eq(ws6.get_primary_divert_target(), "eq_gen_01", "Primary divert target resolves eq_gen_01 on Sub-Sector 06")
	ws6.dispose()


func _test_ticket_01_physical_hardware_and_epistemic_separation(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# Run A: Head of IT starts with blind spot on L06 Reservoir -> verifies zero-leak -> restores relay -> files Verified report!
	var ws_ver := WorldState.new(9001)
	ws_ver.load_scenario(SILO09_SCENARIO_PATH, KnowledgeStore.ROLE_IT, 9001, sim_cfg, bal_cfg)

	var v_pump0 := ws_ver.get_role_view(KnowledgeStore.ROLE_IT, "eq_pump_l06")
	ctx.assert_eq(str(v_pump0.get("signal_status", "")), KnowledgeStore.SIG_NO_SIGNAL, "Ticket #01 starts with L06 Pump in IT [NO SIGNAL] blind spot")
	ctx.assert_eq(ws_ver.logistics.get_room_item_count("l04_supply_warehouse", "part_seal"), 6, "L04 Warehouse starts with 6 physical Impeller Seals")
	ctx.assert_eq(ws_ver.logistics.get_room_item_count("l06_water_reservoir_tanks", "part_seal"), 0, "L06 Reservoir starts with 0 seals on site (requires Spine haul)")

	# Zero-leak check: mutating eq_pump_l06 wear behind offline eq_relay_l06 MUST NOT leak into IT view!
	ws_ver.equipment.instances["eq_pump_l06"]["components"]["impeller_seal"]["health"] = 4.0
	ws_ver.knowledge.update_from_world(ws_ver, 0.2)
	var v_pump_leak := ws_ver.get_role_view(KnowledgeStore.ROLE_IT, "eq_pump_l06")
	ctx.assert_eq(str(v_pump_leak.get("signal_status", "")), KnowledgeStore.SIG_NO_SIGNAL, "Zero ground-truth leak on eq_pump_l06 while eq_relay_l06 is offline")

	# Step 20 ticks (4.0s): pump +25% overload (35.0 MW > 33.5 MW) MUST trip eq_breaker_life_l06!
	for _t in range(20):
		ws_ver.step_fixed(0.20)
	ctx.assert_true("eq_breaker_life_l06" in ws_ver.power_net.tripped_breakers, "L06 Pump seal failure physically overloads & trips L06-L08 Life-Support Breaker")
	ctx.assert_eq(ws_ver.get_room_power_state("l06_water_reservoir_tanks"), WorldState.POWER_BLACKOUT, "L06 Water Reservoir darkens when Life-Support Breaker trips")
	ctx.assert_eq(ws_ver.get_room_power_state("l01_council_gallery"), WorldState.POWER_POWERED, "Crown Council Gallery stays powered on its separate Crown Breaker")

	# IT restores L06 Data Relay (powered by separate IT Ops breaker!) -> blind spot lifts -> files Verified report!
	ws_ver.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l06"})
	ws_ver.step_fixed(0.0)
	var v_pump_live := ws_ver.get_role_view(KnowledgeStore.ROLE_IT, "eq_pump_l06")
	ctx.assert_eq(str(v_pump_live.get("signal_status", "")), KnowledgeStore.SIG_LIVE, "Restoring eq_relay_l06 lifts L06 blind spot immediately")

	ws_ver.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_pump_l06", "choice": KnowledgeStore.CHOICE_VERIFIED})
	for _s in range(260):
		ws_ver.step_fixed(0.20)

	ctx.assert_true(ws_ver.logistics.completed_hauls >= 1, "AI Engineering dispatches real Porter Spine haul on SILO-09")
	ctx.assert_true(ws_ver.logistics.completed_repairs >= 1, "AI Engineering repairs eq_pump_l06 physically on SILO-09")
	ctx.assert_true(ws_ver.sys_campaign.ticket_01_resolved, "Ticket #01 transitions cleanly to RESOLVED after physical pump repair")
	ctx.assert_true(ws_ver.power_net.tripped_breakers.is_empty(), "L06-L08 Life-Support Breaker resets & holds after pump repair")
	ctx.assert_true(bool(ws_ver.logistics.verify_conservation(ws_ver.dwellers)["ok"]), "SILO-09 spare-parts conservation holds 100%")
	ctx.assert_true(ws_ver.it_ops.active_incident.is_empty() and ws_ver.it_ops.recurring_resolved_count == 0, "Zero timer-spam recurring tickets spawned in systemic mode")

	# Run B: Counterfactual Altered Report diverts AI Engineering to eq_gen_main -> exposes IT discrepancy!
	var ws_alt := WorldState.new(9001)
	ws_alt.load_scenario(SILO09_SCENARIO_PATH, KnowledgeStore.ROLE_IT, 9001, sim_cfg, bal_cfg)
	ws_alt.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l06"})
	ws_alt.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_pump_l06", "choice": KnowledgeStore.CHOICE_ALTER, "divert_eq_id": "eq_gen_main"})
	for _s2 in range(280):
		ws_alt.step_fixed(0.20)
	ctx.assert_true(ws_alt.knowledge.discrepancies_detected >= 1, "Altered Ticket #01 filing triggers real physical Discrepancy Audit on SILO-09")
	ctx.assert_true(ws_alt.habitat.it_suspicion > ws_ver.habitat.it_suspicion, "Altered Ticket #01 filing increases IT Suspicion vs. Verified filing")
	ctx.assert_true(ws_alt.compute_state_signature() != ws_ver.compute_state_signature(), "Verified vs. Altered Ticket #01 trajectories diverge cleanly on same Seed 9001")
	ws_ver.dispose()
	ws_alt.dispose()


func _test_standing_policies_authority_delegation_and_save_v2(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# 1. Authority enforcement: IT cannot toggle Chief Engineer Standing Policies!
	var ws_it := WorldState.new(9001)
	ws_it.load_scenario(SILO09_SCENARIO_PATH, KnowledgeStore.ROLE_IT, 9001, sim_cfg, bal_cfg)
	var sig_before := ws_it.compute_state_signature()
	ws_it.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_HAUL, "enabled": true})
	var res_it := ws_it.step_fixed(0.0)
	var cmd_res: Array = res_it["commands"]
	ctx.assert_true(not cmd_res.is_empty() and not bool(cmd_res[0]["ok"]) and str(cmd_res[0]["error"]) == "unauthorized_role", "IT is strictly blocked from mutating Chief Engineer Standing Policies")
	ctx.assert_eq(ws_it.compute_state_signature(), sig_before, "Rejected Standing Policy command causes zero state delta")
	ws_it.dispose()

	# 2. Chief Engineer enables all 3 Standing Policies -> autonomous zero-chore haul, repair & breaker reset!
	var ws := WorldState.new(9001)
	ws.load_scenario(SILO09_SCENARIO_PATH, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)
	ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_HAUL, "enabled": true})
	ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_REPAIR, "enabled": true})
	ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_RESET, "enabled": true})
	ws.step_fixed(0.0)
	ctx.assert_eq(ws.standing_policies.get_enabled_count(), 3, "All 3 Chief Engineer Standing Policies toggle ON via CommandBus")

	# Step 30 ticks (mid-haul!) -> Save v2 -> verify bit-exact 60-tick replay parity!
	for _m in range(30):
		ws.step_fixed(0.20)
	ctx.assert_true(ws.standing_policies.actions_taken >= 1, "Standing Policy autonomously dispatched first Porter Spine haul")
	var saved := SaveManager.save_to_file(ws, TEST_SAVE_PATH)
	ctx.assert_true(saved, "SaveManager v2 saves full 31-room SILO-09 mid-campaign snapshot")

	var ws_reloaded := WorldState.new(1)
	var loaded := SaveManager.load_from_file(ws_reloaded, TEST_SAVE_PATH)
	ctx.assert_true(loaded, "SaveManager v2 reloads full 31-room SILO-09 snapshot cleanly")
	ctx.assert_eq(ws_reloaded.standing_policies.get_enabled_count(), 3, "Reloaded snapshot restores all 3 Standing Policies")
	ctx.assert_eq(ws_reloaded.compute_state_signature(), ws.compute_state_signature(), "Reloaded 31-room SILO-09 matches live state signature bit-for-bit")

	for _r in range(60):
		ws.step_fixed(0.20)
		ws_reloaded.step_fixed(0.20)
	ctx.assert_eq(ws_reloaded.compute_state_signature(), ws.compute_state_signature(), "31-room SILO-09 mid-campaign replay stays bit-exact 60 ticks after reload")

	# Continue until Standing Policies finish full repair & reset breaker autonomously!
	for _f in range(220):
		ws.step_fixed(0.20)
	ctx.assert_true(ws.sys_campaign.ticket_01_resolved, "Standing Policies autonomously resolve Ticket #01 pump seal fault")
	ctx.assert_true(ws.power_net.tripped_breakers.is_empty(), "Auto-Reset Standing Policy re-energizes cleared L06-L08 Breaker")
	ctx.assert_true(ws.atmosphere.avg_air_quality_pct >= 88.0, "Full 31-room SILO-09 air recovers cleanly above 88%% (got %.1f%%)" % ws.atmosphere.avg_air_quality_pct)
	ctx.assert_true(bool(ws.logistics.verify_conservation(ws.dwellers)["ok"]), "Standing Policies preserve 100% spare-parts conservation")

	SaveManager.delete_slot(TEST_SAVE_PATH)
	ws.dispose()
	ws_reloaded.dispose()


func _test_full_30_cycle_campaign_both_roles_and_conservation(ctx) -> void:
	# Use accelerated 10s/cycle sim_cfg for fast deterministic 30-cycle full-campaign soak (1,500 fixed ticks = 300 sim seconds = 30 cycles!)
	var fast_sim_cfg := {"clock": {"seconds_per_cycle": 10.0, "default_speed": 1.0}}
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# 1. Chief Engineer 30-Cycle Campaign with Standing Policies enabled
	var ws_eng := WorldState.new(9001)
	ws_eng.load_scenario(SILO09_SCENARIO_PATH, KnowledgeStore.ROLE_ENG, 9001, fast_sim_cfg, bal_cfg)
	ws_eng.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_HAUL, "enabled": true})
	ws_eng.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_REPAIR, "enabled": true})
	ws_eng.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_RESET, "enabled": true})
	for _t in range(1520):
		ws_eng.step_fixed(0.20)
		if ws_eng.sys_campaign.outcome != SystemicCampaign.OUTCOME_ACTIVE:
			break
	ctx.assert_eq(ws_eng.sys_campaign.outcome, SystemicCampaign.OUTCOME_VICTORY, "Chief Engineer completes full 30-Cycle SILO-09 Campaign with VICTORY")
	ctx.assert_true(ws_eng.clock.total_cycles >= 30, "Chief Engineer campaign reached Cycle 30 (%d)" % ws_eng.clock.total_cycles)
	ctx.assert_true(ws_eng.sys_campaign.foundry_parts_crafted >= 20, "Foundry physically crafted spare parts across 30 cycles (%d)" % ws_eng.sys_campaign.foundry_parts_crafted)
	ctx.assert_true(bool(ws_eng.logistics.verify_conservation(ws_eng.dwellers)["ok"]), "30-Cycle Chief Engineer campaign keeps 100% strict item conservation")
	ctx.assert_true(not is_nan(ws_eng.atmosphere.avg_air_quality_pct) and ws_eng.atmosphere.avg_air_quality_pct >= 65.0, "30-Cycle Chief Engineer air stable with zero NaNs (%.1f%%)" % ws_eng.atmosphere.avg_air_quality_pct)
	ws_eng.dispose()

	# 2. Head of IT 30-Cycle Campaign (actively restoring failed relays & filing verified disclosures alongside AI Engineering)
	var ws_it := WorldState.new(9001)
	ws_it.load_scenario(SILO09_SCENARIO_PATH, KnowledgeStore.ROLE_IT, 9001, fast_sim_cfg, bal_cfg)
	ws_it.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l06"})
	ws_it.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_pump_l06", "choice": KnowledgeStore.CHOICE_VERIFIED})
	for _t2 in range(1520):
		if (_t2 % 10) == 0:
			var off_r := ws_it.data_net.get_offline_relays(ws_it.equipment)
			if not off_r.is_empty() and ws_it.habitat.it_compute >= SystemicOps.RELAY_REPAIR_COMPUTE_COST:
				ws_it.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": off_r[0]})
			var peq := ws_it.get_primary_fault_target()
			if not peq.is_empty() and ws_it.equipment.get_worst_component_health(peq) < 55.0 and not ws_it.knowledge.has_filed_report_for(peq):
				var pv := ws_it.get_role_view(KnowledgeStore.ROLE_IT, peq)
				if str(pv.get("signal_status", "")) in [KnowledgeStore.SIG_LIVE, KnowledgeStore.SIG_INFORMANT]:
					ws_it.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": peq, "choice": KnowledgeStore.CHOICE_VERIFIED})
		ws_it.step_fixed(0.20)
		if ws_it.sys_campaign.outcome != SystemicCampaign.OUTCOME_ACTIVE:
			break
	ctx.assert_eq(ws_it.sys_campaign.outcome, SystemicCampaign.OUTCOME_VICTORY, "Head of IT completes full 30-Cycle SILO-09 Campaign with VICTORY")
	ctx.assert_true(ws_it.clock.total_cycles >= 30, "Head of IT campaign reached Cycle 30 (%d)" % ws_it.clock.total_cycles)
	ctx.assert_true(bool(ws_it.logistics.verify_conservation(ws_it.dwellers)["ok"]), "30-Cycle Head of IT campaign keeps 100% strict item conservation")
	ctx.assert_true(ws_it.habitat.it_suspicion < 80.0 and not is_nan(ws_it.habitat.it_suspicion), "30-Cycle Head of IT stays below Purge Suspicion with zero NaNs")
	ws_it.dispose()


func _test_guided_objective_plain_english(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var forbidden := ["eq_", "l06_", "r_", "part_"]

	var ws_e := WorldState.new(9001)
	ws_e.load_scenario(SILO09_SCENARIO_PATH, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)
	var ge := ws_e.sys_campaign.get_guided_objective(ws_e)
	var ge_txt := (str(ge.get("headline", "")) + " " + str(ge.get("next_step", ""))).to_lower()
	var clean_e := not str(ge.get("headline", "")).is_empty() and str(ge.get("focus_room_id", "")) == "l06_water_reservoir_tanks"
	for bad: String in forbidden:
		if ge_txt.find(bad) != -1:
			clean_e = false
	ctx.assert_true(clean_e, "Chief Engineer Guided Objective Banner is plain English with zero raw internal IDs")

	# Reproduce desktop-UAT Defect #1: manual lockout + seal swap + breaker reset WITHOUT clearing lockout
	# must NOT resolve Ticket #01 or declare ALL SYSTEMS STABLE until pump is re-energized!
	ws_e.logistics.containers["l06_water_reservoir_tanks"]["items"]["part_seal"] = 1
	ws_e.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_pump_l06", "isolated": true})
	ws_e.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_pump_l06", "comp_id": "impeller_seal", "mode": "lockout", "require_local_part": true})
	for _s in range(25):
		ws_e.step_fixed(0.20)
	if not ws_e.power_net.tripped_breakers.is_empty():
		ws_e.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_breaker_life_l06"})
		ws_e.step_fixed(0.20)
	ctx.assert_true(not ws_e.sys_campaign.ticket_01_resolved, "Ticket #01 stays unresolved while repaired L06 Pump is still Locked Out (OFF)")
	var ge_lock := ws_e.sys_campaign.get_guided_objective(ws_e)
	ctx.assert_true(str(ge_lock.get("headline", "")).find("RE-ENERGIZE") != -1 and str(ge_lock.get("headline", "")).find("STABLE") == -1, "Guided Banner prompts RE-ENERGIZE / CLEAR LOCKOUT instead of ALL SYSTEMS STABLE")

	# Clear Lockout -> pump energizes to 100%, Ticket #01 resolves, and banner turns ALL SYSTEMS STABLE!
	ws_e.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_pump_l06", "isolated": false})
	ws_e.step_fixed(0.20)
	ctx.assert_true(float(ws_e.equipment.get_instance("eq_pump_l06").get("powered_ratio", 0.0)) >= 0.95, "Clearing Lockout re-energizes L06 Deep Water Pump to 100% power")
	ctx.assert_true(ws_e.sys_campaign.ticket_01_resolved, "Ticket #01 resolves only once L06 Deep Water Pump is repaired AND re-energized")
	var ge_ok := ws_e.sys_campaign.get_guided_objective(ws_e)
	ctx.assert_true(str(ge_ok.get("headline", "")).find("ALL SYSTEMS STABLE") != -1, "Guided Banner reports ALL SYSTEMS STABLE once pump is operating live")
	ws_e.dispose()

	var ws_i := WorldState.new(9001)
	ws_i.load_scenario(SILO09_SCENARIO_PATH, KnowledgeStore.ROLE_IT, 9001, sim_cfg, bal_cfg)
	var gi := ws_i.sys_campaign.get_guided_objective(ws_i)
	var gi_txt := (str(gi.get("headline", "")) + " " + str(gi.get("next_step", ""))).to_lower()
	var clean_i := str(gi.get("headline", "")).find("STEP 1") != -1 and gi_txt.find("blind spot") != -1
	for bad2: String in forbidden:
		if gi_txt.find(bad2) != -1:
			clean_i = false
	ctx.assert_true(clean_i, "Head of IT Guided Objective Banner explains L06 Blind Spot in plain English with zero raw IDs")
	ws_i.dispose()


func _test_1200_dweller_31_room_systemic_performance(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var bp := _load_json(SILO09_BP_PATH)
	var ws := WorldState.new(9009)
	ws.load_blueprint(bp, null, sim_cfg, bal_cfg, 1200, false, KnowledgeStore.ROLE_ENG)
	ctx.assert_eq(ws.dwellers.count, 1200, "Full 31-room systemic SILO-09 spawns 1,200 dwellers cleanly")

	# Warmup 10 ticks
	for _w in range(10):
		ws.step_fixed(0.20)

	var t0 := Time.get_ticks_usec()
	for _i in range(100):
		ws.step_fixed(0.20)
	var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var avg_ms := elapsed_ms / 100.0
	print("  [PERF V3-4] 1,200-dweller 31-room systemic SILO-09 step_fixed(0.20) avg = %.3f ms (target < 2.500 ms)" % avg_ms)
	ctx.assert_true(avg_ms < 2.500, "1,200-dweller 31-room systemic SILO-09 avg %.3f ms stays below 2.500 ms budget" % avg_ms)
	ws.dispose()
