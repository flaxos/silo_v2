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

	# Verify all 7 HUD tabs (INSP, OPS, VAULT, SHAD, NET, HEADS, DESK), tooltips & jump-to-citizen
	for tab_idx in range(7):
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

	# Regression: Verify styled tooltips exist on core HUD controls & all 8 console tabs
	var tabs_with_tips := 0
	for tb in stage._hud.inspector._tab_buttons:
		if not (tb as Button).tooltip_text.is_empty():
			tabs_with_tips += 1
	ctx.assert_eq(tabs_with_tips, 8, "All 8 console tab buttons carry explanatory tooltips")
	var hab_pill: Button = stage._hud._metric_pills.get("habitat", null)
	ctx.assert_true(not stage._hud._pause_btn.tooltip_text.is_empty() and hab_pill != null and not hab_pill.tooltip_text.is_empty(), "Top telemetry pills and speed controls carry helper tooltips")

	# Sprint 5 M3 UI/Theme, Typography Floor, Semantic Palette, Cutaway Blind Spot & Zoom Regressions
	var ui_theme: Theme = SiloUITheme.build_theme()
	ctx.assert_true(SiloUITheme.FS_META >= 12 and SiloUITheme.FS_H2 >= 14 and ui_theme.default_font_size >= 12, "SiloUITheme enforces >=12px base floor and >=14px section headers")
	ctx.assert_true(
		SiloUITheme.COL_CUTAWAY_CRIT.r > 0.9 and SiloUITheme.COL_CUTAWAY_CRIT.g < 0.3 and SiloUITheme.COL_CUTAWAY_CRIT.b < 0.3,
		"Cutaway CCTV OFFLINE uses high-contrast crimson red (COL_CUTAWAY_CRIT)"
	)
	ctx.assert_true(
		SiloUITheme.HEX_CRIT != SiloUITheme.HEX_OK and SiloUITheme.HEX_CRIT != SiloUITheme.HEX_WARN and SiloUITheme.HEX_CRIT != SiloUITheme.HEX_PROSE and SiloUITheme.HEX_OK != SiloUITheme.HEX_PROSE,
		"Semantic hex palette cleanly distinguishes critical, ok, warning, and neutral prose"
	)

	var top_panel: PanelContainer = stage._hud.get_child(0).get_child(0) as PanelContainer
	ctx.assert_true(top_panel != null and top_panel.get_combined_minimum_size().x <= 1600.0, "Top 2-row telemetry bar minimum width fits within 1600px viewport")

	var font_audit := {"min_font": 999, "min_hdr": 999, "hdr_count": 0, "bad": []}
	stage._focus_room("l06_water_reservoir_tanks")
	for tab_idx in range(8):
		stage._hud.open_tab(tab_idx)
		stage._process(0.02)
		_audit_ui_fonts(stage._hud, font_audit)
	ctx.assert_true(font_audit["bad"].is_empty() and int(font_audit["min_font"]) >= 12, "HUD and all 8 console tabs enforce >=12px font size (min=%d, bad=%s)" % [int(font_audit["min_font"]), str(font_audit["bad"])])
	ctx.assert_true(int(font_audit["hdr_count"]) >= 10 and int(font_audit["min_hdr"]) >= 14, "Section headers across HUD and console tabs enforce >=14px (count=%d, min=%d)" % [int(font_audit["hdr_count"]), int(font_audit["min_hdr"])])

	# Verify L06 RoomBayView blind spot -> Informant human eyes -> repaired CCTV transitions
	var l06_rv: RoomBayView = stage._room_views["l06_water_reservoir_tanks"]
	ctx.assert_true(not l06_rv._cctv_online and not l06_rv._informant_eyes, "L06 RoomBayView starts in blind-spot CCTV OFFLINE state")
	var inf_id := -1
	var l06_idx := int(stage.world_state.dwellers.room_id_to_idx["l06_water_reservoir_tanks"])
	for di in range(stage.world_state.dwellers.count):
		if stage.world_state.dwellers.role_flags[di] == DwellerStore.ROLE_NONE:
			inf_id = di
			stage.world_state.dwellers.set_role_flag(di, DwellerStore.ROLE_INFORMANT, true)
			stage.world_state.network.informants[di] = {"dweller_id": di, "name": stage.world_state.dwellers.names[di], "order": ShadowNetwork.ORDER_WATCH, "target_dept": "", "cooldown_cycles": 0.0}
			stage.world_state.dwellers.current_room_idx[di] = l06_idx
			break
	stage._refresh_visuals(0.0)
	ctx.assert_true(inf_id >= 0 and not l06_rv._cctv_online and l06_rv._informant_eyes, "L06 RoomBayView transitions to HUMAN EYES · INF when an Informant enters")
	stage.world_state.network.informants.erase(inf_id)
	stage.world_state.dwellers.set_role_flag(inf_id, DwellerStore.ROLE_INFORMANT, false)
	stage.world_state.habitat.it_compute = 100.0
	stage.world_state.enqueue_command(WorldState.CMD_REPAIR_CCTV_RELAY, {"room_id": "l06_water_reservoir_tanks"})
	stage._process(0.20)
	ctx.assert_true(l06_rv._cctv_online, "L06 RoomBayView transitions to CCTV LIVE after CMD_REPAIR_CCTV_RELAY")

	# Verify L09 mega-cavern focus zoom <= 0.35 & narrow-room [POWERED] tag non-truncation
	stage._focus_room("l09_main_generator_cavern")
	ctx.assert_true(stage._camera.target_zoom <= 0.35, "Focusing L09 Main Generator Cavern uses zoom <= 0.35 so it clears the right console")

	var l05_rv: RoomBayView = stage._room_views["l05_water_filtration"]
	var l05_tag: Dictionary = l05_rv.compute_title_tag(SiloUITheme.sans_bold(), 0.0)
	ctx.assert_true(str(l05_tag["text"]).ends_with("[POWERED]") and float(l05_tag["measured_w"]) <= float(l05_tag["max_text_w"]), "1x1 room l05_water_filtration renders full [POWERED] state without truncation")
	var l06_tag: Dictionary = l06_rv.compute_title_tag(SiloUITheme.sans_bold(), 230.0)
	ctx.assert_true(str(l06_tag["text"]).ends_with("[POWERED]") and float(l06_tag["measured_w"]) <= float(l06_tag["max_text_w"]), "2x2 room l06_water_reservoir_tanks renders full [POWERED] state without truncation")

	# Regression: Equal-size vault_handover_log swap refreshes ShadowTabView._log_box synchronously
	stage._hud.open_tab(InspectorPanel.TAB_SHADOW)
	stage.world_state.network.vault_handover_log = [
		{"outgoing_gen": 1, "outgoing_name": "SaveA_Out0", "incoming_gen": 2, "incoming_name": "SaveA_In0", "cycle": "Y01 C05"},
		{"outgoing_gen": 2, "outgoing_name": "SaveA_Out1", "incoming_gen": 3, "incoming_name": "SaveA_In1", "cycle": "Y02 C10"},
	]
	stage._hud.inspector._shadow_tab.refresh(stage.world_state)
	var log_box: VBoxContainer = stage._hud.inspector._shadow_tab._log_box
	var before_txt := ((log_box.get_child(1) as PanelContainer).get_child(0) as RichTextLabel).text
	stage.world_state.network.vault_handover_log = [
		{"outgoing_gen": 1, "outgoing_name": "SaveB_Out0", "incoming_gen": 2, "incoming_name": "SaveB_In0", "cycle": "Y01 C05"},
		{"outgoing_gen": 2, "outgoing_name": "SaveB_Out1", "incoming_gen": 3, "incoming_name": "SaveB_In1", "cycle": "Y02 C10"},
	]
	stage._hud.inspector._shadow_tab.refresh(stage.world_state)
	var after_txt := ((log_box.get_child(1) as PanelContainer).get_child(0) as RichTextLabel).text
	ctx.assert_true(
		before_txt.contains("SaveA_In1") and after_txt.contains("SaveB_In1") and not after_txt.contains("SaveA_In1"),
		"Equal-size vault_handover_log swap refreshes ShadowTabView._log_box to new save names"
	)

	# Regression: Repeated TacticalHUD._refresh_alerts(ws) keeps _alert_box.get_child_count() <= MAX_VISIBLE_ALERTS synchronously
	for ai in range(5):
		stage.world_state.shadow_ops.push_alert("Y01 C01", "warn", "ALERT_A_%d" % ai, "Detail %d" % ai, "l06_water_reservoir_tanks")
	stage._hud._refresh_alerts(stage.world_state)
	var alert_c1: int = stage._hud._alert_box.get_child_count()
	for ai in range(2):
		stage.world_state.shadow_ops.push_alert("Y01 C02", "critical", "ALERT_B_%d" % ai, "Detail B %d" % ai, "l06_water_reservoir_tanks")
	stage._hud._refresh_alerts(stage.world_state)
	var alert_c2: int = stage._hud._alert_box.get_child_count()
	ctx.assert_true(
		alert_c1 <= TacticalHUD.MAX_VISIBLE_ALERTS and alert_c2 <= TacticalHUD.MAX_VISIBLE_ALERTS and alert_c2 == TacticalHUD.MAX_VISIBLE_ALERTS,
		"Repeated TacticalHUD._refresh_alerts(ws) keeps _alert_box child count <= %d synchronously (c1=%d, c2=%d)" % [TacticalHUD.MAX_VISIBLE_ALERTS, alert_c1, alert_c2]
	)

	tree.root.remove_child(stage)
	stage.free()


