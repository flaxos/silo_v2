extends SceneTree
## Rendered 1600x900 Vulkan screenshot capture harness for SILO v2 Sprint 5 UAT.
## Usage:
##   DISPLAY=:0.0 godot --windowed --resolution 1600x900 -s tools/capture_uat_screens.gd -- --out /path/to/dir

func _initialize() -> void:
	call_deferred("_run_capture")


func _run_capture() -> void:
	await process_frame
	if DisplayServer.get_name() == "headless":
		push_error("capture_uat_screens.gd requires a non-headless DisplayServer (run with DISPLAY=:0.0 --windowed --resolution 1600x900)")
		quit(1)
		return

	var out_dir := _parse_out_dir()
	if out_dir.is_empty():
		push_error("Missing required --out <dir> argument")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)

	var packed: PackedScene = load("res://src/game/silo_stage.tscn")
	if packed == null:
		push_error("Failed to load res://src/game/silo_stage.tscn")
		quit(1)
		return

	var stage: SiloStage = packed.instantiate() as SiloStage
	if stage == null:
		push_error("Failed to instantiate SiloStage")
		quit(1)
		return

	root.add_child(stage)
	stage.start_new_watch(CampaignDirector.MODE_CAMPAIGN, false, 1337)
	stage._process(0.05)
	stage.world_state.clock.paused = true

	# 1. Default boot: top bar, Cycle-1 Opening Prompt, cutaway L06 red CCTV OFFLINE, INSP tab
	stage._focus_room("l06_water_reservoir_tanks")
	stage._fly_to_overview()
	stage._hud.open_tab(InspectorPanel.TAB_INSPECT)
	await _snap_and_capture(stage, out_dir, "01_hud_prompt_l06_insp.png")

	# 2. Dismiss opening prompt -> zoomed L06 blind spot
	stage._hud.command_requested.emit(WorldState.CMD_DISMISS_OPENING_PROMPT, {})
	stage._process(0.05)
	stage._focus_room("l06_water_reservoir_tanks")
	await _snap_and_capture(stage, out_dir, "02_zoomed_l06_blind_spot.png")

	# 3. DESK pre-check (top & scrolled to show full option buttons + Signed Ledger)
	stage._open_desk_incident("l06_water_reservoir_tanks")
	stage._process(0.05)
	var scroll := _find_scroll_container(stage._hud.inspector)
	if scroll != null:
		scroll.scroll_vertical = 0
	await _snap_and_capture(stage, out_dir, "03_desk_pre_check.png")

	if scroll != null:
		scroll.scroll_vertical = 260
	await _snap_and_capture(stage, out_dir, "03b_desk_pre_scrolled.png")
	if scroll != null:
		scroll.scroll_vertical = 0

	# 4. DESK post-CCTV check (live 66% Pump Wear, CCTV LIVE green badge, Channel 2 VERIFIED)
	stage.world_state.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_INCIDENT_CHECK_EVIDENCE, {"channel": ITOperations.CHANNEL_CAMERA_BADGES})
	stage._process(0.05)
	await _snap_and_capture(stage, out_dir, "04_desk_post_cctv.png")

	# 5. OPS tab
	stage._hud.open_tab(InspectorPanel.TAB_OPS)
	await _snap_and_capture(stage, out_dir, "05_tab_ops.png")

	# 6. VAULT tab (Campaign Vault Protocol Decryption + Playbook)
	stage._hud.open_tab(InspectorPanel.TAB_VAULT)
	await _snap_and_capture(stage, out_dir, "06_tab_vault.png")

	# 7. SHAD tab (with an IT Shadow designated)
	var cands := stage.world_state.dwellers.find_shadow_candidates("tech", 1)
	if not cands.is_empty():
		stage.world_state.habitat.it_compute = 100.0
		stage._hud.command_requested.emit(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": int(cands[0]["id"])})
		stage._process(0.05)
	stage._hud.open_tab(InspectorPanel.TAB_SHADOW)
	await _snap_and_capture(stage, out_dir, "07_tab_shad.png")

	# 8. NET tab (with 1 Deep Informant recruited)
	stage.world_state.campaign.unlocked_protocols[CampaignDirector.PROTO_INFORMANTS] = true
	for i in range(stage.world_state.dwellers.count):
		if stage.world_state.dwellers.stratum[i] == DwellerStore.STRATUM_DEEP and stage.world_state.dwellers.role_flags[i] == DwellerStore.ROLE_NONE:
			stage.world_state.habitat.it_compute = 100.0
			stage._hud.command_requested.emit(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": i, "method": ShadowNetwork.RECRUIT_RATION})
			stage._process(0.05)
			break
	stage._hud.open_tab(InspectorPanel.TAB_NETWORK)
	await _snap_and_capture(stage, out_dir, "08_tab_net.png")

	# 9. HEADS tab
	stage._hud.open_tab(InspectorPanel.TAB_HEADS)
	await _snap_and_capture(stage, out_dir, "09_tab_heads.png")

	root.remove_child(stage)
	stage.free()
	quit(0)


func _snap_and_capture(stage: SiloStage, out_dir: String, filename: String) -> void:
	stage._camera.position = stage._camera.target_position
	stage._camera.zoom = Vector2.ONE * stage._camera.target_zoom
	stage._refresh_visuals(0.0)
	for _i in range(3):
		await process_frame
		stage._camera.position = stage._camera.target_position
		stage._camera.zoom = Vector2.ONE * stage._camera.target_zoom
	var img: Image = root.get_texture().get_image()
	if img == null:
		push_error("Failed to capture viewport image for %s" % filename)
		return
	var err := img.save_png(out_dir.path_join(filename))
	if err != OK:
		push_error("Failed to save PNG %s (err=%d)" % [filename, err])
	else:
		print("[CAPTURE] Saved %s (%dx%d)" % [out_dir.path_join(filename), img.get_width(), img.get_height()])


func _find_scroll_container(node: Node) -> ScrollContainer:
	if node is ScrollContainer:
		return node as ScrollContainer
	for child in node.get_children():
		var found := _find_scroll_container(child)
		if found != null:
			return found
	return null


func _parse_out_dir() -> String:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--out":
			return ProjectSettings.globalize_path(args[i + 1])
	return ""
