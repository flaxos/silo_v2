extends RefCounted
## V3-5 (Phase P4B) Regression Suite:
## Component Workbench Style-A Art & Composite QA, ScenarioSchema Validation,
## BlueprintService Metadata/Inventory Ops, Dual-Generator Edge Flow Conservation,
## Headless Preview PNG Generation, and 12-Room Zero-Code Content Proof ("Sub-Sector 09 Cold Reserve").

const COLD_RESERVE_BP := "res://data/blueprints/cold_reserve_09.json"
const COLD_RESERVE_SC := "res://data/scenarios/cold_reserve_09.json"


func run_tests(ctx) -> void:
	_test_compiled_component_and_prop_assets(ctx)
	_test_catalog_variants_and_component_art_mapping(ctx)
	_test_scenario_schema_validation_and_roundtrip(ctx)
	_test_blueprint_service_blank_and_inventory_ops(ctx)
	_test_cold_reserve_12_room_blueprint_and_dual_gen(ctx)
	_test_cold_reserve_chief_engineer_and_it_loops(ctx)
	_test_cold_reserve_observer_determinism_and_preview(ctx)


func _test_compiled_component_and_prop_assets(ctx) -> void:
	var comp_ids := [
		"comp_impeller_seal",
		"comp_motor_winding",
		"comp_power_contactor",
		"comp_signal_repeater",
		"comp_pressure_sensor",
		"comp_tape_bus",
	]
	for cid in comp_ids:
		ctx.assert_true(FileAccess.file_exists("res://assets/components/%s.png" % cid), "Compiled component diffuse exists: %s" % cid)
		ctx.assert_true(FileAccess.file_exists("res://assets/components/%s_n.png" % cid), "Compiled component normal exists: %s" % cid)
		ctx.assert_true(FileAccess.file_exists("res://assets/components/%s_e.png" % cid), "Compiled component emission exists: %s" % cid)
		ctx.assert_true(FileAccess.file_exists("res://assets/components/%s.tres" % cid), "Compiled component CanvasTexture .tres exists: %s" % cid)

	ctx.assert_true(FileAccess.file_exists("res://art/qa/props_components_workbench_sheet_composite_qa.png"), "Workbench components composite QA sheet exists")

	var prop_ids := [
		"prop_reserve_scrubber",
		"prop_aux_capacitor_bank",
		"prop_manifold_valve",
		"prop_pressure_cistern",
		"prop_busbar_junction",
		"prop_coolant_unit",
	]
	for pid in prop_ids:
		ctx.assert_true(FileAccess.file_exists("res://assets/props/%s.png" % pid), "Compiled V3-5 prop diffuse exists: %s" % pid)
		ctx.assert_true(FileAccess.file_exists("res://assets/props/%s.tres" % pid), "Compiled V3-5 prop .tres exists: %s" % pid)
		ctx.assert_true(FileAccess.file_exists("res://art/qa/%s_composite_qa.png" % pid), "Compiled V3-5 prop composite QA exists: %s" % pid)


func _test_catalog_variants_and_component_art_mapping(ctx) -> void:
	var cat := EquipmentCatalog.load_from_file()
	ctx.assert_true(cat.def_order.size() >= 11, "EquipmentCatalog includes >=11 definitions (9 base + 2 V3-5 variants)")
	ctx.assert_true(cat.has_def("eq_def_cold_reserve_scrubber"), "Catalog contains eq_def_cold_reserve_scrubber")
	ctx.assert_true(cat.has_def("eq_def_aux_capacitor_bank"), "Catalog contains eq_def_aux_capacitor_bank")

	var cryo_def := cat.get_def("eq_def_cold_reserve_scrubber")
	ctx.assert_eq(str(cryo_def.get("asset_id", "")), "prop_reserve_scrubber", "Cryo scrubber references prop_reserve_scrubber")
	ctx.assert_approx(float(cryo_def.get("air_scrub_output", 0.0)), 48.0, 0.01, "Cryo scrubber outputs 48.0 air")

	var aux_def := cat.get_def("eq_def_aux_capacitor_bank")
	ctx.assert_eq(str(aux_def.get("power_role", "")), "generator", "Aux capacitor bank acts as generator")
	ctx.assert_approx(float(aux_def.get("rated_supply_mw", 0.0)), 22.0, 0.01, "Aux capacitor bank rated at 22.0 MW")

	var all_comps_have_art := true
	for did in cat.def_order:
		var ed := cat.get_def(did)
		for c_raw in ed.get("components", []):
			if c_raw is Dictionary:
				var cd := c_raw as Dictionary
				var p := EquipmentCatalog.get_component_art_path(str(cd.get("art_id", "")), str(cd.get("id", "")))
				if p.is_empty() or not FileAccess.file_exists(p):
					all_comps_have_art = false
	ctx.assert_true(all_comps_have_art, "Every equipment component in EquipmentCatalog resolves to an existing Style-A PNG")


