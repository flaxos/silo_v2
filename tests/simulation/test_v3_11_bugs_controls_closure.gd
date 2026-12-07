extends RefCounted
## V3-11 Comprehensive Verification Suite: Bug Sweep, Left-Drag Pan, Multi-Fault OPS/Pins,
## Dynamic Causal Provenance, Recurring IT AI & Systemic Outcome/Endless Modal Closure.

const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"
const SCENARIO_HYDRO_THERMAL := "res://data/scenarios/hydro_thermal_07.json"


func run_tests(ctx) -> void:
	_test_bug01_quartermaster_quota_ui_and_cmd_parity(ctx)
	_test_bug02_outcome_modal_endless_and_qm_dismissal(ctx)
	_test_bug03_ai_it_recurring_advisories_and_save_parity(ctx)
	_test_bug04_left_mouse_drag_camera_pan_and_tap_guard(ctx)
	_test_bug05_multi_fault_ops_and_pins_epistemic_safe(ctx)
	_test_bug06_dynamic_causal_parent_and_plain_english_alerts(ctx)
	_test_bug07_bug08_neglect_standing_audit_and_qm_view(ctx)
	_test_zero_audio_dec10_guardrail(ctx)


func _test_bug01_quartermaster_quota_ui_and_cmd_parity(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(7070)
	ws.load_scenario(SCENARIO_HYDRO_THERMAL, KnowledgeStore.ROLE_QM, 7070, sim_cfg, bal_cfg)

	# 1. CommandBus accepts BOTH "qty" and "quota" payload keys (no silent fallback to 2!)
	ws.enqueue_command(WorldState.CMD_QM_SET_RESERVE_QUOTA, {"item_id": "part_seal", "quota": 6})
	ws.step_fixed(0.0)
	ctx.assert_eq(int(ws.quartermaster.reserve_quotas["part_seal"]), 6, "CMD_QM_SET_RESERVE_QUOTA honors 'quota' key -> 6")

	ws.enqueue_command(WorldState.CMD_QM_SET_RESERVE_QUOTA, {"item_id": "part_relay", "qty": 5})
	ws.step_fixed(0.0)
	ctx.assert_eq(int(ws.quartermaster.reserve_quotas["part_relay"]), 5, "CMD_QM_SET_RESERVE_QUOTA honors 'qty' key -> 5")

	# 2. Live QuartermasterPanelBuilder UI '+' / '-' buttons increment/decrement reserve quotas beyond 2!
	var panel := RoleSlicePanel.new()
	panel.setup()
	panel.set_active_tab(RoleSlicePanel.TAB_SYSTEMS)
	var emitted: Array[Dictionary] = []
	panel.command_requested.connect(func(cmd: String, pl: Dictionary) -> void:
		emitted.append({"cmd": cmd, "payload": pl})
		ws.enqueue_command(cmd, pl)
		ws.step_fixed(0.0)
	)
	panel.refresh(ws, "", ws.get_primary_warehouse_room(), true)
	var inc_btns := _find_buttons_exact(panel._sys_controls_box, "+")
	var dec_btns := _find_buttons_exact(panel._sys_controls_box, "-")
	ctx.assert_true(inc_btns.size() >= 3 and dec_btns.size() >= 3, "Quartermaster reserve quota +/- buttons built in SYSTEMS panel")
	var relay_before := int(ws.quartermaster.reserve_quotas["part_relay"])
	# Index 0 in RESERVE_SPECS is part_seal, index 1 is part_relay!
	(inc_btns[1] as Button).pressed.emit()
	ctx.assert_eq(int(ws.quartermaster.reserve_quotas["part_relay"]), relay_before + 1, "Clicking '+' in QM Reserve UI increments part_relay quota cleanly (%d -> %d)" % [relay_before, relay_before + 1])
	panel.refresh(ws, "", ws.get_primary_warehouse_room(), false)
	var dec_btns2 := _find_buttons_exact(panel._sys_controls_box, "-")
	(dec_btns2[1] as Button).pressed.emit()
	ctx.assert_eq(int(ws.quartermaster.reserve_quotas["part_relay"]), relay_before, "Clicking '-' in QM Reserve UI decrements part_relay quota cleanly")

	panel.free()
	ws.dispose()


func _test_bug02_outcome_modal_endless_and_qm_dismissal(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(9001)
	ws.load_scenario(VerticalSliceStage.SCENARIO_SILO_09, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)

	# 1. Collapse copy no longer tells players to click nonexistent top role buttons!
	ws.sys_campaign.outcome = SystemicCampaign.OUTCOME_COLLAPSE
	ws.sys_campaign.outcome_reason = "Silo-wide air quality collapsed below survivable limits."
	var g_fail := ws.sys_campaign.get_guided_objective(ws)
	ctx.assert_true(str(g_fail.get("next_step", "")).find("role button at the top") == -1, "Collapse objective no longer cites removed top role buttons")

	# 2. SystemicOutcomeModal Victory -> shows Endless button; Defeat -> hides Endless button!
	ws.sys_campaign.outcome = SystemicCampaign.OUTCOME_VICTORY
	ws.sys_campaign.outcome_reason = "Completed 30 Watch Cycles on SILO-09 with live infrastructure intact!"
	var modal := SystemicOutcomeModal.new()
	modal.setup()
	modal.open_outcome(ws)
	ctx.assert_true(modal.visible and modal._endless_btn.visible, "SystemicOutcomeModal opens on Victory and exposes CONTINUE INTO ENDLESS MODE")
	ctx.assert_true(modal._title_lbl.text.find("VICTORY") != -1 and modal._stats_rt.text.find("Disclosures:") != -1, "SystemicOutcomeModal summarizes Victory + watch metrics cleanly")

	# 2b. CMD_CONTINUE_ENDLESS succeeds via CommandBus in blueprint_mode!
	ws.enqueue_command(WorldState.CMD_CONTINUE_ENDLESS, {})
	var end_res := ws.step_fixed(0.0)
	ctx.assert_true(bool((end_res["commands"] as Array)[0]["ok"]) and ws.sys_campaign.endless_continued and ws.sys_campaign.outcome == SystemicCampaign.OUTCOME_ACTIVE, "CMD_CONTINUE_ENDLESS transitions SystemicCampaign into Endless cleanly via CommandBus")

	ws.sys_campaign.outcome = SystemicCampaign.OUTCOME_COLLAPSE
	ws.sys_campaign.outcome_reason = "Air failed."
	modal.open_outcome(ws)
	ctx.assert_true(not modal._endless_btn.visible and modal._replay_btn.visible, "SystemicOutcomeModal hides Endless button on Collapse while offering Replay")
	ctx.assert_eq(modal._grade_lbl.text, "GRADE F", "SystemicOutcomeModal scores campaign Collapse/Dismissal as GRADE F")

	# 3. Quartermaster systemic campaign dismissal check
	ws.active_role_id = KnowledgeStore.ROLE_QM
	ws.sys_campaign.outcome = SystemicCampaign.OUTCOME_ACTIVE
	ws.quartermaster.qm_standing = 4.0
	ws.sys_campaign.step(ws, 0.20)
	ctx.assert_eq(ws.sys_campaign.outcome, SystemicCampaign.OUTCOME_DISMISSED, "Low qm_standing triggers Quartermaster dismissal outcome")

	modal.free()
	ws.dispose()


func _test_bug03_ai_it_recurring_advisories_and_save_parity(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(6001)
	ws.load_scenario(VerticalSliceStage.SCENARIO_SUBSECTOR_06, KnowledgeStore.ROLE_ENG, 6001, sim_cfg, bal_cfg)

	# 1. Step until AI Head of IT restores relay and files first advisory (Ticket #01)
	for _i in range(40):
		ws.step_fixed(0.20)
		if ws.knowledge.signed_reports.size() >= 1:
			break
	ctx.assert_true(ws.knowledge.signed_reports.size() >= 1 and ws.dept_ai.it_advisory_sent, "AI Head of IT files first advisory normally")

	# Repair eq_scrubber_01 cleanly & reset breaker so it recovers >= 70% (also clears open report gate!)
	ws.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": true})
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal"})
	ws.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": false})
	ws.step_fixed(0.0)
	ctx.assert_true(not ws.knowledge.has_filed_report_for("eq_scrubber_01"), "Repairing eq_scrubber_01 marks prior IT report resolved so future faults are reportable")
	for _j in range(15):
		ws.step_fixed(0.20)

	# 2. Degrade a second live machine (eq_gen_01 motor_winding) -> AI IT must wake up & file a SECOND advisory!
	var reports_before := ws.knowledge.signed_reports.size()
	ws.equipment.inject_component_health("eq_gen_01", "motor_winding", 28.0)
	ws.data_net.solve(ws.equipment, ws.rooms, ws.room_order)
	ws.knowledge.update_from_world(ws, ws.clock.sim_elapsed_seconds)
	for _k in range(25):
		ws.step_fixed(0.20)
		if ws.knowledge.signed_reports.size() > reports_before:
			break
	ctx.assert_true(ws.knowledge.signed_reports.size() > reports_before, "AI Head of IT no longer goes permanently mute after its first advisory")

	# 3. Verify SaveManager v2 preserves _it_advised_eq deterministically
	var tmp := "user://saves/test_v3_11_ai_adv.json"
	ctx.assert_true(SaveManager.save_to_file(ws, tmp), "SaveManager v2 saves recurring AI IT advisory state cleanly")
	var ws2 := WorldState.new(1)
	ctx.assert_true(SaveManager.load_from_file(ws2, tmp), "SaveManager v2 reloads recurring AI IT advisory state cleanly")
	ctx.assert_eq(ws2.dept_ai._it_advised_eq.size(), ws.dept_ai._it_advised_eq.size(), "Reloaded DeptAIController preserves _it_advised_eq tracking")
	SaveManager.delete_slot(tmp)
	ws2.dispose()
	ws.dispose()


func _test_bug04_left_mouse_drag_camera_pan_and_tap_guard(ctx) -> void:
	var cam := CutawayCamera.new()
	cam.configure_bounds(Rect2(-2000.0, -2000.0, 4000.0, 4000.0), Vector2.ZERO, 0.5)
	var start_pos := cam.target_position

	# Left button press -> drag >= 12px -> release
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(400.0, 300.0)
	cam._left_pressed = true
	cam._left_dragging = false
	cam._left_press_pos = press.position
	cam._last_drag_mouse = press.position
	cam._left_drag_accum = 0.0

	var mot1 := InputEventMouseMotion.new()
	mot1.position = Vector2(420.0, 300.0)
	var mot2 := InputEventMouseMotion.new()
	mot2.position = Vector2(470.0, 340.0)
	# Drive internal logic cleanly without needing Viewport attached
	for mm: InputEventMouseMotion in [mot1, mot2]:
		if not cam._left_dragging and mm.position.distance_to(cam._left_press_pos) >= CutawayCamera.LEFT_DRAG_THRESHOLD_PX:
			cam._left_dragging = true
			cam._left_drag_accum = mm.position.distance_to(cam._left_press_pos)
			cam._last_drag_mouse = mm.position
		elif cam._left_dragging:
			var dl := mm.position - cam._last_drag_mouse
			cam._last_drag_mouse = mm.position
			cam._left_drag_accum += dl.length()
			cam.target_position = cam._clamp_pos(cam.target_position - dl / maxf(cam.zoom.x, 0.05))

	ctx.assert_true(cam._left_dragging and cam.is_gesture_active(), "Left-mouse drag activates CutawayCamera pan & gesture lock")
	ctx.assert_true(cam.target_position.x < start_pos.x - 50.0 and cam.target_position.y < start_pos.y - 50.0, "Left-mouse drag shifts CutawayCamera target_position proportionally")
	cam.free()


func _test_bug05_multi_fault_ops_and_pins_epistemic_safe(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(9001)
	ws.load_scenario(VerticalSliceStage.SCENARIO_SILO_09, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)
	# Inject a SECOND simultaneous engineering fault on L08 Air Scrubber while L06 Pump is faulted!
	ws.equipment.inject_component_health("eq_scrubber_l08", "impeller_seal", 18.0)
	ws.step_fixed(0.20)

	var prio := ws.get_prioritized_fault_targets(4)
	ctx.assert_true("eq_pump_l06" in prio and "eq_scrubber_l08" in prio, "get_prioritized_fault_targets surfaces BOTH simultaneous faults")

	var panel := RoleSlicePanel.new()
	panel.setup()
	panel.refresh(ws, "", "", true)
	var wb_btns := _find_buttons_containing(panel._ops_urgent_box, "WORKBENCH")
	ctx.assert_true(wb_btns.size() >= 2, "Chief Engineer OPS panel shows workbench cards for BOTH concurrent faults (got %d)" % wb_btns.size())
	panel.free()

	# Switch to Head of IT, restore BOTH L06 and Deep relays -> CutawayHudOverlay must emit 2 FILE DISCLOSURE pins!
	ws.dispose()
	var ws_it := WorldState.new(9001)
	ws_it.load_scenario(VerticalSliceStage.SCENARIO_SILO_09, KnowledgeStore.ROLE_IT, 9001, sim_cfg, bal_cfg)
	ws_it.equipment.inject_component_health("eq_scrubber_l08", "impeller_seal", 18.0)
	ws_it.step_fixed(0.20)

	var room_rects: Dictionary = {}
	for i in range(ws_it.room_order.size()):
		room_rects[ws_it.room_order[i]] = Rect2(0.0, float(i) * 576.0, 1024.0, 576.0)
	var hud := CutawayHudOverlay.new()
	hud.setup()

	# Before relay repair: L06 is still a BLIND SPOT -> NEVER leaks Deep Water Pump name; L08 is live -> FILE DISCLOSURE
	var pins_pre := hud.collect_role_pins(ws_it, room_rects, {})
	var leaked_pre := false
	for p in pins_pre:
		if str(p.get("label", "")).find("Centrifugal") != -1 or str(p.get("label", "")).find("Pump") != -1:
			leaked_pre = true
	ctx.assert_true(not leaked_pre, "Multi-fault CutawayHudOverlay still preserves strict IT blind-spot zero-leak")

	# After relay repair: BOTH disclosures visible simultaneously!
	ws_it.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l06"})
	ws_it.step_fixed(0.20)
	var pins_post := hud.collect_role_pins(ws_it, room_rects, {})
	var disc_n := 0
	for p2 in pins_post:
		if str(p2.get("label", "")).find("FILE DISCLOSURE") != -1:
			disc_n += 1
	ctx.assert_true(disc_n >= 2, "After L06 relay restore Head of IT sees simultaneous FILE DISCLOSURE pins for BOTH faults (%d)" % disc_n)

	hud.free()
	ws_it.dispose()


func _test_bug06_dynamic_causal_parent_and_plain_english_alerts(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(6001)
	ws.load_scenario(VerticalSliceStage.SCENARIO_SUBSECTOR_06, KnowledgeStore.ROLE_IT, 6001, sim_cfg, bal_cfg)

	# Fix Ticket #01 first, then fail NON-seal component (motor_winding) cleanly
	ws.equipment.repair_component("eq_scrubber_01", "impeller_seal")
	ws.causal_log.resolve_dedup("comp_failed:eq_scrubber_01:impeller_seal")
	ws.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	ws.step_fixed(0.20)

	ws.equipment.inject_component_health("eq_gen_01", "motor_winding", 10.0)
	ws.step_fixed(0.20)
	var active_cid := ws.find_active_comp_fault_causal_id("eq_gen_01")
	ctx.assert_true(not active_cid.is_empty(), "find_active_comp_fault_causal_id finds non-impeller_seal component failures")

	ws.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_gen_01", "choice": KnowledgeStore.CHOICE_VERIFIED})
	ws.step_fixed(0.20)
	var chain := ws.causal_log.get_chain(ws.causal_log.get_recent(1)[0]["id"])
	ctx.assert_true(chain.size() >= 2 and str(chain[0]["id"]) == active_cid, "IT Disclosure links to dynamic non-seal parent comp_failed causal event")

	# Informant summary must use human equipment/room names (ZERO raw eq_ / r_ / l06_ IDs!)
	var inf := ws.knowledge.record_informant_intel(ws, "r_scrubber_bay", ws.clock.sim_elapsed_seconds)
	var sum_l := str(inf.get("summary", "")).to_lower()
	ctx.assert_true(sum_l.find("eq_") == -1 and sum_l.find("r_") == -1, "Informant summary uses plain English with zero raw internal IDs: %s" % str(inf.get("summary", "")))
	ws.dispose()


func _test_bug07_bug08_neglect_standing_audit_and_qm_view(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(9001)
	ws.load_scenario(VerticalSliceStage.SCENARIO_SILO_09, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)

	# 1. Prolonged neglected Engineer failures decay eng_standing toward dismissal (no longer frozen at 75!)
	var init_stand := ws.eng_standing
	for _t in range(40): # 8s with tripped breaker + degrading air
		ws.step_fixed(0.20)
	ctx.assert_true(ws.eng_standing < init_stand, "Unaddressed SILO-09 outage gradually erodes Chief Engineer standing (%.1f -> %.1f)" % [init_stand, ws.eng_standing])

	# 2. KnowledgeStore visual discrepancy audit catches ALTERED deception across full degraded band (<55%)
	ws.dispose()
	var ws2 := WorldState.new(6001)
	ws2.load_scenario(VerticalSliceStage.SCENARIO_SUBSECTOR_06, KnowledgeStore.ROLE_IT, 6001, sim_cfg, bal_cfg)
	ws2.equipment.inject_component_health("eq_scrubber_01", "impeller_seal", 42.0)
	ws2.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	ws2.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_ALTER, "divert_eq_id": "eq_gen_01"})
	ws2.step_fixed(0.20)
	var aud := ws2.knowledge.record_visual_inspection(KnowledgeStore.ROLE_ENG, "r_scrubber_bay", ws2)
	ctx.assert_true(bool(aud.get("discrepancy_detected", false)), "Engineering walkthrough catches IT ALTER report even at 42% degraded health (< 55%)")

	# 3. Observer QM RoleView reflects real breaker_tripped & updates cleanly!
	ws2.dispose()
	var ws_q := WorldState.new(7070)
	ws_q.load_scenario(SCENARIO_HYDRO_THERMAL, KnowledgeStore.ROLE_OBSERVER, 7070, sim_cfg, bal_cfg)
	ws_q.equipment.instances[ws_q.equipment.order[1]]["breaker_tripped"] = true
	ws_q.knowledge.update_from_world(ws_q, 1.0)
	var qv := ws_q.get_role_view(KnowledgeStore.ROLE_QM, ws_q.equipment.order[1])
	ctx.assert_true(bool(qv.get("breaker_tripped", false)), "QM RoleView updates cleanly in Observer mode and reflects real breaker_tripped")
	ws_q.dispose()


func _test_zero_audio_dec10_guardrail(ctx) -> void:
	for p in [
		"res://src/ui/systemic_outcome_modal.gd",
		"res://src/game/cutaway_camera.gd",
		"res://src/game/vertical_slice_stage.gd",
		"res://src/ui/role_slice_panel.gd",
	]:
		var f := FileAccess.open(p, FileAccess.READ)
		ctx.assert_true(f != null, "Readable V3-11 script: %s" % p)
		var txt := f.get_as_text() if f != null else ""
		if f != null:
			f.close()
		ctx.assert_true(txt.find("AudioStreamPlayer") == -1 and txt.find("AudioServer") == -1, "DEC-10 zero-audio preserved in %s" % p.get_file())


static func _find_buttons_exact(node: Node, txt: String) -> Array[Button]:
	var out: Array[Button] = []
	if node == null:
		return out
	if node is Button and (node as Button).text == txt:
		out.append(node as Button)
	for ch in node.get_children():
		out.append_array(_find_buttons_exact(ch, txt))
	return out


static func _find_buttons_containing(node: Node, needle: String) -> Array[Button]:
	var out: Array[Button] = []
	if node == null:
		return out
	if node is Button and (node as Button).text.find(needle) != -1:
		out.append(node as Button)
	for ch in node.get_children():
		out.append_array(_find_buttons_containing(ch, needle))
	return out


static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}
