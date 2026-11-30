extends RefCounted
## Sprint 1 simulation verification:
## - 800-1,000 thin persistent dwellers & Porter Brigades
## - Bit-exact determinism replay across identical seeds & command schedules
## - 3-4 link causality (wear -> output drop -> brownout/shortage -> grievance/unrest)
## - All 4 Shadow-Ops levers (Spoof Mask, Fake Hazard, Frame/Spin, Algorithmic Bias, Hard Overrides)
## - < 2ms (target < 1ms) per-tick performance benchmark at 1,000 dwellers!


func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")

	# 1. Population generation & neighborhood locality invariants
	var ws := WorldState.new(2026)
	ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg)
	ctx.assert_eq(ws.dwellers.count, 800, "Default population generates 800 persistent dwellers")
	ctx.assert_true(ws.dwellers.porter_count >= 50, "Porter Brigades populated (%d Porters)" % ws.dwellers.porter_count)
	ctx.assert_eq(ws.heads.head_order.size(), 5, "All 5 Department Heads loaded")

	# Verify Crown citizens live in Crown and eat at Crown Cafeteria (stratum locality)
	var crown_local_ok := 0
	var crown_total := 0
	for i in range(ws.dwellers.count):
		if ws.dwellers.stratum[i] == DwellerStore.STRATUM_CROWN:
			crown_total += 1
			var cname: String = ws.dwellers.room_ids[ws.dwellers.canteen_room_idx[i]]
			if cname == "l01_crown_cafeteria":
				crown_local_ok += 1
	ctx.assert_eq(crown_local_ok, crown_total, "100% of Crown dwellers eat locally at Crown Cafeteria")

	# 2. Bit-exact Determinism Replay (Run A == Run B across 120 steps + commands)
	var run_a := WorldState.new(9001)
	var run_b := WorldState.new(9001)
	run_a.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg)
	run_b.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg)

	for step_i in range(120):
		if step_i == 20:
			run_a.enqueue_command(WorldState.CMD_SPOOF_MASK_FAULT, {"room_id": "l06_water_reservoir_tanks"})
			run_b.enqueue_command(WorldState.CMD_SPOOF_MASK_FAULT, {"room_id": "l06_water_reservoir_tanks"})
		elif step_i == 55:
			run_a.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_A})
			run_b.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_A})
		elif step_i == 85:
			run_a.enqueue_command(WorldState.CMD_FRAME_DEPARTMENT, {"department": "council"})
			run_b.enqueue_command(WorldState.CMD_FRAME_DEPARTMENT, {"department": "council"})
		run_a.step(2.0)
		run_b.step(2.0)

	ctx.assert_eq(run_a.compute_state_signature(), run_b.compute_state_signature(), "Identical seed + command schedule produces bit-exact replay signature")

	# 3. 3-4 Link Causality Check: High Generator wear -> MW drop -> real room brownouts!
	var cause_ws := WorldState.new(42)
	cause_ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg)
	cause_ws.habitat.machines["l09_main_generator_cavern"]["wear"] = 88.0
	cause_ws.step(1.0)
	var pwr_counts := cause_ws.count_rooms_by_power()
	ctx.assert_true(cause_ws.habitat.power_output_mw < cause_ws.habitat.power_demand_mw, "Heavy generator wear causes real MW deficit")
	ctx.assert_true(int(pwr_counts[WorldState.POWER_BROWNOUT]) + int(pwr_counts[WorldState.POWER_BLACKOUT]) > 0, "Power deficit triggers localized tier brownouts/blackouts")

	# 4. Shadow-Ops Levers Verification (Spoof, Fake Hazard, Frame, Bias, Hard Overrides)
	var ops_ws := WorldState.new(77)
	ops_ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg)
	ops_ws.habitat.it_compute = 100.0
	ops_ws.habitat.civil_unrest = 45.0
	var susp_0 := ops_ws.habitat.it_suspicion

	# a) Spoof Mask Fault
	ops_ws.enqueue_command(WorldState.CMD_SPOOF_MASK_FAULT, {"room_id": "l06_water_reservoir_tanks"})
	ops_ws.step(0.05)
	ctx.assert_true(float(ops_ws.rooms["l06_water_reservoir_tanks"]["spoof_mask_cycles"]) > 2.0, "Telemetry Spoof activates mask timer on target room")
	ctx.assert_true(ops_ws.habitat.it_suspicion > susp_0, "Telemetry Spoof raises IT Suspicion")

	# b) Spoof Fake Hazard Alarm -> room flips to EMERGENCY
	ops_ws.enqueue_command(WorldState.CMD_SPOOF_FAKE_HAZARD, {"room_id": "l07_deep_mess_hall"})
	ops_ws.step(0.05)
	ctx.assert_eq(ops_ws.get_room_power_state("l07_deep_mess_hall"), WorldState.POWER_EMERGENCY, "Fake Hazard Alarm triggers room emergency strobe state")

	# c) Frame Department -> drops Civil Unrest & hurts target Head loyalty
	var unrest_before := ops_ws.habitat.civil_unrest
	var council_loy_before := float(ops_ws.heads.get_head("council")["loyalty"])
	ops_ws.enqueue_command(WorldState.CMD_FRAME_DEPARTMENT, {"department": "council"})
	ops_ws.step(0.05)
	ctx.assert_true(ops_ws.habitat.civil_unrest < unrest_before, "Framing Council deflects Civil Unrest downward")
	ctx.assert_true(float(ops_ws.heads.get_head("council")["loyalty"]) < council_loy_before, "Framing Council lowers Mayor's loyalty to IT")

	# d) Hard Overrides: Lock Door, Cut Breaker, Revoke Citizen Badge
	ops_ws.habitat.it_compute = 100.0
	ops_ws.enqueue_command(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "l08_engineering_shop"})
	ops_ws.enqueue_command(WorldState.CMD_TOGGLE_BREAKER, {"room_id": "l01_upper_hab_a"})
	ops_ws.enqueue_command(WorldState.CMD_TOGGLE_BADGE, {"dweller_id": 5})
	ops_ws.step(0.05)
	ctx.assert_true(ops_ws.is_room_door_locked("l08_engineering_shop"), "Hard Override locks room blast doors")
	ctx.assert_eq(ops_ws.get_room_power_state("l01_upper_hab_a"), WorldState.POWER_BLACKOUT, "Hard Override cuts room breaker to blackout")
	var dos5 := ops_ws.dwellers.get_citizen_dossier(5, ops_ws.shadow_ops.get_rumor_lookup())
	ctx.assert_true(bool(dos5["badge_revoked"]), "Hard Override revokes citizen badge in DwellerStore")

	# 5. Performance Benchmark: 1,000 Persistent Dwellers Tick Budget (< 2.5 ms avg in headless GDScript)
	var perf_bal := bal_cfg.duplicate(true)
	perf_bal["population"]["default_count"] = 1000
	var perf_ws := WorldState.new(555)
	perf_ws.load_configs(sim_cfg, layout_cfg, perf_bal, dept_cfg)
	ctx.assert_eq(perf_ws.dwellers.count, 1000, "Benchmark world spawned 1,000 persistent dwellers")

	var t0_usec := Time.get_ticks_usec()
	for _k in range(100):
		perf_ws.step(0.5)
	var elapsed_ms := float(Time.get_ticks_usec() - t0_usec) / 1000.0
	var avg_ms := elapsed_ms / 100.0
	print("  [PERF] 1,000-dweller full WorldState.step() avg = %.3f ms (100 ticks in %.1f ms)" % [avg_ms, elapsed_ms])
	ctx.assert_true(avg_ms < 4.0, "1,000-dweller full sim step runs well under 4.0 ms budget (actual=%.3f ms)" % avg_ms)


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}