func _test_scenario_schema_validation_and_roundtrip(ctx) -> void:
	var cat := EquipmentCatalog.load_from_file()
	for sc_path in [
		"res://data/scenarios/silo_09_campaign.json",
		"res://data/scenarios/slice_subsector_06_fault.json",
		COLD_RESERVE_SC,
	]:
		var lr := ScenarioSchema.load_from_file(sc_path)
		ctx.assert_true(bool(lr.get("ok", false)), "Scenario loads cleanly: %s" % sc_path.get_file())
		var v := ScenarioSchema.validate_scenario(lr["scenario"], cat, true)
		ctx.assert_true(bool(v["ok"]), "Scenario passes validation: %s" % sc_path.get_file())
		ctx.assert_eq(int(v["error_count"]), 0, "Scenario has 0 errors: %s" % sc_path.get_file())

	# Negative validation tests
	var bad_sc := {
		"scenario_id": "bad_test",
		"title": "Broken Scenario",
		"blueprint_id": "cold_reserve_09",
		"blueprint_path": COLD_RESERVE_BP,
		"default_seed": 123,
		"population": 40,
		"initial_overrides": [
			{"cmd": "inject_comp_wear", "authority": "scenario_init", "payload": {"eq_id": "eq_nonexistent", "comp_id": "impeller_seal", "health": 10.0}},
			{"cmd": "inject_comp_wear", "authority": "scenario_init", "payload": {"eq_id": "eq_cr_scrubber_01", "comp_id": "bogus_part", "health": 10.0}},
			{"cmd": "forbidden_cmd", "authority": "scenario_init", "payload": {"eq_id": "eq_cr_scrubber_01"}},
		],
		"ticket_01": {"target_eq_id": "eq_missing_target", "warehouse_room_id": "room_missing", "required_item_id": "item_missing"},
	}
	var bad_v := ScenarioSchema.validate_scenario(bad_sc, cat, true)
	ctx.assert_true(not bool(bad_v["ok"]), "ScenarioSchema rejects broken overrides & ticket bindings")
	ctx.assert_true(int(bad_v["error_count"]) >= 6, "ScenarioSchema flags all broken override & ticket fields")

	# Canonical roundtrip save -> reload -> re-export
	var loaded_cr := ScenarioSchema.load_from_file(COLD_RESERVE_SC)["scenario"] as Dictionary
	var tmp_path := "user://scenarios/test_v3_5_roundtrip.json"
	var sr := ScenarioSchema.save_to_file(loaded_cr, tmp_path, cat, true)
	ctx.assert_true(bool(sr.get("ok", false)), "ScenarioSchema saves valid scenario to user://scenarios/")
	var reloaded := ScenarioSchema.load_from_file(tmp_path)["scenario"] as Dictionary
	ctx.assert_eq(ScenarioSchema.to_canonical_json(loaded_cr), ScenarioSchema.to_canonical_json(reloaded), "Scenario save -> reload -> re-export is byte-identical")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


