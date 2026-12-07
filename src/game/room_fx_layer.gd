class_name RoomFXLayer
extends Node2D
## Sprint 8 Reactive Environmental State layer per room bay:
## - Conditional decals (grime, riot graffiti, barricade, warning hazard, spark conduit, steam vent)
## - Stuttering overhead fluorescent tubes on brownout / darkened on blackout
## - GPUParticles2D steam puffs (wear >= 40%) & electrical sparks (wear >= 65% or brownout/emergency)
## - Sweeping crimson emergency strobe cone on lockdown / riot / emergency power
## - Unshaded CRT blind-spot scanline/static shader overlay when CCTV is offline

const CRT_SHADER_PATH := "res://src/game/shaders/crt_static.gdshader"
const DECAL_SPECS: Array[Dictionary] = [
	{"id": "decal_grime_stain", "pos": [-0.30, 0.34], "scale": 0.92},
	{"id": "decal_riot_graffiti", "pos": [0.06, 0.06], "scale": 0.88},
	{"id": "decal_barricade_scrap", "pos": [-0.38, 0.36], "scale": 0.86},
	{"id": "decal_warning_hazard", "pos": [0.36, 0.37], "scale": 0.72},
	{"id": "decal_spark_conduit", "pos": [-0.28, -0.18], "scale": 0.72},
	{"id": "decal_steam_vent", "pos": [0.24, 0.28], "scale": 0.78},
]

var _room_size: Vector2 = Vector2(1024.0, 576.0)
var _level_num: int = 1
var _flicker_seed: float = 0.0

var _decals: Dictionary = {} # decal_id -> Sprite2D
var _crt_rect: ColorRect
var _crt_mat: ShaderMaterial
var _fx_canvas: Node2D
var _steam_particles: GPUParticles2D
var _spark_particles: GPUParticles2D

var _power_state: String = WorldState.POWER_POWERED
var _crisis_state: String = VaultAndCrises.CRISIS_NONE
var _cctv_online: bool = true
var _informant_eyes: bool = false
var _door_locked: bool = false
var _machine_wear: float = 0.0
var _avg_grievance: float = 0.0
var _elapsed: float = 0.0
var _tube_intensity: float = 1.0
var _strobe_active: bool = false
var _grime_alpha: float = 0.0
var _graffiti_vis: bool = false
var _barricade_vis: bool = false
var _last_canvas_power: String = ""
var _last_canvas_strobe: bool = false


func setup(
	p_room_size: Vector2,
	p_level_num: int,
	p_flicker_seed: float,
	unshaded_add_mat: Material
) -> void:
	_room_size = p_room_size
	_level_num = p_level_num
	_flicker_seed = p_flicker_seed

	# 1. Conditional prop decals rendered inside room lighting
	for spec in DECAL_SPECS:
		var did := str(spec["id"])
		var tres_path := "res://assets/props/%s.tres" % did
		if not ResourceLoader.exists(tres_path):
			continue
		var spr := Sprite2D.new()
		spr.name = did
		spr.texture = load(tres_path)
		var pos_arr: Array = spec["pos"]
		spr.position = Vector2(float(pos_arr[0]) * _room_size.x, float(pos_arr[1]) * _room_size.y)
		var s := float(spec["scale"]) * clampf(_room_size.y / 576.0, 0.9, 1.35)
		spr.scale = Vector2(s, s)
		spr.visible = false
		spr.modulate = Color(1.0, 1.0, 1.0, 0.0)
		add_child(spr)
		_decals[did] = spr

	# 2. Procedural GPUParticles2D emitters (worn pump steam + electrical sparks)
	_steam_particles = _build_steam_emitter()
	_steam_particles.position = Vector2(_room_size.x * 0.18, _room_size.y * 0.24)
	add_child(_steam_particles)

	_spark_particles = _build_spark_emitter(unshaded_add_mat)
	_spark_particles.position = Vector2(-_room_size.x * 0.24, -_room_size.y * 0.12)
	add_child(_spark_particles)

	# 3. Unshaded CRT static/scanline Shader overlay for blind spots
	_crt_rect = ColorRect.new()
	_crt_rect.name = "CRTStaticOverlay"
	_crt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crt_rect.position = -_room_size * 0.5
	_crt_rect.size = _room_size
	_crt_rect.color = Color(0.95, 0.22, 0.20, 0.0)
	_crt_rect.visible = false
	if ResourceLoader.exists(CRT_SHADER_PATH):
		var sh: Shader = load(CRT_SHADER_PATH)
		if sh != null:
			_crt_mat = ShaderMaterial.new()
			_crt_mat.shader = sh
			_crt_mat.set_shader_parameter("u_time", 0.0)
			_crt_mat.set_shader_parameter("u_intensity", 0.18)
			_crt_mat.set_shader_parameter("u_tint", Color(1.0, 0.24, 0.22, 1.0))
			_crt_rect.material = _crt_mat
	add_child(_crt_rect)

	# 4. Unshaded canvas for fluorescent tubes and sweeping emergency strobe cones
	_fx_canvas = Node2D.new()
	_fx_canvas.name = "FXCanvas"
	_fx_canvas.z_index = 1
	var canvas_mat := CanvasItemMaterial.new()
	canvas_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_fx_canvas.material = canvas_mat
	_fx_canvas.draw.connect(_draw_fx)
	add_child(_fx_canvas)


