class_name RoomBayView
extends Node2D
## Visual cutaway node for a variable-size room bay (1x1 standard, 2x2 double-height, or 3x2 mega-chamber).
## Layers: normal-mapped CanvasTexture backdrop -> props -> PointLight2D fixtures ->
## unshaded additive emission overlay -> crisp hover/selection framing.

const COL_EMERGENCY_LIGHT := Color(0.95, 0.16, 0.14, 1.0)
const COL_HOVER_BORDER := Color(0.92, 0.68, 0.32, 0.85)
const COL_SELECTED_BORDER := Color(0.27, 0.84, 0.54, 0.95)
const COL_TAG_BG := Color(0.06, 0.08, 0.10, 0.88)

var room_id: String = ""
var room_name: String = ""
var level_num: int = 1
var wing: String = "left"
var department: String = "neutral"
var room_size: Vector2 = Vector2(1024.0, 576.0)
var current_power_state: String = WorldState.POWER_POWERED

var _backdrop_sprite: Sprite2D
var _emission_sprite: Sprite2D
var _props_root: Node2D
var _lights_root: Node2D
var _room_lights: Array[Dictionary] = [] # {node: PointLight2D, base_energy: float}
var _prop_emissions: Array[Sprite2D] = []
var _emergency_light: PointLight2D

var _is_hovered: bool = false
var _is_selected: bool = false
var _flicker_seed: float = 0.0
var _crisis_state: String = VaultAndCrises.CRISIS_NONE
var _wiretapped: bool = false
var _last_elapsed: float = 0.0


func setup(
	room_cfg: Dictionary,
	p_room_size: Vector2,
	light_tex: Texture2D,
	unshaded_add_mat: Material
) -> void:
	room_id = str(room_cfg.get("id", ""))
	room_name = str(room_cfg.get("name", room_id))
	level_num = int(room_cfg.get("level", 1))
	wing = str(room_cfg.get("wing", "left"))
	department = str(room_cfg.get("department", "neutral"))
	room_size = p_room_size
	current_power_state = str(room_cfg.get("initial_power", WorldState.POWER_POWERED))
	_flicker_seed = float(abs(room_id.hash()) % 997) * 0.17

	# 1. Normal-mapped CanvasTexture backdrop scaled cleanly to room_size
	_backdrop_sprite = Sprite2D.new()
	_backdrop_sprite.name = "Backdrop"
	var tres_path := str(room_cfg.get("backdrop_tres", ""))
	var tex_scale := Vector2.ONE
	if ResourceLoader.exists(tres_path):
		var tex: Texture2D = load(tres_path)
		_backdrop_sprite.texture = tex
		if tex != null and tex.get_width() > 0 and tex.get_height() > 0:
			tex_scale = Vector2(room_size.x / float(tex.get_width()), room_size.y / float(tex.get_height()))
			_backdrop_sprite.scale = tex_scale
	add_child(_backdrop_sprite)

	# 2. Optional props layered in front of backdrop (normalized [-0.5..+0.5] positions)
	_props_root = Node2D.new()
	_props_root.name = "Props"
	add_child(_props_root)
	for prop_def in room_cfg.get("props", []):
		_spawn_prop(prop_def, unshaded_add_mat)

	# 3. Unshaded additive emission overlay (lamps + glowing CRT screens)
	_emission_sprite = Sprite2D.new()
	_emission_sprite.name = "EmissionOverlay"
	_emission_sprite.material = unshaded_add_mat
	var em_path := str(room_cfg.get("emission_png", ""))
	if ResourceLoader.exists(em_path):
		var em_tex: Texture2D = load(em_path)
		_emission_sprite.texture = em_tex
		if em_tex != null and em_tex.get_width() > 0 and em_tex.get_height() > 0:
			_emission_sprite.scale = Vector2(room_size.x / float(em_tex.get_width()), room_size.y / float(em_tex.get_height()))
	add_child(_emission_sprite)

	# 4. Dynamic PointLight2D fixtures (normalized [-0.5..+0.5] positions relative to room_size)
	_lights_root = Node2D.new()
	_lights_root.name = "Lights"
	add_child(_lights_root)
	for light_def in room_cfg.get("lights", []):
		var pt := PointLight2D.new()
		pt.texture = light_tex
		var pos_arr: Array = light_def.get("pos", [0.0, -0.22])
		pt.position = _resolve_local_pos(pos_arr)
		pt.color = Color(str(light_def.get("color", "#E8A24A")))
		var base_e := float(light_def.get("energy", 1.25))
		pt.energy = base_e
		pt.texture_scale = float(light_def.get("scale", 2.2))
		pt.height = 75.0
		_lights_root.add_child(pt)
		_room_lights.append({"node": pt, "base_energy": base_e})

	# 5. Dedicated crimson emergency strobe light
	_emergency_light = PointLight2D.new()
	_emergency_light.name = "EmergencyStrobe"
	_emergency_light.texture = light_tex
	_emergency_light.position = Vector2(0.0, -room_size.y * 0.22)
	_emergency_light.color = COL_EMERGENCY_LIGHT
	_emergency_light.texture_scale = maxf(room_size.x / 360.0, 2.8)
	_emergency_light.height = 85.0
	_emergency_light.energy = 0.0
	_lights_root.add_child(_emergency_light)


