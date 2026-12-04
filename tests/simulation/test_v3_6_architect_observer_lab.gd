extends RefCounted
## V3-6 (Phase P5 — Human Fun Gate #2) Regression Suite:
## Modular Concrete Bay Shell art, 20x accelerated determinism parity, SurvivalReport & multi-seed
## stress comparison, architectural bottleneck iteration payoff, strict Observer authority,
## and checkpoint-forked Committed Role Entry with zero epistemic leakage.

const COLD_RESERVE_BP := "res://data/blueprints/cold_reserve_09.json"


func run_tests(ctx) -> void:
	_test_modular_shell_asset_and_template(ctx)
	_test_20x_speed_determinism_parity(ctx)
	_test_architectural_iteration_and_survival_report(ctx)
	_test_multi_seed_comparison_and_persistence(ctx)
	_test_observer_authority_and_checkpoint_role_fork(ctx)


func _test_modular_shell_asset_and_template(ctx) -> void:
	ctx.assert_true(FileAccess.file_exists("res://assets/rooms/shared/room_modular_shell.png"), "Compiled modular concrete shell diffuse exists")
	ctx.assert_true(FileAccess.file_exists("res://assets/rooms/shared/room_modular_shell_n.png"), "Compiled modular concrete shell normal exists")
	ctx.assert_true(FileAccess.file_exists("res://assets/rooms/shared/room_modular_shell_e.png"), "Compiled modular concrete shell emission exists")
	ctx.assert_true(FileAccess.file_exists("res://assets/rooms/shared/room_modular_shell.tres"), "Compiled modular concrete shell CanvasTexture .tres exists")
	ctx.assert_true(FileAccess.file_exists("res://art/qa/room_modular_shell_qa.png"), "Modular concrete shell QA sheet exists")
	ctx.assert_true(BlueprintSchema.ROOM_TEMPLATES.has("modular_shell"), "BlueprintSchema.ROOM_TEMPLATES exposes modular_shell")
	var tmpl: Dictionary = BlueprintSchema.ROOM_TEMPLATES["modular_shell"]
	ctx.assert_eq(str(tmpl.get("backdrop_tres", "")), "res://assets/rooms/shared/room_modular_shell.tres", "modular_shell template points to compiled .tres")


func _test_20x_speed_determinism_parity(ctx) -> void:
	var cat := EquipmentCatalog.load_from_file()
	var svc := BlueprintService.new(cat)
	svc.load_from_file(COLD_RESERVE_BP)
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")

	var ws_1x := WorldState.new(7742)
	var ws_20x := WorldState.new(7742)
	ws_1x.load_blueprint(svc.blueprint, cat, sim_cfg, bal_cfg, 120, false, KnowledgeStore.ROLE_OBSERVER)
	ws_20x.load_blueprint(svc.blueprint, cat, sim_cfg, bal_cfg, 120, false, KnowledgeStore.ROLE_OBSERVER)
	ws_1x.clock.set_speed(1.0)
	ws_20x.clock.set_speed(20.0)
	ctx.assert_approx(ws_20x.clock.speed_multiplier, 20.0, 0.001, "SimClock supports 20x speed for Observer Survival Lab")

	# Advance identical 20.0 simulated seconds (100 fixed ticks): 1x via 100*0.20s vs 20x via 5*0.20s!
	for _i in range(100):
		ws_1x.step_fixed(0.20)
	for _j in range(5):
		ws_20x.step_fixed(0.20)
	ctx.assert_eq(ws_1x.tick_count, ws_20x.tick_count, "1x and 20x execute exact same fixed tick count")
	ctx.assert_eq(ws_1x.compute_state_signature(), ws_20x.compute_state_signature(), "20x accelerated Observer run is bit-exact with 1x replay")
	ws_1x.dispose()
	ws_20x.dispose()


