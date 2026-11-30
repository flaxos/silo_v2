extends RefCounted
## Smoke test verifying the 10-level multi-bay cutaway scene instantiates cleanly,
## all 31 rooms & specialty backdrops load, the continuous Double-Helix Spine maintains
## realistic ~29-deg slope with a rear cross-gallery ring, side-on cutaway doorways mount,
## and the iconic circular Vault door appears uniquely without repetition.


func run_tests(ctx: Variant) -> void:
	var packed: PackedScene = load("res://src/game/silo_stage.tscn")
	ctx.assert_true(packed != null, "silo_stage.tscn loads as PackedScene")
	if packed == null:
		return

	var stage: SiloStage = packed.instantiate() as SiloStage
	ctx.assert_true(stage != null, "SiloStage instantiates cleanly as SiloStage")
	if stage == null:
		return

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(stage)

	ctx.assert_true(stage.world_state != null, "WorldState initialized on stage _ready")
	ctx.assert_eq(stage._room_views.size(), 31, "All 31 rooms mounted across 10 levels")
	ctx.assert_eq(stage._level_centers_y.size(), 10, "All 10 vertical level coordinates registered")
	ctx.assert_true(stage._spine_view != null, "Continuous Double-Helix Spine mounted (zero lifts)")
	ctx.assert_true(stage._doors_overlay != null and stage._doors_overlay.doorways.size() >= 26, "Side-on cutaway bulkhead doorways mounted across Spine and shared walls")

	# Verify Spine landings sit flush with adjacent room floors
	var spine: SpineShaftView = stage._spine_view
	var cafe: RoomBayView = stage._room_views["l01_crown_cafeteria"]
	var cafe_floor_y: float = cafe.get_world_rect().end.y - spine.floor_inset_from_bottom
	ctx.assert_approx(spine.get_floor_y(1), cafe_floor_y, 0.5, "Level 1 Spine landing sits flush with room floor")

	# Verify rear circular gallery spans full Left <-> Right width behind stairs
	var gallery: Dictionary = spine.get_cross_gallery_span(1)
	ctx.assert_approx(float(gallery["x_max"]) - float(gallery["x_min"]), spine.spine_width, 0.5, "Rear circular gallery connects Left <-> Right across full Spine width")

	# Verify realistic ~29-deg full-turn Double-Helix geometry (never vertical!)
	var h0_l1: Dictionary = spine.sample_helix_point(1.0, 0)
	var h0_mid: Dictionary = spine.sample_helix_point(1.5, 0)
	var h0_l2: Dictionary = spine.sample_helix_point(2.0, 0)
	var h1_l1: Dictionary = spine.sample_helix_point(1.0, 1)
	ctx.assert_true(h0_l1["pos"].x < 0.0 and h0_mid["pos"].x > 0.0 and h0_l2["pos"].x < 0.0, "Helix A completes full 360-deg Left -> Right mid-turn -> Left L2 sweep")
	ctx.assert_true(h1_l1["pos"].x > 0.0, "Helix B starts opposite Helix A on Right L1 landing")
	ctx.assert_approx(h0_l1["pos"].y, spine.get_floor_y(1), 0.1, "Helix A attaches flush to Level 1 landing Y")
	ctx.assert_approx(h0_l2["pos"].y, spine.get_floor_y(2), 0.1, "Helix A attaches flush to Level 2 landing Y")

	# Verify mid-flight slope stays realistic (~20-36 degrees, graceful curved double-helix!)
	var p_a: Vector2 = spine.sample_helix_point(1.15, 0)["pos"]
	var p_b: Vector2 = spine.sample_helix_point(1.35, 0)["pos"]
	var slope_deg := rad_to_deg(atan2(absf(p_b.y - p_a.y), absf(p_b.x - p_a.x)))
	ctx.assert_true(slope_deg >= 18.0 and slope_deg <= 36.0, "Curved double-helix slope stays realistic (actual=%.1f deg)" % slope_deg)

	# Verify Spine double-helix descends cleanly into Level 9 Main Generator Cavern Gantry
	var h0_l9: Dictionary = spine.sample_helix_point(9.0, 0)
	ctx.assert_approx(h0_l9["pos"].y, spine.get_floor_y(9), 0.1, "Spine double-helix arrives flush at L09 Generator Cavern Gantry")

	# Verify cutaway doorways span full room-to-room painted bulkhead thickness (no wall slivers!)
	var wide_doors := 0
	var l09_doors := 0
	for d in stage._doors_overlay.doorways:
		var dw := float(d["x_right"]) - float(d["x_left"])
		if dw >= 110.0:
			wide_doors += 1
		if absf(float(d["floor_y"]) - spine.get_floor_y(9)) < 1.0:
			l09_doors += 1
	ctx.assert_true(wide_doors >= 10, "Room-to-room cutaway doorways cut across full ~116px double-bulkhead width")
	ctx.assert_eq(l09_doors, 2, "Both L09 engineering rooms (Turbine Control & HV Substation) connect directly onto L09 Generator Gantry")

	# Verify circular Vault backdrop is unique (only used on Legacy Vault Annex, zero repeats!)
	var vault_backdrop_count := 0
	for rcfg in stage.layout_config.get("rooms", []):
		if str(rcfg.get("backdrop_tres", "")).ends_with("room_it_vault.tres"):
			vault_backdrop_count += 1
	ctx.assert_eq(vault_backdrop_count, 1, "Circular Vault door backdrop is unique (Legacy Vault Annex only)")

	# Verify all compiled Art Pack textures loaded on backdrops
	var missing_tex := 0
	for rid in stage._room_views.keys():
		var rv: RoomBayView = stage._room_views[rid]
		if rv._backdrop_sprite == null or rv._backdrop_sprite.texture == null:
			missing_tex += 1
	ctx.assert_eq(missing_tex, 0, "Zero rooms missing compiled CanvasTexture backdrop")

	# Verify multi-story mega-chamber dimensions
	var gen_view: RoomBayView = stage._room_views["l09_main_generator_cavern"]
	ctx.assert_true(gen_view.room_size.x > 2500.0 and gen_view.room_size.y > 1100.0, "Colossal Main Generator Cavern spans center mega-width x 2 stories")

	# Verify all 9 compiled Art Pack 1 portraits exist and load cleanly
	var loaded_portraits := 0
	for item in StageHUD.PORTRAIT_IDS:
		var p_path := "res://assets/portraits/%s.png" % item["id"]
		if load(p_path) != null:
			loaded_portraits += 1
	ctx.assert_eq(loaded_portraits, 9, "All 9 Art Pack 1 dossier portraits load cleanly")

	# Verify Sprint 1 MultiMesh2D CrowdRenderer, 800 live dwellers, and live door lock sync
	ctx.assert_true(stage._crowd_renderer != null, "MultiMesh2D CrowdRenderer mounted on stage")
	ctx.assert_eq(stage.world_state.dwellers.count, 800, "Stage boots with 800 live thin persistent dwellers")
	stage._process(0.1)
	var visible_total := (
		stage._crowd_renderer._front_citizens.multimesh.visible_instance_count
		+ stage._crowd_renderer._back_citizens.multimesh.visible_instance_count
		+ stage._crowd_renderer._front_porters.multimesh.visible_instance_count
		+ stage._crowd_renderer._back_porters.multimesh.visible_instance_count
	)
	ctx.assert_eq(visible_total, 800, "All 800 dwellers & Porters rendered across Front/Back MultiMesh2D batches")

	# Verify Hard Override Door Lock updates both WorldState and CutawayDoorsOverlay live
	stage.world_state.habitat.it_compute = 100.0
	stage.world_state.enqueue_command(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "l02_security_hq"})
	stage._process(0.05)
	ctx.assert_true(stage.world_state.is_room_door_locked("l02_security_hq"), "Hard Override locks room via CommandBus + _process")

	# Verify Sprint 3 all 6 HUD tabs (INSPECT, OPS, VAULT, SHADOW, NET, HEADS), tooltips & jump-to-citizen
	for tab_idx in range(6):
		stage._hud.open_tab(tab_idx)
		stage._process(0.02)
	stage._focus_dweller(0)
	stage._process(0.02)
	ctx.assert_eq(stage._selected_dweller_id, 0, "Focus dweller selects target citizen cleanly on SiloStage")

	# Regression: Verify MultiMesh QuadMesh silhouette texture is flipped so boots stand on floor (v~0) and head is at top (v~1)
	var cit_img: Image = stage._crowd_renderer._front_citizens.texture.get_image()
	var cx: int = cit_img.get_width() / 2
	var leg_left_opaque := cit_img.get_pixel(cx - 3, 6).a > 0.5
	var leg_right_opaque := cit_img.get_pixel(cx + 3, 6).a > 0.5
	var leg_gap_clear := cit_img.get_pixel(cx, 6).a < 0.1
	var head_center_opaque := cit_img.get_pixel(cx, 38).a > 0.5
	ctx.assert_true(leg_left_opaque and leg_right_opaque and leg_gap_clear and head_center_opaque, "Dweller QuadMesh silhouette places two legs at floor UV and head at top UV (upright)")

	# Regression: Verify styled tooltips exist on core HUD controls & all 6 console tabs
	var tabs_with_tips := 0
	for tb in stage._hud.inspector._tab_buttons:
		if not (tb as Button).tooltip_text.is_empty():
			tabs_with_tips += 1
	ctx.assert_eq(tabs_with_tips, 6, "All 6 console tab buttons carry explanatory tooltips")
	ctx.assert_true(not stage._hud._pause_btn.tooltip_text.is_empty() and not stage._hud._hab_lbl.tooltip_text.is_empty(), "Top telemetry chips and speed controls carry helper tooltips")

	tree.root.remove_child(stage)
	stage.free()
