class_name SiloStage
extends Node2D
## Main Sprint 0 playable 10-level subterranean cutaway scene.
## Renders the multi-bay, asymmetric, multi-story Silo blueprint (Crown, Mids, Deep Mechanical,
## 2-story Agro-Farm Atrium, 2-story Water Reservoir Tanks, Colossal Main Generator Cavern),
## plus the continuous walkable Double-Helix Central Spine (zero lifts — Porters only).
## All state changes route through WorldState.enqueue_command().

const SIM_CONFIG_PATH := "res://data/sim_config.json"
const LAYOUT_CONFIG_PATH := "res://data/silo_layout.json"

var world_state: WorldState
var sim_config: Dictionary = {}
var layout_config: Dictionary = {}

var _backdrop_frame: SiloBackdropFrame
var _spine_view: SpineShaftView
var _rooms_root: Node2D
var _doors_overlay: CutawayDoorsOverlay
var _ambient_modulate: CanvasModulate
var _camera: CutawayCamera
var _hud: StageHUD

var _room_views: Dictionary = {} # room_id -> RoomBayView
var _level_centers_y: Dictionary = {} # level_num (int) -> float
var _hovered_room_id: String = ""
var _selected_room_id: String = ""

var _shaft_rect: Rect2 = Rect2()
var _overview_center: Vector2 = Vector2.ZERO
var _overview_zoom: float = 0.14

var _elapsed_time: float = 0.0
var _light_tex: Texture2D
var _unshaded_add_mat: CanvasItemMaterial


func _ready() -> void:
	sim_config = _load_json(SIM_CONFIG_PATH)
	layout_config = _load_json(LAYOUT_CONFIG_PATH)

	world_state = WorldState.new(1337)
	world_state.load_configs(sim_config, layout_config)

	_light_tex = _create_radial_light_texture()
	_unshaded_add_mat = CanvasItemMaterial.new()
	_unshaded_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_unshaded_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_build_scene_graph()
	_connect_hud()
	_refresh_visuals(0.0)


func _build_scene_graph() -> void:
	_ambient_modulate = CanvasModulate.new()
	_ambient_modulate.name = "AmbientModulate"
	add_child(_ambient_modulate)

	_backdrop_frame = SiloBackdropFrame.new()
	_backdrop_frame.name = "BackdropFrame"
	_backdrop_frame.z_index = -10
	add_child(_backdrop_frame)

	_rooms_root = Node2D.new()
	_rooms_root.name = "Rooms"
	_rooms_root.z_index = 1
	add_child(_rooms_root)

	var grid: Dictionary = layout_config.get("grid", {})
	var bay_w := float(grid.get("bay_width", 1024.0))
	var bay_gap := float(grid.get("bay_gap", 12.0))
	var spine_w := float(grid.get("spine_width", 768.0))
	var wing_slots := int(grid.get("wing_slots", 2))
	var level_h := float(grid.get("level_height", 576.0))
	var slab_gap := float(grid.get("slab_gap", 18.0))
	var wall_margin := float(grid.get("wall_margin", 460.0))
	var cap_h := float(grid.get("crown_cap_height", 360.0))
	var floor_h := float(grid.get("bedrock_floor_height", 360.0))

	var level_labels: Array = layout_config.get("level_labels", [])
	var num_levels := maxi(level_labels.size(), 10)
	var wing_total_w := float(wing_slots) * bay_w + float(maxi(wing_slots - 1, 0)) * bay_gap
	var total_shaft_w := wing_total_w * 2.0 + spine_w
	var total_shaft_h := float(num_levels) * level_h + float(maxi(num_levels - 1, 0)) * slab_gap

	_shaft_rect = Rect2(-total_shaft_w * 0.5, 0.0, total_shaft_w, total_shaft_h)
	var outer_rect := Rect2(
		_shaft_rect.position - Vector2(wall_margin, cap_h),
		_shaft_rect.size + Vector2(wall_margin * 2.0, cap_h + floor_h)
	)

	var level_rows: Array[Dictionary] = []
	for i in range(num_levels):
		var lvl_num := i + 1
		var y_top := float(i) * (level_h + slab_gap)
		_level_centers_y[lvl_num] = y_top + level_h * 0.5
		var lbl := "L%02d" % lvl_num
		if i < level_labels.size():
			lbl = str(level_labels[i].get("label", lbl))
		level_rows.append({
			"level": lvl_num,
			"y_top": y_top,
			"y_bottom": y_top + level_h,
			"label": lbl,
		})

	# Mount continuous walkable Double-Helix Spine across L01..L08 + L09/L10 Engineering access
	var spine_cfg: Dictionary = layout_config.get("spine", {})
	var spine_levels := int(spine_cfg.get("spine_levels", 8))
	var gen_half_w := (bay_w * 2.0 + spine_w) * 0.5
	_spine_view = SpineShaftView.new()
	_spine_view.name = "CentralSpine"
	_spine_view.z_index = 2
	add_child(_spine_view)
	_spine_view.setup(
		spine_w,
		level_h,
		slab_gap,
		spine_levels,
		num_levels,
		gen_half_w,
		str(spine_cfg.get("chasm_tres", "")),
		str(spine_cfg.get("chasm_emission", "")),
		_light_tex,
		_unshaded_add_mat
	)

	# Mount all multi-bay & multi-story room bays
	var room_rects: Dictionary = {}
	for room_cfg in layout_config.get("rooms", []):
		var rect := _compute_room_rect(room_cfg, bay_w, bay_gap, spine_w, level_h, slab_gap)
		_spawn_room(room_cfg, rect)
		room_rects[str(room_cfg.get("id", ""))] = {
			"rect": rect,
			"cfg": room_cfg,
		}

	# Mount side-on cutaway bulkhead doorway passages between adjacent rooms & Spine portals
	_doors_overlay = CutawayDoorsOverlay.new()
	_doors_overlay.name = "CutawayDoors"
	_doors_overlay.z_index = 8
	add_child(_doors_overlay)
	_doors_overlay.set_doorways(_build_cutaway_doorways(room_rects, spine_w, spine_levels, level_h, slab_gap))

	_backdrop_frame.configure(_shaft_rect, outer_rect, level_rows, slab_gap, spine_w, spine_levels)

	# Camera setup — start cleanly framed on full 10-level Silo overview
	_camera = CutawayCamera.new()
	_camera.name = "CutawayCamera"
	add_child(_camera)
	_camera.make_current()

	_overview_center = _shaft_rect.get_center()
	var vp_size := get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = Vector2(1600.0, 900.0)
	var zoom_x := (vp_size.x * 0.90) / maxf(total_shaft_w + 560.0, 1.0)
	var zoom_y := (vp_size.y * 0.84) / maxf(total_shaft_h + 260.0, 1.0)
	_overview_zoom = clampf(minf(zoom_x, zoom_y), 0.11, 0.55)
	_camera.configure_bounds(outer_rect, _overview_center, _overview_zoom)

	# Stage HUD
	_hud = StageHUD.new()
	_hud.name = "StageHUD"
	add_child(_hud)


