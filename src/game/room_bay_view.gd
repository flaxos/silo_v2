class_name RoomBayView
extends Node2D
## Visual cutaway node for a variable-size room bay (1x1 standard, 2x2 double-height, or 3x2 mega-chamber).
## Layers: normal-mapped CanvasTexture backdrop -> props -> PointLight2D fixtures ->
## unshaded additive emission overlay -> crisp hover/selection framing.

const COL_EMERGENCY_LIGHT := Color(0.95, 0.16, 0.14, 1.0)
const COL_HOVER_BORDER := Color(0.92, 0.68, 0.32, 0.85)
const COL_SELECTED_BORDER := Color(0.27, 0.84, 0.54, 0.95)
const COL_TAG_BG := Color(0.06, 0.08, 0.10, 0.88)

const LENS_NORMAL := 0
const LENS_POWER := 1
const LENS_WATER := 2
const LENS_UNREST := 3
const LENS_CCTV := 4
const LENS_INTEL := 5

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
var _equipment_root: Node2D
var equipment_views: Dictionary = {} # instance_id -> EquipmentNodeView
var fx_layer: RoomFXLayer
var _lights_root: Node2D
var _room_lights: Array[Dictionary] = [] # {node: PointLight2D, base_energy: float}
var _prop_emissions: Array[Sprite2D] = []
var _emergency_light: PointLight2D
var _overlay_node: Node2D

var _is_hovered: bool = false
var _is_selected: bool = false
var _flicker_seed: float = 0.0
var _crisis_state: String = VaultAndCrises.CRISIS_NONE
var _wiretapped: bool = false
var _cctv_online: bool = true
var _informant_eyes: bool = false
var _last_elapsed: float = 0.0
var _lens_id: int = 0
var _lens_fill: Color = Color(0.0, 0.0, 0.0, 0.0)
var _lens_border: Color = Color(0.0, 0.0, 0.0, 0.0)
var _lens_tag: String = ""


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

	# 2b. Simulation-owned interactive equipment sprites (V3-1+)
	_equipment_root = Node2D.new()
	_equipment_root.name = "Equipment"
	_equipment_root.z_index = 1
	add_child(_equipment_root)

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

	# 3b. Sprint 8 Reactive Environmental State & Blind-Spot CRT Shader Layer
	fx_layer = RoomFXLayer.new()
	fx_layer.name = "FXLayer"
	fx_layer.z_index = 1
	add_child(fx_layer)
	fx_layer.setup(room_size, level_num, _flicker_seed, unshaded_add_mat)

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

	# 6. Unshaded overlay layer so diegetic status borders/pills stay crisp during night/blackout shifts
	_overlay_node = Node2D.new()
	_overlay_node.name = "DiegeticOverlay"
	_overlay_node.z_index = 2
	var overlay_mat := CanvasItemMaterial.new()
	overlay_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_overlay_node.material = overlay_mat
	_overlay_node.draw.connect(_draw_overlays)
	add_child(_overlay_node)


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


func mount_equipment(
	eq_cfg: Dictionary,
	eq_def: Dictionary,
	unshaded_add_mat: Material,
	floor_inset: float = 48.0
) -> EquipmentNodeView:
	if _equipment_root == null:
		return null
	var ev := EquipmentNodeView.new()
	ev.name = str(eq_cfg.get("instance_id", "eq"))
	_equipment_root.add_child(ev)
	ev.setup(eq_cfg, eq_def, room_size, unshaded_add_mat, floor_inset)
	equipment_views[ev.instance_id] = ev
	return ev


func clear_equipment() -> void:
	for ev in equipment_views.values():
		if is_instance_valid(ev):
			(ev as Node).queue_free()
	equipment_views.clear()


func _redraw_overlays() -> void:
	if _overlay_node != null:
		_overlay_node.queue_redraw()


func set_lens_state(lens_id: int, fill_col: Color, border_col: Color, tag: String) -> void:
	if _lens_id == lens_id and _lens_tag == tag and _lens_border.is_equal_approx(border_col):
		return
	_lens_id = lens_id
	_lens_fill = fill_col
	_lens_border = border_col
	_lens_tag = tag
	if _overlay_node != null:
		_overlay_node.queue_redraw()
	else:
		queue_redraw()


func set_hovered(hovered: bool) -> void:
	if _is_hovered != hovered:
		_is_hovered = hovered
		_redraw_overlays()