func _test_architectural_iteration_and_survival_report(ctx) -> void:
	## Proves the core Human Fun Gate #2 loop:
	## Build custom silo with undersized breaker -> Observer Lab catches trip & reports bottleneck hint ->
	## Fix breaker trip rating via BlueprintService.update_equipment_state -> re-run same seed -> 0 trips & S/A grade!
	var cat := EquipmentCatalog.load_from_file()
	var svc := BlueprintService.new(cat)
	svc.create_blank_blueprint("arch_bottleneck_test", "ARCHITECT BOTTLENECK LAB", 4, 1, false)
	var ops := [
		{"op": "set_metadata", "patch": {"grid": {"wing_slots": 1}, "spine": {"spine_levels": 4}}},
		{"op": "add_room", "id": "ab_l1_hab", "level": 1, "wing": "left", "slot": 0, "template": "habitation", "tags": ["housing", "hab_mid"], "lighting_breaker_eq": "ab_brk"},
		{"op": "add_room", "id": "ab_l1_it", "level": 1, "wing": "right", "slot": 0, "template": "it_core", "tags": ["it_core", "workplace_it"], "lighting_breaker_eq": "ab_brk"},
		{"op": "add_room", "id": "ab_l2_sup", "level": 2, "wing": "left", "slot": 0, "template": "supply", "tags": ["supply_warehouse"], "lighting_breaker_eq": "ab_brk"},
		{"op": "add_room", "id": "ab_l3_air", "level": 3, "wing": "left", "slot": 0, "template": "modular_shell", "tags": ["air_scrubber"], "lighting_breaker_eq": "ab_brk"},
		{"op": "add_room", "id": "ab_l4_gen", "level": 4, "wing": "right", "slot": 0, "template": "foundry", "tags": ["power_gen"], "lighting_breaker_eq": "ab_brk"},
		{"op": "place_equipment", "instance_id": "ab_it", "def_id": "eq_def_it_mainframe", "room_id": "ab_l1_it", "local_pos": [0.0, 0.24], "label": "IT Mainframe"},
		{"op": "place_equipment", "instance_id": "ab_scrub", "def_id": "eq_def_air_scrubber", "room_id": "ab_l3_air", "local_pos": [0.0, 0.24], "label": "Main Air Scrubber"},
		{"op": "place_equipment", "instance_id": "ab_brk", "def_id": "eq_def_breaker_panel", "room_id": "ab_l3_air", "local_pos": [0.30, 0.24], "initial_state": {"closed": true, "trip_rating_mw": 14.0}, "label": "Undersized Main Breaker"},
		{"op": "place_equipment", "instance_id": "ab_gen", "def_id": "eq_def_generator_turbine", "room_id": "ab_l4_gen", "local_pos": [0.0, 0.24], "initial_state": {"rated_supply_mw": 46.0}, "label": "Turbine"},
		{"op": "connect_ports", "network": "power", "from_eq": "ab_gen", "from_port": "pwr_out", "to_eq": "ab_brk", "to_port": "pwr_in", "rated_mw": 46.0},
		{"op": "connect_ports", "network": "power", "from_eq": "ab_brk", "from_port": "pwr_out_a", "to_eq": "ab_scrub", "to_port": "pwr_in", "rated_mw": 24.0},
		{"op": "connect_ports", "network": "power", "from_eq": "ab_brk", "from_port": "pwr_out_b", "to_eq": "ab_it", "to_port": "pwr_in", "rated_mw": 16.0},
		{"op": "connect_ports", "network": "data", "from_eq": "ab_it", "from_port": "data_trunk_a", "to_eq": "ab_scrub", "to_port": "data_tap"},
		{"op": "set_initial_inventory", "room_id": "ab_l2_sup", "items": {"part_seal": 4, "part_relay": 4, "part_coil": 2}},
	]
	var bres := svc.apply_ops_batch(ops, true)
	ctx.assert_true(bool(bres.get("ok", false)), "Custom 4-level modular shell blueprint validates structurally")
	# TopologyValidator should even warn BREAKER_UNDERSIZED!
	var v1 := svc.validate(true)
	var saw_undersized_warn := false
	for d in v1["diagnostics"]:
		if str(d.get("code", "")) == "BREAKER_UNDERSIZED":
			saw_undersized_warn = true
	ctx.assert_true(saw_undersized_warn, "TopologyValidator warns on undersized custom breaker")

	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")

	# Run 1 (flawed design): breaker trips repeatedly, uptime drops, SurvivalReport emits actionable bottleneck hint!
	var ws_bad := WorldState.new(7742)
	ws_bad.load_blueprint(svc.blueprint, cat, sim_cfg, bal_cfg, 48, false, KnowledgeStore.ROLE_OBSERVER)
	for _t in range(40):
		ws_bad.step_fixed(WorldState.FIXED_STEP_SECONDS)
	var sum_bad := ws_bad.survival_report.get_summary(ws_bad)
	ctx.assert_true(int(sum_bad["breaker_trips"]) >= 1, "Undersized custom breaker trips during Observer run")
	ctx.assert_true(float(sum_bad["uptime_pct"]) < 100.0, "Tripped breaker lowers SurvivalReport uptime %")
	var found_trip_hint := false
	for h in sum_bad["hints"]:
		if str(h.get("text", "")).find("Undersized Main Breaker") != -1:
			found_trip_hint = true
	ctx.assert_true(found_trip_hint, "SurvivalReport identifies exact plain-English bottleneck breaker")
	ws_bad.dispose()

	# Fix design in Architect Mode via BlueprintService.update_equipment_state -> re-run exact same seed!
	var ures := svc.update_equipment_state("ab_brk", {"trip_rating_mw": 36.0})
	ctx.assert_true(bool(ures.get("ok", false)), "BlueprintService.update_equipment_state tunes breaker rating")
	var ws_good := WorldState.new(7742)
	ws_good.load_blueprint(svc.blueprint, cat, sim_cfg, bal_cfg, 48, false, KnowledgeStore.ROLE_OBSERVER)
	for _t in range(40):
		ws_good.step_fixed(WorldState.FIXED_STEP_SECONDS)
	var sum_good := ws_good.survival_report.get_summary(ws_good)
	ctx.assert_eq(int(sum_good["breaker_trips"]), 0, "Fixed breaker eliminates trips on exact same seed")
	ctx.assert_approx(float(sum_good["uptime_pct"]), 100.0, 0.1, "Fixed design achieves 100% power uptime")
	ctx.assert_true(str(sum_good["grade"]) in ["S", "A"], "Fixed design earns S/A Survival Report Card grade")
	ws_good.dispose()


