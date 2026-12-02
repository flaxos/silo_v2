class_name VerticalSliceStage
extends Node2D
## V3-2 Playable Asymmetric Two-Role Vertical Slice Stage (Human Fun Gate #1).
## Boots slice_subsector_06_fault.json on Seed 6001 and lets the player experience the exact same
## crisis as Chief Engineer (Power/Air Lenses + tactile Equipment Cutaway Workbench @ 0.25x slow-mo)
## OR as Head of IT (Epistemic Blind Spots + Data Lens + sparking Signal Traces + Disclosure Card).

const SCENARIO_PATH := "res://data/scenarios/slice_subsector_06_fault.json"
const SIM_CONFIG_PATH := "res://data/sim_config.json"
const BALANCE_CONFIG_PATH := "res://data/balance_config.json"
const SLICE_SAVE_PATH := "user://saves/v3_slice_slot.json"

var world_state: WorldState
var catalog: EquipmentCatalog
var selected_eq_id: String = ""
var selected_room_id: String = ""
var active_lens: String = "role_default" # "normal" | "power" | "air" | "data" | "role_default"

var _sim_cfg: Dictionary = {}
var _bal_cfg: Dictionary = {}
var _light_tex: Texture2D
var _unshaded_add_mat: CanvasItemMaterial

var _ambient_modulate: CanvasModulate
var _cutaway_root: Node2D
var _net_overlay: NetworkGraphOverlay
var _signal_overlay: SignalPulseOverlay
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
var _top_bar: PanelContainer
var _eng_role_btn: Button
var _it_role_btn: Button
var _obs_role_btn: Button
var _clock_lbl: Label
var _save_status_lbl: Label
var _speed_btns: Dictionary = {}
var _lens_btns: Dictionary = {}
var _drawer_toggle_btn: Button
var _role_panel: RoleSlicePanel
var _workbench_modal: EquipmentWorkbenchModal

var _elapsed: float = 0.0
var _ui_accum: float = 0.0
var _left_pressed: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO
var _hovered_eq_id: String = ""
var _last_trace_count: int = 0


func _ready() -> void:
	_sim_cfg = _load_json(SIM_CONFIG_PATH)
	_bal_cfg = _load_json(BALANCE_CONFIG_PATH)
	catalog = EquipmentCatalog.load_from_file()
	_light_tex = CutawayLayoutBuilder.create_radial_light_texture()
	_unshaded_add_mat = CutawayLayoutBuilder.create_unshaded_add_material()

	_ambient_modulate = CanvasModulate.new()
	_ambient_modulate.name = "AmbientModulate"
	_ambient_modulate.color = Color(0.56, 0.60, 0.66, 1.0)
	add_child(_ambient_modulate)

	_cutaway_root = Node2D.new()
	_cutaway_root.name = "CutawayRoot"
	add_child(_cutaway_root)

	_net_overlay = NetworkGraphOverlay.new()
	_net_overlay.name = "NetworkGraphOverlay"
	add_child(_net_overlay)

	_signal_overlay = SignalPulseOverlay.new()
	_signal_overlay.name = "SignalPulseOverlay"
	add_child(_signal_overlay)

	_camera = CutawayCamera.new()
	_camera.name = "CutawayCamera"
	add_child(_camera)
	_camera.make_current()

	_build_ui()
	start_role_scenario(KnowledgeStore.ROLE_ENG, 6001)


func start_role_scenario(role_id: String, seed_val: int = 6001) -> Dictionary:
	## Cleanly starts or restarts Sub-Sector 06 on the exact same seed as Chief Engineer or Head of IT!
	if _workbench_modal != null and _workbench_modal.visible:
		_workbench_modal.close_workbench()
	if world_state != null:
		world_state.dispose()

	world_state = WorldState.new(seed_val)
	var res := world_state.load_scenario(SCENARIO_PATH, role_id, seed_val, _sim_cfg, _bal_cfg)
	_last_trace_count = 0
	_rebuild_cutaway(true)
	_net_overlay.view_role_id = role_id
	_apply_lens("role_default")

	if role_id == KnowledgeStore.ROLE_ENG or role_id == KnowledgeStore.ROLE_OBSERVER:
		selected_eq_id = "eq_scrubber_01"
		selected_room_id = "r_scrubber_bay"
	else:
		selected_eq_id = "eq_relay_l03"
		selected_room_id = "r_breaker_room"
		# Immediately fire a live diagnostic trace showing the crimson broken hop at Spine Data Relay!
		call_deferred("trace_signal_to", "eq_scrubber_01")

	if _save_status_lbl != null:
		_save_status_lbl.text = ""
	_sync_role_buttons()
	_refresh_visuals(0.0)
	_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
	return res


