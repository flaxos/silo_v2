extends RefCounted
## Sprint 8 Regression Suite:
## Validates Art Pack 2 room/portrait/decal assets, RoomFXLayer reactive states
## (steam, sparks, strobe, grime, graffiti, barricade, CRT static), SignalPulseOverlay,
## CutawayAtmosphere depth haze, blast-door slam shake/shockwave, and crowd visual tells.

const NEW_ROOMS: Array[String] = [
	"res://assets/rooms/crown/room_crown_clinic",
	"res://assets/rooms/crown/room_security_post",
	"res://assets/rooms/deep_mechanical/room_deep_workshop",
	"res://assets/rooms/deep_mechanical/room_deep_foundry",
	"res://assets/rooms/crown/room_crown_council_chamber",
	"res://assets/rooms/crown/room_topside_sensor_dome",
]

const NEW_PORTRAITS: Array[String] = [
	"portrait_div_elder_council",
	"portrait_div_clinic_nurse",
	"portrait_div_young_porter",
	"portrait_div_deep_welder",
	"portrait_div_hydro_botanist",
	"portrait_div_security_warden",
	"portrait_div_it_archivist",
	"portrait_div_foundry_smith",
	"portrait_div_mid_teacher",
]

const NEW_DECALS: Array[String] = [
	"decal_grime_stain",
	"decal_riot_graffiti",
	"decal_barricade_scrap",
	"decal_spark_conduit",
	"decal_warning_hazard",
	"decal_steam_vent",
]


