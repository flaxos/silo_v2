extends RefCounted
## V3-12 Comprehensive Verification Suite: Timed Lockout vs. Hot-Swap Dilemma,
## Standing Policy Overtime Fatigue & Contactor Thermal Lockout, Scrap-Backed Foundry
## & Salvage Conservation, Deterministic Act I-III Waves, and V3-12 UI & DEC-10 Checks.

const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"
const SILO09_SCENARIO := "res://data/scenarios/silo_09_campaign.json"
const SUBSECTOR_SCENARIO := "res://data/scenarios/slice_subsector_06_fault.json"


func run_tests(ctx) -> void:
	_test_timed_swap_lockout_vs_hotswap_and_save_v2(ctx)
	_test_standing_policies_fatigue_rest_and_contactor_lockout(ctx)
	_test_scrap_salvage_and_foundry_scarcity_conservation(ctx)
	_test_pressure_waves_stop_afk_exploit_and_reward_active_play(ctx)
	_test_v3_12_workbench_panel_ui_and_zero_audio(ctx)


func _test_timed_swap_lockout_vs_hotswap_and_save_v2(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(6001)
	ws.load_scenario(SUBSECTOR_SCENARIO, KnowledgeStore.ROLE_ENG, 6001, sim_cfg, bal_cfg)

	# 1. Hot-Swap duration is strictly faster (0.60x) than Safe Lockout, while Overtime Strain slows swaps (1.35x)
	var lock_s := ws.equipment.compute_swap_duration_s("eq_scrubber_01", "impeller_seal", "lockout", 0.0)
	var hot_s := ws.equipment.compute_swap_duration_s("eq_scrubber_01", "impeller_seal", "hot_swap", 0.0)
	var strain_s := ws.equipment.compute_swap_duration_s("eq_scrubber_01", "impeller_seal", "lockout", 75.0)
	ctx.assert_true(absf(lock_s - 7.0) < 0.05, "Catalog impeller_seal (14s) Safe Lockout scales to 7.0s (got %.1fs)" % lock_s)
	ctx.assert_true(absf(hot_s - 4.2) < 0.05 and hot_s < lock_s, "Hot-Swap duration is 40%% faster than Safe Lockout (%.1fs vs %.1fs)" % [hot_s, lock_s])
	ctx.assert_true(strain_s > lock_s * 1.25, "Crew Overtime Strain >=65%% slows Safe Lockout cleanly (%.1fs > %.1fs)" % [strain_s, lock_s])

	# 2. Deliver part_seal on site & initiate 1-click Timed Safe Lockout Swap from energized state
	ws.logistics.produce_item("r_scrubber_bay", "part_seal", 1)
	var seals_init := ws.logistics.get_silo_stored("part_seal")
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
		"eq_id": "eq_scrubber_01",
		"comp_id": "impeller_seal",
		"mode": "lockout",
		"require_local_part": true,
		"timed": true,
	})
	var start_res := ws.step_fixed(0.0)
	ctx.assert_true(bool((start_res["commands"] as Array)[0]["ok"]), "Timed Lockout swap command accepted")
	ctx.assert_true(ws.equipment.has_active_swap("eq_scrubber_01"), "Active timed swap registered on eq_scrubber_01")
	ctx.assert_true(bool(ws.equipment.instances["eq_scrubber_01"]["isolated"]), "Timed Lockout engages physical isolation during swap")
	ctx.assert_eq(ws.logistics.get_silo_stored("part_seal"), seals_init - 1, "Spare part consumed discretely at timed swap start")
	ctx.assert_true(bool(ws.logistics.verify_conservation(ws.dwellers)["ok"]), "Strict item conservation holds mid-timed-swap")

	# 3. Mid-swap SaveManager v2 snapshot restores active_swap & completes bit-exactly in sync with live state!
	for _m in range(15): # 3.0s < 7.0s
		ws.step_fixed(0.20)
	ctx.assert_true(ws.equipment.has_active_swap("eq_scrubber_01"), "Timed swap remains active at 3.0s (< 7.0s)")
	var save_p := "user://saves/test_v3_12_mid_swap.json"
	ctx.assert_true(SaveManager.save_to_file(ws, save_p), "SaveManager v2 writes mid-swap snapshot")
	var ws_b := WorldState.new(1)
	ctx.assert_true(SaveManager.load_from_file(ws_b, save_p), "SaveManager v2 reloads mid-swap snapshot")
	ctx.assert_eq(ws_b.compute_state_signature(), ws.compute_state_signature(), "Mid-swap Save/Load v2 state signature is bit-exact")

	for _c in range(25): # +5.0s -> 8.0s > 7.0s completion!
		ws.step_fixed(0.20)
		ws_b.step_fixed(0.20)
	ctx.assert_eq(ws_b.compute_state_signature(), ws.compute_state_signature(), "Mid-swap Save/Load stays bit-exact after swap completion")
	ctx.assert_true(not ws.equipment.has_active_swap("eq_scrubber_01"), "Timed swap cleared upon completion")
	ctx.assert_true(ws.equipment.get_worst_component_health("eq_scrubber_01") >= 95.0, "Timed swap restored impeller_seal health to >=95%")
	ctx.assert_true(not bool(ws.equipment.instances["eq_scrubber_01"]["isolated"]), "1-click live Lockout auto-re-energizes equipment once swap finishes")
	ctx.assert_true(int(ws.logistics.get_silo_stored("scrap_stock")) >= 1, "Completed non-wrong timed swap salvaged +1 scrap_stock")
	ctx.assert_true(bool(ws.logistics.verify_conservation(ws.dwellers)["ok"]), "Discrete conservation holds after timed swap + salvage")

	# 4. Pre-locked manual lockout preserves isolated=true on completion (Tutorial / Lockout discipline parity!)
	ws.equipment.inject_component_health("eq_scrubber_01", "impeller_seal", 20.0)
	ws.logistics.produce_item("r_scrubber_bay", "part_seal", 1)
	ws.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": true})
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
		"eq_id": "eq_scrubber_01",
		"comp_id": "impeller_seal",
		"mode": "lockout",
		"require_local_part": true,
		"timed": true,
	})
	for _m2 in range(40):
		ws.step_fixed(0.20)
	ctx.assert_true(bool(ws.equipment.instances["eq_scrubber_01"]["isolated"]), "Pre-locked Safe Lockout remains isolated until engineer clears Step 1")

	SaveManager.delete_slot(save_p)
	ws_b.dispose()
	ws.dispose()