func _resolve_local_pos(pos_arr: Array) -> Vector2:
	var rx := float(pos_arr[0])
	var ry := float(pos_arr[1])
	# Normalized fractions in [-1.0..1.0] scale cleanly with any room_size!
	if absf(rx) <= 1.0 and absf(ry) <= 1.0:
		return Vector2(rx * room_size.x, ry * room_size.y)
	return Vector2(rx, ry)


func _spawn_prop(prop_def: Dictionary, unshaded_add_mat: Material) -> void:
	var pid := str(prop_def.get("id", ""))
	if pid.is_empty():
		return
	var tres_path := "res://assets/props/%s.tres" % pid
	if not ResourceLoader.exists(tres_path):
		return

	var pos_arr: Array = prop_def.get("pos", [0.0, 0.0])
	var s := float(prop_def.get("scale", 1.0))

	var sprite := Sprite2D.new()
	sprite.name = pid
	sprite.texture = load(tres_path)
	sprite.position = _resolve_local_pos(pos_arr)
	sprite.scale = Vector2(s, s)
	_props_root.add_child(sprite)

	var em_path := "res://assets/props/%s_e.png" % pid
	if ResourceLoader.exists(em_path):
		var em_sprite := Sprite2D.new()
		em_sprite.texture = load(em_path)
		em_sprite.material = unshaded_add_mat
		sprite.add_child(em_sprite)
		_prop_emissions.append(em_sprite)


func get_world_rect() -> Rect2:
	return Rect2(global_position - room_size * 0.5, room_size)


func set_hovered(hovered: bool) -> void:
	if _is_hovered != hovered:
		_is_hovered = hovered
		queue_redraw()


func set_selected(selected: bool) -> void:
	if _is_selected != selected:
		_is_selected = selected
		queue_redraw()


func update_lighting(power_state: String, elapsed_time: float, crisis_state: String = VaultAndCrises.CRISIS_NONE, wiretapped: bool = false) -> void:
	_last_elapsed = elapsed_time
	if current_power_state != power_state or _crisis_state != crisis_state or _wiretapped != wiretapped:
		current_power_state = power_state
		_crisis_state = crisis_state
		_wiretapped = wiretapped
		queue_redraw()
	elif _crisis_state != VaultAndCrises.CRISIS_NONE or _wiretapped:
		queue_redraw()

	var lamp_mult := 1.0
	var emission_mod := Color(1.0, 1.0, 1.0, 1.0)
	var emergency_energy := 0.0

	match current_power_state:
		WorldState.POWER_POWERED:
			lamp_mult = 0.97 + 0.03 * sin(elapsed_time * 3.1 + _flicker_seed)
			emission_mod = Color(1.0, 1.0, 1.0, 0.95)
		WorldState.POWER_BROWNOUT:
			var wave := sin(elapsed_time * 13.5 + _flicker_seed) * sin(elapsed_time * 29.0 + _flicker_seed * 1.9)
			if wave > 0.42:
				lamp_mult = 0.08
				emission_mod = Color(0.55, 0.65, 0.65, 0.45)
			else:
				lamp_mult = 0.42 + 0.22 * absf(sin(elapsed_time * 5.2 + _flicker_seed))
				emission_mod = Color(0.85, 0.78, 0.68, 0.72)
		WorldState.POWER_BLACKOUT:
			lamp_mult = 0.0
			emission_mod = Color(0.38, 0.95, 0.78, 0.75)
		WorldState.POWER_EMERGENCY:
			lamp_mult = 0.16
			var pulse := 0.5 + 0.5 * sin(elapsed_time * 5.4 + _flicker_seed)
			emergency_energy = 0.35 + pulse * 1.65
			emission_mod = Color(1.0, 0.42, 0.38, 0.85)

	for entry in _room_lights:
		var pt: PointLight2D = entry["node"]
		pt.energy = float(entry["base_energy"]) * lamp_mult

	_emergency_light.energy = emergency_energy
	if _emission_sprite != null:
		_emission_sprite.modulate = emission_mod
	for pem in _prop_emissions:
		pem.modulate = emission_mod


