extends RefCounted
## V3-9 Headless Verification Suite: Live-Cutaway Title Flow, Pure Diegetic Gameplay HUD,
## Unified DirectiveCard, Tabbed Role Console & Epistemic-Safe Cutaway Pins (ADR-047).

const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"


func run_tests(ctx) -> void:
	_test_project_boots_into_title_stage(ctx)
	_test_scenario_role_picker_discovery(ctx)
	_test_title_save_peek_metadata(ctx)
	_test_directive_card_unification_and_collapse(ctx)
	_test_cutaway_pins_epistemic_no_leak(ctx)
	_test_quartermaster_compact_labels(ctx)
	_test_zero_audio_dec10_guardrail(ctx)


func _test_project_boots_into_title_stage(ctx) -> void:
	var f := FileAccess.open("res://project.godot", FileAccess.READ)
	ctx.assert_true(f != null, "project.godot readable")
	var txt := f.get_as_text() if f != null else ""
	if f != null:
		f.close()
	ctx.assert_true(txt.find("run/main_scene=\"res://src/game/title_stage.tscn\"") != -1, "project.godot boots directly into live-cutaway TitleStage")
	ctx.assert_true(ResourceLoader.exists("res://src/game/title_stage.tscn"), "title_stage.tscn resource exists")


func _test_scenario_role_picker_discovery(ctx) -> void:
	var picker := ScenarioRolePicker.new()
	picker.setup()
	picker.open_picker("", "", false)
	ctx.assert_true(picker.discovered_scenarios.size() >= 4, "ScenarioRolePicker discovers all 4 shipped scenarios")
	ctx.assert_eq(str(picker.discovered_scenarios[0]["scenario_id"]), "slice_subsector_06_fault", "Sub-Sector 06 Quick Intro appears first in ordered scenario picker")
	ctx.assert_eq(str(picker.discovered_scenarios[1]["scenario_id"]), "silo_09_campaign", "SILO-09 Flagship Campaign appears second")
	ctx.assert_true(str(picker.discovered_scenarios[0]["badge"]).find("QUICK INTRO") != -1, "Sub-Sector 06 clearly tagged QUICK INTRO")

	# Selecting Hydro-Thermal 07 exposes Quartermaster as supported/default role
	for sc in picker.discovered_scenarios:
		if str(sc["scenario_id"]) == "hydro_thermal_07":
			picker._select_scenario(str(sc["path"]))
			break
	ctx.assert_eq(picker.selected_role_id, KnowledgeStore.ROLE_QM, "Hydro-Thermal 07 defaults to Quartermaster role in picker")
	picker.free()


func _test_title_save_peek_metadata(ctx) -> void:
	var tmp := "user://saves/test_v3_9_peek_slot.json"
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(9001)
	ws.load_scenario(VerticalSliceStage.SCENARIO_SILO_09, KnowledgeStore.ROLE_IT, 9001, sim_cfg, bal_cfg)
	var saved := SaveManager.save_to_file(ws, tmp)
	ctx.assert_true(saved, "SaveManager writes v2 snapshot for TitleStage Continue peek")
	var meta := TitleStage.peek_saved_slice_metadata(tmp)
	ctx.assert_true(bool(meta.get("exists", false)), "TitleStage detects saved snapshot metadata")
	ctx.assert_eq(str(meta.get("role_id", "")), KnowledgeStore.ROLE_IT, "Peeked save metadata preserves active role")
	ctx.assert_true(int(meta.get("cycle", 0)) >= 1, "Peeked save metadata reports valid cycle >= 1")
	ws.dispose()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))


func _test_directive_card_unification_and_collapse(ctx) -> void:
	var card := DirectiveCard.new()
	card.setup()
	card.refresh_directive(
		{"headline": "STEP 1: L06 WATER PUMP FAILING", "next_step": "Send Porter with Impeller Seal.", "focus_room_id": "l06_reservoir", "severity": "crit"},
		{"id": "eng_porter_haul", "tag": "SPINE LOGISTICS", "title": "Spare Parts Travel Physically", "body": "Watch the stairs.", "action_label": "POWER LENS", "action_id": "lens_power"}
	)
	ctx.assert_true(card.visible, "DirectiveCard visible with objective + inline tip")
	ctx.assert_true(card.tip_visible, "DirectiveCard shows inline tip footer inside the single unified card")
	ctx.assert_eq(card.current_hint_id, "eng_porter_haul", "DirectiveCard tracks active inline hint id")
	ctx.assert_true(not card.collapsed, "DirectiveCard starts expanded")
	card.set_collapsed(true)
	ctx.assert_true(card.collapsed, "DirectiveCard collapses cleanly to a compact pill")
	card.set_collapsed(false)
	ctx.assert_true(not card.collapsed, "DirectiveCard expands cleanly")
	card.refresh_directive({}, {})
	ctx.assert_true(not card.visible, "DirectiveCard hides cleanly when neither objective nor tip is active")
	card.free()


