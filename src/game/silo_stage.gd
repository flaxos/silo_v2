class_name SiloStage
extends Node2D
## Main playable 10-level subterranean cutaway scene (Sprint 1 Vertical Slice).
## Renders the normal-mapped Silo cutaway, continuous walkable Curved Double-Helix Spine,
## MultiMesh2D crowd & Porter Brigades, dynamic room power/brownout/blackout lighting,
## live lockable side-on cutaway blast doors, and the Diegetic Tactical HUD & Shadow-Ops Console.
## All state mutations route strictly through WorldState.enqueue_command().

const SIM_CONFIG_PATH := "res://data/sim_config.json"
const LAYOUT_CONFIG_PATH := "res://data/silo_layout.json"
const BALANCE_CONFIG_PATH := "res://data/balance_config.json"
const DEPT_CONFIG_PATH := "res://data/departments.json"
const CHAINS_CONFIG_PATH := "res://data/event_chains.json"
const CAMPAIGN_CONFIG_PATH := "res://data/campaign_config.json"
const INCIDENTS_CONFIG_PATH := "res://data/it_incidents.json"

var world_state: WorldState
var sim_config: Dictionary = {}
var layout_config: Dictionary = {}
var balance_config: Dictionary = {}
var dept_config: Dictionary = {}
var chains_config: Dictionary = {}
var campaign_config: Dictionary = {}
var incidents_config: Dictionary = {}

var _backdrop_frame: SiloBackdropFrame
var _spine_view: SpineShaftView
var _rooms_root: Node2D
var _atmosphere: CutawayAtmosphere
var _crowd_renderer: CrowdRenderer
var _doors_overlay: CutawayDoorsOverlay
var _signal_pulses: SignalPulseOverlay
var _ambient_modulate: CanvasModulate
var _camera: CutawayCamera
var _hud: TacticalHUD

var _room_views: Dictionary = {} # room_id -> RoomBayView
var _room_rect_map: Dictionary = {} # room_id -> Rect2
var _door_records: Array[Dictionary] = [] # {x_left, x_right, floor_y, room_a, room_b}
var _level_centers_y: Dictionary = {} # level_num (int) -> float

var _hovered_room_id: String = ""
var _selected_room_id: String = "l06_water_reservoir_tanks"
var _selected_dweller_id: int = -1

var _shaft_rect: Rect2 = Rect2()
var _overview_center: Vector2 = Vector2.ZERO
var _overview_zoom: float = 0.14

var _elapsed_time: float = 0.0
var _light_tex: Texture2D
var _unshaded_add_mat: CanvasItemMaterial

var brightness_scale: float = 1.0
var ui_scale: float = 1.0
var touch_mode: bool = false
var active_lens: int = 0
var _next_ironman: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO
var _left_pressed: bool = false


func _ready() -> void:
	sim_config = _load_json(SIM_CONFIG_PATH)
	layout_config = _load_json(LAYOUT_CONFIG_PATH)
	balance_config = _load_json(BALANCE_CONFIG_PATH)
	dept_config = _load_json(DEPT_CONFIG_PATH)
	chains_config = _load_json(CHAINS_CONFIG_PATH)
	campaign_config = _load_json(CAMPAIGN_CONFIG_PATH)
	incidents_config = _load_json(INCIDENTS_CONFIG_PATH)

	world_state = WorldState.new(1337)
	world_state.load_configs(sim_config, layout_config, balance_config, dept_config, chains_config, campaign_config, CampaignDirector.MODE_CAMPAIGN, false, incidents_config)
	world_state.autosave_enabled = (DisplayServer.get_name() != "headless")

	_light_tex = _create_radial_light_texture()
	_unshaded_add_mat = CanvasItemMaterial.new()
	_unshaded_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_unshaded_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_build_scene_graph()
	_connect_hud()
	var is_mobile := OS.has_feature("mobile") or OS.has_feature("android")
	apply_display_settings(1.18 if is_mobile else 1.0, 1.40 if is_mobile else 1.0, is_mobile)
	_set_selected_room(_selected_room_id)
	_refresh_visuals(0.0)


