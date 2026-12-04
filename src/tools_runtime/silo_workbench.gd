class_name SiloWorkbench
extends Node2D
## Shared Runtime Visual Authoring Workbench & Sim Lab (ADR-031).
## Reuses CutawayLayoutBuilder, RoomBayView, SpineShaftView, EquipmentNodeView, NetworkGraphOverlay,
## CrowdRenderer, and CutawayCamera with zero duplicated rendering logic.

const DEFAULT_BLUEPRINT_PATH := "res://data/blueprints/testbed_subsector_06.json"
const SIM_CONFIG_PATH := "res://data/sim_config.json"
const BALANCE_CONFIG_PATH := "res://data/balance_config.json"

const TOOL_SELECT := "select"
const TOOL_ADD_ROOM := "add_room"
const TOOL_PLACE_EQ := "place_eq"
const TOOL_WIRE_POWER := "wire_power"
const TOOL_WIRE_DATA := "wire_data"
const TOOL_DELETE := "delete"

var service: BlueprintService
var catalog: EquipmentCatalog
var world_state: WorldState
var test_run_active: bool = false
var active_tool: String = TOOL_SELECT
var selected_room_id: String = ""
var selected_eq_id: String = ""

var _sim_cfg: Dictionary = {}
var _bal_cfg: Dictionary = {}
var _light_tex: Texture2D
var _unshaded_add_mat: CanvasItemMaterial

var _ambient_modulate: CanvasModulate
var _cutaway_root: Node2D
var _grid_overlay: GridSnapOverlay
var _net_overlay: NetworkGraphOverlay
var _crowd_renderer: CrowdRenderer
var _camera: CutawayCamera

var _room_views: Dictionary = {}
var _room_rect_map: Dictionary = {}
var _equipment_views: Dictionary = {}
var _door_records: Array[Dictionary] = []
var _doors_overlay: CutawayDoorsOverlay
var _spine_view: SpineShaftView
var _shaft_rect: Rect2 = Rect2()
var _outer_rect: Rect2 = Rect2()

var _ui_layer: CanvasLayer
var _toolbar: WorkbenchToolbar
var _panel: WorkbenchPanel
var _scenario_drawer: ScenarioEditorDrawer
var scenario_drawer_open: bool = false

var _elapsed: float = 0.0
var _left_pressed: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO
var _hovered_eq_id: String = ""


func _ready() -> void:
	_sim_cfg = _load_json(SIM_CONFIG_PATH)
	_bal_cfg = _load_json(BALANCE_CONFIG_PATH)
	catalog = EquipmentCatalog.load_from_file()
	service = BlueprintService.new(catalog)
	service.load_from_file(DEFAULT_BLUEPRINT_PATH)

	_light_tex = CutawayLayoutBuilder.create_radial_light_texture()
	_unshaded_add_mat = CutawayLayoutBuilder.create_unshaded_add_material()

	_ambient_modulate = CanvasModulate.new()
	_ambient_modulate.name = "AmbientModulate"
	_ambient_modulate.color = Color(0.54, 0.58, 0.64, 1.0)
	add_child(_ambient_modulate)

	_cutaway_root = Node2D.new()
	_cutaway_root.name = "CutawayRoot"
	add_child(_cutaway_root)

	_grid_overlay = GridSnapOverlay.new()
	_grid_overlay.name = "GridSnapOverlay"
	add_child(_grid_overlay)

	_net_overlay = NetworkGraphOverlay.new()
	_net_overlay.name = "NetworkGraphOverlay"
	add_child(_net_overlay)

	_camera = CutawayCamera.new()
	_camera.name = "CutawayCamera"
	add_child(_camera)
	_camera.make_current()

	_build_ui()
	_rebuild_cutaway(true)
	if not _equipment_views.is_empty():
		var first_eq := ""
		for eid in _equipment_views.keys():
			if str(eid).find("scrubber") != -1 or str(eid).find("pump") != -1:
				first_eq = str(eid)
				break
		if first_eq.is_empty():
			first_eq = str(_equipment_views.keys()[0])
		select_equipment(first_eq)
	_refresh_panel()


