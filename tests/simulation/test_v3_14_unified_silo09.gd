extends RefCounted
## V3-14 Verification Suite: Unified 3-Role SILO-09 (IT <-> Engineering <-> Quartermaster),
## Cistern Buffering & Potable Bottling, Thermal Wear Escalation, Cargo Desk Logistics,
## AFK QM Famine vs Active 30-Cycle 3-Role Victory, Save v2 Parity & DEC-10 Zero Audio.

const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"
const SILO09_BP := "res://data/blueprints/silo_09_canonical.json"
const SILO09_SCENARIO := "res://data/scenarios/silo_09_campaign.json"
const TEST_SAVE_PATH := "user://test_v3_14_unified_save.json"


func run_tests(ctx) -> void:
	_test_silo09_blueprint_and_quartermaster_scenario(ctx)
	_test_cistern_buffer_and_thermal_wear_cascade(ctx)
	_test_quartermaster_mechanics_famine_victory_and_save_v2(ctx)


func _test_silo09_blueprint_and_quartermaster_scenario(ctx) -> void:
	var svc := BlueprintService.new()
	var lres := svc.load_from_file(SILO09_BP)
	ctx.assert_true(bool(lres.get("ok", false)), "silo_09_canonical.json loads cleanly")
	var val := svc.validate(true)
	ctx.assert_true(bool(val.get("ok", false)), "silo_09_canonical.json passes TopologyValidator (0 errors/warnings)")
	ctx.assert_eq(int(val.get("error_count", -1)), 0, "silo_09_canonical.json has 0 validation errors")
	ctx.assert_eq(int(val.get("warning_count", -1)), 0, "silo_09_canonical.json has 0 validation warnings")
	var bp: Dictionary = svc.blueprint
	ctx.assert_eq((bp.get("rooms", []) as Array).size(), 31, "Canonical SILO-09 preserves all 31 rooms")
	ctx.assert_eq((bp.get("equipment", []) as Array).size(), 26, "Canonical SILO-09 mounts all 26 systemic equipment nodes")
	ctx.assert_true(not bool((bp.get("rules", {}) as Dictionary).get("allow_lifts", true)), "Canonical SILO-09 enforces allow_lifts == false")

	var sc := _load_json(SILO09_SCENARIO)
	var roles: Array = sc.get("playable_roles", [])
	ctx.assert_true(KnowledgeStore.ROLE_IT in roles and KnowledgeStore.ROLE_ENG in roles and KnowledgeStore.ROLE_QM in roles, "silo_09_campaign.json offers all 3 playable roles (IT, Engineering, Quartermaster)")

	var picker := ScenarioRolePicker.new()
	picker.open_picker(SILO09_SCENARIO, KnowledgeStore.ROLE_QM, false)
	var role_names: Array[String] = []
	for child in picker._role_list.get_children():
		role_names.append(_collect_text(child))
	var picker_blob := " || ".join(role_names)
	ctx.assert_true(picker_blob.find("QUARTERMASTER") != -1 and picker_blob.find("HEAD OF IT") != -1 and picker_blob.find("CHIEF ENGINEER") != -1, "ScenarioRolePicker exposes Quartermaster, Head of IT & Chief Engineer for SILO-09")
	picker.free()