func update_fx(
	power_state: String,
	elapsed: float,
	crisis_state: String,
	cctv_online: bool,
	informant_eyes: bool,
	machine_wear: float,
	avg_grievance: float,
	door_locked: bool
) -> float:
	_power_state = power_state
	_elapsed = elapsed
	_crisis_state = crisis_state
	_cctv_online = cctv_online
	_informant_eyes = informant_eyes
	_machine_wear = machine_wear
	_avg_grievance = avg_grievance
	_door_locked = door_locked

	# Fluorescent ceiling tube ballast response
	if _power_state == WorldState.POWER_BLACKOUT:
		_tube_intensity = 0.0
	elif _power_state == WorldState.POWER_BROWNOUT:
		var n1 := sin(elapsed * 19.0 + _flicker_seed)
		var n2 := sin(elapsed * 41.0 + _flicker_seed * 2.3)
		_tube_intensity = 0.06 if (n1 * n2 > 0.28) else (0.38 + 0.34 * absf(sin(elapsed * 6.4 + _flicker_seed)))
	elif _power_state == WorldState.POWER_EMERGENCY:
		_tube_intensity = 0.14
	else:
		_tube_intensity = 0.94 + 0.06 * sin(elapsed * 2.7 + _flicker_seed)

	# Grime & Deep-deck neglect accumulation
	var wear_grime := clampf((machine_wear - 30.0) / 70.0, 0.0, 0.85)
	var deep_neglect := 0.0
	if _level_num >= 7 and avg_grievance >= 40.0:
		deep_neglect = clampf((avg_grievance - 35.0) / 65.0, 0.0, 0.65)
	_grime_alpha = clampf(maxf(wear_grime, deep_neglect), 0.0, 0.72)
	_set_decal("decal_grime_stain", _grime_alpha > 0.05, _grime_alpha, Color(0.68, 0.66, 0.64, 1.0))

	# Riot graffiti & protest tell
	_graffiti_vis = avg_grievance >= 58.0 or crisis_state == VaultAndCrises.CRISIS_STRIKE or crisis_state == VaultAndCrises.CRISIS_RIOT or crisis_state == VaultAndCrises.CRISIS_RAID
	var graf_alpha := 0.62 if crisis_state != VaultAndCrises.CRISIS_NONE else clampf((avg_grievance - 52.0) / 36.0, 0.0, 0.56)
	_set_decal("decal_riot_graffiti", _graffiti_vis, graf_alpha, Color(0.72, 0.68, 0.66, 1.0))

	# Barricades & warning hazard stanchion
	_barricade_vis = door_locked or crisis_state == VaultAndCrises.CRISIS_RIOT or crisis_state == VaultAndCrises.CRISIS_RAID
	var haz_vis := _barricade_vis or crisis_state == VaultAndCrises.CRISIS_STRIKE or machine_wear >= 68.0
	_set_decal("decal_barricade_scrap", _barricade_vis, 0.94)
	_set_decal("decal_warning_hazard", haz_vis, 0.90)

	# Reactive Steam & Electrical Sparks
	var steam_on := machine_wear >= 40.0 and _power_state != WorldState.POWER_BLACKOUT
	var spark_on := machine_wear >= 65.0 or _power_state == WorldState.POWER_BROWNOUT or _power_state == WorldState.POWER_EMERGENCY
	_set_decal("decal_steam_vent", steam_on, clampf((machine_wear - 35.0) / 55.0, 0.35, 0.90))
	_set_decal("decal_spark_conduit", spark_on, 0.92)
	if _steam_particles != null:
		_steam_particles.emitting = steam_on
		_steam_particles.amount_ratio = clampf((machine_wear - 30.0) / 70.0, 0.25, 1.0)
	if _spark_particles != null:
		_spark_particles.emitting = spark_on

	# Emergency crimson strobe sweep on lock / riot / raid / emergency power
	_strobe_active = door_locked or _power_state == WorldState.POWER_EMERGENCY or crisis_state == VaultAndCrises.CRISIS_RIOT or crisis_state == VaultAndCrises.CRISIS_RAID

	# CRT static shader when room is a CCTV blind spot
	if _crt_rect != null:
		_crt_rect.visible = not cctv_online
		if _crt_mat != null and _crt_rect.visible:
			_crt_mat.set_shader_parameter("u_time", elapsed)
			_crt_mat.set_shader_parameter("u_intensity", 0.14 if informant_eyes else 0.24)
			_crt_mat.set_shader_parameter("u_tint", SiloUITheme.COL_INTEL if informant_eyes else SiloUITheme.COL_CUTAWAY_CRIT)

	if _fx_canvas != null:
		var needs_redraw := (
			_power_state == WorldState.POWER_BROWNOUT
			or _strobe_active
			or _power_state != _last_canvas_power
			or _strobe_active != _last_canvas_strobe
		)
		if needs_redraw:
			_last_canvas_power = _power_state
			_last_canvas_strobe = _strobe_active
			_fx_canvas.queue_redraw()

	return _tube_intensity