func save_slice_snapshot(path: String = SLICE_SAVE_PATH) -> bool:
	if world_state == null:
		return false
	var ok := SaveManager.save_to_file(world_state, path)
	if _save_status_lbl != null:
		_save_status_lbl.text = "SAVED v2" if ok else "SAVE ERR"
		_save_status_lbl.add_theme_color_override("font_color", SiloUITheme.COL_OK if ok else SiloUITheme.COL_CRIT)
	return ok


func load_slice_snapshot(path: String = SLICE_SAVE_PATH) -> bool:
	if world_state == null:
		return false
	var ok := SaveManager.load_from_file(world_state, path)
	if ok:
		_net_overlay.view_role_id = world_state.active_role_id
		_sync_role_buttons()
		_refresh_visuals(0.0)
		_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
		if _workbench_modal.visible:
			_workbench_modal.refresh(world_state)
	if _save_status_lbl != null:
		_save_status_lbl.text = "LOADED v2" if ok else "NO SAVE"
		_save_status_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL if ok else SiloUITheme.COL_WARN)
	return ok


func open_equipment_workbench(eq_id: String) -> void:
	if world_state == null or world_state.active_role_id != KnowledgeStore.ROLE_ENG:
		return
	if _workbench_modal != null and world_state.equipment.instances.has(eq_id):
		selected_eq_id = eq_id
		_workbench_modal.open_for_equipment(world_state, eq_id)


func close_equipment_workbench() -> void:
	if _workbench_modal != null and _workbench_modal.visible:
		_workbench_modal.close_workbench()


func trace_signal_to(target_id: String) -> Dictionary:
	if world_state == null or not world_state.blueprint_mode:
		return {}
	var trace := world_state.data_net.get_signal_trace(target_id, world_state.equipment)
	var hops: Array[String] = []
	for h in trace.get("path_eq_ids", []):
		hops.append(str(h))
	var pts := _net_overlay.build_traced_polyline(hops)
	if pts.size() >= 2:
		var ok := bool(trace.get("reachable", false))
		var col := SiloUITheme.COL_INTEL if ok else SiloUITheme.COL_CRIT
		var tag := "LINK LIVE" if ok else "SIGNAL LOST @ %s" % str(trace.get("failed_at_eq_id", "LINK")).to_upper()
		_signal_overlay.emit_traced_pulse(pts, col, not ok, tag)
	return trace