func set_selected(selected: bool) -> void:
	if _is_selected != selected:
		_is_selected = selected
		_redraw_overlays()


func update_lighting(
	power_state: String,
	elapsed_time: float,
	crisis_state: String = VaultAndCrises.CRISIS_NONE,
	wiretapped: bool = false,
	cctv_online: bool = true,
	informant_eyes: bool = false,
	machine_wear: float = 0.0,
	avg_grievance: float = 0.0,
	door_locked: bool = false
) -> void:
	_last_elapsed = elapsed_time
	if (
		current_power_state != power_state
		or _crisis_state != crisis_state
		or _wiretapped != wiretapped
		or _cctv_online != cctv_online
		or _informant_eyes != informant_eyes
	):
		current_power_state = power_state
		_crisis_state = crisis_state
		_wiretapped = wiretapped
		_cctv_online = cctv_online
		_informant_eyes = informant_eyes
		_redraw_overlays()
	elif _crisis_state != VaultAndCrises.CRISIS_NONE or _wiretapped or not _cctv_online:
		_redraw_overlays()

	var ballast_mult := 1.0
	if fx_layer != null:
		ballast_mult = fx_layer.update_fx(power_state, elapsed_time, crisis_state, cctv_online, informant_eyes, machine_wear, avg_grievance, door_locked)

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
				lamp_mult = 0.08 * clampf(ballast_mult, 0.2, 1.0)
				emission_mod = Color(0.55, 0.65, 0.65, 0.45)
			else:
				lamp_mult = (0.42 + 0.22 * absf(sin(elapsed_time * 5.2 + _flicker_seed))) * clampf(ballast_mult + 0.25, 0.35, 1.0)
				emission_mod = Color(0.85, 0.78, 0.68, 0.72)
		WorldState.POWER_BLACKOUT:
			lamp_mult = 0.0
			emission_mod = Color(0.38, 0.95, 0.78, 0.75)
		WorldState.POWER_EMERGENCY:
			lamp_mult = 0.16
			emission_mod = Color(1.0, 0.42, 0.38, 0.85)

	if current_power_state == WorldState.POWER_EMERGENCY or door_locked or crisis_state == VaultAndCrises.CRISIS_RIOT or crisis_state == VaultAndCrises.CRISIS_RAID:
		var pulse := 0.5 + 0.5 * sin(elapsed_time * 5.4 + _flicker_seed)
		emergency_energy = 0.35 + pulse * 1.65

	for entry in _room_lights:
		var pt: PointLight2D = entry["node"]
		pt.energy = float(entry["base_energy"]) * lamp_mult

	_emergency_light.energy = emergency_energy
	if _emission_sprite != null:
		_emission_sprite.modulate = emission_mod
	for pem in _prop_emissions:
		pem.modulate = emission_mod


func _draw() -> void:
	if _overlay_node == null:
		_draw_overlays_on(self)


func _draw_overlays() -> void:
	_draw_overlays_on(_overlay_node)


