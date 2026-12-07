extends RefCounted
## V3-13 Verification Suite: Head of IT Agency, AFK Exploit Elimination,
## Disclosure Consequence Divergence, Blueprint-Mode Thriller Levers + Save v2 Parity,
## Blind-Spot Attribution Accuracy, Live UX Layout Stability, and DEC-10 Zero Audio.

const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"
const SILO09_SCENARIO := "res://data/scenarios/silo_09_campaign.json"
const SUBSECTOR_SCENARIO := "res://data/scenarios/slice_subsector_06_fault.json"
const TEST_SAVE_PATH := "user://test_v3_13_thriller_save.json"


func run_tests(ctx) -> void:
	_test_it_afk_fails_while_active_it_wins(ctx)
	_test_it_disclosure_consequences_and_observer_safety(ctx)
	_test_blueprint_thriller_levers_and_save_v2_parity(ctx)
	_test_v3_13_ui_attribution_workbench_picker_pins_and_dec10(ctx)


func _test_it_afk_fails_while_active_it_wins(ctx) -> void:
	var fast_sim_cfg := {"clock": {"seconds_per_cycle": 10.0, "default_speed": 1.0}}
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# 1. AFK Head of IT resolving ONLY Ticket #01 (or neglecting C12-C30 faults/relays) MUST fail Dismissal instead of scoring free Victory!
	var ws_afk := WorldState.new(9001)
	ws_afk.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_IT, 9001, fast_sim_cfg, bal_cfg)
	ws_afk.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l06"})
	ws_afk.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_pump_l06", "choice": KnowledgeStore.CHOICE_VERIFIED})
	for _s in range(1550):
		ws_afk.step_fixed(0.20)
		if ws_afk.sys_campaign.outcome != SystemicCampaign.OUTCOME_ACTIVE:
			break
	ctx.assert_true(ws_afk.sys_campaign.outcome != SystemicCampaign.OUTCOME_VICTORY, "AFK Head of IT after Ticket #01 cannot exploit free Victory (outcome=%s)" % ws_afk.sys_campaign.outcome)
	ctx.assert_eq(ws_afk.sys_campaign.outcome, SystemicCampaign.OUTCOME_DISMISSED, "Chronic unfiled IT faults & dead relays trigger Dismissal (trust=%.1f)" % ws_afk.knowledge.eng_trust_in_it)
	ws_afk.dispose()

	# 2. Active Head of IT restoring dead trunks & filing verified telemetry completes 30-Cycle SILO-09 Campaign cleanly!
	var ws_act := WorldState.new(9001)
	ws_act.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_IT, 9001, fast_sim_cfg, bal_cfg)
	var disclosures_filed := 0
	var relays_fixed := 0
	for i in range(1520):
		if (i % 8) == 0:
			var off_r := ws_act.data_net.get_offline_relays(ws_act.equipment)
			if not off_r.is_empty() and ws_act.habitat.it_compute >= SystemicOps.RELAY_REPAIR_COMPUTE_COST:
				ws_act.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": off_r[0]})
				relays_fixed += 1
			for feq in ws_act.get_prioritized_fault_targets(3):
				if ws_act.equipment.get_worst_component_health(feq) < 55.0 and not ws_act.knowledge.has_filed_report_for(feq):
					var pv := ws_act.get_role_view(KnowledgeStore.ROLE_IT, feq)
					if str(pv.get("signal_status", "")) in [KnowledgeStore.SIG_LIVE, KnowledgeStore.SIG_INFORMANT]:
						ws_act.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": feq, "choice": KnowledgeStore.CHOICE_VERIFIED})
						disclosures_filed += 1
						break
		ws_act.step_fixed(0.20)
		if ws_act.sys_campaign.outcome != SystemicCampaign.OUTCOME_ACTIVE:
			break
	ctx.assert_eq(ws_act.sys_campaign.outcome, SystemicCampaign.OUTCOME_VICTORY, "Active Head of IT completes full 30-cycle campaign cleanly")
	ctx.assert_true(relays_fixed >= 2 and disclosures_filed >= 3, "Active IT resolved post-opening relays & disclosures (%d relays, %d filings)" % [relays_fixed, disclosures_filed])
	ctx.assert_true(ws_act.habitat.it_suspicion < 25.0 and ws_act.knowledge.eng_trust_in_it >= 60.0, "Honest active watch keeps suspicion low (%.1f%%) and Eng trust high (%.1f%%)" % [ws_act.habitat.it_suspicion, ws_act.knowledge.eng_trust_in_it])
	ws_act.dispose()

	# 3. Observer AI stays unaffected & stable
	var ws_obs := WorldState.new(9001)
	ws_obs.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_OBSERVER, 9001, fast_sim_cfg, bal_cfg)
	for _o in range(1520):
		ws_obs.step_fixed(0.20)
		if ws_obs.sys_campaign.outcome != SystemicCampaign.OUTCOME_ACTIVE:
			break
	ctx.assert_eq(ws_obs.sys_campaign.outcome, SystemicCampaign.OUTCOME_VICTORY, "Observer AI remains 100% capable of finishing SILO-09 Campaign cleanly")
	ws_obs.dispose()