func _build_scene_graph() -> void:
	_ambient_modulate = CanvasModulate.new()
	_ambient_modulate.name = "AmbientModulate"
	add_child(_ambient_modulate)

	_backdrop_frame = SiloBackdropFrame.new()
	_backdrop_frame.name = "BackdropFrame"
	_backdrop_frame.z_as_relative = false
	_backdrop_frame.z_index = -10
	add_child(_backdrop_frame)

	_rooms_root = Node2D.new()
	_rooms_root.name = "Rooms"
	_rooms_root.z_as_relative = false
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

	# Mount continuous walkable Double-Helix Spine + Engineering Cavern access
	var spine_cfg: Dictionary = layout_config.get("spine", {})
	var spine_levels := int(spine_cfg.get("spine_levels", 8))
	var gen_half_w := (bay_w * 2.0 + spine_w) * 0.5
	_spine_view = SpineShaftView.new()
	_spine_view.name = "CentralSpine"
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

	# Mount all 31 multi-bay & multi-story rooms
	var room_rects: Dictionary = {}
	_room_rect_map.clear()
	for room_cfg in layout_config.get("rooms", []):
		var rid := str(room_cfg.get("id", ""))
		var rect := _compute_room_rect(room_cfg, bay_w, bay_gap, spine_w, level_h, slab_gap)
		_spawn_room(room_cfg, rect)
		_room_rect_map[rid] = rect
		room_rects[rid] = {"rect": rect, "cfg": room_cfg}

	# Mount continuous translucent cutaway shaft depth haze
	_atmosphere = CutawayAtmosphere.new()
	_atmosphere.name = "CutawayAtmosphere"
	add_child(_atmosphere)
	_atmosphere.setup(_shaft_rect)

	# Mount single-draw-call MultiMesh2D Crowd & Porter Brigade renderer
	_crowd_renderer = CrowdRenderer.new()
	_crowd_renderer.name = "CrowdRenderer"
	add_child(_crowd_renderer)
	_crowd_renderer.setup(
		world_state.room_order,
		_room_rect_map,
		world_state.rooms,
		_spine_view,
		maxi(world_state.dwellers.count, 800)
	)

	# Mount illuminated cable-signal pulse overlay (L03 IT Core -> target rooms)
	_signal_pulses = SignalPulseOverlay.new()
	_signal_pulses.name = "SignalPulseOverlay"
	add_child(_signal_pulses)
	var it_rect: Rect2 = _room_rect_map.get("l03_it_core", Rect2(0, 0, 100, 100))
	_signal_pulses.setup(it_rect.get_center(), spine_w * 0.5, _room_rect_map)

	# Mount side-on cutaway bulkhead doorways (synced live with room door_locked state!)
	_doors_overlay = CutawayDoorsOverlay.new()
	_doors_overlay.name = "CutawayDoors"
	_doors_overlay.z_as_relative = false
	_doors_overlay.z_index = 8
	add_child(_doors_overlay)
	_door_records = _build_cutaway_doorways(room_rects, spine_w, spine_levels, level_h, slab_gap)
	_sync_door_locks()

	_backdrop_frame.configure(_shaft_rect, outer_rect, level_rows, slab_gap, spine_w, spine_levels)

	# Camera setup — start cleanly framed in the unobstructed viewport left of the 560px Ops Console
	_camera = CutawayCamera.new()
	_camera.name = "CutawayCamera"
	add_child(_camera)
	_camera.make_current()

	var ov := _compute_overview_target()
	_overview_center = ov["center"]
	_overview_zoom = ov["zoom"]
	_camera.configure_bounds(outer_rect, _overview_center, _overview_zoom)

	# Diegetic Tactical HUD
	_hud = TacticalHUD.new()
	_hud.name = "TacticalHUD"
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
		var w := bay_w * 2.0 + spine_w
		return Rect2(-w * 0.5, y_top, w, h)

	var w := float(col_span) * bay_w + float(col_span - 1) * bay_gap
	if wing == "left":
		var right_edge := -spine_w * 0.5 - float(slot) * (bay_w + bay_gap)
		return Rect2(right_edge - w, y_top, w, h)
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
	var list: Array[Dictionary] = []
	var seen_keys: Dictionary = {}
	var floor_inset := _spine_view.floor_inset_from_bottom

	# 1. Room-to-Spine landing doorways on L01..L08
	for lvl in range(1, spine_levels + 1):
		var fy := float(lvl - 1) * (level_h + slab_gap) + level_h - floor_inset
		var left_rid := _find_room_touching_spine(room_rects, lvl, "left")
		var right_rid := _find_room_touching_spine(room_rects, lvl, "right")
		list.append({
			"x_left": -spine_w * 0.5 - 57.0,
			"x_right": -spine_w * 0.5 + 34.0,
			"floor_y": fy,
			"room_a": left_rid,
			"room_b": "",
			"locked": false,
		})
		list.append({
			"x_left": spine_w * 0.5 - 34.0,
			"x_right": spine_w * 0.5 + 57.0,
			"floor_y": fy,
			"room_a": right_rid,
			"room_b": "",
			"locked": false,
		})

	# 2. Horizontal dividing walls between any two rooms sharing a vertical seam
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
			if gap_ab >= -2.0 and gap_ab <= 24.0:
				left_r = ra
				right_r = rb
			elif gap_ba >= -2.0 and gap_ba <= 24.0:
				left_r = rb
				right_r = ra
			else:
				continue

			var wall_l := clampf(left_r.size.x * 0.056, 56.0, 158.0)
			var wall_r := clampf(right_r.size.x * 0.056, 56.0, 158.0)
			var x_left := left_r.end.x - wall_l
			var x_right := right_r.position.x + wall_r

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
				list.append({
					"x_left": x_left,
					"x_right": x_right,
					"floor_y": fy,
					"room_a": id_a,
					"room_b": id_b,
					"locked": false,
				})

	return list