func is_steam_active() -> bool:
	return _steam_particles != null and _steam_particles.emitting


func is_sparks_active() -> bool:
	return _spark_particles != null and _spark_particles.emitting


func is_strobe_active() -> bool:
	return _strobe_active


func is_crt_static_active() -> bool:
	return _crt_rect != null and _crt_rect.visible


func get_grime_alpha() -> float:
	return _grime_alpha


func is_graffiti_visible() -> bool:
	return _graffiti_vis


func is_barricade_visible() -> bool:
	return _barricade_vis


func _set_decal(did: String, vis: bool, alpha: float, tint: Color = Color(1.0, 1.0, 1.0, 1.0)) -> void:
	if not _decals.has(did):
		return
	var spr: Sprite2D = _decals[did]
	spr.visible = vis
	spr.modulate = Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0))


func _draw_fx() -> void:
	if _fx_canvas == null:
		return
	# 1. Overhead fluorescent tube fixtures (dim warm/cool strips stuttering on brownout)
	var tube_y := -_room_size.y * 0.42
	var tube_col := Color(0.92, 0.95, 0.90, clampf(_tube_intensity * 0.72, 0.0, 0.75))
	if _power_state == WorldState.POWER_BROWNOUT:
		tube_col = Color(0.96, 0.74, 0.36, clampf(_tube_intensity * 0.85, 0.0, 0.85))
	var offsets := [-0.26, 0.0, 0.26] if _room_size.x > 1600.0 else [-0.24, 0.24]
	for frac in offsets:
		var tx := _room_size.x * float(frac)
		var bar := Rect2(tx - 44.0, tube_y - 3.0, 88.0, 6.0)
		_fx_canvas.draw_rect(bar, Color(0.14, 0.16, 0.18, 0.90), true)
		if _tube_intensity > 0.04:
			_fx_canvas.draw_rect(Rect2(tx - 40.0, tube_y - 2.0, 80.0, 4.0), tube_col, true)

	# 2. Sweeping red emergency strobe cones
	if _strobe_active:
		var pulse := 0.45 + 0.55 * absf(sin(_elapsed * 5.2 + _flicker_seed))
		var sweep := sin(_elapsed * 4.2 + _flicker_seed)
		var origin := Vector2(-_room_size.x * 0.40, -_room_size.y * 0.35)
		var fan_center := origin + Vector2(sweep * 180.0 + 160.0, _room_size.y * 0.72)
		var cone := PackedVector2Array([
			origin,
			fan_center + Vector2(-95.0, 0.0),
			fan_center + Vector2(95.0, 0.0),
		])
		_fx_canvas.draw_colored_polygon(cone, Color(0.96, 0.16, 0.14, 0.10 + pulse * 0.16))
		_fx_canvas.draw_circle(origin, 7.0, Color(1.0, 0.26, 0.22, 0.55 + pulse * 0.45))


func _build_steam_emitter() -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.name = "SteamParticles"
	p.amount = 14
	p.lifetime = 2.0
	p.emitting = false
	p.texture = _make_soft_puff_texture()
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(48.0, 12.0, 0.0)
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = 22.0
	mat.gravity = Vector3(0.0, -18.0, 0.0)
	mat.initial_velocity_min = 24.0
	mat.initial_velocity_max = 52.0
	mat.scale_min = 1.2
	mat.scale_max = 2.8
	mat.color = Color(0.84, 0.88, 0.92, 0.38)
	p.process_material = mat
	return p


func _build_spark_emitter(unshaded_add_mat: Material) -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.name = "SparkParticles"
	p.amount = 12
	p.lifetime = 0.55
	p.emitting = false
	p.texture = _make_spark_texture()
	p.material = unshaded_add_mat
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	mat.direction = Vector3(0.4, 0.6, 0.0)
	mat.spread = 110.0
	mat.gravity = Vector3(0.0, 280.0, 0.0)
	mat.initial_velocity_min = 65.0
	mat.initial_velocity_max = 155.0
	mat.scale_min = 0.8
	mat.scale_max = 1.6
	mat.color = Color(1.0, 0.84, 0.42, 0.95)
	p.process_material = mat
	return p


func _make_soft_puff_texture() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(16):
			var d := Vector2(float(x) - 7.5, float(y) - 7.5).length() / 7.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a * 0.72))
	return ImageTexture.create_from_image(img)


func _make_spark_texture() -> ImageTexture:
	var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
	for y in range(6):
		for x in range(6):
			var d := Vector2(float(x) - 2.5, float(y) - 2.5).length() / 2.6
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.92, 0.55, a))
	return ImageTexture.create_from_image(img)