func _test_standing_policies_fatigue_rest_and_contactor_lockout(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(9001)
	ws.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)

	ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_HAUL, "enabled": true})
	ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_REPAIR, "enabled": true})
	ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_RESET, "enabled": true})
	ws.step_fixed(0.0)

	# 1. Sustained multi-machine policy dispatches accumulate Overtime Fatigue & trigger Rest Cooldown >= 90%
	ws.standing_policies.crew_overtime_fatigue = 86.0
	ws.step_fixed(0.20)
	ctx.assert_true(ws.standing_policies.is_strained(), "Crew fatigue >=65% registers Overtime Strain")
	ctx.assert_true(ws.standing_policies.get_overtime_grievance_rate() > 0.0, "Overtime Strain produces positive porter/tech grievance rate")
	ws.standing_policies._record_dispatch_fatigue()
	ctx.assert_true(ws.standing_policies.is_resting() and ws.standing_policies.rest_cooldown_s >= 9.0, "Hitting >=90% fatigue puts Auto-Crew into mandatory Shift Rest Cooldown")

	# Turning policies OFF accelerates recovery cleanly
	ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_HAUL, "enabled": false})
	ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_REPAIR, "enabled": false})
	ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_RESET, "enabled": false})
	var fat_pre := ws.standing_policies.crew_overtime_fatigue
	for _r in range(15):
		ws.step_fixed(0.20)
	ctx.assert_true(ws.standing_policies.crew_overtime_fatigue < fat_pre - 5.0, "Disabling Auto-Crew cools fatigue cleanly")

	# 2. Breaker Contactor Thermal Wear & Streak Lockout on Auto-Reset
	var bid := "eq_breaker_life_l06"
	var h0 := float((ws.equipment.instances[bid]["components"]["power_contactor"] as Dictionary)["health"])
	var r1 := ws.equipment.apply_auto_reset_breaker(bid)
	var h1 := float((ws.equipment.instances[bid]["components"]["power_contactor"] as Dictionary)["health"])
	ctx.assert_true(bool(r1.get("ok", false)) and h1 < h0 - 10.0, "First Auto-Reset succeeds while adding contactor thermal wear (%.1f -> %.1f)" % [h0, h1])

	ws.equipment.instances[bid]["breaker_tripped"] = true
	ws.equipment.instances[bid]["breaker_closed"] = false
	var r2 := ws.equipment.apply_auto_reset_breaker(bid)
	ctx.assert_true(not bool(r2.get("ok", false)) and bool(r2.get("locked_out", false)), "Repeated Auto-Reset hits Thermal Contactor Lockout on streak >= 2")
	ctx.assert_true(float(ws.equipment.instances[bid]["auto_reset_lockout_s"]) >= 30.0, "Thermal lockout sets ~36s auto-reset block cooldown")

	# Manual Chief Engineer reset clears streak & thermal lockout immediately!
	ws.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": bid, "force_close": true})
	var man_res := ws.step_fixed(0.0)
	ctx.assert_true(bool((man_res["commands"] as Array)[0]["ok"]), "Manual Chief Engineer breaker reset overrides Thermal Contactor Lockout immediately")
	ctx.assert_eq(int(ws.equipment.instances[bid]["auto_reset_streak"]), 0, "Manual breaker reset zeroes auto_reset_streak")
	ctx.assert_true(float(ws.equipment.instances[bid]["auto_reset_lockout_s"]) <= 0.0, "Manual breaker reset clears thermal lockout timer")
	ws.dispose()