func _build_ui() -> void:
	var is_mobile := OS.has_feature("mobile") or OS.has_feature("android")
	SiloUITheme.touch_mode = is_mobile

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "WorkbenchUI"
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = SiloUITheme.build_theme()
	_ui_layer.add_child(root)

	# Top Workbench / Sim Lab Toolbar
	_toolbar = WorkbenchToolbar.new()
	root.add_child(_toolbar)
	_toolbar.back_requested.connect(func() -> void:
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/title_stage.tscn")
	)
	_toolbar.tool_selected.connect(set_active_tool)
	_toolbar.blueprint_cycle_requested.connect(_cycle_blueprint)
	_toolbar.scenario_drawer_toggled.connect(func() -> void: set_scenario_drawer_open(not scenario_drawer_open))
	_toolbar.undo_requested.connect(_do_undo)
	_toolbar.redo_requested.connect(_do_redo)
	_toolbar.save_requested.connect(_do_save)
	_toolbar.test_run_toggled.connect(func() -> void:
		if test_run_active:
			exit_test_run()
		else:
			enter_test_run()
	)
	_toolbar.pause_toggled.connect(func() -> void:
		if world_state != null:
			world_state.enqueue_command(WorldState.CMD_TOGGLE_PAUSE)
	)
	_toolbar.step_once_requested.connect(func() -> void:
		if world_state != null:
			world_state.clock.set_paused(false)
			world_state.step_fixed(WorldState.FIXED_STEP_SECONDS)
			world_state.clock.set_paused(true)
			_refresh_live_visuals(0.0)
	)
	_toolbar.speed_selected.connect(func(sv: float) -> void:
		if world_state != null:
			world_state.clock.set_paused(false)
			world_state.clock.set_speed(sv)
	)
	_toolbar.toggle_power_overlay.connect(func() -> void:
		_net_overlay.show_power_graph = not _net_overlay.show_power_graph
		_net_overlay.queue_redraw()
	)
	_toolbar.toggle_air_overlay.connect(func() -> void:
		_net_overlay.show_air_overlay = not _net_overlay.show_air_overlay
		_net_overlay.queue_redraw()
	)

	# Right-Side Contextual Panel
	_panel = WorkbenchPanel.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -410.0
	_panel.offset_top = 58.0
	root.add_child(_panel)
	_panel.diagnostic_focus_requested.connect(_on_diagnostic_focus)
	_panel.delete_selected_requested.connect(_delete_selected)
	_panel.sim_command_requested.connect(_on_sim_command)
	_panel.demo_seal_fault_requested.connect(trigger_demo_seal_fault)
	_panel.room_template_selected.connect(func(_t: String) -> void: _refresh_panel())
	_panel.equipment_def_selected.connect(func(_d: String) -> void: _refresh_panel())

	# Scenario Editor Drawer (swaps cleanly with right Inspector when SCENARIO button is toggled)
	_scenario_drawer = ScenarioEditorDrawer.new()
	_scenario_drawer.anchor_left = 1.0
	_scenario_drawer.anchor_right = 1.0
	_scenario_drawer.anchor_top = 0.0
	_scenario_drawer.anchor_bottom = 1.0
	_scenario_drawer.offset_left = -410.0
	_scenario_drawer.offset_top = 58.0
	_scenario_drawer.visible = false
	root.add_child(_scenario_drawer)
	_scenario_drawer.scenario_blueprint_requested.connect(func(bp_path: String) -> void: load_blueprint_file(bp_path))
	_scenario_drawer.test_scenario_requested.connect(func(sc_dict: Dictionary) -> void: enter_test_run_scenario(sc_dict))
	_scenario_drawer.play_live_requested.connect(func(sc_path: String, role_id: String) -> void:
		VerticalSliceStage.pending_scenario_path = sc_path
		VerticalSliceStage.pending_role_id = role_id
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/vertical_slice_stage.tscn")
	)
	_scenario_drawer.status_message.connect(func(msg: String, col: Color) -> void:
		_panel.set_status_message(msg, col)
	)
	set_active_tool(TOOL_SELECT)