func _test_it_disclosure_consequences_and_observer_safety(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# Run A: VERIFIED severe critical fault drops suspicion (-3.5%) & boosts trust, while stirring local bay grievance!
	var ws_v := WorldState.new(6001)
	ws_v.load_scenario(SUBSECTOR_SCENARIO, KnowledgeStore.ROLE_IT, 6001, sim_cfg, bal_cfg)
	ws_v.habitat.it_suspicion = 20.0
	var g_before_v := ws_v.dwellers.get_room_avg_grievance("r_scrubber_bay")
	ws_v.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	ws_v.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_VERIFIED})
	ws_v.step_fixed(0.20)
	var g_after_v := ws_v.dwellers.get_room_avg_grievance("r_scrubber_bay")
	ctx.assert_true(ws_v.habitat.it_suspicion < 17.5, "Honest VERIFIED filing cools IT Suspicion (20.0 -> %.1f%%)" % ws_v.habitat.it_suspicion)
	ctx.assert_true(g_after_v > g_before_v + 1.5, "Verified critical failure warning visibly increases target bay grievance (%.1f -> %.1f)" % [g_before_v, g_after_v])
	ws_v.dispose()

	# Run B: SUPPRESS buys 12s walkthrough delay & calms bay anxiety, at suspicion cost & future audit exposure
	var ws_s := WorldState.new(6001)
	ws_s.load_scenario(SUBSECTOR_SCENARIO, KnowledgeStore.ROLE_IT, 6001, sim_cfg, bal_cfg)
	var g_before_s := ws_s.dwellers.get_room_avg_grievance("r_scrubber_bay")
	ws_s.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	ws_s.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_SUPPRESS})
	ws_s.step_fixed(0.20)
	var g_after_s := ws_s.dwellers.get_room_avg_grievance("r_scrubber_bay")
	ctx.assert_true(g_after_s < g_before_s, "SUPPRESS filing dampens immediate crowd grievance in fault bay (%.1f -> %.1f)" % [g_before_s, g_after_s])
	# Advance 8s (< 12s suppress window): Engineering must NOT have walked into suppressed r_scrubber_bay yet!
	for _k in range(40):
		ws_s.step_fixed(0.20)
	ctx.assert_true(not ws_s.knowledge.eng_inspected_rooms.has("r_scrubber_bay"), "SUPPRESS delays AI Engineering walkthrough into r_scrubber_bay for 12s")
	ws_s.dispose()