func _build_ui() -> void:
	var is_mobile := OS.has_feature("mobile") or OS.has_feature("android")
	SiloUITheme.touch_mode = is_mobile

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "SliceUI"
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = SiloUITheme.build_theme()
	_ui_layer.add_child(root)

	# Top Bar: Navigation + Same-Seed Role Fork + Speed/Slow-Mo
	_top_bar = PanelContainer.new()
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_bottom = SiloUITheme.btn_h(56.0) + 12.0
	_top_bar.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 1, 0, 10, 6))
	root.add_child(_top_bar)

	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 6)
	_top_bar.add_child(tb)

	var b_back := SiloUITheme.make_btn("← SILO-09", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "Return to canonical SILO-09 cutaway.")
	b_back.pressed.connect(func() -> void:
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/silo_stage.tscn")
	)
	tb.add_child(b_back)

	_eng_role_btn = SiloUITheme.make_btn("CHIEF ENGINEER", SiloUITheme.COL_AMBER_HDR, 36.0, SiloUITheme.FS_META, "Play Sub-Sector 06 Seed 6001 as Chief Engineer (Breakers, Porter Hauls & Workbench).", "parts")
	_eng_role_btn.pressed.connect(func() -> void: start_role_scenario(KnowledgeStore.ROLE_ENG, 6001))
	tb.add_child(_eng_role_btn)

	_it_role_btn = SiloUITheme.make_btn("HEAD OF IT", SiloUITheme.COL_INTEL, 36.0, SiloUITheme.FS_META, "Replay exact same Seed 6001 as Head of IT (Blind Spots, Data Relays & Disclosure).", "monitor")
	_it_role_btn.pressed.connect(func() -> void: start_role_scenario(KnowledgeStore.ROLE_IT, 6001))
	tb.add_child(_it_role_btn)

	_obs_role_btn = SiloUITheme.make_btn("OBSERVER AI", SiloUITheme.COL_OK, 36.0, SiloUITheme.FS_META, "Watch zero-player Autonomous IT + Engineering AI solve Seed 6001 with live Spine hauls.", "population")
	_obs_role_btn.pressed.connect(func() -> void: start_role_scenario(KnowledgeStore.ROLE_OBSERVER, 6001))
	tb.add_child(_obs_role_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.add_child(sp)

	_save_status_lbl = Label.new()
	_save_status_lbl.text = ""
	_save_status_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_save_status_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	tb.add_child(_save_status_lbl)

	var b_save := SiloUITheme.make_btn("SAVE", SiloUITheme.COL_OK, 34.0, SiloUITheme.FS_META, "Save full v2 snapshot (including mid-haul Porters, KnowledgeStore & CausalLog).")
	b_save.pressed.connect(func() -> void: save_slice_snapshot())
	tb.add_child(b_save)

	var b_load := SiloUITheme.make_btn("LOAD", SiloUITheme.COL_INTEL, 34.0, SiloUITheme.FS_META, "Reload saved v2 snapshot bit-for-bit.")
	b_load.pressed.connect(func() -> void: load_slice_snapshot())
	tb.add_child(b_load)

	_clock_lbl = Label.new()
	_clock_lbl.text = "SEED #6001 · 1.0x"
	_clock_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_clock_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_clock_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	tb.add_child(_clock_lbl)

	var b_pause := SiloUITheme.make_btn("||", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "Pause / Resume (Space)")
	b_pause.pressed.connect(func() -> void: _dispatch_cmd(WorldState.CMD_TOGGLE_PAUSE, {}))
	tb.add_child(b_pause)
	_speed_btns["pause"] = b_pause

	for sv_val in [1.0, 2.0, 4.0]:
		var sv := float(sv_val)
		var sb := SiloUITheme.make_btn("%dx" % int(sv), SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META)
		sb.pressed.connect(func() -> void: _dispatch_cmd(WorldState.CMD_SET_CLOCK_SPEED, {"speed": sv}))
		tb.add_child(sb)
		_speed_btns[int(sv)] = sb

	var b_edit := SiloUITheme.make_btn("WORKBENCH", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "Open blueprint editor & Dev Sim Lab.")
	b_edit.pressed.connect(func() -> void:
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/tools_runtime/silo_workbench.tscn")
	)
	tb.add_child(b_edit)

	_drawer_toggle_btn = SiloUITheme.make_btn("PANEL", SiloUITheme.COL_INTEL, 34.0, SiloUITheme.FS_META, "Show or hide the department console drawer.")
	_drawer_toggle_btn.pressed.connect(func() -> void: _role_panel.visible = not _role_panel.visible)
	tb.add_child(_drawer_toggle_btn)

	# Bottom Strategic Lens Bar (F1 Normal, F2 Power, F3 Air, F5 Data)
	var lens_panel := PanelContainer.new()
	lens_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	lens_panel.offset_left = 14.0
	lens_panel.offset_bottom = -14.0
	lens_panel.offset_top = -(SiloUITheme.btn_h(40.0) + 28.0)
	lens_panel.offset_right = 520.0
	lens_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 1, 4, 8, 6))
	root.add_child(lens_panel)

	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", 6)
	lens_panel.add_child(lh)
	for spec in [
		["normal", "F1 NORMAL", ""],
		["power", "F2 POWER", "power"],
		["air", "F3 AIR", "habitat"],
		["data", "F5 DATA", "monitor"],
	]:
		var lid := str(spec[0])
		var lb := SiloUITheme.make_btn(str(spec[1]), SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "", str(spec[2]))
		lb.pressed.connect(func() -> void: _apply_lens(lid))
		lh.add_child(lb)
		_lens_btns[lid] = lb

	# Right-Side Role Console Drawer
	_role_panel = RoleSlicePanel.new()
	_role_panel.anchor_left = 1.0
	_role_panel.anchor_right = 1.0
	_role_panel.anchor_top = 0.0
	_role_panel.anchor_bottom = 1.0
	_role_panel.offset_left = -450.0
	_role_panel.offset_top = _top_bar.offset_bottom
	_role_panel.setup()
	_role_panel.command_requested.connect(_dispatch_cmd)
	_role_panel.open_workbench_requested.connect(open_equipment_workbench)
	_role_panel.trace_signal_requested.connect(func(tid: String) -> void: trace_signal_to(tid))
	_role_panel.close_drawer_requested.connect(func() -> void: _role_panel.visible = false)
	root.add_child(_role_panel)

	# Centered Chief Engineer Equipment Cutaway Workbench Modal
	_workbench_modal = EquipmentWorkbenchModal.new()
	_workbench_modal.setup()
	_workbench_modal.command_requested.connect(_dispatch_cmd)
	_workbench_modal.closed.connect(func() -> void:
		if world_state != null:
			_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
	)
	root.add_child(_workbench_modal)


