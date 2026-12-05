extends RefCounted
## V3-10 Headless Verification Suite: 3-Act Interactive Teaching Tutorial (ADR-048).
## Verifies all 14 steps across Chief Engineer (Sub-Sector 06), Head of IT (Blind Spots & Disclosure),
## and Quartermaster (Hydro-Thermal Depot 07), plus prefs persistence, Act jump, plain English & DEC-10.

const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"


func run_tests(ctx) -> void:
	_test_step_catalog_plain_english(ctx)
	_test_full_act1_engineer_progression(ctx)
	_test_full_act2_it_progression(ctx)
	_test_full_act3_qm_and_graduation(ctx)
	_test_act_jump_and_prefs_persistence(ctx)
	_test_zero_audio_dec10_guardrail(ctx)


func _test_step_catalog_plain_english(ctx) -> void:
	var td := TutorialDirector.new()
	ctx.assert_eq(td.get_step_count(), 14, "TutorialDirector defines all 14 progressive lessons across 3 Acts")
	var seen_ids: Dictionary = {}
	for s in TutorialDirector.STEPS:
		var sid := str(s.get("id", ""))
		ctx.assert_true(not sid.is_empty() and not seen_ids.has(sid), "Unique tutorial step id: %s" % sid)
		seen_ids[sid] = true
		var combined := str(s.get("title", "")) + " " + str(s.get("body", "")) + " " + str(s.get("move", ""))
		ctx.assert_true(
			combined.find("eq_") == -1 and combined.find("r_scrubber") == -1 and combined.find("ht_") == -1 and combined.find("CMD_") == -1,
			"Plain everyday English in tutorial step %s (zero raw internal IDs)" % sid
		)


func _test_full_act1_engineer_progression(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var td := TutorialDirector.new()
	var step := td.start_tutorial(1)
	ctx.assert_eq(str(step["id"]), "tut_welcome_camera", "Act I starts on tut_welcome_camera")

	var ws := WorldState.new(6001)
	ws.load_scenario(TutorialDirector.SCENARIO_ACT1, KnowledgeStore.ROLE_ENG, 6001, sim_cfg, bal_cfg)
	ws.step_fixed(0.20)
	td.on_step_entered(ws, "role_default")

	# Step 1: Camera interaction advances -> tut_power_lens
	var r1 := td.evaluate_live(ws, {"active_lens": "role_default", "workbench_open": false, "camera_interacted": true})
	ctx.assert_true(bool(r1["advanced"]), "Step 1 advances on camera/focus interaction")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_power_lens", "Step 2 is tut_power_lens")
	td.on_step_entered(ws, "role_default")

	# Step 2: Switching to F3 Air lens advances -> tut_send_porter
	var r2 := td.evaluate_live(ws, {"active_lens": "air", "workbench_open": false, "camera_interacted": false})
	ctx.assert_true(bool(r2["advanced"]), "Step 2 advances when player switches cutaway lens")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_send_porter", "Step 3 is tut_send_porter")
	td.on_step_entered(ws, "air")

	# Step 3: Dispatch Porter with Impeller Seal -> tut_wait_delivery
	ws.enqueue_command(WorldState.CMD_DISPATCH_HAUL_PART, {"item_id": "part_seal", "to_room_id": "r_scrubber_bay"})
	ws.step_fixed(0.20)
	var r3 := td.evaluate_live(ws, {"active_lens": "air", "workbench_open": false})
	ctx.assert_true(bool(r3["advanced"]), "Step 3 advances immediately on Porter dispatch")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_wait_delivery", "Step 4 is tut_wait_delivery")
	td.on_step_entered(ws, "air")

	# Step 4: Sim advances until Porter delivers seal to r_scrubber_bay -> tut_open_workbench
	var delivered := false
	for _t in range(180):
		ws.step_fixed(0.20)
		var r4 := td.evaluate_live(ws, {"active_lens": "air", "workbench_open": false})
		if bool(r4["advanced"]):
			delivered = true
			break
	ctx.assert_true(delivered, "Step 4 waits for real Spine Porter delivery and auto-advances on arrival")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_open_workbench", "Step 5 is tut_open_workbench")
	td.on_step_entered(ws, "air")

	# Step 5: Open Equipment Workbench -> tut_safe_lockout
	var r5 := td.evaluate_live(ws, {"active_lens": "air", "workbench_open": true})
	ctx.assert_true(bool(r5["advanced"]), "Step 5 advances when Workbench opens")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_safe_lockout", "Step 6 is tut_safe_lockout")
	td.on_step_entered(ws, "air")

	# Step 6: Engage Safe Lockout -> tut_swap_seal
	ws.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": true})
	ws.step_fixed(0.20)
	var r6 := td.evaluate_live(ws, {"active_lens": "air", "workbench_open": true})
	ctx.assert_true(bool(r6["advanced"]), "Step 6 advances when Safe Lockout is engaged")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_swap_seal", "Step 7 is tut_swap_seal")
	td.on_step_entered(ws, "air")

	# Step 7: Swap Impeller Seal -> tut_reenergize_and_reset
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal"})
	ws.step_fixed(0.20)
	var r7 := td.evaluate_live(ws, {"active_lens": "air", "workbench_open": true})
	ctx.assert_true(bool(r7["advanced"]), "Step 7 advances when Impeller Seal is swapped")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_reenergize_and_reset", "Step 8 is tut_reenergize_and_reset")
	td.on_step_entered(ws, "air")

	# Step 8: Clear Lockout & Reset any tripped breaker -> tut_standing_policies
	ws.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": false})
	ws.step_fixed(0.20)
	for br_id in ws.power_net.tripped_breakers.duplicate():
		ws.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": str(br_id)})
	ws.step_fixed(0.20)
	var r8 := td.evaluate_live(ws, {"active_lens": "air", "workbench_open": false})
	ctx.assert_true(bool(r8["advanced"]), "Step 8 advances when scrubber is re-energized and breakers are restored")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_standing_policies", "Step 9 is tut_standing_policies")
	td.on_step_entered(ws, "air")

	# Step 9: Enable Auto-Haul Standing Policy -> transitions to Act II Head of IT!
	ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_HAUL, "enabled": true})
	ws.step_fixed(0.20)
	var r9 := td.evaluate_live(ws, {"active_lens": "air", "workbench_open": false})
	ctx.assert_true(bool(r9["advanced"]) and bool(r9["needs_scene_reload"]), "Step 9 advances to Act II and requests role/scenario reload")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_it_blindspot", "Step 10 is Act II Head of IT tut_it_blindspot")
	ws.dispose()