func _find_room_touching_spine(room_rects: Dictionary, lvl: int, wing: String) -> String:
	for rid in room_rects.keys():
		var cfg: Dictionary = room_rects[rid]["cfg"]
		if str(cfg.get("wing", "")) != wing or int(cfg.get("slot", 0)) != 0:
			continue
		var l0 := int(cfg.get("level", 1))
		var l1 := l0 + maxi(int(cfg.get("row_span", 1)), 1) - 1
		if lvl >= l0 and lvl <= l1:
			return rid
	return ""


func _sync_door_locks() -> void:
	var changed := false
	for d in _door_records:
		var ra := str(d.get("room_a", ""))
		var rb := str(d.get("room_b", ""))
		var was_locked := bool(d.get("locked", false))
		var should_lock := world_state.is_room_door_locked(ra) or world_state.is_room_door_locked(rb)
		if was_locked != should_lock:
			d["locked"] = should_lock
			changed = true
			if should_lock and _doors_overlay != null:
				var slam_pos := Vector2((float(d.get("x_left", 0.0)) + float(d.get("x_right", 0.0))) * 0.5, float(d.get("floor_y", 0.0)) - 67.0)
				_doors_overlay.trigger_slam_shockwave(slam_pos)
				if _camera != null:
					_camera.add_shake(12.0, 0.28)
	if changed or _doors_overlay.doorways.is_empty():
		_doors_overlay.set_doorways(_door_records)


func _connect_hud() -> void:
	_hud.command_requested.connect(_on_hud_command)
	_hud.full_silo_view_requested.connect(_fly_to_overview)
	_hud.level_jump_requested.connect(_fly_to_level)
	_hud.focus_room_requested.connect(_focus_room)
	_hud.focus_dweller_requested.connect(_focus_dweller)
	_hud.open_desk_incident_requested.connect(_open_desk_incident)
	_hud.mode_requested.connect(start_new_watch)
	_hud.scenario_launch_requested.connect(start_new_watch)
	_hud.restart_requested.connect(_restart_watch)
	_hud.display_settings_changed.connect(apply_display_settings)
	_hud.lens_selected.connect(set_active_lens)
	_hud.ironman_next_toggled.connect(func(en: bool) -> void: _next_ironman = en)