func _rebuild_cutaway(reset_camera: bool = false) -> void:
	for c in _cutaway_root.get_children():
		c.queue_free()
	_room_views.clear()
	_room_rect_map.clear()
	_equipment_views.clear()
	_door_records.clear()

	var built := CutawayLayoutBuilder.build_cutaway(_cutaway_root, world_state.active_blueprint, catalog, _light_tex, _unshaded_add_mat)
	_spine_view = built["spine_view"]
	_doors_overlay = built["doors_overlay"]
	_room_views = built["room_views"]
	_room_rect_map = built["room_rect_map"]
	_equipment_views = built["equipment_views"]
	_door_records = built["door_records"]
	_shaft_rect = built["shaft_rect"]
	_outer_rect = built["outer_rect"]

	var spine_w := float((world_state.active_blueprint.get("grid", {}) as Dictionary).get("spine_width", 768.0))
	_net_overlay.bind_scene(_equipment_views, _room_rect_map, spine_w)
	_net_overlay.set_blueprint_edges(world_state.active_blueprint)

	var it_room := world_state.resolver.get_first_room_with_tag("it_core", world_state.room_order[0])
	var it_center: Vector2 = (_room_rect_map[it_room] as Rect2).get_center() if _room_rect_map.has(it_room) else Vector2.ZERO
	_signal_overlay.setup(it_center, spine_w * 0.5, _room_rect_map)

	_crowd_renderer = CrowdRenderer.new()
	_crowd_renderer.name = "CrowdRenderer"
	_cutaway_root.add_child(_crowd_renderer)
	_crowd_renderer.setup(world_state.room_order, _room_rect_map, world_state.rooms, _spine_view, maxi(world_state.dwellers.count, 48))

	if reset_camera:
		var vp := get_viewport_rect().size
		if vp.x < 10.0 or vp.y < 10.0:
			vp = Vector2(1600.0, 900.0)
		var usable_w := maxf(vp.x - 460.0, 480.0)
		var usable_h := maxf(vp.y - 120.0, 360.0)
		var z := clampf(minf(usable_w / maxf(_outer_rect.size.x, 1.0), usable_h / maxf(_outer_rect.size.y, 1.0)) * 0.94, 0.18, 0.55)
		var center := _outer_rect.get_center() + Vector2(220.0 / maxf(z, 0.2), 0.0)
		_camera.configure_bounds(_outer_rect, center, z)