func _rebuild_cutaway(reset_camera: bool = false) -> void:
	for c in _cutaway_root.get_children():
		c.queue_free()
	_room_views.clear()
	_room_rect_map.clear()
	_equipment_views.clear()
	_door_records.clear()

	var built := CutawayLayoutBuilder.build_cutaway(_cutaway_root, service.blueprint, catalog, _light_tex, _unshaded_add_mat)
	_spine_view = built["spine_view"]
	_doors_overlay = built["doors_overlay"]
	_room_views = built["room_views"]
	_room_rect_map = built["room_rect_map"]
	_equipment_views = built["equipment_views"]
	_door_records = built["door_records"]
	_shaft_rect = built["shaft_rect"]
	_outer_rect = built["outer_rect"]

	var spine_w := float((service.blueprint.get("grid", {}) as Dictionary).get("spine_width", 768.0))
	_grid_overlay.configure(service.blueprint, _room_rect_map)
	_net_overlay.bind_scene(_equipment_views, _room_rect_map, spine_w)
	_net_overlay.set_blueprint_edges(service.blueprint)

	if reset_camera:
		var ov := _compute_overview_target()
		_camera.configure_bounds(_outer_rect, ov["center"], ov["zoom"])
	_sync_selection_visuals()
	_update_title()


func load_blueprint_file(bp_path: String) -> Dictionary:
	if test_run_active:
		exit_test_run()
	var res := service.load_from_file(bp_path)
	if not bool(res.get("ok", false)):
		_panel.set_status_message(str(res.get("error", "Blueprint load failed.")), SiloUITheme.COL_CRIT)
		return res
	selected_eq_id = ""
	selected_room_id = ""
	_rebuild_cutaway(true)
	if not _equipment_views.is_empty():
		var first_eq := ""
		for eid in _equipment_views.keys():
			if str(eid).find("scrubber") != -1 or str(eid).find("pump") != -1:
				first_eq = str(eid)
				break
		if first_eq.is_empty():
			first_eq = str(_equipment_views.keys()[0])
		select_equipment(first_eq)
	_panel.invalidate_cache()
	_panel.set_status_message("Loaded blueprint '%s'." % str(service.blueprint.get("silo_name", bp_path.get_file())), SiloUITheme.COL_INTEL)
	_refresh_panel()
	if _scenario_drawer != null and scenario_drawer_open:
		_scenario_drawer.bind_context(service, catalog)
	return res


func _cycle_blueprint() -> void:
	var paths := ScenarioSchema.list_blueprint_paths(true)
	if paths.is_empty():
		return
	var cur_idx := paths.find(service.source_path)
	var next_path := paths[(cur_idx + 1) % paths.size()]
	load_blueprint_file(next_path)


func set_scenario_drawer_open(open: bool) -> void:
	if test_run_active and open:
		return
	scenario_drawer_open = open
	if _scenario_drawer != null:
		_scenario_drawer.visible = open
		if open:
			_scenario_drawer.bind_context(service, catalog)
	if _panel != null:
		_panel.visible = not open
	if _toolbar != null:
		_toolbar.set_scenario_drawer_open(open)