func _on_hud_command(cmd_type: String, payload: Dictionary) -> void:
	world_state.enqueue_command(cmd_type, payload)
	_emit_command_pulse(cmd_type, payload)


func _emit_command_pulse(cmd_type: String, payload: Dictionary) -> void:
	if _signal_pulses == null or world_state == null:
		return
	var target_room := str(payload.get("room_id", ""))
	if target_room.is_empty() and payload.has("dweller_id"):
		var did := int(payload.get("dweller_id", -1))
		if did >= 0 and did < world_state.dwellers.count:
			var r_idx := world_state.dwellers.current_room_idx[did]
			if r_idx >= 0 and r_idx < world_state.dwellers.room_ids.size():
				target_room = world_state.dwellers.room_ids[r_idx]
	if target_room.is_empty() and cmd_type == WorldState.CMD_INCIDENT_FILE_REPORT:
		target_room = "l06_water_reservoir_tanks"
	if target_room.is_empty() and cmd_type == WorldState.CMD_INCIDENT_CHECK_EVIDENCE:
		target_room = "l06_water_reservoir_tanks"
	if target_room.is_empty():
		return

	var col := SiloUITheme.COL_INTEL
	match cmd_type:
		WorldState.CMD_TOGGLE_DOOR_LOCK, WorldState.CMD_TOGGLE_BREAKER, WorldState.CMD_SET_ROOM_POWER, WorldState.CMD_CYCLE_ROOM_POWER, WorldState.CMD_TOGGLE_BADGE:
			col = SiloUITheme.COL_CRIT
		WorldState.CMD_REPAIR_CCTV_RELAY, WorldState.CMD_INCIDENT_CHECK_EVIDENCE:
			col = SiloUITheme.COL_OK
		WorldState.CMD_INCIDENT_FILE_REPORT:
			var choice := str(payload.get("choice", ""))
			col = SiloUITheme.COL_CRIT if choice == "alter" else SiloUITheme.COL_OK
		WorldState.CMD_FRAME_DEPARTMENT, WorldState.CMD_SET_ALGO_BIAS, WorldState.CMD_TOGGLE_TIER_BREAKER, WorldState.CMD_VAULT_DOSSIER_ACTION:
			col = SiloUITheme.COL_WARN
	_signal_pulses.emit_signal_pulse(target_room, col, cmd_type)


func set_active_lens(lens_id: int) -> void:
	active_lens = clampi(lens_id, RoomBayView.LENS_NORMAL, RoomBayView.LENS_INTEL)
	if _hud != null:
		_hud.set_active_lens_visual(active_lens)
	if world_state != null:
		_refresh_visuals(0.0)


func apply_display_settings(p_brightness: float, p_ui_scale: float, p_touch: bool) -> void:
	brightness_scale = clampf(p_brightness, 0.80, 1.60)
	ui_scale = clampf(p_ui_scale, 1.0, 1.60)
	touch_mode = p_touch
	SiloUITheme.touch_mode = touch_mode
	SiloUITheme.ui_scale = ui_scale
	if DisplayServer.get_name() != "headless" and get_window() != null:
		get_window().content_scale_factor = ui_scale
	if _hud != null:
		_hud.apply_touch_layout(touch_mode)
		_hud.sync_display_settings(brightness_scale, ui_scale, touch_mode)
	if world_state != null and _ambient_modulate != null:
		_ambient_modulate.color = _compute_shift_ambient(world_state.clock.phase)


func _open_desk_incident(room_id: String) -> void:
	if not room_id.is_empty():
		_focus_room(room_id)
	_hud.open_tab(InspectorPanel.TAB_DESK)


