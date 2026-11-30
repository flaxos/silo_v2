extends RefCounted
## Unit tests for WorldState configuration loading and CommandBus-routed mutations.


func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")

	ctx.assert_true(not sim_cfg.is_empty(), "sim_config.json loads cleanly")
	ctx.assert_true(not layout_cfg.is_empty(), "silo_layout.json loads cleanly")

	var ws := WorldState.new(777)
	ws.load_configs(sim_cfg, layout_cfg)

	ctx.assert_eq(ws.room_order.size(), 31, "10-level multi-bay Silo blueprint loads all 31 rooms")
	ctx.assert_eq(ws.get_room_power_state("l09_main_generator_cavern"), WorldState.POWER_POWERED, "Main Generator Cavern starts powered")
	ctx.assert_eq(ws.get_room_power_state("l07_deep_dorms_a"), WorldState.POWER_BROWNOUT, "Initial deep dorm brownout preserved")
	ctx.assert_eq(ws.get_room_power_state("l08_foundry_reclamation"), WorldState.POWER_EMERGENCY, "Initial foundry emergency preserved")
	ctx.assert_eq(ws.get_room_power_state("l10_sealed_bedrock_vault"), WorldState.POWER_BLACKOUT, "Sealed bedrock vault starts blacked out")

	# Verify multi-story specialty rooms retain col_span / row_span metadata
	var farms := ws.get_room("l05_agro_farm_atrium")
	ctx.assert_eq(int(farms.get("row_span", 0)), 2, "Agro-Farm Atrium spans 2 vertical floors")
	var gen := ws.get_room("l09_main_generator_cavern")
	ctx.assert_eq(int(gen.get("col_span", 0)), 3, "Main Generator Cavern spans center mega-width")
	ctx.assert_eq(int(gen.get("row_span", 0)), 2, "Main Generator Cavern spans 2 vertical floors")

	# Cycle room power via CommandBus
	ws.enqueue_command(WorldState.CMD_CYCLE_ROOM_POWER, {"room_id": "l01_crown_cafeteria"})
	var step_res := ws.step(1.0)
	ctx.assert_eq(step_res["commands"].size(), 1, "Queued command processed on step")
	ctx.assert_eq(ws.get_room_power_state("l01_crown_cafeteria"), WorldState.POWER_BROWNOUT, "Cycle advances powered -> brownout")

	ws.enqueue_command(WorldState.CMD_SET_ROOM_POWER, {
		"room_id": "l02_holding_jail",
		"power_state": WorldState.POWER_BLACKOUT,
	})
	ws.step(0.0)
	ctx.assert_eq(ws.get_room_power_state("l02_holding_jail"), WorldState.POWER_BLACKOUT, "Direct power command applies cleanly")

	# Set all rooms to emergency and verify counts
	ws.enqueue_command(WorldState.CMD_SET_ALL_ROOMS_POWER, {"power_state": WorldState.POWER_EMERGENCY})
	ws.step(0.0)
	var counts := ws.count_rooms_by_power()
	ctx.assert_eq(counts[WorldState.POWER_EMERGENCY], 31, "All 31 rooms transition to emergency")

	# Reject invalid command payload safely
	ws.enqueue_command(WorldState.CMD_SET_ROOM_POWER, {"room_id": "nonexistent", "power_state": "powered"})
	var bad_res := ws.step(0.0)
	ctx.assert_eq(bad_res["commands"][0]["ok"], false, "Unknown room_id rejected cleanly")


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}