func enter_test_run_scenario(sc_raw: Dictionary) -> Dictionary:
	var sc := ScenarioSchema.normalize_scenario(sc_raw)
	var bp_path := str(sc.get("blueprint_path", ""))
	if not bp_path.is_empty() and bp_path != service.source_path and FileAccess.file_exists(bp_path):
		load_blueprint_file(bp_path)
	var res := enter_test_run(int(sc.get("default_seed", 6001)), int(sc.get("population", 48)))
	if not bool(res.get("ok", false)) or world_state == null:
		return res
	world_state.active_scenario_id = str(sc.get("scenario_id", ""))
	world_state.sys_campaign.configure(sc, world_state)
	for ov_raw in sc.get("initial_overrides", []):
		if not (ov_raw is Dictionary):
			continue
		var ov := ov_raw as Dictionary
		var cmd := str(ov.get("cmd", ""))
		var auth := str(ov.get("authority", "scenario_init"))
		var pl: Dictionary = (ov.get("payload", {}) as Dictionary).duplicate(true)
		pl["authority"] = auth
		if not cmd.is_empty():
			world_state.command_bus.enqueue(cmd, pl, {"role_id": "dev_lab", "authority": auth})
	world_state.command_bus.process_all()
	world_state.power_net.solve(0.0, world_state.equipment, world_state.rooms, world_state.room_order)
	world_state.data_net.solve(world_state.equipment, world_state.rooms, world_state.room_order)
	SystemicOps.track_causal_events(world_state)
	world_state.knowledge.update_from_world(world_state, 0.0)
	_panel.set_status_message("Sim Lab running scenario '%s' (Seed #%d, %d dwellers)." % [str(sc.get("title", "")), int(sc["default_seed"]), world_state.dwellers.count], SiloUITheme.COL_OK)
	_refresh_live_visuals(0.0)
	return {"ok": true, "scenario_id": world_state.active_scenario_id}


func enter_test_run(seed_val: int = 6001, pop_target: int = 48) -> Dictionary:
	var val := service.validate(true)
	if not bool(val["ok"]):
		_panel.set_status_message("Cannot launch TEST RUN: fix %d validation error(s) first." % int(val["error_count"]), SiloUITheme.COL_CRIT)
		_refresh_panel()
		return {"ok": false, "validation": val}

	if scenario_drawer_open:
		set_scenario_drawer_open(false)
	if world_state != null:
		world_state.dispose()
	world_state = WorldState.new(seed_val)
	world_state.load_blueprint(service.blueprint, catalog, _sim_cfg, _bal_cfg, maxi(pop_target, 12), true)

	test_run_active = true
	_net_overlay.wire_active = false
	_net_overlay.show_ports = false
	_net_overlay.show_power_graph = true
	_net_overlay.show_air_overlay = true
	_grid_overlay.active = false

	if _crowd_renderer != null and is_instance_valid(_crowd_renderer):
		_crowd_renderer.queue_free()
	_crowd_renderer = CrowdRenderer.new()
	_crowd_renderer.name = "WorkbenchCrowd"
	_cutaway_root.add_child(_crowd_renderer)
	_crowd_renderer.setup(world_state.room_order, _room_rect_map, world_state.rooms, _spine_view, maxi(world_state.dwellers.count, 48))

	_toolbar.set_test_run_mode(true)
	_panel.invalidate_cache()
	_panel.set_status_message("Live Sim Lab running (Seed #%d, 48 dwellers). Click any equipment or trigger a Seal Fault." % seed_val, SiloUITheme.COL_OK)
	_refresh_live_visuals(0.0)
	return {"ok": true}


func exit_test_run() -> void:
	test_run_active = false
	if _crowd_renderer != null and is_instance_valid(_crowd_renderer):
		_crowd_renderer.queue_free()
		_crowd_renderer = null
	if world_state != null:
		world_state.dispose()
		world_state = null
	_toolbar.set_test_run_mode(false)
	_grid_overlay.active = true
	_net_overlay.show_ports = (active_tool == TOOL_WIRE_POWER or active_tool == TOOL_WIRE_DATA)
	_net_overlay.set_blueprint_edges(service.blueprint)
	_rebuild_cutaway(false)
	_panel.invalidate_cache()
	_panel.set_status_message("Returned cleanly to Edit Mode.", SiloUITheme.COL_INTEL)
	_refresh_panel()