func start_new_watch(
	mode: String = CampaignDirector.MODE_CAMPAIGN,
	unlock_all: bool = false,
	seed_val: int = 1337,
	difficulty_id: String = "director",
	population: int = 0
) -> void:
	if world_state != null:
		world_state.dispose()
	world_state = WorldState.new(seed_val)
	world_state.load_configs(sim_config, layout_config, balance_config, dept_config, chains_config, campaign_config, mode, unlock_all, incidents_config, difficulty_id, population, _next_ironman)
	world_state.autosave_enabled = (DisplayServer.get_name() != "headless")
	_selected_dweller_id = -1
	_crowd_renderer.set_selected_dweller(-1)
	_set_selected_room("l06_water_reservoir_tanks")
	_sync_door_locks()
	_refresh_visuals(0.0)


func _restart_watch() -> void:
	var prev_mode := world_state.campaign.mode if world_state != null else CampaignDirector.MODE_CAMPAIGN
	var prev_unlock := world_state.campaign.unlock_all_protocols if world_state != null else false
	var prev_seed := world_state.scenario_seed if world_state != null else 1337
	var prev_diff := world_state.difficulty_id if world_state != null else "director"
	var prev_pop := world_state.population_target if world_state != null else 0
	start_new_watch(prev_mode, prev_unlock, prev_seed, prev_diff, prev_pop)


func _exit_tree() -> void:
	if world_state != null:
		world_state.dispose()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		match ke.keycode:
			KEY_K:
				if ke.ctrl_pressed:
					_hud.toggle_command_palette()
					get_viewport().set_input_as_handled()
			KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6:
				set_active_lens(ke.keycode - KEY_F1)
				get_viewport().set_input_as_handled()
			KEY_SPACE:
				world_state.enqueue_command(WorldState.CMD_TOGGLE_PAUSE)
				get_viewport().set_input_as_handled()
			KEY_0, KEY_HOME:
				_fly_to_overview()
				get_viewport().set_input_as_handled()
			KEY_TAB:
				_hud.toggle_inspector()
				get_viewport().set_input_as_handled()
			KEY_I:
				_hud.open_tab(InspectorPanel.TAB_INSPECT)
				get_viewport().set_input_as_handled()
			KEY_T:
				_hud.open_tab(InspectorPanel.TAB_DESK)
				get_viewport().set_input_as_handled()
			KEY_H:
				_hud.open_tab(InspectorPanel.TAB_HEADS)
				get_viewport().set_input_as_handled()
			KEY_O:
				_hud.open_tab(InspectorPanel.TAB_OPS)
				get_viewport().set_input_as_handled()
			KEY_V:
				_hud.open_tab(InspectorPanel.TAB_VAULT)
				get_viewport().set_input_as_handled()
			KEY_U:
				_hud.open_tab(InspectorPanel.TAB_SHADOW)
				get_viewport().set_input_as_handled()
			KEY_N:
				_hud.open_tab(InspectorPanel.TAB_NETWORK)
				get_viewport().set_input_as_handled()
			KEY_M:
				_hud.open_monitor_channel("power")
				get_viewport().set_input_as_handled()
			KEY_G:
				_fly_to_level(9)
				get_viewport().set_input_as_handled()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				_fly_to_level(ke.keycode - KEY_0)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_left_press_pos = mb.position
				_left_pressed = true
			elif _left_pressed:
				_left_pressed = false
				if mb.position.distance_to(_left_press_pos) < 16.0 and not _camera.is_gesture_active():
					var wpos := get_global_mouse_position()
					var picked_cit := _crowd_renderer.pick_citizen_at(wpos, 16.0 / maxf(_camera.zoom.x, 0.50))
					if picked_cit >= 0:
						_selected_dweller_id = picked_cit
						_crowd_renderer.set_selected_dweller(picked_cit)
						_hud.open_tab(InspectorPanel.TAB_INSPECT)
						get_viewport().set_input_as_handled()
						return
					var picked_room := _pick_room_at_world(wpos)
					if not picked_room.is_empty():
						_selected_dweller_id = -1
						_crowd_renderer.set_selected_dweller(-1)
						_set_selected_room(picked_room)
						_hud.open_tab(InspectorPanel.TAB_INSPECT)
						get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var step_delta := minf(delta, 0.25) if DisplayServer.get_name() != "headless" else delta
	_elapsed_time += step_delta
	world_state.step_fixed(step_delta)
	_update_hover()
	_sync_door_locks()
	_refresh_visuals(step_delta)