func _draw_overlays_on(canvas: CanvasItem) -> void:
	var local_rect := Rect2(-room_size * 0.5, room_size)
	var ui_s := clampf(room_size.y / 576.0, 1.0, 1.85)
	var font := SiloUITheme.sans_bold()
	var pad := 16.0 * ui_s
	var gap := 12.0 * ui_s

	# Sprint 3 Cutaway Barricades & Raid Borders (rendered directly on live room!)
	if _crisis_state == VaultAndCrises.CRISIS_STRIKE:
		var floor_y := room_size.y * 0.5 - 52.0
		var stripe_col := Color(0.95, 0.68, 0.18, 0.92)
		canvas.draw_rect(Rect2(-room_size.x * 0.5 + 64.0, floor_y - 22.0, room_size.x - 128.0, 12.0), Color(0.10, 0.10, 0.12, 0.85), true)
		for sx in range(int(-room_size.x * 0.5 + 72.0), int(room_size.x * 0.5 - 88.0), 44):
			canvas.draw_rect(Rect2(float(sx), floor_y - 21.0, 22.0, 10.0), stripe_col, true)
		canvas.draw_rect(local_rect.grow(-4.0 * ui_s), Color(0.95, 0.62, 0.16, 0.65), false, 3.0 * ui_s)
	elif _crisis_state == VaultAndCrises.CRISIS_RIOT or _crisis_state == VaultAndCrises.CRISIS_RAID:
		var pulse := 0.5 + 0.5 * sin(_last_elapsed * 6.5)
		var floor_y := room_size.y * 0.5 - 52.0
		var bar_col := Color(0.96, 0.24, 0.22, 0.55 + pulse * 0.42)
		canvas.draw_rect(local_rect.grow(-3.0 * ui_s), bar_col, false, 5.0 * ui_s)
		# Steel cross-barricade beams across doorway approaches
		for side: float in [-1.0, 1.0]:
			var bx: float = side * (room_size.x * 0.5 - 120.0)
			canvas.draw_line(Vector2(bx - 36.0, floor_y), Vector2(bx + 36.0, floor_y - 54.0), Color(0.32, 0.26, 0.24, 0.95), 7.0)
			canvas.draw_line(Vector2(bx - 36.0, floor_y - 54.0), Vector2(bx + 36.0, floor_y), bar_col, 5.0)

	# Wiretap & Blind-Spot Mediated Surveillance telemetry chips (top-right corner, keeping room readable!)
	var chip_y := -room_size.y * 0.5 + pad
	var right_reserved := 0.0
	if not _cctv_online:
		var pulse_c := 0.45 + 0.55 * absf(sin(_last_elapsed * 2.8))
		var frame_col := Color(SiloUITheme.COL_INTEL, 0.72) if _informant_eyes else Color(SiloUITheme.COL_CUTAWAY_CRIT, 0.60 + 0.35 * pulse_c)
		var bracket_col := Color(SiloUITheme.COL_INTEL, 0.90) if _informant_eyes else Color(SiloUITheme.COL_CUTAWAY_CRIT, 0.82 + 0.18 * pulse_c)
		var scan_col := Color(SiloUITheme.COL_INTEL, 0.045) if _informant_eyes else Color(SiloUITheme.COL_CUTAWAY_CRIT, 0.055)
		var scan_step := maxi(roundi(32.0 * ui_s), 24)
		for sy in range(int(-room_size.y * 0.5 + 24.0 * ui_s), int(room_size.y * 0.5 - 20.0 * ui_s), scan_step):
			canvas.draw_line(Vector2(-room_size.x * 0.5 + 16.0 * ui_s, float(sy)), Vector2(room_size.x * 0.5 - 16.0 * ui_s, float(sy)), scan_col, 1.0 * ui_s)

		var bs_frame := local_rect.grow(-8.0 * ui_s)
		canvas.draw_rect(bs_frame, frame_col, false, (2.5 if _informant_eyes else 3.0) * ui_s)
		_draw_corner_brackets(canvas, bs_frame, (30.0 if _informant_eyes else 36.0) * ui_s, (3.0 if _informant_eyes else 3.5) * ui_s, bracket_col)

		var label_txt := "HUMAN EYES · INF" if _informant_eyes else "CCTV OFFLINE · SENSOR"
		var badge_fs := maxi(roundi(13.0 * ui_s), 12)
		var min_chip_w := (184.0 if _informant_eyes else 210.0) * ui_s
		var measured_w := font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_fs).x if font != null else 150.0 * ui_s
		var chip_w := maxf(measured_w + 36.0 * ui_s, min_chip_w)
		var chip_h := 28.0 * ui_s
		right_reserved = maxf(right_reserved, chip_w + gap)

		var bs_rect := Rect2(room_size.x * 0.5 - chip_w - pad, chip_y, chip_w, chip_h)
		var pill_bg := Color(0.03, 0.11, 0.14, 0.94) if _informant_eyes else Color(SiloUITheme.COL_CUTAWAY_CRIT_BG, 0.95)
		var pill_border := SiloUITheme.COL_INTEL if _informant_eyes else Color(SiloUITheme.COL_CUTAWAY_CRIT, 0.85 + 0.15 * pulse_c)
		var dot_col := SiloUITheme.COL_INTEL if _informant_eyes else Color(SiloUITheme.COL_CUTAWAY_CRIT_TEXT, 0.65 + 0.35 * pulse_c)
		var txt_col := SiloUITheme.COL_INTEL.lightened(0.22) if _informant_eyes else SiloUITheme.COL_CUTAWAY_CRIT_TEXT
		canvas.draw_rect(bs_rect, pill_bg, true)
		canvas.draw_rect(bs_rect, pill_border, false, 2.0 * ui_s)
		canvas.draw_circle(bs_rect.position + Vector2(14.0 * ui_s, chip_h * 0.5), 4.5 * ui_s, dot_col)
		if font != null:
			var bs_y := bs_rect.position.y + (bs_rect.size.y + font.get_ascent(badge_fs) - font.get_descent(badge_fs)) * 0.5
			canvas.draw_string(font, Vector2(bs_rect.position.x + 25.0 * ui_s, bs_y), label_txt, HORIZONTAL_ALIGNMENT_LEFT, chip_w - 30.0 * ui_s, badge_fs, txt_col)
		chip_y += chip_h + 6.0 * ui_s

	if _wiretapped:
		var blink := 0.45 + 0.55 * absf(sin(_last_elapsed * 4.5))
		var tap_fs := maxi(roundi(12.0 * ui_s), 12)
		var tap_txt := "WIRETAP"
		var tap_measured := font.get_string_size(tap_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tap_fs).x if font != null else 64.0 * ui_s
		var tap_w := maxf(tap_measured + 34.0 * ui_s, 102.0 * ui_s)
		var tap_h := 26.0 * ui_s
		right_reserved = maxf(right_reserved, tap_w + gap)
		var tap_rect := Rect2(room_size.x * 0.5 - tap_w - pad, chip_y, tap_w, tap_h)
		canvas.draw_rect(tap_rect, Color(0.05, 0.11, 0.14, 0.92), true)
		canvas.draw_rect(tap_rect, Color(0.28, 0.90, 0.96, blink), false, 1.5 * ui_s)
		canvas.draw_circle(tap_rect.position + Vector2(13.0 * ui_s, tap_h * 0.5), 4.0 * ui_s, Color(0.28, 0.95, 0.98, blink))
		if font != null:
			var tap_y := tap_rect.position.y + (tap_rect.size.y + font.get_ascent(tap_fs) - font.get_descent(tap_fs)) * 0.5
			canvas.draw_string(font, Vector2(tap_rect.position.x + 23.0 * ui_s, tap_y), tap_txt, HORIZONTAL_ALIGNMENT_LEFT, tap_w - 28.0 * ui_s, tap_fs, Color(0.55, 0.95, 0.98, 1.0))

	if _is_selected:
		canvas.draw_rect(local_rect.grow(-2.0 * ui_s), COL_SELECTED_BORDER, false, 4.0 * ui_s)
	elif _is_hovered:
		canvas.draw_rect(local_rect.grow(-2.0 * ui_s), COL_HOVER_BORDER, false, 3.0 * ui_s)

	if _lens_id != LENS_NORMAL:
		canvas.draw_rect(local_rect.grow(-6.0 * ui_s), _lens_fill, true)
		canvas.draw_rect(local_rect.grow(-5.0 * ui_s), _lens_border, false, 3.5 * ui_s)
		if not _lens_tag.is_empty():
			var l_fs := maxi(roundi(13.0 * ui_s), 13)
			var mw := font.get_string_size(_lens_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, l_fs).x if font != null else 140.0 * ui_s
			var lw := minf(mw + 28.0 * ui_s, room_size.x - 32.0 * ui_s)
			var lh := 28.0 * ui_s
			var lrect := Rect2(-room_size.x * 0.5 + pad, room_size.y * 0.5 - lh - pad, lw, lh)
			canvas.draw_rect(lrect, Color(0.03, 0.05, 0.07, 0.94), true)
			canvas.draw_rect(lrect, _lens_border, false, 2.0 * ui_s)
			if font != null:
				var ly := lrect.position.y + (lrect.size.y + font.get_ascent(l_fs) - font.get_descent(l_fs)) * 0.5
				canvas.draw_string(font, Vector2(lrect.position.x + 12.0 * ui_s, ly), _lens_tag, HORIZONTAL_ALIGNMENT_LEFT, lw - 20.0 * ui_s, l_fs, _lens_border.lightened(0.25))

	if _is_hovered or _is_selected or current_power_state != WorldState.POWER_POWERED or _crisis_state != VaultAndCrises.CRISIS_NONE:
		var tag_data := compute_title_tag(font, right_reserved)
		var tag_w := float(tag_data["tag_w"])
		var tag_h := float(tag_data["tag_h"])
		var tag_fs := int(tag_data["tag_fs"])
		var text := str(tag_data["text"])
		var tag_rect := Rect2(-room_size.x * 0.5 + pad, -room_size.y * 0.5 + pad, tag_w, tag_h)
		canvas.draw_rect(tag_rect, COL_TAG_BG, true)
		var state_col := _state_color(current_power_state)
		if _crisis_state == VaultAndCrises.CRISIS_STRIKE:
			state_col = Color(0.96, 0.68, 0.22, 1.0)
		elif _crisis_state == VaultAndCrises.CRISIS_RIOT or _crisis_state == VaultAndCrises.CRISIS_RAID:
			state_col = Color(0.96, 0.24, 0.22, 1.0)
		canvas.draw_rect(Rect2(tag_rect.position, Vector2(6.0 * ui_s, tag_rect.size.y)), state_col, true)
		canvas.draw_rect(tag_rect, state_col.darkened(0.35), false, 1.5 * ui_s)
		if font != null:
			var tag_y := tag_rect.position.y + (tag_rect.size.y + font.get_ascent(tag_fs) - font.get_descent(tag_fs)) * 0.5
			canvas.draw_string(font, Vector2(tag_rect.position.x + 14.0 * ui_s, tag_y), text, HORIZONTAL_ALIGNMENT_LEFT, tag_w - 22.0 * ui_s, tag_fs, Color(0.92, 0.94, 0.95, 1.0))