func _test_blueprint_service_blank_and_inventory_ops(ctx) -> void:
	var cat := EquipmentCatalog.load_from_file()
	var svc := BlueprintService.new(cat)
	svc.create_blank_blueprint("test_blank_3l", "TEST 3-LEVEL", 3, 1, false)
	var ops := [
		{"op": "add_room", "id": "tb_l1", "level": 1, "wing": "left", "slot": 0, "template": "it_core"},
		{"op": "add_room", "id": "tb_l2", "level": 2, "wing": "left", "slot": 0, "template": "supply"},
		{"op": "add_room", "id": "tb_l3", "level": 3, "wing": "left", "slot": 0, "template": "foundry"},
		{"op": "place_equipment", "instance_id": "tb_gen", "def_id": "eq_def_aux_capacitor_bank", "room_id": "tb_l3", "local_pos": [0.0, 0.24], "label": "Aux Gen"},
		{"op": "place_equipment", "instance_id": "tb_scr", "def_id": "eq_def_cold_reserve_scrubber", "room_id": "tb_l2", "local_pos": [0.0, 0.24], "label": "Cryo Scrub"},
		{"op": "connect_ports", "network": "power", "from_eq": "tb_gen", "from_port": "pwr_out", "to_eq": "tb_scr", "to_port": "pwr_in", "rated_mw": 24.0},
		{"op": "set_initial_inventory", "room_id": "tb_l2", "max_slots": 16, "items": {"part_seal": 2, "part_relay": 2}},
	]
	var res := svc.apply_ops_batch(ops, true)
	ctx.assert_true(bool(res.get("ok", false)), "BlueprintService builds valid 3-level blueprint atomically via ops batch")
	ctx.assert_eq((svc.blueprint["rooms"] as Array).size(), 3, "Blank blueprint now has 3 rooms")
	ctx.assert_eq(int(((svc.blueprint["initial_inventories"]["tb_l2"] as Dictionary)["items"] as Dictionary)["part_seal"]), 2, "set_initial_inventory sets room part stock")

	# Hash parity across JSON round-trip
	var h_before := svc.get_hash()
	var tmp_bp := "user://blueprints/test_v3_5_blank.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://blueprints"))
	var sres := svc.save_to_file(tmp_bp, true)
	ctx.assert_true(bool(sres.get("ok", false)), "BlueprintService saves generated blueprint")
	var svc2 := BlueprintService.new(cat)
	svc2.load_from_file(tmp_bp)
	ctx.assert_eq(svc2.get_hash(), h_before, "BlueprintService save -> reload SHA-256 hash matches bit-for-bit")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_bp))

	# Atomic rollback on unknown inventory item
	var bad_ops := [{"op": "set_initial_inventory", "room_id": "tb_l2", "items": {"bogus_item": 3}}]
	var bad_res := svc.apply_ops_batch(bad_ops, true)
	ctx.assert_true(not bool(bad_res.get("ok", false)), "Atomic batch rolls back on unknown inventory item")
	ctx.assert_eq(svc.get_hash(), h_before, "Failed batch leaves blueprint hash completely unchanged")