func _refresh_visuals(delta: float) -> void:
	_ambient_modulate.color = _compute_shift_ambient(world_state.clock.phase)

	var n_rooms := world_state.dwellers.room_ids.size()
	var g_sums := PackedFloat32Array()
	var g_cnts := PackedInt32Array()
	g_sums.resize(n_rooms)
	g_cnts.resize(n_rooms)
	g_sums.fill(0.0)
	g_cnts.fill(0)
	for di in range(world_state.dwellers.count):
		var ri := world_state.dwellers.current_room_idx[di]
		if ri >= 0 and ri < n_rooms:
			g_sums[ri] += world_state.dwellers.grievance[di]
			g_cnts[ri] += 1

	var wear_sum := 0.0
	var wear_cnt := 0
	for room_id in _room_views.keys():
		var view: RoomBayView = _room_views[room_id]
		var rdata := world_state.get_room(room_id)
		var state := world_state.get_room_power_state(room_id)
		var cstate := str(rdata.get("crisis_state", VaultAndCrises.CRISIS_NONE))
		var tapped := float(rdata.get("wiretap_cycles", 0.0)) > 0.0
		var cctv_on := bool(rdata.get("cctv_online", true))
		var inf_eyes := world_state.it_ops.has_informant_in_room(world_state, room_id)
		var door_locked := bool(rdata.get("door_locked", false))
		var m_wear := float(world_state.habitat.machines.get(room_id, {}).get("wear", 0.0))
		if world_state.habitat.machines.has(room_id):
			wear_sum += m_wear
			wear_cnt += 1
		var r_idx := int(world_state.dwellers.room_id_to_idx.get(room_id, -1))
		var avg_g := (g_sums[r_idx] / float(maxi(g_cnts[r_idx], 1))) if (r_idx >= 0 and r_idx < n_rooms) else 0.0
		var r_cnt := g_cnts[r_idx] if (r_idx >= 0 and r_idx < n_rooms) else 0
		view.update_lighting(state, _elapsed_time, cstate, tapped, cctv_on, inf_eyes, m_wear, avg_g, door_locked)
		_apply_room_lens(room_id, view, rdata, state, cctv_on, inf_eyes, tapped, avg_g, r_cnt)

	if _signal_pulses != null:
		_signal_pulses.update_pulses(delta)
	if _doors_overlay != null:
		_doors_overlay.update_effects(delta)
	if _atmosphere != null:
		var avg_w := wear_sum / float(maxi(wear_cnt, 1))
		_atmosphere.update_atmosphere(_elapsed_time, world_state.habitat.habitat_integrity, avg_w)

	var interp_dt := 0.0 if world_state.clock.paused else world_state.sim_accumulator
	_crowd_renderer.update_crowd(world_state.dwellers, _elapsed_time, world_state.rooms, interp_dt)
	_hud.update_hud(world_state, _selected_room_id, _selected_dweller_id, int(Engine.get_frames_per_second()))