func _test_multi_seed_comparison_and_persistence(ctx) -> void:
	var cat := EquipmentCatalog.load_from_file()
	var svc := BlueprintService.new(cat)
	svc.load_from_file(COLD_RESERVE_BP)
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")

	var seeds: Array[int] = [7742, 7743, 7744]
	var results := SurvivalReport.compare_seeds(svc.blueprint, cat, seeds, 1, 100, sim_cfg, bal_cfg)
	ctx.assert_eq(results.size(), 3, "SurvivalReport.compare_seeds evaluates all 3 seeds")
	for r in results:
		ctx.assert_true(bool(r.get("item_conservation_ok", false)), "Seed #%d maintains 100%% part conservation" % int(r.get("seed", 0)))
		ctx.assert_true(str(r.get("grade", "")) in ["S", "A", "B", "C", "D", "F"], "Seed #%d produces valid grade" % int(r.get("seed", 0)))
	ctx.assert_true(str(results[0]["state_signature"]) != str(results[1]["state_signature"]), "Distinct seeds produce distinct survival trajectories")

	# Verify SurvivalReport serializes cleanly inside SaveManager v2
	var ws := WorldState.new(7742)
	ws.load_blueprint(svc.blueprint, cat, sim_cfg, bal_cfg, 100, false, KnowledgeStore.ROLE_OBSERVER)
	for _i in range(30):
		ws.step_fixed(WorldState.FIXED_STEP_SECONDS)
	var tmp_save := "user://saves/test_v3_6_report_save.json"
	ctx.assert_true(SaveManager.save_to_file(ws, tmp_save), "SaveManager v2 saves Observer WorldState with SurvivalReport")
	var ws2 := WorldState.new(1)
	ctx.assert_true(SaveManager.load_from_file(ws2, tmp_save), "SaveManager v2 reloads Observer WorldState with SurvivalReport")
	ctx.assert_eq(ws2.survival_report.ticks_recorded, ws.survival_report.ticks_recorded, "SurvivalReport ticks_recorded preserved across Save/Load")
	ctx.assert_approx(ws2.survival_report.peak_load_mw, ws.survival_report.peak_load_mw, 0.01, "SurvivalReport peak_load_mw preserved across Save/Load")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))
	ws.dispose()
	ws2.dispose()