func _test_scrap_salvage_and_foundry_scarcity_conservation(ctx) -> void:
	var sim_cfg := {"clock": {"seconds_per_cycle": 10.0, "default_speed": 1.0}}
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(9001)
	ws.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)

	# 1. Wrong component swap consumes part & yields ZERO scrap salvage!
	ws.logistics.produce_item("l06_water_reservoir_tanks", "part_relay", 1)
	var scrap_init := ws.logistics.get_silo_stored("scrap_stock")
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
		"eq_id": "eq_pump_l06",
		"comp_id": "pressure_sensor",
		"mode": "lockout",
		"require_local_part": true,
	})
	ws.step_fixed(0.0)
	ctx.assert_eq(ws.logistics.get_silo_stored("scrap_stock"), scrap_init, "Wrong component swap yields ZERO scrap salvage while consuming the spare")

	# 2. Valid repair salvages +1 scrap_stock strictly conserved
	ws.logistics.produce_item("l06_water_reservoir_tanks", "part_seal", 1)
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
		"eq_id": "eq_pump_l06",
		"comp_id": "impeller_seal",
		"mode": "lockout",
		"require_local_part": true,
	})
	ws.step_fixed(0.0)
	ctx.assert_eq(ws.logistics.get_silo_stored("scrap_stock"), scrap_init + 1, "Replacing damaged impeller_seal salvages +1 Reclaimed Scrap")
	ctx.assert_true(bool(ws.logistics.verify_conservation(ws.dwellers)["ok"]), "Conservation holds cleanly across wrong-swap + valid salvage")

	# 3. Blacking out L08 Foundry bay halts Foundry spare-part forging completely!
	var crafted_pre := ws.sys_campaign.foundry_parts_crafted
	ws.rooms["l08_foundry_reclamation"]["door_locked"] = true
	ws.sys_campaign._step_foundry_manufacturing(ws, 1, 1)
	ctx.assert_eq(ws.sys_campaign.foundry_parts_crafted, crafted_pre, "Sealed/unpowered Foundry bay halts free part manufacturing")
	ctx.assert_true(not ws.sys_campaign.foundry_idle_reason.is_empty(), "Halted Foundry publishes plain-English foundry_idle_reason")
	ws.rooms["l08_foundry_reclamation"]["door_locked"] = false

	# 4. Restored Foundry spends scrap_stock via consumed_in_crafting cleanly
	var scrap_crafted_pre := int(ws.logistics.consumed_in_crafting.get("scrap_stock", 0))
	ws.sys_campaign._step_foundry_manufacturing(ws, 2, 2)
	ctx.assert_true(ws.sys_campaign.foundry_parts_crafted > crafted_pre, "Powered Foundry forges parts cleanly")
	ctx.assert_true(int(ws.logistics.consumed_in_crafting.get("scrap_stock", 0)) > scrap_crafted_pre, "Foundry forging consumes scrap_stock via consumed_in_crafting (no free printing)")
	ctx.assert_true(bool(ws.logistics.verify_conservation(ws.dwellers)["ok"]), "Foundry scrap-backed manufacturing obeys 100% discrete conservation")
	ws.dispose()