func _apply_lens(lens_id: String) -> void:
	active_lens = lens_id
	var is_it := world_state != null and world_state.active_role_id == KnowledgeStore.ROLE_IT
	match lens_id:
		"normal":
			_net_overlay.show_power_graph = false
			_net_overlay.show_data_graph = false
			_net_overlay.show_air_overlay = false
		"power":
			_net_overlay.show_power_graph = true
			_net_overlay.show_data_graph = false
			_net_overlay.show_air_overlay = true
		"air":
			_net_overlay.show_power_graph = false
			_net_overlay.show_data_graph = false
			_net_overlay.show_air_overlay = true
		"data":
			_net_overlay.show_power_graph = false
			_net_overlay.show_data_graph = true
			_net_overlay.show_air_overlay = true
		_:
			_net_overlay.show_power_graph = not is_it
			_net_overlay.show_data_graph = is_it
			_net_overlay.show_air_overlay = true
	_net_overlay.queue_redraw()
	for lid in _lens_btns.keys():
		var b: Button = _lens_btns[lid]
		var active := (str(lid) == lens_id) or (lens_id == "role_default" and ((str(lid) == "data" and is_it) or (str(lid) == "power" and not is_it)))
		b.modulate = SiloUITheme.COL_INTEL.lightened(0.22) if active else Color(0.76, 0.80, 0.84, 1.0)


func _sync_role_buttons() -> void:
	if world_state == null:
		return
	var r := world_state.active_role_id
	_eng_role_btn.modulate = SiloUITheme.COL_AMBER_HDR.lightened(0.24) if r == KnowledgeStore.ROLE_ENG else Color(0.68, 0.72, 0.76, 1.0)
	_it_role_btn.modulate = SiloUITheme.COL_INTEL.lightened(0.24) if r == KnowledgeStore.ROLE_IT else Color(0.68, 0.72, 0.76, 1.0)
	if _obs_role_btn != null:
		_obs_role_btn.modulate = SiloUITheme.COL_OK.lightened(0.24) if r == KnowledgeStore.ROLE_OBSERVER else Color(0.68, 0.72, 0.76, 1.0)


func _dispatch_cmd(cmd_type: String, payload: Dictionary) -> void:
	if world_state == null:
		return
	world_state.enqueue_command(cmd_type, payload)
	world_state.step_fixed(0.0)
	_refresh_visuals(0.0)
	_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
	if _workbench_modal.visible:
		_workbench_modal.refresh(world_state)


func _process(delta: float) -> void:
	_elapsed += delta
	if world_state == null:
		return
	world_state.step_fixed(delta)
	_refresh_visuals(delta)
	_signal_overlay.update_pulses(delta)

	# Fire traced visual pulses whenever sim commands record new signal traces!
	while _last_trace_count < world_state.last_signal_traces.size():
		var tr := world_state.last_signal_traces[_last_trace_count]
		_last_trace_count += 1
		var hops: Array[String] = []
		for h in tr.get("path_eq_ids", []):
			hops.append(str(h))
		var pts := _net_overlay.build_traced_polyline(hops)
		if pts.size() >= 2:
			var ok := bool(tr.get("reachable", false))
			_signal_overlay.emit_traced_pulse(pts, SiloUITheme.COL_INTEL if ok else SiloUITheme.COL_CRIT, not ok, "LINK LIVE" if ok else "SIGNAL LOST")

	_ui_accum += delta
	if _ui_accum >= 0.25:
		_ui_accum = 0.0
		_role_panel.refresh(world_state, selected_eq_id, selected_room_id, false)
		if _workbench_modal.visible:
			_workbench_modal.refresh(world_state)