func _compute_room_rect(
	room_cfg: Dictionary,
	bay_w: float,
	bay_gap: float,
	spine_w: float,
	level_h: float,
	slab_gap: float
) -> Rect2:
	var lvl := int(room_cfg.get("level", 1))
	var wing := str(room_cfg.get("wing", "left"))
	var slot := int(room_cfg.get("slot", 0))
	var col_span := maxi(int(room_cfg.get("col_span", 1)), 1)
	var row_span := maxi(int(room_cfg.get("row_span", 1)), 1)

	var y_top := float(lvl - 1) * (level_h + slab_gap)
	var h := float(row_span) * level_h + float(row_span - 1) * slab_gap

	if wing == "center_mega":
		# Spans inner left bay + central Spine width + inner right bay cleanly!
		var w := bay_w * 2.0 + spine_w
		return Rect2(-w * 0.5, y_top, w, h)

	var w := float(col_span) * bay_w + float(col_span - 1) * bay_gap
	if wing == "left":
		# slot 0 sits directly adjacent to left Spine landing (-spine_w/2)
		var right_edge := -spine_w * 0.5 - float(slot) * (bay_w + bay_gap)
		return Rect2(right_edge - w, y_top, w, h)
	else:
		# slot 0 sits directly adjacent to right Spine landing (+spine_w/2)
		var left_edge := spine_w * 0.5 + float(slot) * (bay_w + bay_gap)
		return Rect2(left_edge, y_top, w, h)


func _spawn_room(room_cfg: Dictionary, world_rect: Rect2) -> void:
	var view := RoomBayView.new()
	view.name = str(room_cfg.get("id", "room"))
	view.position = world_rect.get_center()
	_rooms_root.add_child(view)
	view.setup(room_cfg, world_rect.size, _light_tex, _unshaded_add_mat)
	_room_views[view.room_id] = view


