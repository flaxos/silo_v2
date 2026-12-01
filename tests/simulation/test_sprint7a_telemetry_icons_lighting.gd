extends RefCounted
## Sprint 7A Verification Suite:
## - Pictogram icon assets (14 x 48x48 RGBA PNGs via SiloUITheme.icon)
## - Cutaway ambient lighting calibration & mobile ambient boost floors
## - TelemetryMonitor rolling 12-cycle history, driver breakdown, root causes & log filtering
## - Seeded determinism & SaveManager round-trip preservation of TelemetryMonitor

func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")
	var chains_cfg := _load_json("res://data/event_chains.json")
	var camp_cfg := _load_json("res://data/campaign_config.json")
	var inc_cfg := _load_json("res://data/it_incidents.json")

	# 1. All 14 crisp 48x48 pictogram icons load cleanly
	var icon_keys := [
		"power", "water", "rations", "parts", "compute", "habitat", "unrest",
		"suspicion", "clock", "population", "informant", "shadow", "vault", "monitor"
	]
	for ik in icon_keys:
		var tex := SiloUITheme.icon(ik)
		ctx.assert_true(tex != null, "SiloUITheme.icon('%s') loads cleanly" % ik)
		if tex != null:
			ctx.assert_eq(tex.get_width(), 48, "Icon '%s' compiles to 48px width" % ik)
			ctx.assert_eq(tex.get_height(), 48, "Icon '%s' compiles to 48px height" % ik)

	# 2. Cutaway ambient lighting calibrated bright enough for Android
	var lcfg: Dictionary = sim_cfg.get("lighting", {})
	var work_amb: Array = lcfg.get("work_shift_ambient", [0.0])
	var night_amb: Array = lcfg.get("night_maintenance_ambient", [0.0])
	ctx.assert_true(float(work_amb[0]) >= 0.40, "Work shift ambient floor lifted >= 0.40 for readability")
	ctx.assert_true(float(night_amb[0]) >= 0.25, "Night shift ambient floor lifted >= 0.25 for readability")
	ctx.assert_true(float(lcfg.get("mobile_ambient_boost", 0.0)) >= 0.10, "Mobile ambient boost configured >= 0.10")

	# 3. TelemetryMonitor rolling ring buffer, drivers, root causes & chronological log
	var ws := WorldState.new(7101)
	ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	ctx.assert_eq((ws.telemetry.history.get("power", []) as Array).size(), 1, "Telemetry initializes with initial sample")
	ctx.assert_true(ws.telemetry.event_log.size() >= 1, "Telemetry ingests opening watch handover alert into log")

	ws.clock.set_speed(4.0)
	ws.habitat.machines["l06_water_reservoir_tanks"]["wear"] = 76.0
	ws.habitat.machines["l09_main_generator_cavern"]["wear"] = 68.0
	for _t in range(180): # 1.5 cycles @ 4x => 6+ samples at 0.25 cycle interval
		ws.step_fixed(0.20)
	var pow_hist: Array = ws.telemetry.history.get("power", [])
	ctx.assert_true(pow_hist.size() >= 6, "Telemetry appends 0.25-cycle sparkline samples cleanly (got %d)" % pow_hist.size())
	ctx.assert_true((ws.telemetry.drivers.get("power", []) as Array).size() >= 3, "Power diagnostics list Generator, Load & Margin drivers")
	ctx.assert_true((ws.telemetry.root_causes.get("water", []) as Array).size() >= 1, "Water diagnostics surface pump wear root cause")
	var wat_causes: Array = ws.telemetry.root_causes.get("water", [])
	ctx.assert_eq(str((wat_causes[0] as Dictionary).get("room_id", "")), "l06_water_reservoir_tanks", "Water root cause links directly to l06_water_reservoir_tanks")

	# Ring buffer bounded <= MAX_SAMPLES even across long runs
	for _t in range(1600):
		ws.habitat.civil_unrest = minf(ws.habitat.civil_unrest, 50.0)
		ws.habitat.it_suspicion = minf(ws.habitat.it_suspicion, 50.0)
		ws.step_fixed(0.20)
	ctx.assert_true((ws.telemetry.history.get("power", []) as Array).size() <= TelemetryMonitor.MAX_SAMPLES, "Telemetry history stays bounded <= MAX_SAMPLES")
	ctx.assert_true(ws.telemetry.event_log.size() <= TelemetryMonitor.MAX_LOGS, "Telemetry event log stays bounded <= MAX_LOGS")

	# Channel filtering works
	var all_logs := ws.telemetry.get_logs("all")
	var pow_logs := ws.telemetry.get_logs("power")
	ctx.assert_true(all_logs.size() >= pow_logs.size(), "All-logs filter is superset of single-channel filter")

	# 4. Determinism & SaveManager round-trip preservation
	var ws_a := WorldState.new(7177)
	ws_a.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	var ws_b := WorldState.new(7177)
	ws_b.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	ws_a.clock.set_speed(4.0)
	ws_b.clock.set_speed(4.0)
	for _t in range(80):
		ws_a.step_fixed(0.20)
		ws_b.step_fixed(0.20)
	ctx.assert_eq(ws_a.compute_state_signature(), ws_b.compute_state_signature(), "Telemetry sampling preserves bit-exact deterministic state signatures")

	var save_path := "user://test_sprint7a_save.json"
	ctx.assert_true(SaveManager.save_to_file(ws, save_path), "Sprint 7A save writes cleanly")
	var loaded := WorldState.new(1)
	loaded.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	ctx.assert_true(SaveManager.load_from_file(loaded, save_path), "Sprint 7A save loads cleanly")
	ctx.assert_eq(loaded.compute_state_signature(), ws.compute_state_signature(), "Save/Load restores exact Telemetry state signature")
	ctx.assert_eq((loaded.telemetry.history.get("power", []) as Array).size(), (ws.telemetry.history.get("power", []) as Array).size(), "Save/Load preserves TelemetryMonitor sparkline sample count")
	ctx.assert_eq(loaded.telemetry.event_log.size(), ws.telemetry.event_log.size(), "Save/Load preserves TelemetryMonitor chronological log count")

	ws.dispose()
	ws_a.dispose()
	ws_b.dispose()
	loaded.dispose()


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())