func _test_blueprint_thriller_levers_and_save_v2_parity(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(9001)
	ws.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_IT, 9001, sim_cfg, bal_cfg)
	ws.habitat.it_compute = 50.0

	# 1. Wiretap on blind-spot room l06_water_reservoir_tanks works in blueprint_mode (no legacy protocol lock!)
	ws.enqueue_command(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l06_water_reservoir_tanks"})
	ws.enqueue_command(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "l08_foundry_reclamation"})
	var res := ws.step_fixed(0.20)
	ctx.assert_true(ws.vault.wiretaps.has("l06_water_reservoir_tanks"), "CMD_WIRETAP_ROOM activates wiretap directly in blueprint_mode")
	ctx.assert_true(ws.is_room_door_locked("l08_foundry_reclamation"), "CMD_TOGGLE_DOOR_LOCK seals bulkheads in blueprint_mode")
	ctx.assert_true((res["commands"] as Array).size() == 2 and bool((res["commands"] as Array)[0]["ok"]) and bool((res["commands"] as Array)[1]["ok"]), "Both Wiretap and Door Lock commands accepted cleanly")

	# Advance past blueprint uncover delay (~0.15 cycles = 14.4s) -> uncovers Vault dossier & grants human-eyes intel on L06!
	for _w in range(90):
		ws.step_fixed(0.20)
	ctx.assert_true(ws.vault.dossiers.size() >= 1, "Blueprint Wiretap uncovers a Vault intelligence dossier cleanly")
	var v_l06 := ws.get_role_view(KnowledgeStore.ROLE_IT, "eq_pump_l06")
	ctx.assert_eq(str(v_l06.get("signal_status", "")), KnowledgeStore.SIG_INFORMANT, "Wiretap intercept grants INFORMANT human-eyes telemetry on blind-spot L06 bay")

	# 2. Mask Fault & Fake Hazard work in blueprint_mode & tick deterministically across Save/Load v2
	ws.habitat.it_compute = 45.0
	var g_mask_pre := ws.dwellers.get_room_avg_grievance("l06_water_reservoir_tanks")
	ws.enqueue_command(WorldState.CMD_SPOOF_MASK_FAULT, {"room_id": "l06_water_reservoir_tanks"})
	ws.enqueue_command(WorldState.CMD_SPOOF_FAKE_HAZARD, {"room_id": "l01_crown_cafeteria"})
	ws.step_fixed(0.20)
	ctx.assert_true(float(ws.rooms["l06_water_reservoir_tanks"].get("spoof_mask_cycles", 0.0)) > 0.0, "CMD_SPOOF_MASK_FAULT sets spoof_mask_cycles in blueprint_mode")
	ctx.assert_true(float(ws.rooms["l01_crown_cafeteria"].get("fake_hazard_cycles", 0.0)) > 0.0, "CMD_SPOOF_FAKE_HAZARD sets fake_hazard_cycles in blueprint_mode")
	ctx.assert_true(ws.dwellers.get_room_avg_grievance("l06_water_reservoir_tanks") < g_mask_pre, "Spoof Mask lowers target bay grievance")

	ctx.assert_true(SaveManager.save_to_file(ws, TEST_SAVE_PATH), "SaveManager v2 saves mid-thriller state cleanly")
	var ws_re := WorldState.new(1234)
	ctx.assert_true(SaveManager.load_from_file(ws_re, TEST_SAVE_PATH), "SaveManager v2 reloads mid-thriller state cleanly")
	ctx.assert_eq(ws_re.compute_state_signature(), ws.compute_state_signature(), "Immediate reloaded signature matches live thriller state bit-for-bit")
	for _t in range(40):
		ws.step_fixed(0.20)
		ws_re.step_fixed(0.20)
	ctx.assert_eq(ws_re.compute_state_signature(), ws.compute_state_signature(), "Post-reload 40-tick simulation stays bit-exact identical across Wiretap/Spoof/DoorLock timers")

	SaveManager.delete_slot(TEST_SAVE_PATH)
	ws.dispose()
	ws_re.dispose()