func _test_cold_reserve_12_room_blueprint_and_dual_gen(ctx) -> void:
	var cat := EquipmentCatalog.load_from_file()
	var svc := BlueprintService.new(cat)
	var lr := svc.load_from_file(COLD_RESERVE_BP)
	ctx.assert_true(bool(lr.get("ok", false)), "cold_reserve_09.json loads cleanly")
	var val := svc.validate(true)
	ctx.assert_true(bool(val["ok"]), "cold_reserve_09.json passes TopologyValidator")
	ctx.assert_eq(int(val["error_count"]), 0, "cold_reserve_09.json has 0 errors")
	ctx.assert_eq(int(val["warning_count"]), 0, "cold_reserve_09.json has 0 warnings")
	ctx.assert_eq((svc.blueprint["rooms"] as Array).size(), 12, "Cold Reserve blueprint has exactly 12 rooms")
	ctx.assert_eq(bool((svc.blueprint["rules"] as Dictionary)["allow_lifts"]), false, "Cold Reserve enforces zero-lift canonical Spine")

	# Verify dual-generator proportional edge flow conservation (no overload false-positive on parallel feeds!)
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var ws := WorldState.new(9090)
	ws.load_blueprint(svc.blueprint, cat, sim_cfg, bal_cfg, 140, false, KnowledgeStore.ROLE_ENG)
	ctx.assert_approx(ws.power_net.total_supply_mw, 68.0, 0.05, "Dual generators supply 46 + 22 = 68.0 MW")
	var flow_primary := 0.0
	var flow_aux := 0.0
	var lr_aux := 99.0
	for eg in ws.power_net.edges:
		if str(eg["edge_id"]) == "cr_pe_01":
			flow_primary = float(eg["flow_mw"])
		elif str(eg["edge_id"]) == "cr_pe_02":
			flow_aux = float(eg["flow_mw"])
			lr_aux = float(eg["load_ratio"])
	var main_load := float(ws.equipment.instances["eq_cr_breaker_main"]["last_load_mw"])
	ctx.assert_approx(flow_primary + flow_aux, main_load, 0.15, "Parallel generator edge flows conserve exact main switchboard load")
	ctx.assert_true(lr_aux < 0.85 and lr_aux > 0.2, "Auxiliary Capacitor Bank feeder runs comfortably below rated overload")
	ws.dispose()


func _test_cold_reserve_chief_engineer_and_it_loops(ctx) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")

	# 1. Chief Engineer end-to-end on 12-room Cold Reserve
	var ws_e := WorldState.new(9090)
	var lre := ws_e.load_scenario(COLD_RESERVE_SC, KnowledgeStore.ROLE_ENG, 9090, sim_cfg, bal_cfg)
	ctx.assert_true(bool(lre.get("ok", false)), "Chief Engineer loads Cold Reserve scenario")
	ctx.assert_eq(ws_e.dwellers.count, 140, "Cold Reserve spawns 140 dwellers")
	for _i in range(25):
		ws_e.step_fixed(WorldState.FIXED_STEP_SECONDS)
	ctx.assert_true("eq_cr_breaker_life" in ws_e.power_net.tripped_breakers, "Seized Cryo-Reserve Scrubber trips Cryo Life-Support Breaker after 3.0 sim-s")
	ws_e.enqueue_command(WorldState.CMD_DISPATCH_REPAIR_JOB, {"eq_id": "eq_cr_scrubber_01", "comp_id": "impeller_seal"})
	for _i in range(180):
		ws_e.step_fixed(WorldState.FIXED_STEP_SECONDS)
	if "eq_cr_breaker_life" in ws_e.power_net.tripped_breakers:
		ws_e.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_cr_breaker_life"})
		ws_e.step_fixed(WorldState.FIXED_STEP_SECONDS)
	ctx.assert_true(ws_e.equipment.get_worst_component_health("eq_cr_scrubber_01") >= 90.0, "Chief Engineer crew repairs Cryo-Reserve Scrubber via 6-level Spine haul")
	ctx.assert_true(ws_e.sys_campaign.ticket_01_resolved, "Cold Reserve Ticket #01 resolves once Cryo-Reserve Scrubber is fixed & powered")
	ctx.assert_true(bool(ws_e.logistics.verify_conservation(ws_e.dwellers)["ok"]), "Cold Reserve Chief Engineer run maintains 100% part conservation")
	ws_e.dispose()

	# 2. Head of IT epistemic blind spot + counterfactual verified vs. altered disclosure
	var ws_ver := WorldState.new(9090)
	ws_ver.load_scenario(COLD_RESERVE_SC, KnowledgeStore.ROLE_IT, 9090, sim_cfg, bal_cfg)
	var rv_blind := ws_ver.get_role_view(KnowledgeStore.ROLE_IT, "cr_l05_scrubber")
	ctx.assert_eq(str(rv_blind.get("signal_status", "")), KnowledgeStore.SIG_NO_SIGNAL, "Head of IT initially has true blind spot on Cryo-Scrubber Bay")
	# Unauthorized repair attempt by IT rejected cleanly!
	var sig_pre := ws_ver.compute_state_signature()
	ws_ver.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_cr_scrubber_01", "comp_id": "impeller_seal"})
	ws_ver.step_fixed(0.0)
	ctx.assert_eq(ws_ver.compute_state_signature(), sig_pre, "Head of IT unauthorized repair rejected with 0 state delta on Cold Reserve")
	ws_ver.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_cr_relay_mid"})
	ws_ver.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_cr_scrubber_01", "choice": KnowledgeStore.CHOICE_VERIFIED})
	for _i in range(220):
		ws_ver.step_fixed(WorldState.FIXED_STEP_SECONDS)

	var ws_alt := WorldState.new(9090)
	ws_alt.load_scenario(COLD_RESERVE_SC, KnowledgeStore.ROLE_IT, 9090, sim_cfg, bal_cfg)
	ws_alt.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_cr_relay_mid"})
	ws_alt.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_cr_scrubber_01", "choice": KnowledgeStore.CHOICE_ALTER, "divert_eq_id": "eq_cr_aux_bank"})
	for _i in range(220):
		ws_alt.step_fixed(WorldState.FIXED_STEP_SECONDS)

	ctx.assert_true(ws_ver.compute_state_signature() != ws_alt.compute_state_signature(), "Verified vs. Altered IT disclosure diverges on Cold Reserve")
	ctx.assert_true(ws_alt.knowledge.discrepancies_detected >= 1, "Altered disclosure to Aux Capacitor Bank triggers real Discrepancy Audit")
	ctx.assert_true(ws_alt.habitat.it_suspicion > ws_ver.habitat.it_suspicion, "Altered disclosure raises IT Suspicion above Verified run")
	ws_ver.dispose()
	ws_alt.dispose()