func _refresh_visuals(_delta: float) -> void:
	if world_state == null:
		return
	var role_id := world_state.active_role_id
	for rid in _room_views.keys():
		var rv: RoomBayView = _room_views[rid]
		var rview := world_state.get_role_view(role_id, rid)
		var pstate := str(rview.get("power_state", WorldState.POWER_POWERED))
		if pstate == "unknown":
			pstate = WorldState.POWER_BLACKOUT
		var sig := str(rview.get("signal_status", KnowledgeStore.SIG_LIVE))
		var cctv_on := true if role_id != KnowledgeStore.ROLE_IT else (sig == KnowledgeStore.SIG_LIVE)
		var inf_eyes := (sig == KnowledgeStore.SIG_INFORMANT)
		var locked := bool(world_state.get_room(rid).get("door_locked", false))
		rv.set_selected(rid == selected_room_id)
		rv.update_lighting(pstate, _elapsed, VaultAndCrises.CRISIS_NONE, false, cctv_on, inf_eyes, 0.0, 0.0, locked)

	for iid in _equipment_views.keys():
		var ev: EquipmentNodeView = _equipment_views[iid]
		var eview := world_state.get_role_view(role_id, iid)
		ev.update_from_role_view(eview, world_state.equipment.get_instance(iid), _elapsed)
		ev.set_selected(iid == selected_eq_id)
		ev.set_hovered(iid == _hovered_eq_id)

	_sync_door_locks()
	_net_overlay.update_from_world(world_state, _elapsed)
	if _crowd_renderer != null and is_instance_valid(_crowd_renderer):
		var interp_dt := 0.0 if world_state.clock.paused else world_state.sim_accumulator
		_crowd_renderer.update_crowd(world_state.dwellers, _elapsed, world_state.rooms, interp_dt)

	var eff := world_state.clock.get_effective_speed()
	var spd_txt := "PAUSED" if world_state.clock.paused else ("0.25x FOCUS" if world_state.clock.tactical_slowmo else "%.0fx" % eff)
	_clock_lbl.text = "SEED #%d · %.0fs · %s" % [world_state.scenario_seed, world_state.clock.sim_elapsed_seconds, spd_txt]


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
		if ke.keycode == KEY_ESCAPE and _workbench_modal.visible:
			close_equipment_workbench()
			return
		if ke.keycode == KEY_SPACE:
			_dispatch_cmd(WorldState.CMD_TOGGLE_PAUSE, {})
			return
		if ke.keycode == KEY_F1:
			_apply_lens("normal")
		elif ke.keycode == KEY_F2:
			_apply_lens("power")
		elif ke.keycode == KEY_F3:
			_apply_lens("air")
		elif ke.keycode == KEY_F5:
			_apply_lens("data")

	if _workbench_modal.visible:
		return

	if event is InputEventMouseMotion:
		var wp := _screen_to_world((event as InputEventMouseMotion).position)
		_hovered_eq_id = _pick_equipment_at(wp)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_left_pressed = true
				_left_press_pos = mb.position
			else:
				if _left_pressed and mb.position.distance_to(_left_press_pos) < 16.0 and not _camera.is_gesture_active():
					_handle_world_click(_screen_to_world(mb.position))
				_left_pressed = false


func _handle_world_click(world_pos: Vector2) -> void:
	var eq_id := _pick_equipment_at(world_pos)
	var room_id := _pick_room_at(world_pos)
	if not eq_id.is_empty():
		selected_eq_id = eq_id
		selected_room_id = str(world_state.equipment.instances[eq_id]["room_id"])
		if world_state.active_role_id == KnowledgeStore.ROLE_IT:
			trace_signal_to(eq_id)
		elif world_state.active_role_id == KnowledgeStore.ROLE_ENG:
			var prole := str(world_state.equipment.instances[eq_id]["power_role"])
			if prole != "breaker":
				open_equipment_workbench(eq_id)
	elif not room_id.is_empty():
		selected_room_id = room_id
		selected_eq_id = ""
		if world_state.active_role_id == KnowledgeStore.ROLE_IT:
			trace_signal_to(room_id)
	_role_panel.visible = true
	_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)


func _pick_equipment_at(world_pos: Vector2) -> String:
	for iid in _equipment_views.keys():
		if (_equipment_views[iid] as EquipmentNodeView).get_world_hitbox().has_point(world_pos):
			return str(iid)
	return ""


func _pick_room_at(world_pos: Vector2) -> String:
	for rid in _room_rect_map.keys():
		if (_room_rect_map[rid] as Rect2).has_point(world_pos):
			return str(rid)
	return ""


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen_pos


static func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}