func _test_observer_authority_and_checkpoint_role_fork(ctx) -> void:
	var cat := EquipmentCatalog.load_from_file()
	var svc := BlueprintService.new(cat)
	svc.load_from_file(COLD_RESERVE_BP)
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")

	var ws := WorldState.new(8810)
	ws.load_blueprint(svc.blueprint, cat, sim_cfg, bal_cfg, 120, false, KnowledgeStore.ROLE_OBSERVER)
	ws.clock.set_speed(20.0)
	ctx.assert_eq(ws.dev_lab_enabled, false, "Observer Survival Lab disables dev_lab cheats")

	# Verify Observer cannot inject faults or repair components!
	var sig_pre := ws.compute_state_signature()
	ws.enqueue_command(WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": "eq_cr_scrubber_01", "comp_id": "impeller_seal", "health": 5.0})
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_cr_scrubber_01", "comp_id": "impeller_seal"})
	var res_rej := ws.step_fixed(0.0)
	ctx.assert_eq(ws.compute_state_signature(), sig_pre, "Observer unauthorized fault injection & repair produce 0 state delta")
	var all_unauth := true
	for r in res_rej["commands"]:
		if bool(r.get("ok", true)) or str(r.get("error", "")) != "unauthorized_role":
			all_unauth = false
	ctx.assert_true(all_unauth, "CommandBus rejects dev fault injection & repairs in Observer Lab")

	# Advance 60 ticks autonomously, then enter as Head of IT with auto-saved checkpoint!
	for _i in range(60):
		ws.step_fixed(WorldState.FIXED_STEP_SECONDS / 20.0)
	var ticks_at_entry := ws.tick_count
	var elapsed_at_entry := ws.clock.sim_elapsed_seconds
	var cp_path := "user://saves/test_v3_6_lab_fork_cp.json"
	var entry_it := ws.enter_role_from_observer(KnowledgeStore.ROLE_IT, cp_path)
	ctx.assert_true(bool(entry_it.get("ok", false)), "enter_role_from_observer succeeds for Head of IT")
	ctx.assert_true(bool(entry_it.get("checkpoint_saved", false)) and FileAccess.file_exists(cp_path), "Observer checkpoint auto-saved before role switch")
	ctx.assert_eq(ws.active_role_id, KnowledgeStore.ROLE_IT, "Role switched cleanly to Head of IT")
	ctx.assert_eq(ws.dev_lab_enabled, false, "dev_lab remains disabled after entering department")
	ctx.assert_true(ws.clock.speed_multiplier <= 4.0, "20x Observer speed clamps cleanly down on role entry")
	ctx.assert_eq(ws.tick_count, ticks_at_entry, "100% of elapsed ticks preserved upon role entry")
	ctx.assert_approx(ws.clock.sim_elapsed_seconds, elapsed_at_entry, 0.001, "100% of elapsed sim seconds preserved upon role entry")

	# Verify strict Head of IT authority after entry (cannot flip breakers or inject wear!)
	var sig_it := ws.compute_state_signature()
	ws.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_cr_breaker_life"})
	ws.enqueue_command(WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": "eq_cr_scrubber_01", "comp_id": "impeller_seal", "health": 1.0})
	ws.step_fixed(0.0)
	ctx.assert_eq(ws.compute_state_signature(), sig_it, "Entered Head of IT cannot flip breakers or inject dev wear")
	ws.dispose()

	# Now fork the EXACT same saved Observer checkpoint as Chief Engineer!
	var ws_eng := WorldState.new(1)
	ctx.assert_true(SaveManager.load_from_file(ws_eng, cp_path), "Observer checkpoint reloads cleanly into fresh WorldState")
	ctx.assert_eq(ws_eng.active_role_id, KnowledgeStore.ROLE_OBSERVER, "Saved checkpoint preserved Observer role cleanly")
	ctx.assert_eq(ws_eng.tick_count, ticks_at_entry, "Reloaded checkpoint matches exact tick at entry")
	var entry_eng := ws_eng.enter_role_from_observer(KnowledgeStore.ROLE_ENG, cp_path)
	ctx.assert_true(bool(entry_eng.get("ok", false)), "Exact same checkpoint forks cleanly into Chief Engineer")
	ctx.assert_eq(ws_eng.active_role_id, KnowledgeStore.ROLE_ENG, "Forked role switched to Chief Engineer")
	# Chief Engineer can flip breakers, cannot file IT disclosures!
	var sig_e0 := ws_eng.compute_state_signature()
	ws_eng.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_cr_scrubber_01", "choice": KnowledgeStore.CHOICE_VERIFIED})
	ws_eng.step_fixed(0.0)
	ctx.assert_eq(ws_eng.compute_state_signature(), sig_e0, "Forked Chief Engineer cannot file IT disclosures")
	ws_eng.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_cr_breaker_life"})
	ws_eng.step_fixed(0.0)
	ctx.assert_true(ws_eng.compute_state_signature() != sig_e0, "Forked Chief Engineer controls breakers authoritatively")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(cp_path))
	ws_eng.dispose()


static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return p as Dictionary if p is Dictionary else {}