func trigger_demo_seal_fault() -> void:
	if not test_run_active or world_state == null:
		return
	var target_eq := world_state.get_primary_fault_target()
	if target_eq.is_empty():
		for iid in world_state.equipment.order:
			if float(world_state.equipment.instances[iid]["air_scrub_output"]) > 0.0:
				target_eq = iid
				break
	if not target_eq.is_empty():
		world_state.enqueue_command(WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": target_eq, "comp_id": "impeller_seal", "health": 5.0})
		select_equipment(target_eq)
		_panel.set_status_message("Injected impeller_seal fault on %s! Watch overload -> breaker trip -> room blackout & air drop." % target_eq, SiloUITheme.COL_CRIT)


func set_active_tool(tool_id: String) -> void:
	active_tool = tool_id
	_net_overlay.wire_active = false
	_net_overlay.wire_from_port = {}
	_net_overlay.show_ports = (tool_id == TOOL_WIRE_POWER or tool_id == TOOL_WIRE_DATA)
	_net_overlay.show_data_graph = (tool_id == TOOL_WIRE_DATA)
	_net_overlay.wire_network = "data" if tool_id == TOOL_WIRE_DATA else "power"
	_grid_overlay.show_empty_slots = (tool_id == TOOL_ADD_ROOM)
	_grid_overlay.show_subgrid_room_id = ""
	_toolbar.set_active_tool_visual(tool_id)
	_grid_overlay.queue_redraw()
	_net_overlay.queue_redraw()
	_panel.invalidate_cache()
	_refresh_panel()


func select_equipment(eq_id: String) -> void:
	selected_eq_id = eq_id
	if _equipment_views.has(eq_id):
		selected_room_id = (_equipment_views[eq_id] as EquipmentNodeView).room_id
	_sync_selection_visuals()
	_panel.invalidate_cache()
	_refresh_panel()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.25) if DisplayServer.get_name() != "headless" else delta
	_elapsed += dt
	if test_run_active and world_state != null:
		world_state.step_fixed(dt)
		_refresh_live_visuals(dt)
	else:
		_update_edit_hover()
		_net_overlay.update_edit_time(_elapsed)


func _refresh_live_visuals(_dt: float) -> void:
	if world_state == null:
		return
	for rid in _room_views.keys():
		var view: RoomBayView = _room_views[rid]
		var rdata := world_state.get_room(rid)
		var pstate := world_state.get_room_power_state(rid)
		var locked := bool(rdata.get("door_locked", false))
		view.update_lighting(pstate, _elapsed, VaultAndCrises.CRISIS_NONE, false, true, false, 0.0, 0.0, locked)
	for iid in _equipment_views.keys():
		var ev: EquipmentNodeView = _equipment_views[iid]
		ev.update_from_sim(world_state.equipment.get_instance(iid), _elapsed)
	_sync_door_locks()
	_net_overlay.update_from_world(world_state, _elapsed)
	if _crowd_renderer != null and is_instance_valid(_crowd_renderer):
		var interp_dt := 0.0 if world_state.clock.paused else world_state.sim_accumulator
		_crowd_renderer.update_crowd(world_state.dwellers, _elapsed, world_state.rooms, interp_dt)
	_panel.refresh_sim_lab(world_state, selected_room_id, selected_eq_id)