func _test_cistern_buffer_and_thermal_wear_cascade(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# 1. Cistern Reserve Buffers Water Network During L06 Pump Outage; Draining Stalls L01 Ration Bottler & Coolers
	var ws := WorldState.new(9001)
	var lr := ws.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)
	ctx.assert_true(bool(lr.get("ok", false)), "SILO-09 boots into Chief Engineer cleanly with 26 machines")
	ctx.assert_eq(ws.equipment.order.size(), 26, "Live SILO-09 EquipmentStore holds 26 wired machines")
	for nid in ["eq_cistern_l06", "eq_valve_l06", "eq_filter_l05", "eq_exchanger_l05", "eq_chiller_l10", "eq_lathe_l08", "eq_cargo_desk_l04", "eq_ration_station_l01"]:
		ctx.assert_true(ws.equipment.instances.has(nid), "SILO-09 installs %s" % nid)

	ws.step(8.0)
	var bottler_on := ws.quartermaster.get_equipment_status_by_def(ws, "eq_def_ration_station", true)
	ctx.assert_true(bool(bottler_on.get("active", false)), "L01 Ration Bottler active under live potable water & power")
	var base_chiller_kw := ws.equipment.get_effective_cooling_kw("eq_chiller_l10")
	ctx.assert_true(base_chiller_kw > 8.0, "L10 Coolant Chiller provides strong baseline cooling (%.1f kW)" % base_chiller_kw)

	var cis_before := float(ws.equipment.instances["eq_cistern_l06"]["cistern_stored_l"])
	ws.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_pump_l06", "isolated": true})
	ws.step(4.0)
	var cis_after := float(ws.equipment.instances["eq_cistern_l06"]["cistern_stored_l"])
	var p_buffered := ws.fluid_net.get_room_pressure("l01_crown_cafeteria")
	ctx.assert_true(cis_after < cis_before and p_buffered >= 35.0, "Reserve Cistern discharges (%.1f -> %.1f L) to sustain L01 pressure (%.1f%%)" % [cis_before, cis_after, p_buffered])

	ws.equipment.instances["eq_cistern_l06"]["cistern_stored_l"] = 0.0
	ws.step(2.0)
	var bottler_dry := ws.quartermaster.get_equipment_status_by_def(ws, "eq_def_ration_station", true)
	var dry_chiller_kw := ws.equipment.get_effective_cooling_kw("eq_chiller_l10")
	ctx.assert_true(not bool(bottler_dry.get("active", true)) and str(bottler_dry.get("reason", "")) == "no water", "Drained Cistern stalls L01 Ration Bottler with 'no water' diagnostic")
	ctx.assert_true(dry_chiller_kw < base_chiller_kw * 0.60, "Water loss degrades L10 Coolant Chiller capacity (%.1f -> %.1f kW)" % [base_chiller_kw, dry_chiller_kw])
	ws.dispose()

	# 2. Thermal Wear Escalation: Overheated Room (>= 36C) Wears Active Machine Components Faster Than Cool Room
	var ws_cool := WorldState.new(9012)
	var ws_hot := WorldState.new(9012)
	ws_cool.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_ENG, 9012, sim_cfg, bal_cfg)
	ws_hot.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_ENG, 9012, sim_cfg, bal_cfg)
	ws_hot.equipment.instances["eq_chiller_l10"]["isolated"] = true
	ws_hot.equipment.instances["eq_exchanger_l05"]["isolated"] = true
	var h_cool0 := ws_cool.equipment.get_worst_component_health("eq_gen_main")
	var h_hot0 := ws_hot.equipment.get_worst_component_health("eq_gen_main")
	var gen_rid := str(ws_cool.equipment.instances["eq_gen_main"]["room_id"])
	for _t in range(50):
		ws_cool.rooms[gen_rid]["temp_c"] = 22.0
		ws_hot.rooms[gen_rid]["temp_c"] = 48.0
		ws_cool.equipment.step(0.20, 10.0, 1.0, ws_cool.rooms)
		ws_hot.equipment.step(0.20, 10.0, 1.0, ws_hot.rooms)
	var wear_cool := h_cool0 - ws_cool.equipment.get_worst_component_health("eq_gen_main")
	var wear_hot := h_hot0 - ws_hot.equipment.get_worst_component_health("eq_gen_main")
	ctx.assert_true(wear_hot > wear_cool * 1.40, "Unchilled >=36C bay accelerates component wear (hot %.3f vs cool %.3f)" % [wear_hot, wear_cool])
	ws_cool.dispose()
	ws_hot.dispose()