func _test_v3_13_ui_attribution_workbench_picker_pins_and_dec10(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# 1. EquipmentWorkbenchModal: stable breaker button & active swap card replaces Dispatch/Crew buttons
	var ws := WorldState.new(9001)
	ws.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)
	var modal := EquipmentWorkbenchModal.new()
	modal.open_for_equipment(ws, "eq_pump_l06")
	ctx.assert_true(modal._breaker_btn.visible, "Workbench keeps upstream breaker slot visible to avoid Step 2 layout jump")
	modal.open_for_equipment(ws, "eq_scrubber_l08")
	ctx.assert_true(modal._breaker_btn.visible and modal._breaker_btn.disabled and modal._breaker_btn.text.find("NOMINAL") != -1, "Healthy bay shows disabled NOMINAL breaker slot keeping zero-jump alignment")
	ws.logistics.produce_item("l06_water_reservoir_tanks", "part_seal", 1)
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
		"eq_id": "eq_pump_l06",
		"comp_id": "impeller_seal",
		"mode": "lockout",
		"require_local_part": true,
		"timed": true,
	})
	ws.step_fixed(0.20)
	modal.open_for_equipment(ws, "eq_pump_l06")
	var card0_txt := _collect_text(modal._comp_box.get_child(0)) if modal._comp_box.get_child_count() > 0 else ""
	ctx.assert_true(card0_txt.find("TECHNICIAN SWAPPING") != -1 and card0_txt.find("DISPATCH PORTER") == -1, "Active swap card replaces Dispatch Porter / Crew Repair row cleanly")
	modal.free()
	ws.dispose()

	# 2. ScenarioRolePicker: full-card clicks wired via card containers (blurb/rdesc mouse_filter == IGNORE)
	var picker := ScenarioRolePicker.new()
	picker.open_picker("", "", false)
	ctx.assert_true(picker._scenario_list.get_child_count() >= 1 and picker._role_list.get_child_count() >= 1, "ScenarioRolePicker builds scenario & role cards")
	var sc0 := picker._scenario_list.get_child(0) as Control
	var rc0 := picker._role_list.get_child(0) as Control
	ctx.assert_eq(sc0.mouse_filter, Control.MOUSE_FILTER_STOP, "Scenario card accepts clicks across its entire body")
	ctx.assert_eq(rc0.mouse_filter, Control.MOUSE_FILTER_STOP, "Role card accepts clicks across its entire body")
	picker.free()

	# 3. CutawayHudOverlay: pins intersecting avoid_rect (DirectiveCard) never remain inside avoid_rect!
	var ws_pin := WorldState.new(9001)
	ws_pin.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_IT, 9001, sim_cfg, bal_cfg)
	var hud := CutawayHudOverlay.new()
	hud.setup()
	var rrects: Dictionary = {}
	for i in range(ws_pin.room_order.size()):
		rrects[ws_pin.room_order[i]] = Rect2(0.0, float(i) * 40.0, 220.0, 40.0)
	var avoid := Rect2(18.0, 66.0, 340.0, 120.0)
	hud.update_overlay(ws_pin, Transform2D.IDENTITY, rrects, {}, Rect2(16.0, 60.0, 1100.0, 800.0), avoid, "", "", Vector2.ZERO, false, 0.05)
	var overlap_avoid := false
	for pb in hud._pin_pool:
		if pb.visible:
			var pr := Rect2(pb.position, pb.size)
			if pr.intersects(avoid):
				overlap_avoid = true
	ctx.assert_true(not overlap_avoid, "CutawayHudOverlay keeps all visible pins strictly outside DirectiveCard avoid_rect")
	hud.free()
	ws_pin.dispose()

	# 4. RoleSlicePanel: Unpowered blind-spot NEVER falsely points to L06 Reservoir Data Relay, AND IT SYSTEMS tab is populated
	var ws_unp := WorldState.new(9001)
	ws_unp.load_scenario(SILO09_SCENARIO, KnowledgeStore.ROLE_IT, 9001, sim_cfg, bal_cfg)
	ws_unp.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l06"})
	ws_unp.step_fixed(0.20)
	# Now isolate/unpower L08 relay so L08 becomes unpowered while L06 relay is ONLINE!
	ws_unp.equipment.inject_component_health("eq_scrubber_l08", "impeller_seal", 18.0)
	ws_unp.equipment.instances["eq_relay_deep"]["powered_ratio"] = 0.0
	ws_unp.data_net.solve(ws_unp.equipment, ws_unp.rooms, ws_unp.room_order)
	ws_unp.knowledge.update_from_world(ws_unp, ws_unp.clock.sim_elapsed_seconds)
	var rp := RoleSlicePanel.new()
	rp.setup()
	rp.refresh(ws_unp, "eq_scrubber_l08", "l08_upper_air_scrubber", true)
	var rp_txt := _collect_text(rp)
	ctx.assert_true(rp_txt.find("RESTORE L06 RESERVOIR DATA RELAY") == -1, "Unpowered relay blind spot never falsely blames L06 Reservoir Data Relay")
	ctx.assert_true(rp_txt.find("TRUST, AUDIT & SURVEILLANCE") != -1 and rp_txt.find("PLANT ROOM WIRETAP") != -1, "Head of IT drawer exposes covert bay overrides and SYSTEMS trust card")
	rp.free()
	ws_unp.dispose()

	# 5. DEC-10 Zero-Audio compliance check across V3-13 touched scripts
	for p in [
		"res://src/sim/people/dweller_store.gd",
		"res://src/sim/people/dept_ai_controller.gd",
		"res://src/sim/ops/shadow_ops.gd",
		"res://src/sim/ops/vault_and_crises.gd",
		"res://src/sim/ops/systemic_campaign.gd",
		"res://src/sim/ops/knowledge_store.gd",
		"res://src/sim/core/systemic_ops.gd",
		"res://src/sim/core/world_state.gd",
		"res://src/ui/equipment_workbench_modal.gd",
		"res://src/ui/scenario_role_picker.gd",
		"res://src/ui/cutaway_hud_overlay.gd",
		"res://src/ui/role_slice_panel.gd",
		"res://src/game/vertical_slice_stage.gd",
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