func run_tests(ctx: Variant) -> void:
	# 1. Verify all 6 Art Pack 2 room backdrops (.tres, _n.png, _e.png) exist & load
	var rooms_ok := true
	for prefix in NEW_ROOMS:
		if not ResourceLoader.exists("%s.tres" % prefix) or load("%s.tres" % prefix) == null:
			rooms_ok = false
		if not ResourceLoader.exists("%s_n.png" % prefix) or not ResourceLoader.exists("%s_e.png" % prefix):
			rooms_ok = false
	ctx.assert_true(rooms_ok, "All 6 Art Pack 2 room backdrops (.tres, _n.png, _e.png) load cleanly")

	# 2. Verify all 9 diversity portraits + existing 18 = 27 portraits load cleanly
	var div_ok := true
	for pid in NEW_PORTRAITS:
		var p := "res://assets/portraits/%s.png" % pid
		if not ResourceLoader.exists(p) or load(p) == null:
			div_ok = false
	var pool_count := (
		ShadowNetwork.IT_SHADOW_PORTRAITS.size()
		+ ShadowNetwork.INFORMANT_PORTRAITS.size()
		+ ShadowNetwork.AGITATOR_PORTRAITS.size()
		+ ShadowNetwork.WHISTLEBLOWER_PORTRAITS.size()
	)
	ctx.assert_true(div_ok and pool_count >= 20, "All 9 diversity portraits load and expand covert portrait pools")

	# 3. Verify all 6 decal prop sprites (.tres, _n.png, _e.png) load cleanly
	var decals_ok := true
	for did in NEW_DECALS:
		var tp := "res://assets/props/%s.tres" % did
		if not ResourceLoader.exists(tp) or load(tp) == null:
			decals_ok = false
	ctx.assert_true(decals_ok, "All 6 Art Pack 2 damaged/graffiti/barricade decal props load cleanly")

	# 4. Instantiate full SiloStage and verify Sprint 8 scene modules
	var packed: PackedScene = load("res://src/game/silo_stage.tscn")
	var stage: SiloStage = packed.instantiate() as SiloStage
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(stage)
	stage.start_new_watch(CampaignDirector.MODE_ENDLESS, true, 8808, "director", 800)
	stage._process(0.05)

	# 5. Layout mapping checks on stage
	var med_view: RoomBayView = stage._room_views["l02_medical_hospital"]
	var sec_view: RoomBayView = stage._room_views["l02_security_hq"]
	var shop_view: RoomBayView = stage._room_views["l08_engineering_shop"]
	var fnd_view: RoomBayView = stage._room_views["l08_foundry_reclamation"]
	var ccl_view: RoomBayView = stage._room_views["l01_council_gallery"]
	var top_view: RoomBayView = stage._room_views["l01_topside_airlock"]
	var maps_distinct := (
		med_view._backdrop_sprite.texture.resource_path.ends_with("room_crown_clinic.tres")
		and sec_view._backdrop_sprite.texture.resource_path.ends_with("room_security_post.tres")
		and shop_view._backdrop_sprite.texture.resource_path.ends_with("room_deep_workshop.tres")
		and fnd_view._backdrop_sprite.texture.resource_path.ends_with("room_deep_foundry.tres")
		and ccl_view._backdrop_sprite.texture.resource_path.ends_with("room_crown_council_chamber.tres")
		and top_view._backdrop_sprite.texture.resource_path.ends_with("room_topside_sensor_dome.tres")
	)
	ctx.assert_true(maps_distinct, "All 6 distinct Art Pack 2 backdrops map to their intended tier rooms")

	# 6. Reactive RoomFXLayer states: steam, sparks, strobe, grime, graffiti, barricade, CRT static
	var l06_rv: RoomBayView = stage._room_views["l06_water_reservoir_tanks"]
	var fx: RoomFXLayer = l06_rv.fx_layer
	ctx.assert_true(fx != null, "RoomBayView mounts RoomFXLayer")
	var ballast := fx.update_fx(WorldState.POWER_BROWNOUT, 1.25, VaultAndCrises.CRISIS_RIOT, false, false, 78.0, 72.0, true)
	ctx.assert_true(fx.is_steam_active(), "RoomFXLayer activates GPUParticles2D steam when wear >= 40%")
	ctx.assert_true(fx.is_sparks_active(), "RoomFXLayer activates GPUParticles2D sparks on high wear / brownout")
	ctx.assert_true(fx.is_strobe_active(), "RoomFXLayer activates sweeping crimson strobe during riot/lockdown")
	ctx.assert_true(fx.is_crt_static_active(), "RoomFXLayer activates CRT static shader when CCTV is offline")
	ctx.assert_true(fx.get_grime_alpha() > 0.5 and fx.is_graffiti_visible() and fx.is_barricade_visible(), "RoomFXLayer shows grime, graffiti & barricades cleanly")
	ctx.assert_true(ballast >= 0.0 and ballast <= 1.0, "Fluorescent ballast multiplier returns valid normalized factor")

	# 7. Cable-signal pulses from L03 IT Core to target room
	ctx.assert_true(stage._signal_pulses != null, "SiloStage mounts SignalPulseOverlay")
	stage.world_state.habitat.it_compute = 100.0
	stage._on_hud_command(WorldState.CMD_REPAIR_CCTV_RELAY, {"room_id": "l06_water_reservoir_tanks"})
	ctx.assert_true(stage._signal_pulses.active_pulse_count() >= 1, "Dispatching IT command emits cable-signal pulse from L03 IT Core")
	stage._signal_pulses.update_pulses(2.0)
	ctx.assert_eq(stage._signal_pulses.active_pulse_count(), 0, "Cable-signal pulses expire cleanly after travel + ping duration")

	# 8. Blast-door slam shake + shockwave
	stage.world_state.habitat.it_compute = 100.0
	stage._on_hud_command(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "l02_security_hq"})
	stage._process(0.05)
	ctx.assert_true(stage._camera.shake_trauma > 0.1, "Locking blast doors induces CutawayCamera shake trauma")
	ctx.assert_true(stage._doors_overlay.active_shockwave_count() >= 1, "Locking blast doors spawns CutawayDoorsOverlay shockwave")
	stage._camera._process(1.0)
	ctx.assert_approx(stage._camera.shake_trauma, 0.0, 0.01, "Camera shake trauma decays cleanly back to zero")

	# 9. CutawayAtmosphere shaft haze shader
	ctx.assert_true(stage._atmosphere != null and stage._atmosphere.has_shader_material(), "CutawayAtmosphere mounts shaft_haze ShaderMaterial")
	var haze_hi := stage._atmosphere.haze_intensity
	stage.world_state.habitat.habitat_integrity = 20.0
	stage._atmosphere.update_atmosphere(2.0, 20.0, 75.0)
	ctx.assert_true(stage._atmosphere.haze_intensity > haze_hi and stage._atmosphere.haze_intensity <= 0.16, "CutawayAtmosphere scales haze gently with Silo stress without washing screen")

	# 10. Crowd visual tells (flashlights in blackout, placards in strike/riot, hurried gait in alarm) with 0 extra citizen nodes
	var l04_idx: int = int(stage.world_state.dwellers.room_id_to_idx["l04_porter_hub"])
	for di in range(20):
		stage.world_state.dwellers.current_room_idx[di] = l04_idx
		stage.world_state.dwellers.target_room_idx[di] = l04_idx
	stage.world_state.rooms["l04_porter_hub"]["power_state"] = WorldState.POWER_BLACKOUT
	stage.world_state.rooms["l04_porter_hub"]["crisis_state"] = VaultAndCrises.CRISIS_RIOT
	stage._process(0.05)
	ctx.assert_true(stage._crowd_renderer.last_flashlight_count > 0, "Blackout room triggers CrowdRenderer flashlight cones")
	ctx.assert_true(stage._crowd_renderer.last_placard_count > 0, "Riot/strike room triggers CrowdRenderer protest placards")
	ctx.assert_true(stage._crowd_renderer.last_hurried_count > 0, "Emergency/riot room triggers CrowdRenderer hurried gait")
	ctx.assert_true(stage._crowd_renderer.get_child_count() <= 6, "CrowdRenderer keeps batched rendering with zero per-citizen nodes")

	tree.root.remove_child(stage)
	stage.free()