func compute_title_tag(font: Font, right_reserved: float = 0.0) -> Dictionary:
	var ui_s := clampf(room_size.y / 576.0, 1.0, 1.85)
	var pad := 16.0 * ui_s
	var tag_h := 34.0 * ui_s
	var tag_fs := maxi(roundi(13.0 * ui_s), 12)
	var crisis_tag := ""
	if _crisis_state == VaultAndCrises.CRISIS_STRIKE:
		crisis_tag = " · STRIKE"
	elif _crisis_state == VaultAndCrises.CRISIS_RIOT:
		crisis_tag = " · RIOT!"
	elif _crisis_state == VaultAndCrises.CRISIS_RAID:
		crisis_tag = " · SECURITY RAID!"
	var suffix := "  [%s%s]" % [current_power_state.to_upper(), crisis_tag]
	var name_part := room_name.to_upper()
	var text := name_part + suffix
	var measured_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fs).x if font != null else 280.0 * ui_s
	var avail_w := maxf(120.0, room_size.x - pad * 2.0 - right_reserved)
	var tag_w := minf(maxf(measured_w + 26.0 * ui_s, 180.0 * ui_s), avail_w)
	var max_text_w := maxf(40.0, tag_w - 22.0 * ui_s)
	if font != null and measured_w > max_text_w:
		while name_part.length() > 3:
			name_part = name_part.substr(0, name_part.length() - 1).strip_edges(false, true)
			text = name_part + "..." + suffix
			measured_w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fs).x
			if measured_w <= max_text_w:
				break
	return {
		"text": text,
		"tag_w": tag_w,
		"tag_h": tag_h,
		"tag_fs": tag_fs,
		"measured_w": measured_w,
		"max_text_w": max_text_w,
		"avail_w": avail_w,
	}


func _draw_corner_brackets(canvas: CanvasItem, r: Rect2, arm: float, stroke: float, col: Color) -> void:
	var p00 := r.position
	var p10 := Vector2(r.end.x, r.position.y)
	var p01 := Vector2(r.position.x, r.end.y)
	var p11 := r.end
	canvas.draw_line(p00, p00 + Vector2(arm, 0.0), col, stroke)
	canvas.draw_line(p00, p00 + Vector2(0.0, arm), col, stroke)
	canvas.draw_line(p10, p10 + Vector2(-arm, 0.0), col, stroke)
	canvas.draw_line(p10, p10 + Vector2(0.0, arm), col, stroke)
	canvas.draw_line(p01, p01 + Vector2(arm, 0.0), col, stroke)
	canvas.draw_line(p01, p01 + Vector2(0.0, -arm), col, stroke)
	canvas.draw_line(p11, p11 + Vector2(-arm, 0.0), col, stroke)
	canvas.draw_line(p11, p11 + Vector2(0.0, -arm), col, stroke)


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
