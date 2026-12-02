extends SceneTree
## Sprint 9 Desktop & Android 1,200-Dweller Performance Profiler.
## Headless usage:
##   godot --headless -s tools/profile_1200_dwellers.gd
## Rendered Vulkan Desktop + Touch Layout usage:
##   DISPLAY=:0.0 godot --windowed --resolution 1600x900 -s tools/profile_1200_dwellers.gd

const LAYOUT_PATH := "res://data/silo_layout.json"
const BALANCE_PATH := "res://data/balance_config.json"
const DEPT_PATH := "res://data/departments.json"
const CHAINS_PATH := "res://data/event_chains.json"
const CAMPAIGN_PATH := "res://data/campaign_config.json"
const INCIDENTS_PATH := "res://data/it_incidents.json"
const SIM_PATH := "res://data/sim_config.json"


func _initialize() -> void:
	call_deferred("_run_profile")


func _run_profile() -> void:
	await process_frame
	print("============================================================")
	print("SILO v2 Sprint 9 :: 1,200-Dweller Performance Audit")
	print("DisplayServer: %s" % DisplayServer.get_name())
	print("============================================================")

	var sim_ok := _profile_headless_sim_1200()
	var render_ok := true
	if DisplayServer.get_name() != "headless":
		render_ok = await _profile_rendered_1200()
	else:
		print("[INFO] Headless mode — skipping live Vulkan/Mobile Touch frame profiling.")

	var ok := sim_ok and render_ok
	print("PROFILE_RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)


func _profile_headless_sim_1200() -> bool:
	var ws := WorldState.new(9001)
	ws.load_configs(
		_load_json(SIM_PATH),
		_load_json(LAYOUT_PATH),
		_load_json(BALANCE_PATH),
		_load_json(DEPT_PATH),
		_load_json(CHAINS_PATH),
		_load_json(CAMPAIGN_PATH),
		CampaignDirector.MODE_ENDLESS,
		true,
		_load_json(INCIDENTS_PATH),
		"director",
		1200
	)
	ws.clock.set_speed(1.0)
	ws.clock.set_paused(false)

	# Warm up JIT / cache
	for _w in range(5):
		ws.step_fixed(0.20)

	var samples := PackedFloat64Array()
	samples.resize(120)
	var sum_dwellers := 0.0
	var sum_habitat := 0.0
	var sum_ops := 0.0
	var total_t0 := Time.get_ticks_usec()
	for i in range(120):
		var t0 := Time.get_ticks_usec()
		ws.step_fixed(0.20)
		var t1 := Time.get_ticks_usec()
		samples[i] = float(t1 - t0) / 1000.0
	var total_ms := float(Time.get_ticks_usec() - total_t0) / 1000.0
	var avg_ms := total_ms / 120.0

	# Focused subsystem micro-breakdown (120 ticks)
	ws._fill_room_buffers()
	var d0 := Time.get_ticks_usec()
	var pstats := {}
	for _i in range(120):
		pstats = ws.dwellers.step_simulation(0.0156, 0.25, 1, ws.rng, ws._room_locked_buf, ws._room_hazard_buf, ws._room_power_buf, ws.habitat.water_air_pct, ws.habitat.rations_pct, ws.habitat.ration_bias, ws.habitat.porter_bias, ws.habitat.it_suspicion, 0)
	sum_dwellers = float(Time.get_ticks_usec() - d0) / 120000.0

	var h0 := Time.get_ticks_usec()
	for _i in range(120):
		ws.habitat.step(0.0156, ws.rooms, ws.room_order, ws.dwellers, ws.heads, pstats, ws._alert_cb, 1.0, 1.0, 1.0, 1.0, 1.0)
	sum_habitat = float(Time.get_ticks_usec() - h0) / 120000.0

	var o0 := Time.get_ticks_usec()
	for _i in range(120):
		ws.network.step(ws, 0.0156)
		ws.vault.step(ws, 0.0156)
		ws.it_ops.step(ws, 0.0156)
		ws.counter_esp.step(ws, 0.0156)
		ws.dynasty.step(ws, 0.0156)
		ws.telemetry.step(ws, 0.0156)
		ws.auto_pause.evaluate(ws)
		ws.campaign.step(ws)
	sum_ops = float(Time.get_ticks_usec() - o0) / 120000.0

	var arr := Array(samples)
	arr.sort()
	var p95 := float(arr[int(arr.size() * 0.95)])
	print("[SIM 1,200 DWELLERS] full WorldState.step_fixed(0.20): avg=%.3f ms | p95=%.3f ms | target < 2.000 ms" % [avg_ms, p95])
	print("  breakdown: dwellers=%.3f ms | habitat=%.3f ms | ops+telemetry+campaign=%.3f ms" % [sum_dwellers, sum_habitat, sum_ops])
	return avg_ms < 2.0


func _profile_rendered_1200() -> bool:
	var packed: PackedScene = load("res://src/game/silo_stage.tscn")
	var stage: SiloStage = packed.instantiate() as SiloStage
	root.add_child(stage)
	stage.start_new_watch(CampaignDirector.MODE_ENDLESS, true, 9002, "director", 1200)
	stage.world_state.clock.set_speed(4.0)
	stage.world_state.clock.set_paused(false)
	stage._fly_to_overview()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	var desktop_res := await _measure_frames(stage, 90, "DESKTOP 1600x900")
	stage.apply_display_settings(1.18, 1.40, true)
	var mobile_res := await _measure_frames(stage, 90, "ANDROID TOUCH 1.4x")
	stage.apply_display_settings(1.0, 1.0, false)

	root.remove_child(stage)
	stage.free()
	return float(desktop_res["avg_ms"]) < 17.5 and float(mobile_res["avg_ms"]) < 17.5


func _measure_frames(stage: SiloStage, frames: int, label: String) -> Dictionary:
	for _w in range(25):
		await process_frame
	var times: Array[float] = []
	for _i in range(frames):
		var t0 := Time.get_ticks_usec()
		await process_frame
		var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		times.append(dt_ms)
	times.sort()
	var sum := 0.0
	for v in times:
		sum += v
	var avg := sum / float(maxi(times.size(), 1))
	var p95 := times[int(times.size() * 0.95)]
	print("[RENDER %s :: 1,200 DWELLERS] frame avg=%.2f ms (%.1f FPS) | p95=%.2f ms | active MultiMesh=%d" % [label, avg, 1000.0 / maxf(avg, 0.1), p95, stage.world_state.dwellers.count])
	return {"avg_ms": avg, "p95_ms": p95}


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p: Variant = JSON.parse_string(f.get_as_text())
	return p if p is Dictionary else {}