func _apply_room_lens(
	room_id: String,
	view: RoomBayView,
	rdata: Dictionary,
	power_state: String,
	cctv_on: bool,
	inf_eyes: bool,
	tapped: bool,
	avg_g: float = 0.0,
	g_cnt: int = 0
) -> void:
	if active_lens == RoomBayView.LENS_NORMAL:
		view.set_lens_state(RoomBayView.LENS_NORMAL, Color(0, 0, 0, 0), Color(0, 0, 0, 0), "")
		return
	var fill := Color(0.10, 0.25, 0.20, 0.14)
	var border := SiloUITheme.COL_OK
	var tag := ""
	match active_lens:
		RoomBayView.LENS_POWER:
			if power_state == WorldState.POWER_BLACKOUT:
				fill = Color(0.90, 0.16, 0.16, 0.26)
				border = SiloUITheme.COL_CRIT
				tag = "BLACKOUT"
			elif power_state == WorldState.POWER_BROWNOUT:
				fill = Color(0.95, 0.65, 0.16, 0.22)
				border = SiloUITheme.COL_WARN
				tag = "BROWNOUT"
			elif power_state == WorldState.POWER_EMERGENCY:
				fill = Color(0.96, 0.30, 0.20, 0.24)
				border = SiloUITheme.COL_CRIT
				tag = "EMERGENCY"
			else:
				tag = "POWERED"
		RoomBayView.LENS_WATER:
			var m: Dictionary = world_state.habitat.machines.get(room_id, {})
			if m.is_empty():
				fill = Color(0.10, 0.16, 0.20, 0.08)
				border = SiloUITheme.COL_BORDER_STEEL
				tag = "WATER %d%%" % int(round(world_state.habitat.water_air_pct))
			else:
				var w := float(m.get("wear", 0.0))
				border = SiloUITheme.COL_CRIT if w >= 70.0 else (SiloUITheme.COL_WARN if w >= 45.0 else SiloUITheme.COL_OK)
				fill = Color(border.r, border.g, border.b, 0.22)
				tag = "WEAR %d%% · %s" % [int(round(w)), str(m.get("role", "util")).to_upper()]
		RoomBayView.LENS_UNREST:
			border = SiloUITheme.metric_color(avg_g, false)
			fill = Color(border.r, border.g, border.b, 0.22)
			tag = "GRIEV %d%% (%d)" % [int(round(avg_g)), g_cnt]
		RoomBayView.LENS_CCTV:
			if cctv_on:
				border = SiloUITheme.COL_OK
				fill = Color(0.15, 0.65, 0.42, 0.14)
				tag = "CCTV LIVE"
			elif inf_eyes:
				border = SiloUITheme.COL_INTEL
				fill = Color(0.18, 0.72, 0.84, 0.18)
				tag = "HUMAN EYES · INF"
			else:
				border = SiloUITheme.COL_CUTAWAY_CRIT
				fill = Color(0.88, 0.14, 0.16, 0.24)
				tag = "BLIND SPOT"
		RoomBayView.LENS_INTEL:
			var locked := bool(rdata.get("door_locked", false))
			if tapped:
				border = SiloUITheme.COL_INTEL
				fill = Color(0.18, 0.78, 0.88, 0.22)
				tag = "WIRETAP ACTIVE"
			elif locked:
				border = SiloUITheme.COL_WARN
				fill = Color(0.92, 0.56, 0.16, 0.20)
				tag = "DOOR SEALED"
			else:
				border = SiloUITheme.COL_BORDER_STEEL
				fill = Color(0.08, 0.12, 0.16, 0.08)
				tag = "SUSP %d%%" % int(round(world_state.habitat.it_suspicion))
	view.set_lens_state(active_lens, fill, border, tag)


func _compute_shift_ambient(phase: float) -> Color:
	var lcfg: Dictionary = sim_config.get("lighting", {})
	var c_work := _arr_to_color(lcfg.get("work_shift_ambient", [0.44, 0.48, 0.54, 1.0]))
	var c_eve := _arr_to_color(lcfg.get("evening_rush_ambient", [0.39, 0.38, 0.44, 1.0]))
	var c_night := _arr_to_color(lcfg.get("night_maintenance_ambient", [0.28, 0.32, 0.39, 1.0]))
	var base := c_work
	if phase < 0.45:
		var t := smoothstep(0.0, 0.45, phase)
		base = c_night.lerp(c_work, clampf(t * 2.5, 0.0, 1.0))
	elif phase < 0.75:
		var t := smoothstep(0.45, 0.75, phase)
		base = c_work.lerp(c_eve, t)
	else:
		var t := smoothstep(0.75, 1.0, phase)
		base = c_eve.lerp(c_night, t)
	var mob_lift := float(lcfg.get("mobile_ambient_boost", 0.14)) if (touch_mode or OS.has_feature("mobile") or OS.has_feature("android")) else 0.0
	return Color(
		clampf((base.r + mob_lift) * brightness_scale, 0.0, 0.92),
		clampf((base.g + mob_lift) * brightness_scale, 0.0, 0.92),
		clampf((base.b + mob_lift) * brightness_scale, 0.0, 0.92),
		1.0
	)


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