func _build_cutaway_doorways(
	room_rects: Dictionary,
	spine_w: float,
	spine_levels: int,
	level_h: float,
	slab_gap: float
) -> Array[Dictionary]:
	## Computes full-wall-width side-on cutaway bulkhead doorways along every room-to-room
	## dividing wall (cutting completely across both rooms' 52px painted side bulkheads + bay_gap)
	## and every room-to-Spine threshold, 100% flush with measured painted floor surface (48px inset).
	var list: Array[Dictionary] = []
	var seen_keys: Dictionary = {}
	var floor_inset := _spine_view.floor_inset_from_bottom
	var locked_rooms := ["l03_legacy_vault", "l10_sealed_bedrock_vault"]

	# 1. Room-to-Spine landing doorways on L01..L08
	#    Spans cleanly across the full 57px room side bulkhead AND the 34px Spine outer column!
	for lvl in range(1, spine_levels + 1):
		var fy := float(lvl - 1) * (level_h + slab_gap) + level_h - floor_inset
		list.append({
			"x_left": -spine_w * 0.5 - 57.0,
			"x_right": -spine_w * 0.5 + 34.0,
			"floor_y": fy,
			"locked": false,
		})
		list.append({
			"x_left": spine_w * 0.5 - 34.0,
			"x_right": spine_w * 0.5 + 57.0,
			"floor_y": fy,
			"locked": false,
		})

	# 2. Horizontal dividing walls between any two rooms sharing an adjacent vertical seam
	var ids := room_rects.keys()
	for i in range(ids.size()):
		var id_a: String = ids[i]
		var ra: Rect2 = room_rects[id_a]["rect"]
		var cfga: Dictionary = room_rects[id_a]["cfg"]
		for j in range(i + 1, ids.size()):
			var id_b: String = ids[j]
			var rb: Rect2 = room_rects[id_b]["rect"]
			var cfgb: Dictionary = room_rects[id_b]["cfg"]

			var gap_ab := rb.position.x - ra.end.x
			var gap_ba := ra.position.x - rb.end.x
			var left_r: Rect2
			var right_r: Rect2
			var left_cfg: Dictionary
			var right_cfg: Dictionary
			if gap_ab >= -2.0 and gap_ab <= 24.0:
				left_r = ra
				right_r = rb
				left_cfg = cfga
				right_cfg = cfgb
			elif gap_ba >= -2.0 and gap_ba <= 24.0:
				left_r = rb
				right_r = ra
				left_cfg = cfgb
				right_cfg = cfga
			else:
				continue

			# Painted bulkhead thickness scales with room width (~57px on 1024px bay, ~158px on 2816px Generator)
			var wall_l := clampf(left_r.size.x * 0.056, 56.0, 158.0)
			var wall_r := clampf(right_r.size.x * 0.056, 56.0, 158.0)
			var x_left := left_r.end.x - wall_l
			var x_right := right_r.position.x + wall_r

			# Connect EVERY overlapping level floor (so L09 Turbine Control & L10 Deep Sump BOTH connect into L09-L10 Generator!)
			var lvl_a0 := int(cfga.get("level", 1))
			var lvl_a1 := lvl_a0 + maxi(int(cfga.get("row_span", 1)), 1) - 1
			var lvl_b0 := int(cfgb.get("level", 1))
			var lvl_b1 := lvl_b0 + maxi(int(cfgb.get("row_span", 1)), 1) - 1
			var ov_start := maxi(lvl_a0, lvl_b0)
			var ov_end := mini(lvl_a1, lvl_b1)
			if ov_end < ov_start:
				continue

			for shared_lvl in range(ov_start, ov_end + 1):
				var fy := float(shared_lvl - 1) * (level_h + slab_gap) + level_h - floor_inset
				var key := "%d_%d" % [int(round((x_left + x_right) * 0.5)), int(round(fy))]
				if seen_keys.has(key):
					continue
				seen_keys[key] = true

				var is_locked := (id_a in locked_rooms) or (id_b in locked_rooms)
				list.append({
					"x_left": x_left,
					"x_right": x_right,
					"floor_y": fy,
					"locked": is_locked,
				})

	return list