func _sync_door_locks() -> void:
	if world_state == null or _doors_overlay == null:
		return
	var changed := false
	for d in _door_records:
		var ra := str(d.get("room_a", ""))
		var rb := str(d.get("room_b", ""))
		var should_lock := world_state.is_room_door_locked(ra) or world_state.is_room_door_locked(rb)
		if bool(d.get("locked", false)) != should_lock:
			d["locked"] = should_lock
			changed = true
	if changed:
		_doors_overlay.set_doorways(_door_records)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_Z and ke.ctrl_pressed and not test_run_active:
			_do_undo()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_Y and ke.ctrl_pressed and not test_run_active:
			_do_redo()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_ESCAPE:
			_net_overlay.wire_active = false
			_net_overlay.wire_from_port = {}
			_net_overlay.queue_redraw()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_SPACE and test_run_active and world_state != null:
			world_state.enqueue_command(WorldState.CMD_TOGGLE_PAUSE)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_left_pressed = true
				_left_press_pos = mb.position
			elif _left_pressed:
				_left_pressed = false
				if mb.position.distance_to(_left_press_pos) < 16.0 and not _camera.is_gesture_active():
					_handle_world_click(get_global_mouse_position())
					get_viewport().set_input_as_handled()


func _handle_world_click(wpos: Vector2) -> void:
	if test_run_active:
		var peq := _pick_equipment_at_world(wpos)
		if not peq.is_empty():
			select_equipment(peq)
			return
		var pr := _pick_room_at_world(wpos)
		if not pr.is_empty():
			selected_room_id = pr
			selected_eq_id = ""
			_sync_selection_visuals()
			_panel.invalidate_cache()
			_refresh_panel()
		return

	match active_tool:
		TOOL_ADD_ROOM:
			var cell := _grid_overlay.pick_empty_cell_at_world(wpos)
			if bool(cell.get("ok", false)):
				var rid := service.generate_unique_room_id("r_%s" % _panel.active_room_template.substr(0, 4))
				var res := service.add_room(rid, int(cell["level"]), str(cell["wing"]), int(cell["slot"]), _panel.active_room_template)
				if bool(res["ok"]):
					selected_room_id = rid
					selected_eq_id = ""
					_rebuild_cutaway(false)
					_panel.set_status_message("Added room '%s' at L%02d %s." % [rid, int(cell["level"]), str(cell["wing"])], SiloUITheme.COL_OK)
				else:
					_panel.set_status_message(str(res.get("error", "")), SiloUITheme.COL_CRIT)
				_refresh_panel()
		TOOL_PLACE_EQ:
			var rid := _pick_room_at_world(wpos)
			if not rid.is_empty():
				var rect: Rect2 = _room_rect_map[rid]
				var lx := clampf((wpos.x - rect.get_center().x) / maxf(rect.size.x, 1.0), -0.38, 0.38)
				var ly := clampf((wpos.y - rect.get_center().y) / maxf(rect.size.y, 1.0), -0.32, 0.28)
				var iid := service.generate_unique_equipment_id(_panel.active_eq_def)
				var res := service.place_equipment(iid, _panel.active_eq_def, rid, [lx, ly])
				if bool(res["ok"]):
					selected_eq_id = iid
					selected_room_id = rid
					_rebuild_cutaway(false)
					_panel.set_status_message("Placed %s in %s." % [iid, rid], SiloUITheme.COL_OK)
				else:
					_panel.set_status_message(str(res.get("error", "")), SiloUITheme.COL_CRIT)
				_refresh_panel()
		TOOL_WIRE_POWER, TOOL_WIRE_DATA:
			var net := "data" if active_tool == TOOL_WIRE_DATA else "power"
			var port := _net_overlay.pick_port_at_world(wpos, 28.0 / maxf(_camera.zoom.x, 0.35), net)
			if port.is_empty():
				_net_overlay.wire_active = false
				_net_overlay.wire_from_port = {}
				_net_overlay.queue_redraw()
				return
			if not _net_overlay.wire_active:
				if str(port["dir"]) != "out":
					_panel.set_status_message("Start wiring from an OUT port socket (power_out / data_out).", SiloUITheme.COL_WARN)
					return
				_net_overlay.wire_active = true
				_net_overlay.wire_from_port = port
				_panel.set_status_message("Wiring %s:%s -> pick target IN port..." % [str(port["eq_id"]), str(port["port_id"])], SiloUITheme.COL_INTEL)
			else:
				var fp := _net_overlay.wire_from_port
				var res := service.connect_ports(net, str(fp["eq_id"]), str(fp["port_id"]), str(port["eq_id"]), str(port["port_id"]))
				_net_overlay.wire_active = false
				_net_overlay.wire_from_port = {}
				if bool(res["ok"]):
					_net_overlay.set_blueprint_edges(service.blueprint)
					_panel.set_status_message("Wired %s edge %s." % [net.to_upper(), str(res["edge_id"])], SiloUITheme.COL_OK)
				else:
					_panel.set_status_message(str(res.get("error", "")), SiloUITheme.COL_CRIT)
				_panel.invalidate_cache()
				_refresh_panel()
		TOOL_DELETE:
			var peq := _pick_equipment_at_world(wpos)
			if not peq.is_empty():
				selected_eq_id = peq
				_delete_selected()
				return
			var pr := _pick_room_at_world(wpos)
			if not pr.is_empty():
				selected_room_id = pr
				selected_eq_id = ""
				_delete_selected()
		_:
			var peq := _pick_equipment_at_world(wpos)
			if not peq.is_empty():
				select_equipment(peq)
				return
			var pr := _pick_room_at_world(wpos)
			if not pr.is_empty():
				selected_room_id = pr
				selected_eq_id = ""
				_sync_selection_visuals()
				_panel.invalidate_cache()
				_refresh_panel()