func _get_right_hud_width() -> float:
	if _hud == null or _hud.inspector == null or _hud.inspector.visible:
		return 622.0
	return 54.0


func _compute_overview_target() -> Dictionary:
	var vp_size := get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = Vector2(1600.0, 900.0)
	var right_hud_w := _get_right_hud_width()
	var top_hud_h := 80.0
	var usable_w := maxf(vp_size.x - right_hud_w, 320.0)
	var usable_h := maxf(vp_size.y - top_hud_h, 300.0)
	var zoom_x := (usable_w * 0.90) / maxf(_shaft_rect.size.x + 520.0, 1.0)
	var zoom_y := (usable_h * 0.91) / maxf(_shaft_rect.size.y + 620.0, 1.0)
	var z := clampf(minf(zoom_x, zoom_y), 0.11, 0.55)
	var visual_center_x := _shaft_rect.get_center().x - 183.0
	var pan_x := (right_hud_w * 0.5) / z
	var pan_y := -(top_hud_h * 0.5) / z
	return {
		"center": Vector2(visual_center_x + pan_x, _shaft_rect.get_center().y + pan_y),
		"zoom": z,
	}


func _focus_room(room_id: String) -> void:
	if not _room_rect_map.has(room_id):
		return
	_selected_dweller_id = -1
	_crowd_renderer.set_selected_dweller(-1)
	_set_selected_room(room_id)
	_hud.open_tab(InspectorPanel.TAB_INSPECT)
	var rect: Rect2 = _room_rect_map[room_id]
	var z := 0.34 if rect.size.x > 2400.0 else (0.44 if rect.size.x > 1800.0 else 0.68)
	var pan_x := (_get_right_hud_width() * 0.5) / z
	var pan_y := -(80.0 * 0.5) / z
	_camera.fly_to(rect.get_center() + Vector2(pan_x, pan_y), z)


func _focus_dweller(dweller_id: int) -> void:
	if dweller_id < 0 or dweller_id >= world_state.dwellers.count:
		return
	_selected_dweller_id = dweller_id
	_crowd_renderer.set_selected_dweller(dweller_id)
	var pos := _crowd_renderer.get_citizen_world_pos(dweller_id)
	if pos == Vector2.ZERO:
		var rid := world_state.dwellers.room_ids[world_state.dwellers.current_room_idx[dweller_id]]
		if _room_rect_map.has(rid):
			pos = (_room_rect_map[rid] as Rect2).get_center()
	_hud.open_tab(InspectorPanel.TAB_INSPECT)
	var z := 0.78
	var pan_x := (_get_right_hud_width() * 0.5) / z
	var pan_y := -(80.0 * 0.5) / z
	_camera.fly_to(pos + Vector2(pan_x, pan_y), z)


func _pick_room_at_world(world_pos: Vector2) -> String:
	for room_id in _room_views.keys():
		var view: RoomBayView = _room_views[room_id]
		if view.get_world_rect().has_point(world_pos):
			return room_id
	return ""


func _fly_to_overview() -> void:
	var ov := _compute_overview_target()
	_overview_center = ov["center"]
	_overview_zoom = ov["zoom"]
	_camera.fly_to(_overview_center, _overview_zoom)


func _fly_to_level(level_num: int) -> void:
	if _level_centers_y.has(level_num):
		var target_z := 0.34 if level_num >= 9 else 0.44
		var target_y := float(_level_centers_y[level_num])
		if level_num == 9 and _level_centers_y.has(10):
			target_y = (float(_level_centers_y[9]) + float(_level_centers_y[10])) * 0.5
		var pan_x := (_get_right_hud_width() * 0.5) / target_z
		var pan_y := -(80.0 * 0.5) / target_z
		_camera.fly_to(Vector2(pan_x, target_y + pan_y), target_z)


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