func _draw() -> void:
	var local_rect := Rect2(-room_size * 0.5, room_size)
	var font := ThemeDB.fallback_font

	# Sprint 3 Cutaway Barricades & Raid Borders (rendered directly on live room!)
	if _crisis_state == VaultAndCrises.CRISIS_STRIKE:
		var floor_y := room_size.y * 0.5 - 52.0
		var stripe_col := Color(0.95, 0.68, 0.18, 0.92)
		draw_rect(Rect2(-room_size.x * 0.5 + 64.0, floor_y - 22.0, room_size.x - 128.0, 12.0), Color(0.10, 0.10, 0.12, 0.85), true)
		for sx in range(int(-room_size.x * 0.5 + 72.0), int(room_size.x * 0.5 - 88.0), 44):
			draw_rect(Rect2(float(sx), floor_y - 21.0, 22.0, 10.0), stripe_col, true)
		draw_rect(local_rect.grow(-4.0), Color(0.95, 0.62, 0.16, 0.65), false, 3.0)
	elif _crisis_state == VaultAndCrises.CRISIS_RIOT or _crisis_state == VaultAndCrises.CRISIS_RAID:
		var pulse := 0.5 + 0.5 * sin(_last_elapsed * 6.5)
		var floor_y := room_size.y * 0.5 - 52.0
		var bar_col := Color(0.96, 0.24, 0.22, 0.55 + pulse * 0.42)
		draw_rect(local_rect.grow(-3.0), bar_col, false, 5.0)
		# Steel cross-barricade beams across doorway approaches
		for side: float in [-1.0, 1.0]:
			var bx: float = side * (room_size.x * 0.5 - 120.0)
			draw_line(Vector2(bx - 36.0, floor_y), Vector2(bx + 36.0, floor_y - 54.0), Color(0.32, 0.26, 0.24, 0.95), 7.0)
			draw_line(Vector2(bx - 36.0, floor_y - 54.0), Vector2(bx + 36.0, floor_y), bar_col, 5.0)

	# Wiretap active telemetry chip (top-right corner)
	if _wiretapped:
		var blink := 0.45 + 0.55 * absf(sin(_last_elapsed * 4.5))
		var tap_rect := Rect2(room_size.x * 0.5 - 98.0, -room_size.y * 0.5 + 14.0, 82.0, 24.0)
		draw_rect(tap_rect, Color(0.05, 0.11, 0.14, 0.92), true)
		draw_rect(tap_rect, Color(0.28, 0.90, 0.96, blink), false, 1.5)
		draw_circle(tap_rect.position + Vector2(12.0, 12.0), 4.0, Color(0.28, 0.95, 0.98, blink))
		if font != null:
			draw_string(font, tap_rect.position + Vector2(22.0, 16.0), "WIRETAP", HORIZONTAL_ALIGNMENT_LEFT, 58.0, 11, Color(0.55, 0.95, 0.98, 1.0))

	if _is_selected:
		draw_rect(local_rect.grow(-2.0), COL_SELECTED_BORDER, false, 4.0)
	elif _is_hovered:
		draw_rect(local_rect.grow(-2.0), COL_HOVER_BORDER, false, 3.0)

	if _is_hovered or _is_selected or current_power_state != WorldState.POWER_POWERED or _crisis_state != VaultAndCrises.CRISIS_NONE:
		var tag_w := minf(460.0, room_size.x - 130.0)
		var tag_rect := Rect2(-room_size.x * 0.5 + 16.0, -room_size.y * 0.5 + 14.0, tag_w, 34.0)
		draw_rect(tag_rect, COL_TAG_BG, true)
		var state_col := _state_color(current_power_state)
		if _crisis_state == VaultAndCrises.CRISIS_STRIKE:
			state_col = Color(0.96, 0.68, 0.22, 1.0)
		elif _crisis_state == VaultAndCrises.CRISIS_RIOT or _crisis_state == VaultAndCrises.CRISIS_RAID:
			state_col = Color(0.96, 0.24, 0.22, 1.0)
		draw_rect(Rect2(tag_rect.position, Vector2(6.0, tag_rect.size.y)), state_col, true)
		draw_rect(tag_rect, state_col.darkened(0.35), false, 1.5)
		if font != null:
			var crisis_tag := ""
			if _crisis_state == VaultAndCrises.CRISIS_STRIKE:
				crisis_tag = " · STRIKE"
			elif _crisis_state == VaultAndCrises.CRISIS_RIOT:
				crisis_tag = " · RIOT!"
			elif _crisis_state == VaultAndCrises.CRISIS_RAID:
				crisis_tag = " · SECURITY RAID!"
			var text := "%s  [%s%s]" % [room_name.to_upper(), current_power_state.to_upper(), crisis_tag]
			draw_string(font, tag_rect.position + Vector2(14.0, 22.0), text, HORIZONTAL_ALIGNMENT_LEFT, tag_w - 22.0, 13, Color(0.92, 0.94, 0.95, 1.0))


func _state_color(state: String) -> Color:
	match state:
		WorldState.POWER_BROWNOUT:
			return Color(0.91, 0.64, 0.29, 1.0)
		WorldState.POWER_BLACKOUT:
			return Color(0.30, 0.78, 0.84, 1.0)
		WorldState.POWER_EMERGENCY:
			return Color(0.88, 0.24, 0.24, 1.0)
		_:
			return Color(0.27, 0.84, 0.54, 1.0)