func _connect_hud() -> void:
	_hud.pause_toggled.connect(func() -> void:
		world_state.enqueue_command(WorldState.CMD_TOGGLE_PAUSE)
	)
	_hud.speed_requested.connect(func(spd: float) -> void:
		world_state.enqueue_command(WorldState.CMD_SET_CLOCK_SPEED, {"speed": spd})
	)
	_hud.bulk_power_requested.connect(func(state: String) -> void:
		world_state.enqueue_command(WorldState.CMD_SET_ALL_ROOMS_POWER, {"power_state": state})
	)
	_hud.full_silo_view_requested.connect(_fly_to_overview)
	_hud.level_jump_requested.connect(_fly_to_level)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		match ke.keycode:
			KEY_SPACE:
				world_state.enqueue_command(WorldState.CMD_TOGGLE_PAUSE)
				get_viewport().set_input_as_handled()
			KEY_0, KEY_HOME:
				_fly_to_overview()
				get_viewport().set_input_as_handled()
			KEY_P:
				_hud.toggle_portraits()
				get_viewport().set_input_as_handled()
			KEY_G:
				_fly_to_level(9)
				get_viewport().set_input_as_handled()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				_fly_to_level(ke.keycode - KEY_0)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var picked := _pick_room_at_world(get_global_mouse_position())
			if not picked.is_empty():
				_set_selected_room(picked)
				world_state.enqueue_command(WorldState.CMD_CYCLE_ROOM_POWER, {"room_id": picked})
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_elapsed_time += delta
	world_state.step(delta)
	_update_hover()
	_refresh_visuals(delta)


func _refresh_visuals(_delta: float) -> void:
	_ambient_modulate.color = _compute_shift_ambient(world_state.clock.phase)

	for room_id in _room_views.keys():
		var view: RoomBayView = _room_views[room_id]
		var state := world_state.get_room_power_state(room_id)
		view.update_lighting(state, _elapsed_time)

	var hovered_info: Dictionary = world_state.get_room(_hovered_room_id) if not _hovered_room_id.is_empty() else world_state.get_room(_selected_room_id)
	_hud.update_telemetry(world_state, hovered_info, int(Engine.get_frames_per_second()))


func _compute_shift_ambient(phase: float) -> Color:
	var lcfg: Dictionary = sim_config.get("lighting", {})
	var c_work := _arr_to_color(lcfg.get("work_shift_ambient", [0.24, 0.27, 0.31, 1.0]))
	var c_eve := _arr_to_color(lcfg.get("evening_rush_ambient", [0.22, 0.21, 0.24, 1.0]))
	var c_night := _arr_to_color(lcfg.get("night_maintenance_ambient", [0.11, 0.14, 0.18, 1.0]))

	if phase < 0.45:
		var t := smoothstep(0.0, 0.45, phase)
		return c_night.lerp(c_work, clampf(t * 2.5, 0.0, 1.0))
	elif phase < 0.75:
		var t := smoothstep(0.45, 0.75, phase)
		return c_work.lerp(c_eve, t)
	else:
		var t := smoothstep(0.75, 1.0, phase)
		return c_eve.lerp(c_night, t)


func _update_hover() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var next_hover := _pick_room_at_world(get_global_mouse_position())
	if next_hover == _hovered_room_id:
		return
	if not _hovered_room_id.is_empty() and _room_views.has(_hovered_room_id):
		(_room_views[_hovered_room_id] as RoomBayView).set_hovered(false)
	_hovered_room_id = next_hover
	if not _hovered_room_id.is_empty() and _room_views.has(_hovered_room_id):
		(_room_views[_hovered_room_id] as RoomBayView).set_hovered(true)


func _set_selected_room(room_id: String) -> void:
	if not _selected_room_id.is_empty() and _room_views.has(_selected_room_id):
		(_room_views[_selected_room_id] as RoomBayView).set_selected(false)
	_selected_room_id = room_id
	if not _selected_room_id.is_empty() and _room_views.has(_selected_room_id):
		(_room_views[_selected_room_id] as RoomBayView).set_selected(true)


func _pick_room_at_world(world_pos: Vector2) -> String:
	for room_id in _room_views.keys():
		var view: RoomBayView = _room_views[room_id]
		if view.get_world_rect().has_point(world_pos):
			return room_id
	return ""


func _fly_to_overview() -> void:
	_camera.fly_to(_overview_center, _overview_zoom)


func _fly_to_level(level_num: int) -> void:
	if _level_centers_y.has(level_num):
		var target_z := 0.34 if level_num >= 9 else 0.42
		var target_y := float(_level_centers_y[level_num])
		if level_num == 9 and _level_centers_y.has(10):
			target_y = (float(_level_centers_y[9]) + float(_level_centers_y[10])) * 0.5
		_camera.fly_to(Vector2(0.0, target_y), target_z)


func _create_radial_light_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.65, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.88, 0.88, 0.88, 0.82),
		Color(0.32, 0.32, 0.32, 0.30),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 512
	tex.height = 512
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _arr_to_color(arr: Array) -> Color:
	if arr.size() < 3:
		return Color(0.22, 0.25, 0.28, 1.0)
	var a := float(arr[3]) if arr.size() >= 4 else 1.0
	return Color(float(arr[0]), float(arr[1]), float(arr[2]), a)


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Failed to open JSON config: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}