func _test_pressure_waves_stop_afk_exploit_and_reward_active_play(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH) # 96s real watch cycles
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# 1. Triggering Wave C06, C12, C16 dynamically stresses hardware & emits plain-English CausalEventLog entries
	var ws_w := WorldState.new(9001)
	ws_w.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)
	ws_w.sys_campaign._step_pressure_waves(ws_w, 6)
	ws_w.sys_campaign._step_pressure_waves(ws_w, 12)
	ws_w.sys_campaign._step_pressure_waves(ws_w, 16)
	ctx.assert_true(ws_w.sys_campaign.triggered_waves.has("c06") and ws_w.sys_campaign.triggered_waves.has("c12") and ws_w.sys_campaign.triggered_waves.has("c16"), "Pressure waves C06/C12/C16 trigger deterministically without duplicate firing")
	var wave_ev_clean := true
	for ev in ws_w.causal_log.events:
		if str(ev.get("kind", "")) == "campaign_pressure_wave":
			var txt := (str(ev.get("title", "")) + " " + str(ev.get("detail", ""))).to_lower()
			if txt.find("eq_") != -1 or txt.find("l0") != -1 or txt.find("part_") != -1:
				wave_ev_clean = false
	ctx.assert_true(wave_ev_clean, "Pressure wave CausalEventLog messages use 100% plain English with zero raw IDs")

	# 2. Prove Probe B AFK exploit (Enable 3 Standing Policies @ t=0 then AFK under real 96s waves) no longer wins Effortlessly!
	var ws_afk := WorldState.new(9001)
	ws_afk.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)
	ws_afk.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_HAUL, "enabled": true})
	ws_afk.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_REPAIR, "enabled": true})
	ws_afk.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_RESET, "enabled": true})
	for _s in range(11000): # up to ~23 cycles at 2s step_dt via step() or step_fixed
		ws_afk.step(2.0)
		ws_afk.clock.set_paused(false)
		if ws_afk.sys_campaign.outcome != SystemicCampaign.OUTCOME_ACTIVE:
			break
	ctx.assert_true(ws_afk.sys_campaign.outcome != SystemicCampaign.OUTCOME_VICTORY and ws_afk.sys_campaign.outcome != SystemicCampaign.OUTCOME_ACTIVE, "100%% AFK Standing Policies exploit fails before Cycle 30 Victory (%s @ C%d)" % [ws_afk.sys_campaign.outcome, ws_afk.clock.total_cycles])
	ws_w.dispose()
	ws_afk.dispose()


func _test_v3_12_workbench_panel_ui_and_zero_audio(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(6001)
	ws.load_scenario(SUBSECTOR_SCENARIO, KnowledgeStore.ROLE_ENG, 6001, sim_cfg, bal_cfg)
	ws.logistics.produce_item("r_scrubber_bay", "part_seal", 1)

	# 1. EquipmentWorkbenchModal renders dual SAFE LOCKOUT vs HOT-SWAP duration buttons when energized
	var modal := EquipmentWorkbenchModal.new()
	modal.setup()
	modal.open_for_equipment(ws, "eq_scrubber_01")
	var txt_all := _collect_text(modal)
	ctx.assert_true(txt_all.find("SAFE LOCKOUT") != -1 and txt_all.find("HOT-SWAP") != -1 and txt_all.find("25% ARC") != -1, "EquipmentWorkbenchModal presents timed SAFE LOCKOUT vs faster 25%% ARC HOT-SWAP choices")

	# 2. Initiating timed swap displays live progress bar & countdown banner cleanly
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
		"eq_id": "eq_scrubber_01",
		"comp_id": "impeller_seal",
		"mode": "lockout",
		"require_local_part": true,
		"timed": true,
	})
	ws.step_fixed(0.20)
	ws.step_fixed(0.20)
	modal.refresh(ws)
	ctx.assert_true(modal._swap_prog_panel.visible and modal._swap_prog_bar.value > 0.0, "EquipmentWorkbenchModal shows live timed swap progress bar & countdown")
	modal.free()

	# 3. RoleSlicePanel renders Crew Fatigue badge in SYSTEMS tab
	ws.standing_policies.crew_overtime_fatigue = 72.0
	var panel := RoleSlicePanel.new()
	panel.setup()
	panel.set_active_tab(RoleSlicePanel.TAB_SYSTEMS)
	panel.refresh(ws, "", "", true)
	var ptxt := _collect_text(panel)
	ctx.assert_true(ptxt.find("OVERTIME STRAIN") != -1, "RoleSlicePanel SYSTEMS tab surfaces Crew Fatigue OVERTIME STRAIN telemetry")
	panel.free()
	ws.dispose()

	# 4. Zero-Audio DEC-10 guardrail across all V3-12 modified scripts
	for p in [
		"res://src/sim/world/equipment_store.gd",
		"res://src/sim/world/logistics_sim.gd",
		"res://src/sim/ops/standing_policies.gd",
		"res://src/sim/ops/systemic_campaign.gd",
		"res://src/ui/equipment_workbench_modal.gd",
		"res://src/ui/role_slice_panel.gd",
		"res://src/game/equipment_node_view.gd",
	]:
		var f := FileAccess.open(p, FileAccess.READ)
		var src := f.get_as_text() if f != null else ""
		if f != null:
			f.close()
		ctx.assert_true(src.find("AudioStreamPlayer") == -1 and src.find("AudioServer") == -1, "DEC-10 zero-audio preserved in %s" % p.get_file())


static func _collect_text(node: Node) -> String:
	var parts := PackedStringArray()
	if node is Label:
		parts.append((node as Label).text)
	elif node is Button:
		parts.append((node as Button).text)
	elif node is RichTextLabel:
		parts.append((node as RichTextLabel).text)
	for ch in node.get_children():
		parts.append(_collect_text(ch))
	return " | ".join(parts)


static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}