func _update_edit_hover() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var wpos := get_global_mouse_position()
	if active_tool == TOOL_ADD_ROOM:
		_grid_overlay.set_hovered_cell(_grid_overlay.pick_empty_cell_at_world(wpos))
	elif active_tool == TOOL_PLACE_EQ:
		_grid_overlay.show_subgrid_room_id = _pick_room_at_world(wpos)
		_grid_overlay.queue_redraw()
	elif active_tool == TOOL_WIRE_POWER or active_tool == TOOL_WIRE_DATA:
		var net := "data" if active_tool == TOOL_WIRE_DATA else "power"
		_net_overlay.wire_cursor_world = wpos
		var hp := _net_overlay.pick_port_at_world(wpos, 28.0 / maxf(_camera.zoom.x, 0.35), net)
		_net_overlay.wire_hover_port = hp
		if _net_overlay.wire_active and not hp.is_empty():
			var fp := _net_overlay.wire_from_port
			var c := catalog.are_ports_compatible(str(fp["def_id"]), str(fp["port_id"]), str(hp["def_id"]), str(hp["port_id"]), net)
			_net_overlay.wire_hover_compat = bool(c["ok"]) and str(fp["eq_id"]) != str(hp["eq_id"])
		else:
			_net_overlay.wire_hover_compat = false

	var next_eq := _pick_equipment_at_world(wpos)
	if next_eq != _hovered_eq_id:
		if _equipment_views.has(_hovered_eq_id):
			(_equipment_views[_hovered_eq_id] as EquipmentNodeView).set_hovered(false)
		_hovered_eq_id = next_eq
		if _equipment_views.has(_hovered_eq_id):
			(_equipment_views[_hovered_eq_id] as EquipmentNodeView).set_hovered(true)


func _delete_selected() -> void:
	if test_run_active:
		return
	if not selected_eq_id.is_empty():
		var res := service.delete_equipment(selected_eq_id)
		if bool(res["ok"]):
			_panel.set_status_message("Deleted equipment %s." % selected_eq_id, SiloUITheme.COL_WARN)
			selected_eq_id = ""
			_rebuild_cutaway(false)
	elif not selected_room_id.is_empty():
		var res := service.delete_room(selected_room_id)
		if bool(res["ok"]):
			_panel.set_status_message("Deleted room %s." % selected_room_id, SiloUITheme.COL_WARN)
			selected_room_id = ""
			_rebuild_cutaway(false)
	_panel.invalidate_cache()
	_refresh_panel()