func _test_quartermaster_mechanics_famine_victory_and_save_v2(ctx) -> void:
	var fast_sim_cfg := {"clock": {"seconds_per_cycle": 10.0, "default_speed": 1.0}}
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# 1. Role Authority + Cargo Desk Speed Bonus + Bottling Ration Attenuation + Save v2 Parity
	var ws_qm := WorldState.new(9001)
	ws_qm.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_QM, 9001, fast_sim_cfg, bal_cfg)
	ctx.assert_eq(ws_qm.active_role_id, KnowledgeStore.ROLE_QM, "SILO-09 boots into Quartermaster Role #3 cleanly")
	var rej_before: int = ws_qm.command_bus.rejected_count
	ws_qm.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_breaker_hv_main"})
	ws_qm.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_pump_l06", "choice": KnowledgeStore.CHOICE_VERIFIED})
	ws_qm.step_fixed(0.20)
	ctx.assert_eq(ws_qm.command_bus.rejected_count, rej_before + 2, "Role #3 rejects Engineering breaker toggles & IT disclosures in CommandBus")
	ws_qm.enqueue_command(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": "part_seal"})
	ws_qm.enqueue_command(WorldState.CMD_QM_DISPATCH_RATIONS, {"item_id": "crate_rations"})
	ws_qm.step_fixed(0.20)
	ctx.assert_eq(ws_qm.quartermaster.craft_queue.size(), 1, "Role #3 crafts spares on L08 Deep Foundry Lathe")
	ctx.assert_true(ws_qm.quartermaster.has_active_ration_job(), "Role #3 dispatches Ration Relief along Spine")

	var spd_on := ws_qm.quartermaster.get_haul_speed_multiplier("part_seal", ws_qm)
	ws_qm.equipment.instances["eq_cargo_desk_l04"]["isolated"] = true
	var spd_off := ws_qm.quartermaster.get_haul_speed_multiplier("part_seal", ws_qm)
	ws_qm.equipment.instances["eq_cargo_desk_l04"]["isolated"] = false
	ctx.assert_true(absf((spd_on - spd_off) - 0.10) < 0.02, "Powered L04 Cargo Dispatch Desk adds +0.10x Porter speed (on=%.2f, off=%.2f)" % [spd_on, spd_off])

	ws_qm.step(10.0)
	ctx.assert_true(SaveManager.save_to_file(ws_qm, TEST_SAVE_PATH), "Save v2 writes active SILO-09 Quartermaster run cleanly")
	var ws_rel := WorldState.new(1)
	ctx.assert_true(SaveManager.load_from_file(ws_rel, TEST_SAVE_PATH), "Save v2 reloads SILO-09 Quartermaster state cleanly")
	ctx.assert_eq(ws_rel.compute_state_signature(), ws_qm.compute_state_signature(), "Immediate reloaded SILO-09 QM Save v2 signature matches live state bit-for-bit")
	for _p in range(20):
		ws_qm.step_fixed(0.20)
		ws_rel.step_fixed(0.20)
	ctx.assert_eq(ws_rel.compute_state_signature(), ws_qm.compute_state_signature(), "Reloaded SILO-09 QM Save v2 matches live signature deterministically over 20 steps")
	SaveManager.delete_slot(TEST_SAVE_PATH)
	ws_rel.dispose()
	ws_qm.dispose()

	# 2. AFK Quartermaster Fails via Hunger/Famine Oversight Instead of Scoring Free Victory
	var ws_afk := WorldState.new(9001)
	ws_afk.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_QM, 9001, fast_sim_cfg, bal_cfg)
	for _a in range(1550):
		ws_afk.step_fixed(0.20)
		if ws_afk.sys_campaign.outcome != SystemicCampaign.OUTCOME_ACTIVE:
			break
	ctx.assert_true(ws_afk.sys_campaign.outcome != SystemicCampaign.OUTCOME_VICTORY, "AFK Quartermaster cannot score free Victory (outcome=%s)" % ws_afk.sys_campaign.outcome)
	ctx.assert_eq(ws_afk.sys_campaign.outcome, SystemicCampaign.OUTCOME_DISMISSED, "AFK Quartermaster fails Dismissal when rations collapse (rations=%.1f%%, standing=%.1f%%)" % [ws_afk.habitat.rations_pct, ws_afk.quartermaster.qm_standing])
	ws_afk.dispose()

	# 3. Active Quartermaster + Observer + Chief Engineer All Complete 30-Cycle Unified SILO-09 Campaign
	var ws_act_qm := WorldState.new(9001)
	ws_act_qm.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_QM, 9001, fast_sim_cfg, bal_cfg)
	for tick in range(1550):
		if (tick % 10) == 0:
			if ws_act_qm.habitat.rations_pct < 68.0 and not ws_act_qm.quartermaster.has_active_ration_job() and ws_act_qm.logistics.get_silo_available("crate_rations") >= 1:
				ws_act_qm.enqueue_command(WorldState.CMD_QM_DISPATCH_RATIONS, {"item_id": "crate_rations"})
			elif ws_act_qm.quartermaster.craft_queue.is_empty() and ws_act_qm.logistics.get_silo_available("scrap_stock") >= 1:
				for pid in ["part_seal", "part_relay", "part_coil"]:
					if ws_act_qm.logistics.get_silo_stored(pid) < int(ws_act_qm.quartermaster.reserve_quotas.get(pid, 2)):
						ws_act_qm.enqueue_command(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": pid})
						break
		ws_act_qm.step_fixed(0.20)
		if ws_act_qm.sys_campaign.outcome != SystemicCampaign.OUTCOME_ACTIVE:
			break
	ctx.assert_eq(ws_act_qm.sys_campaign.outcome, SystemicCampaign.OUTCOME_VICTORY, "Active Quartermaster finishes full 30-cycle SILO-09 campaign (standing=%.1f%%, rations=%.1f%%)" % [ws_act_qm.quartermaster.qm_standing, ws_act_qm.habitat.rations_pct])
	ctx.assert_true(bool(ws_act_qm.logistics.verify_conservation(ws_act_qm.dwellers)["ok"]), "Strict item conservation holds across 30-cycle SILO-09 QM Victory")
	ws_act_qm.dispose()

	var ws_obs := WorldState.new(9001)
	ws_obs.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_OBSERVER, 9001, fast_sim_cfg, bal_cfg)
	for _o in range(1550):
		ws_obs.step_fixed(0.20)
		if ws_obs.sys_campaign.outcome != SystemicCampaign.OUTCOME_ACTIVE:
			break
	ctx.assert_eq(ws_obs.sys_campaign.outcome, SystemicCampaign.OUTCOME_VICTORY, "Autonomous Observer AI completes 30-cycle unified 26-machine SILO-09 cleanly")
	ws_obs.dispose()

	# 4. DEC-10 Zero-Audio compliance across V3-14 touched scripts
	for p in [
		"res://src/sim/world/equipment_store.gd",
		"res://src/sim/ops/quartermaster_ops.gd",
		"res://src/sim/people/dept_ai_controller.gd",
		"res://src/sim/ops/systemic_campaign.gd",
		"res://src/sim/world/logistics_sim.gd",
		"res://src/sim/core/world_state.gd",
		"res://src/ui/quartermaster_panel_builder.gd",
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