func _test_full_act2_it_progression(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var td := TutorialDirector.new()
	td.start_tutorial(2)
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_it_blindspot", "Act II starts on tut_it_blindspot")

	var ws := WorldState.new(6001)
	ws.load_scenario(TutorialDirector.SCENARIO_ACT2, KnowledgeStore.ROLE_IT, 6001, sim_cfg, bal_cfg)
	ws.step_fixed(0.20)
	td.on_step_entered(ws, "data")

	# Step 10: Restore Spine Data Relay -> tut_it_disclosure
	ws.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	ws.step_fixed(0.20)
	var r10 := td.evaluate_live(ws, {"active_lens": "data", "workbench_open": false})
	ctx.assert_true(bool(r10["advanced"]), "Step 10 advances when IT blind spot is lifted")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_it_disclosure", "Step 11 is tut_it_disclosure")
	td.on_step_entered(ws, "data")

	# Step 11: File IT Disclosure -> transitions to Act III Quartermaster!
	ws.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_VERIFIED})
	ws.step_fixed(0.20)
	var r11 := td.evaluate_live(ws, {"active_lens": "data", "workbench_open": false})
	ctx.assert_true(bool(r11["advanced"]) and bool(r11["needs_scene_reload"]), "Step 11 advances to Act III Quartermaster and requests scenario reload")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_qm_supply", "Step 12 is Act III Quartermaster tut_qm_supply")
	ws.dispose()


func _test_full_act3_qm_and_graduation(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var td := TutorialDirector.new()
	td.start_tutorial(3)
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_qm_supply", "Act III starts on tut_qm_supply")

	var ws := WorldState.new(7070)
	ws.load_scenario(TutorialDirector.SCENARIO_ACT3, KnowledgeStore.ROLE_QM, 7070, sim_cfg, bal_cfg)
	ws.step_fixed(0.20)
	td.on_step_entered(ws, "water")

	# Step 12: Switch Spine Lane Priority to Parts Express -> tut_qm_craft
	ws.enqueue_command(WorldState.CMD_QM_SET_PRIORITY_LANE, {"lane_id": QuartermasterState.LANE_PARTS_EXPRESS})
	ws.step_fixed(0.20)
	var r12 := td.evaluate_live(ws, {"active_lens": "water", "workbench_open": false})
	ctx.assert_true(bool(r12["advanced"]), "Step 12 advances when Quartermaster engages Parts Express lane")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_qm_craft", "Step 13 is tut_qm_craft")
	td.on_step_entered(ws, "water")

	# Step 13: Queue Seal fabrication on powered Lathe -> Step 14 Graduation!
	ws.enqueue_command(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": "part_seal"})
	ws.step_fixed(0.20)
	var r13 := td.evaluate_live(ws, {"active_lens": "water", "workbench_open": false})
	ctx.assert_true(bool(r13["advanced"]) and bool(r13["completed_now"]), "Step 13 advances cleanly to Graduation and marks completed_now")
	ctx.assert_eq(str(td.get_current_step()["id"]), "tut_complete", "Step 14 is tut_complete Graduation")
	ctx.assert_true(td.completed, "TutorialDirector records completion on Graduation")
	ws.dispose()


func _test_act_jump_and_prefs_persistence(ctx) -> void:
	var tmp := "user://test_v3_10_tut_prefs.json"
	var td := TutorialDirector.new()
	td.start_tutorial(1)
	var j2 := td.jump_to_act(2)
	ctx.assert_eq(str(j2["step"]["id"]), "tut_it_blindspot", "jump_to_act(2) lands cleanly on Act II Head of IT")
	var j3 := td.jump_to_act(3)
	ctx.assert_eq(str(j3["step"]["id"]), "tut_qm_supply", "jump_to_act(3) lands cleanly on Act III Quartermaster")
	td.completed = true
	ctx.assert_true(td.save_prefs(tmp), "TutorialDirector saves completion prefs cleanly")
	var td2 := TutorialDirector.new()
	td2.load_prefs(tmp)
	ctx.assert_true(td2.completed, "Reloaded TutorialDirector restores completion flag")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))


func _test_zero_audio_dec10_guardrail(ctx) -> void:
	for p in [
		"res://src/sim/ops/tutorial_director.gd",
		"res://src/ui/tutorial_overlay.gd",
	]:
		var f := FileAccess.open(p, FileAccess.READ)
		ctx.assert_true(f != null, "Readable V3-10 script: %s" % p)
		var txt := f.get_as_text() if f != null else ""
		if f != null:
			f.close()
		ctx.assert_true(txt.find("AudioStreamPlayer") == -1 and txt.find("AudioServer") == -1, "DEC-10 zero-audio preserved in %s" % p.get_file())


static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}