func _do_undo() -> void:
	if not test_run_active and service.undo():
		_rebuild_cutaway(false)
		_panel.set_status_message("Undid last blueprint edit.", SiloUITheme.COL_INTEL)
		_panel.invalidate_cache()
		_refresh_panel()


func _do_redo() -> void:
	if not test_run_active and service.redo():
		_rebuild_cutaway(false)
		_panel.set_status_message("Redid blueprint edit.", SiloUITheme.COL_INTEL)
		_panel.invalidate_cache()
		_refresh_panel()


func _do_save() -> void:
	var res := service.save_to_file("", true)
	if bool(res["ok"]):
		_update_title()
		_panel.set_status_message("Saved canonical JSON (%s)." % str(res["hash"]).substr(0, 10), SiloUITheme.COL_OK)
	else:
		_panel.set_status_message(str(res.get("error", "Save failed.")), SiloUITheme.COL_CRIT)
	_panel.invalidate_cache()
	_refresh_panel()


func _on_sim_command(cmd_type: String, payload: Dictionary) -> void:
	if test_run_active and world_state != null:
		world_state.enqueue_command(cmd_type, payload)
		world_state.step_fixed(0.0)
		_refresh_live_visuals(0.0)


func _on_diagnostic_focus(room_id: String, entity_id: String) -> void:
	if _equipment_views.has(entity_id):
		select_equipment(entity_id)
		_camera.fly_to((_equipment_views[entity_id] as EquipmentNodeView).global_position + Vector2(180.0, 0.0), 0.72)
	elif _room_rect_map.has(room_id):
		selected_room_id = room_id
		selected_eq_id = ""
		_sync_selection_visuals()
		_camera.fly_to((_room_rect_map[room_id] as Rect2).get_center() + Vector2(180.0, 0.0), 0.56)
		_panel.invalidate_cache()
		_refresh_panel()


func _refresh_panel() -> void:
	if _panel == null:
		return
	if test_run_active:
		_panel.refresh_sim_lab(world_state, selected_room_id, selected_eq_id)
	else:
		_panel.refresh_edit_mode(active_tool, service, service.validate(true), selected_room_id, selected_eq_id)


func _sync_selection_visuals() -> void:
	for rid in _room_views.keys():
		(_room_views[rid] as RoomBayView).set_selected(rid == selected_room_id)
	for iid in _equipment_views.keys():
		(_equipment_views[iid] as EquipmentNodeView).set_selected(iid == selected_eq_id)


func _update_title() -> void:
	if _toolbar != null:
		_toolbar.set_title(str(service.blueprint.get("silo_name", "BLUEPRINT")), service.dirty)


func _pick_equipment_at_world(wpos: Vector2) -> String:
	for iid in _equipment_views.keys():
		if (_equipment_views[iid] as EquipmentNodeView).get_world_hitbox().has_point(wpos):
			return iid
	return ""


func _pick_room_at_world(wpos: Vector2) -> String:
	for rid in _room_views.keys():
		if (_room_views[rid] as RoomBayView).get_world_rect().has_point(wpos):
			return rid
	return ""


func _compute_overview_target() -> Dictionary:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1600.0, 900.0)
	var usable_w := maxf(vp.x - 420.0, 320.0)
	var usable_h := maxf(vp.y - 72.0, 300.0)
	var zx := (usable_w * 0.88) / maxf(_shaft_rect.size.x + 420.0, 1.0)
	var zy := (usable_h * 0.88) / maxf(_shaft_rect.size.y + 420.0, 1.0)
	var z := clampf(minf(zx, zy), 0.14, 0.55)
	return {
		"center": _shaft_rect.get_center() + Vector2(205.0 / z, -28.0 / z),
		"zoom": z,
	}


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


func _exit_tree() -> void:
	if world_state != null:
		world_state.dispose()