func _test_cold_reserve_observer_determinism_and_preview(ctx) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var ws1 := WorldState.new(9090)
	var ws2 := WorldState.new(9090)
	ws1.load_scenario(COLD_RESERVE_SC, KnowledgeStore.ROLE_OBSERVER, 9090, sim_cfg, bal_cfg)
	ws2.load_scenario(COLD_RESERVE_SC, KnowledgeStore.ROLE_OBSERVER, 9090, sim_cfg, bal_cfg)
	for _i in range(180):
		ws1.step_fixed(WorldState.FIXED_STEP_SECONDS)
		ws2.step_fixed(WorldState.FIXED_STEP_SECONDS)
	ctx.assert_eq(ws1.compute_state_signature(), ws2.compute_state_signature(), "Observer AI on Cold Reserve is bit-exact deterministic across runs")
	ctx.assert_true(ws1.logistics.completed_repairs >= 1, "Observer AI repairs Cold Reserve Cryo-Scrubber autonomously")
	ctx.assert_true(bool(ws1.logistics.verify_conservation(ws1.dwellers)["ok"]), "Observer AI maintains 100% part conservation")

	# Headless schematic preview PNG verification
	var tmp_png := "user://test_v3_5_cold_reserve_preview.png"
	var cat := EquipmentCatalog.load_from_file()
	var pres := BlueprintPreviewRenderer.render_headless_schematic(ws1.active_blueprint, cat, ws1, "power", "", 800, 450, tmp_png)
	ctx.assert_true(bool(pres.get("ok", false)), "BlueprintPreviewRenderer writes headless schematic PNG")
	ctx.assert_true(FileAccess.file_exists(tmp_png), "Preview PNG file exists on disk")
	var img := Image.load_from_file(ProjectSettings.globalize_path(tmp_png))
	ctx.assert_true(img != null and img.get_width() == 800 and img.get_height() == 450, "Preview PNG loads with exact requested 800x450 dimensions")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_png))
	ws1.dispose()
	ws2.dispose()


static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return p as Dictionary if p is Dictionary else {}
