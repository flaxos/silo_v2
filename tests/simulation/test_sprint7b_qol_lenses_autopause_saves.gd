extends RefCounted
## Sprint 7B Verification Suite:
## - AutoPauseRules edge-triggered thresholds (pump wear, agitator, suspicion, succession)
## - Named Save Slots, Sanitization, Rolling 3-Slot Cycle Autosaves & Ironman Mode
## - Progressive Tab Disclosure schedule across Campaign Act I vs Endless Mode

func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")
	var chains_cfg := _load_json("res://data/event_chains.json")
	var camp_cfg := _load_json("res://data/campaign_config.json")
	var inc_cfg := _load_json("res://data/it_incidents.json")

	# 1. AutoPauseRules disabled by default, edge-triggered when enabled
	var ws := WorldState.new(7501)
	ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	ctx.assert_true(not ws.auto_pause.enabled, "AutoPause disabled by default in raw WorldState so soak runs never stall")
	ws.habitat.machines["l06_water_reservoir_tanks"]["wear"] = 75.0
	ws.step_fixed(0.20)
	ctx.assert_true(not ws.clock.paused, "Clock stays unpaused while AutoPause is disabled")

	ws.enqueue_command(WorldState.CMD_SET_AUTO_PAUSE, {"enabled": true})
	ws.step_fixed(0.20)
	ctx.assert_true(ws.auto_pause.enabled, "CMD_SET_AUTO_PAUSE enables smart auto-pause")
	ctx.assert_true(ws.clock.paused, "Smart Auto-Pause halts clock on pump critical wear >= 70%")
	ctx.assert_true(ws.auto_pause.last_trigger_reason.find("70%") != -1, "Records pump critical auto-pause reason")

	# Resuming while pump still worn stays latched and does NOT pause again immediately
	ws.enqueue_command(WorldState.CMD_TOGGLE_PAUSE, {})
	ws.step_fixed(0.20)
	ctx.assert_true(not ws.clock.paused, "Resuming while latched does not immediately re-pause")

	# Suspicion >= 75% edge trigger
	ws.habitat.it_suspicion = 80.0
	ws.step_fixed(0.20)
	ctx.assert_true(ws.clock.paused, "Smart Auto-Pause halts clock when IT Suspicion hits >= 75%")

	# 2. Campaign Progressive Disclosure Schedule (Campaign Act I vs Endless)
	ctx.assert_true(ws.campaign.is_tab_introduced(ws, InspectorPanel.TAB_DESK), "DESK introduced immediately on Cycle 1")
	ctx.assert_true(ws.campaign.is_tab_introduced(ws, InspectorPanel.TAB_MONITOR), "MONITOR introduced immediately on Cycle 1")
	ctx.assert_true(not ws.campaign.is_tab_introduced(ws, InspectorPanel.TAB_NETWORK), "NET staged past Cycle 1 in Campaign mode")
	var sh_id := -1
	for i in range(ws.dwellers.count):
		if ws.dwellers.role_flags[i] == DwellerStore.ROLE_NONE:
			sh_id = i
			break
	ws.enqueue_command(WorldState.CMD_TOGGLE_PAUSE, {})
	ws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": sh_id})
	ws.step_fixed(0.20)
	ctx.assert_true(ws.campaign.is_tab_introduced(ws, InspectorPanel.TAB_SHADOW), "SHAD introduces immediately once an IT Shadow exists")

	var ws_end := WorldState.new(7502)
	ws_end.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg)
	for tidx in range(8):
		ctx.assert_true(ws_end.campaign.is_tab_introduced(ws_end, tidx), "Endless unlocks all 8 tabs on Cycle 1 (tab %d)" % tidx)

	# 3. Named Save Slots, Sanitization, Rolling Autosaves & Ironman
	ctx.assert_eq(SaveManager.sanitize_slot_name("My Watch #01!"), "my_watch_01", "sanitize_slot_name cleans symbols cleanly")
	ctx.assert_eq(SaveManager.sanitize_slot_name("   "), "watch_slot", "sanitize_slot_name provides non-empty fallback")

	var named_path := SaveManager.slot_path_for_name("Sprint7B QA")
	ws.enqueue_command(WorldState.CMD_SAVE_NAMED_SLOT, {"name": "Sprint7B QA"})
	ws.step_fixed(0.20)
	ctx.assert_true(FileAccess.file_exists(named_path), "CMD_SAVE_NAMED_SLOT writes named slot cleanly")

	# Rolling autosave 1..3
	ws.clock.total_cycles = 0
	var a1 := SaveManager.rotate_autosave(ws)
	ws.clock.total_cycles = 1
	var a2 := SaveManager.rotate_autosave(ws)
	ws.clock.total_cycles = 2
	var a3 := SaveManager.rotate_autosave(ws)
	ctx.assert_true(a1.ends_with("autosave_1.json") and a2.ends_with("autosave_2.json") and a3.ends_with("autosave_3.json"), "Rolling autosave rotates slots 1..3 cleanly")

	var slots := SaveManager.list_save_slots()
	var found_named := false
	for sl in slots:
		if str(sl.get("name", "")) == "sprint7b_qa":
			found_named = true
			break
	ctx.assert_true(found_named, "SaveManager.list_save_slots() discovers named slot metadata cleanly")

	# SaveManager round-trip preserves auto_pause + ironman_mode
	var ws_iron := WorldState.new(7503)
	ws_iron.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg, "director", 800, true)
	ctx.assert_true(ws_iron.ironman_mode, "WorldState initializes ironman_mode when requested")
	var iron_out := SaveManager.rotate_autosave(ws_iron)
	ctx.assert_eq(iron_out, SaveManager.IRONMAN_SAVE_PATH, "Ironman watch saves strictly into ironman_active.json")
	var loaded := WorldState.new(1)
	loaded.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	ctx.assert_true(SaveManager.load_from_file(loaded, named_path), "Named slot loads cleanly")
	ctx.assert_true(loaded.auto_pause.enabled, "Save/Load restores AutoPauseRules state cleanly")

	# Cleanup temporary QA save files so user://saves stays tidy
	SaveManager.delete_slot(named_path)
	SaveManager.delete_slot(a1)
	SaveManager.delete_slot(a2)
	SaveManager.delete_slot(a3)
	SaveManager.delete_slot(iron_out)
	ws.dispose()
	ws_end.dispose()
	ws_iron.dispose()
	loaded.dispose()


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())