func _test_cutaway_pins_epistemic_no_leak(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(9001)
	ws.load_scenario(VerticalSliceStage.SCENARIO_SILO_09, KnowledgeStore.ROLE_IT, 9001, sim_cfg, bal_cfg)
	ws.step_fixed(0.20)

	var room_rects: Dictionary = {}
	for i in range(ws.room_order.size()):
		room_rects[ws.room_order[i]] = Rect2(0.0, float(i) * 576.0, 1024.0, 576.0)

	var hud := CutawayHudOverlay.new()
	hud.setup()

	# 1. While L06 Reservoir Data Relay is dead, Head of IT MUST ONLY see RELAY DOWN / BLIND SPOT — NEVER ground-truth pump fault!
	var it_pins := hud.collect_role_pins(ws, room_rects, {})
	ctx.assert_true(not it_pins.is_empty(), "Head of IT receives cutaway pins for blind spot / offline relay")
	var leaked_fault := false
	var saw_blind_or_relay := false
	for p in it_pins:
		var lbl := str(p.get("label", "")).to_upper()
		if lbl.find("FAULT:") != -1 or lbl.find("DEEP WATER PUMP") != -1:
			leaked_fault = true
		if lbl.find("BLIND SPOT") != -1 or lbl.find("RELAY DOWN") != -1:
			saw_blind_or_relay = true
	ctx.assert_true(saw_blind_or_relay, "Head of IT pins highlight blind spot and/or offline relay")
	ctx.assert_true(not leaked_fault, "CutawayHudOverlay NEVER leaks ground-truth fault behind IT blind spot")

	# 2. Restore relay -> Head of IT now sees FILE DISCLOSURE pin!
	var relay_eq := ws.get_primary_relay_target()
	ws.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": relay_eq})
	ws.step_fixed(0.20)
	var it_pins_after := hud.collect_role_pins(ws, room_rects, {})
	var saw_disclosure := false
	for p2 in it_pins_after:
		if str(p2.get("label", "")).find("FILE DISCLOSURE") != -1:
			saw_disclosure = true
	ctx.assert_true(saw_disclosure, "After relay restoration Head of IT sees actionable FILE DISCLOSURE cutaway pin")

	# 3. Chief Engineer sees physical FAULT pin on failing pump
	ws.dispose()
	var ws_eng := WorldState.new(9001)
	ws_eng.load_scenario(VerticalSliceStage.SCENARIO_SILO_09, KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)
	ws_eng.step_fixed(0.20)
	var eng_pins := hud.collect_role_pins(ws_eng, room_rects, {})
	var saw_eng_fault := false
	for p3 in eng_pins:
		if str(p3.get("label", "")).find("FAULT:") != -1:
			saw_eng_fault = true
	ctx.assert_true(saw_eng_fault, "Chief Engineer sees direct physical FAULT cutaway pin")
	ws_eng.dispose()
	hud.free()


func _test_quartermaster_compact_labels(ctx) -> void:
	var c1 := QuartermasterPanelBuilder._compact_bay("Water Filtration & Chiller Bay L03", 3)
	var c2 := QuartermasterPanelBuilder._compact_bay("2-Story Water Reservoir Tanks & Deep Pumps", 6)
	ctx.assert_true(c1.length() <= 24, "Quartermaster compact bay label fits cleanly without button truncation: %s" % c1)
	ctx.assert_true(c2.length() <= 24, "Quartermaster compact reservoir label fits cleanly: %s" % c2)
	ctx.assert_eq(QuartermasterPanelBuilder._compact_part("Impeller Seal"), "SEAL", "Compact part name simplifies Impeller Seal -> SEAL")
	ctx.assert_eq(QuartermasterPanelBuilder._compact_part("Spare Relay"), "RELAY", "Compact part name simplifies Spare Relay -> RELAY")


func _test_zero_audio_dec10_guardrail(ctx) -> void:
	for p in [
		"res://src/game/title_stage.gd",
		"res://src/ui/scenario_role_picker.gd",
		"res://src/ui/pause_menu_overlay.gd",
		"res://src/ui/directive_card.gd",
		"res://src/ui/cutaway_hud_overlay.gd",
	]:
		var f := FileAccess.open(p, FileAccess.READ)
		ctx.assert_true(f != null, "Readable V3-9 script: %s" % p)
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