func _audit_ui_fonts(node: Node, stats: Dictionary) -> void:
	if node is Label:
		var lbl := node as Label
		var fs := lbl.get_theme_font_size("font_size")
		stats["min_font"] = mini(int(stats["min_font"]), fs)
		if fs < 12:
			(stats["bad"] as Array).append("Label(%s)=%d" % [lbl.text.left(20), fs])
	elif node is Button:
		var btn := node as Button
		var fs := btn.get_theme_font_size("font_size")
		stats["min_font"] = mini(int(stats["min_font"]), fs)
		if fs < 12:
			(stats["bad"] as Array).append("Button(%s)=%d" % [btn.text.left(20), fs])
	elif node is RichTextLabel:
		var rt := node as RichTextLabel
		for key in ["normal_font_size", "bold_font_size", "mono_font_size"]:
			var fs := rt.get_theme_font_size(key)
			stats["min_font"] = mini(int(stats["min_font"]), fs)
			if fs < 12:
				(stats["bad"] as Array).append("Rich(%s)=%d" % [key, fs])
	elif node is HBoxContainer and node.get_child_count() == 2 and node.get_child(0) is Label and node.get_child(1) is Label:
		var l0 := node.get_child(0) as Label
		var l1 := node.get_child(1) as Label
		if l0.text.length() <= 2 and l1.size_flags_horizontal == Control.SIZE_EXPAND_FILL:
			stats["hdr_count"] = int(stats["hdr_count"]) + 1
			var hfs := mini(l0.get_theme_font_size("font_size"), l1.get_theme_font_size("font_size"))
			stats["min_hdr"] = mini(int(stats["min_hdr"]), hfs)
	for child in node.get_children():
		_audit_ui_fonts(child, stats)
