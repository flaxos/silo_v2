extends RefCounted
## V3-1 (Phase P1) Regression & Physics Invariant Test Suite:
## Covers BlueprintSchema canonical round-trip, BlueprintService undo/redo & atomic rollback,
## TopologyValidator rejection rules, EquipmentStore symptoms, PowerNetworkSim conservation & trips,
## RoomAtmosphereSim scrubber/door isolation, and Sub-Sector 06 end-to-end determinism.

const TESTBED_PATH := "res://data/blueprints/testbed_subsector_06.json"
const SCENARIO_PATH := "res://data/scenarios/slice_subsector_06_fault.json"
const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"


func run_tests(ctx) -> void:
	var catalog := EquipmentCatalog.load_from_file()
	ctx.assert_true(catalog.def_order.size() >= 8, "EquipmentCatalog loads >= 8 equipment definitions (got %d)" % catalog.def_order.size())
	ctx.assert_true(catalog.items.size() == 6, "EquipmentCatalog enforces controlled 6-item vocabulary (got %d)" % catalog.items.size())

	# 1. Blueprint Load, Validation & Byte-Identical Canonical JSON Round-Trip
	var svc := BlueprintService.new(catalog)
	var lr := svc.load_from_file(TESTBED_PATH)
	ctx.assert_true(bool(lr.get("ok", false)), "Sub-Sector 06 testbed blueprint loads cleanly")
	var val := svc.validate(true)
	ctx.assert_true(bool(val["ok"]), "Sub-Sector 06 passes TopologyValidator with 0 errors (got %d)" % int(val["error_count"]))
	ctx.assert_eq(int(val["warning_count"]), 0, "Sub-Sector 06 has 0 TopologyValidator warnings")

	var json_a := svc.export_canonical_json()
	var hash_a := svc.get_hash()
	var parsed_a: Dictionary = JSON.parse_string(json_a)
	var svc2 := BlueprintService.new(catalog)
	svc2.load_from_dict(parsed_a)
	var json_b := svc2.export_canonical_json()
	ctx.assert_eq(json_a, json_b, "Blueprint save -> parse -> re-export canonical JSON is byte-identical")
	ctx.assert_eq(svc2.get_hash(), hash_a, "Blueprint SHA-256 hash matches identically across round-trip")

	# 2. BlueprintService Undo/Redo & Atomic Batch Rollback
	var base_rooms := (svc.blueprint["rooms"] as Array).size()
	var base_eqs := (svc.blueprint["equipment"] as Array).size()
	var add_res := svc.add_room("r_test_aux", 4, "left", 0, "deep_mechanical", 1, 1, ["substation"], "eq_breaker_main")
	ctx.assert_true(bool(add_res["ok"]), "BlueprintService.add_room places valid room on empty L04 left slot 0")
	ctx.assert_eq((svc.blueprint["rooms"] as Array).size(), base_rooms + 1, "Room count increments after add_room")
	var eq_res := svc.place_equipment("eq_test_brk", "eq_def_breaker_panel", "r_test_aux", [0.0, 0.24])
	ctx.assert_true(bool(eq_res["ok"]), "BlueprintService.place_equipment adds breaker in new room")
	var wire_res := svc.connect_ports("power", "eq_gen_01", "pwr_out", "eq_test_brk", "pwr_in", 24.0)
	ctx.assert_true(bool(wire_res["ok"]), "BlueprintService.connect_ports wires compatible power ports")
	ctx.assert_true(svc.can_undo(), "Undo stack active after authoring mutations")
	svc.undo()
	svc.undo()
	svc.undo()
	ctx.assert_eq((svc.blueprint["rooms"] as Array).size(), base_rooms, "3x Undo restores exact original room count")
	ctx.assert_eq((svc.blueprint["equipment"] as Array).size(), base_eqs, "3x Undo restores exact original equipment count")
	ctx.assert_eq(svc.get_hash(), hash_a, "Undo restores byte-identical blueprint hash")
	ctx.assert_true(svc.can_redo(), "Redo stack populated after Undo")
	svc.redo()
	ctx.assert_eq((svc.blueprint["rooms"] as Array).size(), base_rooms + 1, "Redo reapplies room creation cleanly")
	svc.undo()

	# Atomic batch rollback when 2nd operation fails validation
	var bad_batch := [
		{"op": "add_room", "id": "r_atomic_tmp", "level": 4, "wing": "left", "slot": 0, "template": "workshop"},
		{"op": "connect_ports", "network": "power", "from_eq": "eq_gen_01", "from_port": "data_tap", "to_eq": "eq_scrubber_01", "to_port": "pwr_in"},
	]
	var batch_res := svc.apply_ops_batch(bad_batch, true)
	ctx.assert_true(not bool(batch_res["ok"]), "Atomic ops batch fails when port types mismatch")
	ctx.assert_eq(svc.get_hash(), hash_a, "Failed ops batch rolls back blueprint atomically to original hash")

	# 3. TopologyValidator Rule Rejections
	# 3a. ROOM_OVERLAP
	var bp_ov: Dictionary = svc.blueprint.duplicate(true)
	(bp_ov["rooms"] as Array).append(BlueprintSchema.make_room_from_template("r_overlap", "habitation", 1, "left", 0))
	var v_ov := TopologyValidator.validate(bp_ov, catalog, true)
	ctx.assert_true(_has_diag_code(v_ov, "ROOM_OVERLAP"), "TopologyValidator rejects ROOM_OVERLAP")

	# 3b. ROOM_UNREACHABLE (slot 1 with no slot 0 bridge on a 2-slot wing)
	var bp_unr: Dictionary = svc.blueprint.duplicate(true)
	bp_unr["grid"]["wing_slots"] = 2
	(bp_unr["rooms"] as Array).append(BlueprintSchema.make_room_from_template("r_isolated", "workshop", 4, "left", 1))
	var v_unr := TopologyValidator.validate(bp_unr, catalog, true)
	ctx.assert_true(_has_diag_code(v_unr, "ROOM_UNREACHABLE"), "TopologyValidator rejects ROOM_UNREACHABLE")

	# 3c. DUPLICATE_ID
	var bp_dup: Dictionary = svc.blueprint.duplicate(true)
	(bp_dup["equipment"] as Array).append({"instance_id": "eq_gen_01", "def_id": "eq_def_breaker_panel", "room_id": "r_gen_deck", "local_pos": [0.2, 0.2]})
	var v_dup := TopologyValidator.validate(bp_dup, catalog, true)
	ctx.assert_true(_has_diag_code(v_dup, "DUPLICATE_ID"), "TopologyValidator rejects DUPLICATE_ID")

	# 3d. MISSING_ASSET
	var bp_miss: Dictionary = svc.blueprint.duplicate(true)
	bp_miss["rooms"][0]["backdrop_tres"] = "res://assets/rooms/does_not_exist.tres"
	var v_miss := TopologyValidator.validate(bp_miss, catalog, true)
	ctx.assert_true(_has_diag_code(v_miss, "MISSING_ASSET"), "TopologyValidator rejects MISSING_ASSET")

	# 3e. INVALID_PORT_CONNECT (mismatched power -> data + self-loop + dangling)
	var bp_port: Dictionary = svc.blueprint.duplicate(true)
	(bp_port["networks"]["power"] as Array).append({"edge_id": "pe_bad", "from_eq": "eq_it_mainframe", "from_port": "data_trunk_a", "to_eq": "eq_scrubber_01", "to_port": "pwr_in"})
	var v_port := TopologyValidator.validate(bp_port, catalog, true)
	ctx.assert_true(_has_diag_code(v_port, "INVALID_PORT_CONNECT"), "TopologyValidator rejects INVALID_PORT_CONNECT")

	# 3f. LIFT_FORBIDDEN when rules.allow_lifts == false
	var bp_lift: Dictionary = svc.blueprint.duplicate(true)
	(bp_lift["equipment"] as Array).append({"instance_id": "eq_illegal_lift", "def_id": "eq_def_freight_lift", "room_id": "r_gen_deck", "local_pos": [0.0, 0.2]})
	var v_lift := TopologyValidator.validate(bp_lift, catalog, true)
	ctx.assert_true(_has_diag_code(v_lift, "LIFT_FORBIDDEN"), "TopologyValidator enforces canonical zero-lift rule (LIFT_FORBIDDEN)")

	# 3g. Warning codes: UNPOWERED_CRITICAL & BREAKER_UNDERSIZED
	var bp_warn: Dictionary = svc.blueprint.duplicate(true)
	bp_warn["networks"]["power"] = (bp_warn["networks"]["power"] as Array).filter(func(e: Dictionary) -> bool: return str(e.get("edge_id", "")) != "pe_life_scrub")
	var v_unp := TopologyValidator.validate(bp_warn, catalog, true)
	ctx.assert_true(_has_diag_code(v_unp, "UNPOWERED_CRITICAL"), "TopologyValidator emits UNPOWERED_CRITICAL warning when scrubber is unwired")

	var bp_und: Dictionary = svc.blueprint.duplicate(true)
	for eq in bp_und["equipment"]:
		if str(eq.get("instance_id", "")) == "eq_breaker_life":
			eq["initial_state"]["trip_rating_mw"] = 10.0
	var v_und := TopologyValidator.validate(bp_und, catalog, true)
	ctx.assert_true(_has_diag_code(v_und, "BREAKER_UNDERSIZED"), "TopologyValidator emits BREAKER_UNDERSIZED warning when downstream load > trip rating")

	# 4. PowerNetworkSim Conservation, Disconnected Island = 0 MW, Overload Trip & Recovery
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var ws := WorldState.new(6001)
	ws.load_blueprint(svc.blueprint, catalog, sim_cfg, bal_cfg, 48, true)

	# 4a. Healthy nominal state: all 7 rooms powered, zero trips, conservation holds!
	ctx.assert_true(ws.power_net.total_allocated_mw <= ws.power_net.total_supply_mw + 0.001, "Power conservation: allocated <= supply")
	ctx.assert_eq(ws.power_net.tripped_breakers.size(), 0, "Healthy Sub-Sector 06 starts with 0 tripped breakers")
	ctx.assert_eq(ws.get_room_power_state("r_scrubber_bay"), WorldState.POWER_POWERED, "r_scrubber_bay starts POWERED")
	ctx.assert_eq(ws.get_room_power_state("r_it_relay"), WorldState.POWER_POWERED, "r_it_relay starts POWERED")

	# Advance 5 sim-s healthy: air remains high (>= 90%), no nuisance breaker trip
	for _i in range(25):
		ws.step_fixed(0.20)
	ctx.assert_eq(ws.power_net.tripped_breakers.size(), 0, "Nominal load never nuisance-trips eq_breaker_life")
	ctx.assert_true(ws.atmosphere.get_room_air("r_scrubber_bay") >= 90.0, "Healthy scrubber keeps r_scrubber_bay air >= 90%% (got %.1f%%)" % ws.atmosphere.get_room_air("r_scrubber_bay"))

	# 4b. Inject impeller_seal failure -> +25% overload draw -> eq_breaker_life trips after > 3.0 sim-s!
	var draw_before := ws.equipment.get_effective_power_draw_mw("eq_scrubber_01")
	ws.enqueue_command(WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal", "health": 5.0})
	ws.step_fixed(0.0)
	var draw_failed := ws.equipment.get_effective_power_draw_mw("eq_scrubber_01")
	ctx.assert_approx(draw_failed, draw_before * 1.25, 0.05, "Failed impeller_seal spikes scrubber power draw by exactly +25%")

	# Run 18 ticks (3.6 sim-s) -> overload (> 21.0 MW for > 3.0s) MUST trip eq_breaker_life ONLY!
	for _i in range(18):
		ws.step_fixed(0.20)
	ctx.assert_true("eq_breaker_life" in ws.power_net.tripped_breakers, "Sustained overload trips eq_breaker_life after > 3.0 sim-s")
	ctx.assert_eq(ws.get_room_power_state("r_scrubber_bay"), WorldState.POWER_BLACKOUT, "Downstream r_scrubber_bay drops to BLACKOUT when eq_breaker_life trips")
	ctx.assert_eq(ws.get_room_power_state("r_hab_deck"), WorldState.POWER_BLACKOUT, "Downstream r_hab_deck drops to BLACKOUT when eq_breaker_life trips")
	ctx.assert_eq(ws.get_room_power_state("r_it_relay"), WorldState.POWER_POWERED, "Sibling branch r_it_relay stays POWERED when eq_breaker_life trips")
	ctx.assert_eq(ws.get_room_power_state("r_maint_shop"), WorldState.POWER_POWERED, "Sibling branch r_maint_shop stays POWERED when eq_breaker_life trips")
	ctx.assert_approx(float(ws.equipment.get_instance("eq_scrubber_01")["powered_ratio"]), 0.0, 0.001, "Disconnected downstream scrubber receives 0.0 MW")

	# 4c. Air drops visibly while scrubber is blacked out; locked blast door seals vents
	var air_at_trip := ws.atmosphere.get_room_air("r_hab_deck")
	for _i in range(75): # 15 sim-s blackout
		ws.step_fixed(0.20)
	var air_after_drop := ws.atmosphere.get_room_air("r_hab_deck")
	ctx.assert_true(air_after_drop < air_at_trip - 4.0, "Air quality drops visibly during scrubber blackout (%.1f%% -> %.1f%%)" % [air_at_trip, air_after_drop])

	# Lock r_maint_shop door -> vent_sealed must mirror door_locked
	ws.enqueue_command(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "r_maint_shop"})
	ws.step_fixed(0.20)
	ctx.assert_true(bool(ws.rooms["r_maint_shop"]["vent_sealed"]), "Locking blast door sets room vent_sealed = true")
	ws.enqueue_command(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "r_maint_shop"})
	ws.step_fixed(0.20)

	# 4d. Repair impeller_seal + reset eq_breaker_life -> power & air recover cleanly!
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal"})
	ws.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_breaker_life"})
	ws.step_fixed(0.20)
	ctx.assert_eq(ws.power_net.tripped_breakers.size(), 0, "Resetting eq_breaker_life after repair clears tripped state")
	ctx.assert_eq(ws.get_room_power_state("r_scrubber_bay"), WorldState.POWER_POWERED, "r_scrubber_bay immediately returns to POWERED after breaker reset")
	ctx.assert_eq(str(ws.equipment.get_instance("eq_scrubber_01")["operational_state"]), EquipmentStore.STATE_REPAIRED, "Repaired scrubber shows REPAIRED pulse state")

	for _i in range(90): # 18 sim-s recovery
		ws.step_fixed(0.20)
	var air_recovered := ws.atmosphere.get_room_air("r_hab_deck")
	ctx.assert_true(air_recovered > air_after_drop + 3.0, "Air quality recovers visibly after repair & breaker reset (%.1f%% -> %.1f%%)" % [air_after_drop, air_recovered])
	ctx.assert_true(ws.power_net.total_allocated_mw <= ws.power_net.total_supply_mw + 0.001, "Power conservation holds after recovery")
	ws.dispose()

	# 5. Deterministic Replay Parity Across 1x vs 4x Fixed-Step Speeds
	var ws_a := WorldState.new(6001)
	ws_a.load_blueprint(svc.blueprint, catalog, sim_cfg, bal_cfg, 48, true)
	ws_a.enqueue_command(WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal", "health": 10.0})
	ws_a.clock.set_speed(1.0)
	for _i in range(100):
		ws_a.step_fixed(0.20) # 20.0 sim-s at 1x
	var sig_a := ws_a.compute_state_signature()
	ws_a.dispose()

	var ws_b := WorldState.new(6001)
	ws_b.load_blueprint(svc.blueprint, catalog, sim_cfg, bal_cfg, 48, true)
	ws_b.enqueue_command(WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal", "health": 10.0})
	ws_b.clock.set_speed(4.0)
	for _i in range(25):
		ws_b.step_fixed(0.20) # 20.0 sim-s at 4x (4 fixed steps/call)
	var sig_b := ws_b.compute_state_signature()
	ws_b.dispose()
	ctx.assert_eq(sig_a, sig_b, "Sub-Sector 06 deterministic fault replay matches bit-exact between 1x and 4x speeds")

	# 6. Dev-Lab Fault Injection Gate: rejected when dev_lab_enabled == false
	var ws_cam := WorldState.new(6001)
	ws_cam.load_blueprint(svc.blueprint, catalog, sim_cfg, bal_cfg, 48, false)
	ws_cam.enqueue_command(WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal", "health": 1.0})
	var res_cam := ws_cam.step_fixed(0.0)
	var cmds_cam: Array = res_cam.get("commands", [])
	ctx.assert_true(cmds_cam.size() == 1 and not bool(cmds_cam[0]["ok"]), "CMD_INJECT_COMP_WEAR is rejected outside Dev Sim Lab authority")
	ctx.assert_true(ws_cam.equipment.get_worst_component_health("eq_scrubber_01") >= 50.0, "Rejected fault injection leaves component health untouched")
	ws_cam.dispose()


func _has_diag_code(val: Dictionary, code: String) -> bool:
	for d in val.get("diagnostics", []):
		if str(d.get("code", "")) == code:
			return true
	return false


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p: Variant = JSON.parse_string(f.get_as_text())
	return p if p is Dictionary else {}
