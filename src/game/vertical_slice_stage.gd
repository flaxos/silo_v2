class_name VerticalSliceStage
extends Node2D
## Unified Systemic Silo Playable Stage (V3-2 / V3-3 / V3-4, ADR-040/041/042).
## Runs BOTH full 31-room canonical SILO-09 30-Cycle Campaign (Seed 9001, 800 pop)
## AND compact 7-room Sub-Sector 06 Quick Slice (Seed 6001, 48 pop) as Chief Engineer,
## Head of IT, or Autonomous Observer AI — with a plain-English Guided Objective Banner!

const SCENARIO_SUBSECTOR_06 := "res://data/scenarios/slice_subsector_06_fault.json"
const SCENARIO_SILO_09 := "res://data/scenarios/silo_09_campaign.json"
const SCENARIO_PATH := SCENARIO_SUBSECTOR_06 # Preserved alias for V3-2/V3-3 compat
const SIM_CONFIG_PATH := "res://data/sim_config.json"
const BALANCE_CONFIG_PATH := "res://data/balance_config.json"
const SLICE_SAVE_PATH := "user://saves/v3_slice_slot.json"

static var pending_scenario_path: String = ""
static var pending_role_id: String = ""
static var pending_fork_save_path: String = ""
static var pending_observer_checkpoint_path: String = ""

var world_state: WorldState
var catalog: EquipmentCatalog
var active_scenario_path: String = SCENARIO_SUBSECTOR_06
var active_observer_checkpoint_path: String = ""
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
var _overview_center: Vector2 = Vector2.ZERO
var _overview_zoom: float = 0.25

var _ui_layer: CanvasLayer
var _top_bar: PanelContainer
var _scenario_opt: OptionButton
var _discovered_scenarios: Array[String] = []
var _eng_role_btn: Button
var _it_role_btn: Button
var _qm_role_btn: Button
var _obs_role_btn: Button
var _clock_lbl: Label
var _save_status_lbl: Label
var _speed_btns: Dictionary = {}
var _lens_btns: Dictionary = {}
var _drawer_toggle_btn: Button
var _guide_panel: PanelContainer
var _guide_title_lbl: Label
var _guide_body_lbl: Label
var _guide_focus_btn: Button
var _guide_focus_room: String = ""
var _guide_dismissed: bool = false
var _level_rail: VBoxContainer
var _role_panel: RoleSlicePanel
var _workbench_modal: EquipmentWorkbenchModal
var onboarding_hints: OnboardingHints
var _hint_strip: ContextualHintStrip
var _hints_toggle_btn: Button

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
	onboarding_hints = OnboardingHints.new()
	onboarding_hints.load_prefs()
	_light_tex = CutawayLayoutBuilder.create_radial_light_texture()
	_unshaded_add_mat = CutawayLayoutBuilder.create_unshaded_add_material()

	_ambient_modulate = CanvasModulate.new()
	_ambient_modulate.name = "AmbientModulate"
	_ambient_modulate.color = Color(0.58, 0.62, 0.68, 1.0)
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

	var launch_fork := pending_fork_save_path
	var launch_obs_cp := pending_observer_checkpoint_path
	var launch_sc := pending_scenario_path if not pending_scenario_path.is_empty() else SCENARIO_SUBSECTOR_06
	var launch_role := pending_role_id if not pending_role_id.is_empty() else KnowledgeStore.ROLE_ENG
	pending_fork_save_path = ""
	pending_observer_checkpoint_path = ""
	pending_scenario_path = ""
	pending_role_id = ""
	if not launch_fork.is_empty() and FileAccess.file_exists(launch_fork):
		enter_from_fork_snapshot(launch_fork, launch_obs_cp)
	else:
		start_role_scenario(launch_role, -1, launch_sc)


func enter_from_fork_snapshot(save_path: String, observer_cp_path: String = "", role_override: String = "") -> bool:
	## Loads a live custom silo or Observer Survival Lab checkpoint into committed departmental gameplay
	## with strict KnowledgeStore & CommandBus role isolation (ADR-038, ADR-044).
	if _workbench_modal != null and _workbench_modal.visible:
		_workbench_modal.close_workbench()
	if world_state != null:
		world_state.dispose()
	world_state = WorldState.new(6001)
	var ok := SaveManager.load_from_file(world_state, save_path)
	if not ok:
		start_role_scenario(KnowledgeStore.ROLE_ENG, -1, SCENARIO_SUBSECTOR_06)
		return false
	if not role_override.is_empty() and role_override in [KnowledgeStore.ROLE_ENG, KnowledgeStore.ROLE_IT, KnowledgeStore.ROLE_QM]:
		world_state.enter_role_from_observer(role_override, observer_cp_path if not observer_cp_path.is_empty() else "")
	world_state.dev_lab_enabled = false
	world_state.command_bus.enforce_authority = true
	world_state.command_bus.default_role_id = world_state.active_role_id
	world_state.command_bus.default_authority = "role"
	active_observer_checkpoint_path = observer_cp_path
	var loaded_bp_id := str(world_state.active_blueprint.get("blueprint_id", ""))
	active_scenario_path = _find_scenario_for_blueprint(loaded_bp_id)
	_last_trace_count = 0
	_guide_dismissed = false
	_rebuild_cutaway(true)
	_rebuild_level_rail()
	_net_overlay.view_role_id = world_state.active_role_id
	_apply_lens("role_default")

	var fault_eq := world_state.get_primary_fault_target()
	var relay_eq := world_state.get_primary_relay_target()
	if world_state.active_role_id == KnowledgeStore.ROLE_QM:
		selected_room_id = world_state.get_primary_warehouse_room()
		selected_eq_id = ""
	elif world_state.active_role_id == KnowledgeStore.ROLE_ENG or world_state.active_role_id == KnowledgeStore.ROLE_OBSERVER:
		selected_eq_id = fault_eq
		selected_room_id = str(world_state.equipment.get_instance(fault_eq).get("room_id", ""))
	else:
		selected_eq_id = relay_eq if not relay_eq.is_empty() else fault_eq
		selected_room_id = str(world_state.equipment.get_instance(selected_eq_id).get("room_id", ""))
		if not fault_eq.is_empty():
			call_deferred("trace_signal_to", fault_eq)

	if _save_status_lbl != null:
		_save_status_lbl.text = "LAB FORK" if not observer_cp_path.is_empty() else "CUSTOM SILO"
		_save_status_lbl.add_theme_color_override("font_color", SiloUITheme.COL_OK)
	_sync_role_buttons()
	_refresh_visuals(0.0)
	_refresh_guide_banner()
	_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
	return true


func start_silo09_campaign(role_id: String = KnowledgeStore.ROLE_ENG, seed_val: int = 9001) -> Dictionary:
	return start_role_scenario(role_id, seed_val, SCENARIO_SILO_09)


func start_role_scenario(role_id: String, seed_val: int = -1, scenario_path: String = "") -> Dictionary:
	## Cleanly starts or restarts any data-driven scenario JSON (SILO-09, Sub-Sector 06, Cold Reserve, or user scenarios)!
	if _workbench_modal != null and _workbench_modal.visible:
		_workbench_modal.close_workbench()
	if world_state != null:
		world_state.dispose()

	if not scenario_path.is_empty():
		active_scenario_path = scenario_path
	elif seed_val == 6001:
		active_scenario_path = SCENARIO_SUBSECTOR_06
	elif seed_val == 9001:
		active_scenario_path = SCENARIO_SILO_09

	var sc_meta := _load_json(active_scenario_path)
	var use_seed := seed_val if seed_val > 0 else int(sc_meta.get("default_seed", 6001))
	world_state = WorldState.new(use_seed)
	var res := world_state.load_scenario(active_scenario_path, role_id, use_seed, _sim_cfg, _bal_cfg)
	_last_trace_count = 0
	_guide_dismissed = false
	_rebuild_cutaway(true)
	_rebuild_level_rail()
	_net_overlay.view_role_id = role_id
	_apply_lens("role_default")

	var fault_eq := world_state.get_primary_fault_target()
	var relay_eq := world_state.get_primary_relay_target()
	if role_id == KnowledgeStore.ROLE_QM:
		selected_room_id = world_state.get_primary_warehouse_room()
		selected_eq_id = ""
	elif role_id == KnowledgeStore.ROLE_ENG or role_id == KnowledgeStore.ROLE_OBSERVER:
		selected_eq_id = fault_eq
		selected_room_id = str(world_state.equipment.get_instance(fault_eq).get("room_id", ""))
	else:
		selected_eq_id = relay_eq if not relay_eq.is_empty() else fault_eq
		selected_room_id = str(world_state.equipment.get_instance(selected_eq_id).get("room_id", ""))
		if not fault_eq.is_empty():
			call_deferred("trace_signal_to", fault_eq)

	if _save_status_lbl != null:
		_save_status_lbl.text = ""
	_sync_role_buttons()
	_refresh_visuals(0.0)
	_refresh_guide_banner()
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
	var prev_bp_id := str(world_state.active_blueprint.get("blueprint_id", ""))
	var ok := SaveManager.load_from_file(world_state, path)
	if ok:
		var next_bp_id := str(world_state.active_blueprint.get("blueprint_id", ""))
		var matched_sc := _find_scenario_for_blueprint(next_bp_id)
		if not matched_sc.is_empty():
			active_scenario_path = matched_sc
		else:
			active_scenario_path = SCENARIO_SILO_09 if next_bp_id == "silo_09_canonical" else SCENARIO_SUBSECTOR_06
		if next_bp_id != prev_bp_id:
			_rebuild_cutaway(true)
			_rebuild_level_rail()
		_net_overlay.view_role_id = world_state.active_role_id
		_sync_role_buttons()
		_refresh_visuals(0.0)
		_refresh_guide_banner()
		_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
		if _workbench_modal.visible:
			_workbench_modal.refresh(world_state)
	if _save_status_lbl != null:
		_save_status_lbl.text = "LOADED v2" if ok else "NO SAVE"
		_save_status_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL if ok else SiloUITheme.COL_WARN)
	return ok


func focus_room(room_id: String) -> void:
	if room_id.is_empty() or not _room_rect_map.has(room_id) or _camera == null:
		return
	var r: Rect2 = _room_rect_map[room_id]
	var target_zoom := 0.56 if world_state.resolver.level_count >= 6 else 0.48
	var offset_x := 220.0 / maxf(target_zoom, 0.25) if _role_panel.visible else 0.0
	_camera.fly_to(r.get_center() + Vector2(offset_x, 0.0), target_zoom)


func fly_to_level(lvl: int) -> void:
	if world_state == null or _camera == null:
		return
	var grid: Dictionary = world_state.active_blueprint.get("grid", BlueprintSchema.DEFAULT_GRID)
	var lh := float(grid.get("level_height", 576.0))
	var sg := float(grid.get("slab_gap", 18.0))
	var y_mid := float(lvl - 1) * (lh + sg) + lh * 0.5
	var z := 0.34
	var offset_x := 220.0 / z if _role_panel.visible else 0.0
	_camera.fly_to(Vector2(offset_x, y_mid), z)


func focus_haul_route(src_room_id: String, dst_room_id: String) -> void:
	## Frames the Double-Helix Spine stair route between source warehouse and destination bay
	## so the player immediately sees the glowing amber Porter cargo tag descend the stairs!
	if world_state == null or _camera == null:
		return
	var src_lvl := int(world_state.rooms.get(src_room_id, {}).get("level", 0))
	var dst_lvl := int(world_state.rooms.get(dst_room_id, {}).get("level", 0))
	if src_lvl <= 0 or dst_lvl <= 0 or src_lvl == dst_lvl:
		focus_room(dst_room_id)
		return
	var grid: Dictionary = world_state.active_blueprint.get("grid", BlueprintSchema.DEFAULT_GRID)
	var lh := float(grid.get("level_height", 576.0))
	var sg := float(grid.get("slab_gap", 18.0))
	var mid_lvl := (float(src_lvl) + float(dst_lvl)) * 0.5
	var y_mid := (mid_lvl - 1.0) * (lh + sg) + lh * 0.5
	var span := maxf(1.0, absf(float(dst_lvl - src_lvl)) + 1.0)
	var z := clampf(0.88 / span, 0.24, 0.36)
	var offset_x := 220.0 / z if _role_panel.visible else 0.0
	_camera.fly_to(Vector2(offset_x, y_mid), z)


func fly_to_overview() -> void:
	if _camera != null:
		_camera.fly_to(_overview_center, _overview_zoom)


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
		var fhop := str(trace.get("failed_at_eq_id", ""))
		var fhop_name := str(world_state.equipment.get_instance(fhop).get("name", "LINK")) if not fhop.is_empty() else "LINK"
		var tag := "LINK LIVE" if ok else "SIGNAL LOST @ %s" % fhop_name.to_upper()
		_signal_overlay.emit_traced_pulse(pts, col, not ok, tag)
	return trace


func _build_ui() -> void:
	var is_mobile := OS.has_feature("mobile") or OS.has_feature("android")
	if is_mobile:
		SiloUITheme.touch_mode = true

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "SliceUI"
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = SiloUITheme.build_theme()
	_ui_layer.add_child(root)

	# Top Bar: Scenario Switcher + Role Fork + Save/Load + Clock/Speed
	_top_bar = PanelContainer.new()
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_bottom = SiloUITheme.btn_h(56.0) + 12.0
	_top_bar.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 1, 0, 8, 6))
	root.add_child(_top_bar)

	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 5)
	_top_bar.add_child(tb)

	var b_back := SiloUITheme.make_btn("← MENU", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "Return to Classic Legacy SILO-09 cutaway.")
	b_back.pressed.connect(func() -> void:
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/silo_stage.tscn")
	)
	tb.add_child(b_back)

	_scenario_opt = OptionButton.new()
	_scenario_opt.custom_minimum_size = Vector2(180.0, SiloUITheme.btn_h(34.0))
	_scenario_opt.clip_text = true
	_scenario_opt.tooltip_text = "Switch between any data-driven Silo scenario (including custom scenarios authored in SiloWorkbench)."
	_scenario_opt.add_theme_font_override("font", SiloUITheme.sans_bold())
	_scenario_opt.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_scenario_opt.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < _discovered_scenarios.size():
			var sc_p := _discovered_scenarios[idx]
			if sc_p != active_scenario_path:
				active_observer_checkpoint_path = ""
				var r := world_state.active_role_id if world_state != null else KnowledgeStore.ROLE_ENG
				start_role_scenario(r, -1, sc_p)
	)
	tb.add_child(_scenario_opt)
	_refresh_scenario_picker()

	_eng_role_btn = SiloUITheme.make_btn("ENGINEER", SiloUITheme.COL_AMBER_HDR, 36.0, SiloUITheme.FS_META, "Play as Chief Engineer (Breakers, Water Valves, Standing Policies & Workbench).", "parts")
	_eng_role_btn.pressed.connect(func() -> void: _on_role_button_pressed(KnowledgeStore.ROLE_ENG))
	tb.add_child(_eng_role_btn)

	_it_role_btn = SiloUITheme.make_btn("HEAD OF IT", SiloUITheme.COL_INTEL, 36.0, SiloUITheme.FS_META, "Play as Head of IT (Blind Spots, Data Relays, Informants & Disclosure).", "monitor")
	_it_role_btn.pressed.connect(func() -> void: _on_role_button_pressed(KnowledgeStore.ROLE_IT))
	tb.add_child(_it_role_btn)

	_qm_role_btn = SiloUITheme.make_btn("QUARTERMASTER", QuartermasterPanelBuilder.COL_QM_GOLD, 36.0, SiloUITheme.FS_META, "Play as Quartermaster (Supply & Logistics: Porter Spine Squads, Workshop Crafting & Reserve Quotas).", "item_part_seal")
	_qm_role_btn.pressed.connect(func() -> void: _on_role_button_pressed(KnowledgeStore.ROLE_QM))
	tb.add_child(_qm_role_btn)

	_obs_role_btn = SiloUITheme.make_btn("OBSERVER", SiloUITheme.COL_OK, 36.0, SiloUITheme.FS_META, "Watch zero-player Autonomous IT + Engineering + Quartermaster AI solve this silo live.", "population")
	_obs_role_btn.pressed.connect(func() -> void: _on_role_button_pressed(KnowledgeStore.ROLE_OBSERVER))
	tb.add_child(_obs_role_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.add_child(sp)

	_save_status_lbl = Label.new()
	_save_status_lbl.text = ""
	_save_status_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_save_status_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	tb.add_child(_save_status_lbl)

	var b_save := SiloUITheme.make_btn("SAVE", SiloUITheme.COL_OK, 34.0, SiloUITheme.FS_META, "Save full v2 snapshot (including mid-haul Porters, Standing Policies & Campaign state).")
	b_save.pressed.connect(func() -> void: save_slice_snapshot())
	tb.add_child(b_save)

	var b_load := SiloUITheme.make_btn("LOAD", SiloUITheme.COL_INTEL, 34.0, SiloUITheme.FS_META, "Reload saved v2 snapshot bit-for-bit.")
	b_load.pressed.connect(func() -> void: load_slice_snapshot())
	tb.add_child(b_load)

	_clock_lbl = Label.new()
	_clock_lbl.text = "SEED #6001 · 1x"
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

	var b_arch := SiloUITheme.make_btn("ARCHITECT", SiloUITheme.COL_AMBER_HDR, 34.0, SiloUITheme.FS_META, "Open Silo Architect Mode & Observer Survival Lab (build custom silos, stress-test at 1x-20x & step inside).")
	b_arch.pressed.connect(func() -> void:
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/tools_runtime/silo_architect_stage.tscn")
	)
	tb.add_child(b_arch)

	var b_edit := SiloUITheme.make_btn("EDITOR", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "Open developer blueprint editor, ScenarioEditor & Sim Lab.")
	b_edit.pressed.connect(func() -> void:
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/tools_runtime/silo_workbench.tscn")
	)
	tb.add_child(b_edit)

	_drawer_toggle_btn = SiloUITheme.make_btn("PANEL", SiloUITheme.COL_INTEL, 34.0, SiloUITheme.FS_META, "Show or hide the department console drawer.")
	_drawer_toggle_btn.pressed.connect(func() -> void: _role_panel.visible = not _role_panel.visible)
	tb.add_child(_drawer_toggle_btn)

	# Plain-English Guided Objective Banner (top-left below Top Bar — directly solves gameplay clarity!)
	_guide_panel = PanelContainer.new()
	_guide_panel.anchor_left = 0.0
	_guide_panel.anchor_right = 0.0
	_guide_panel.anchor_top = 0.0
	_guide_panel.anchor_bottom = 0.0
	_guide_panel.offset_left = 74.0
	_guide_panel.offset_top = _top_bar.offset_bottom + 10.0
	_guide_panel.offset_right = 650.0
	_guide_panel.offset_bottom = _top_bar.offset_bottom + 94.0
	_guide_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.05, 0.07, 0.09, 0.94), SiloUITheme.COL_AMBER_HDR, 2, 4, 12, 8))
	root.add_child(_guide_panel)

	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 10)
	_guide_panel.add_child(gh)

	var gv := VBoxContainer.new()
	gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gv.add_theme_constant_override("separation", 3)
	gh.add_child(gv)

	_guide_title_lbl = Label.new()
	_guide_title_lbl.text = "CURRENT OBJECTIVE"
	_guide_title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_guide_title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	_guide_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	gv.add_child(_guide_title_lbl)

	_guide_body_lbl = Label.new()
	_guide_body_lbl.text = ""
	_guide_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_body_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_guide_body_lbl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
	gv.add_child(_guide_body_lbl)

	var gbtn_v := VBoxContainer.new()
	gbtn_v.add_theme_constant_override("separation", 4)
	gh.add_child(gbtn_v)

	_guide_focus_btn = SiloUITheme.make_btn("FOCUS BAY", SiloUITheme.COL_INTEL, 32.0, SiloUITheme.FS_META, "Zoom camera straight to the problem room.")
	_guide_focus_btn.pressed.connect(func() -> void:
		if not _guide_focus_room.is_empty():
			focus_room(_guide_focus_room)
	)
	gbtn_v.add_child(_guide_focus_btn)

	var b_ghide := SiloUITheme.make_btn("HIDE", SiloUITheme.COL_BORDER_STEEL, 26.0, SiloUITheme.FS_META, "Hide objective banner.")
	b_ghide.pressed.connect(func() -> void:
		_guide_dismissed = true
		_guide_panel.visible = false
	)
	gbtn_v.add_child(b_ghide)

	# Left Floor Jump Rail (shown automatically on full 10-level SILO-09!)
	_level_rail = VBoxContainer.new()
	_level_rail.anchor_left = 0.0
	_level_rail.anchor_top = 0.0
	_level_rail.offset_left = 10.0
	_level_rail.offset_top = _top_bar.offset_bottom + 12.0
	_level_rail.offset_right = 64.0
	_level_rail.add_theme_constant_override("separation", 4)
	root.add_child(_level_rail)

	# Bottom Strategic Lens Bar (F1 Normal, F2 Power, F3 Air, F4 Water, F5 Data, F6 Heat)
	var lens_panel := PanelContainer.new()
	lens_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	lens_panel.offset_left = 14.0
	lens_panel.offset_bottom = -14.0
	lens_panel.offset_top = -(SiloUITheme.btn_h(40.0) + 28.0)
	lens_panel.offset_right = 920.0
	lens_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 1, 4, 8, 6))
	root.add_child(lens_panel)

	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", 6)
	lens_panel.add_child(lh)
	for spec in [
		["normal", "F1 NORMAL", ""],
		["power", "F2 POWER", "power"],
		["air", "F3 AIR", "habitat"],
		["water", "F4 WATER", "water"],
		["data", "F5 DATA", "monitor"],
		["heat", "F6 HEAT", "unrest"],
	]:
		var lid := str(spec[0])
		var lb := SiloUITheme.make_btn(str(spec[1]), SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "", str(spec[2]))
		lb.pressed.connect(func() -> void: _apply_lens(lid))
		lh.add_child(lb)
		_lens_btns[lid] = lb

	var b_fit := SiloUITheme.make_btn("FULL VIEW", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "Zoom out to see the entire Silo cutaway.")
	b_fit.pressed.connect(fly_to_overview)
	lh.add_child(b_fit)

	_hints_toggle_btn = SiloUITheme.make_btn("HINTS: ON", SiloUITheme.COL_INTEL, 34.0, SiloUITheme.FS_META, "Toggle or reset skippable contextual cutaway tips.")
	_hints_toggle_btn.pressed.connect(_on_hints_toggle_pressed)
	lh.add_child(_hints_toggle_btn)

	# Skippable Cutaway-First Contextual Hint Strip (V3-8, positioned cleanly above bottom Lens Bar!)
	_hint_strip = ContextualHintStrip.new()
	_hint_strip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint_strip.offset_left = 14.0
	_hint_strip.offset_right = 768.0
	_hint_strip.offset_bottom = -(SiloUITheme.btn_h(40.0) + 38.0)
	_hint_strip.offset_top = -(SiloUITheme.btn_h(40.0) + 132.0)
	_hint_strip.hint_dismissed.connect(_on_hint_dismissed)
	_hint_strip.skip_all_requested.connect(_on_hints_skip_all)
	_hint_strip.action_requested.connect(_on_hint_action)
	root.add_child(_hint_strip)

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
	_role_panel.focus_room_requested.connect(focus_room)
	_role_panel.focus_haul_route_requested.connect(focus_haul_route)
	_role_panel.close_drawer_requested.connect(func() -> void: _role_panel.visible = false)
	root.add_child(_role_panel)

	# Centered Chief Engineer Equipment Cutaway Workbench Modal
	_workbench_modal = EquipmentWorkbenchModal.new()
	_workbench_modal.setup()
	_workbench_modal.command_requested.connect(_dispatch_cmd)
	_workbench_modal.closed.connect(func() -> void:
		if world_state != null:
			_refresh_guide_banner()
			_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
	)
	root.add_child(_workbench_modal)


func _rebuild_level_rail() -> void:
	if _level_rail == null or world_state == null:
		return
	for c in _level_rail.get_children():
		_level_rail.remove_child(c)
		c.queue_free()
	var lvls := world_state.resolver.level_count
	_level_rail.visible = lvls >= 6
	_guide_panel.offset_left = 74.0 if _level_rail.visible else 14.0
	_guide_panel.offset_right = 650.0 if _level_rail.visible else 590.0
	if _hint_strip != null:
		_hint_strip.offset_left = 74.0 if _level_rail.visible else 14.0
		_hint_strip.offset_right = 828.0 if _level_rail.visible else 768.0
	if not _level_rail.visible:
		return
	var b_all := SiloUITheme.make_btn("ALL", SiloUITheme.COL_AMBER_HDR, 30.0, SiloUITheme.FS_META, "Overview of all %d levels." % lvls)
	b_all.pressed.connect(fly_to_overview)
	_level_rail.add_child(b_all)
	for lvl in range(1, lvls + 1):
		var cap_l := lvl
		var bl := SiloUITheme.make_btn("L%02d" % lvl, SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Jump camera to Level %02d." % lvl)
		bl.pressed.connect(func() -> void: fly_to_level(cap_l))
		_level_rail.add_child(bl)


func _refresh_guide_banner() -> void:
	if _guide_panel == null or world_state == null:
		return
	if _guide_dismissed:
		_guide_panel.visible = false
		_refresh_contextual_hints()
		return
	var g := world_state.sys_campaign.get_guided_objective(world_state)
	var head := str(g.get("headline", ""))
	if head.is_empty():
		_guide_panel.visible = false
		return
	_guide_panel.visible = true
	_guide_title_lbl.text = head
	_guide_body_lbl.text = str(g.get("next_step", ""))
	_guide_focus_room = str(g.get("focus_room_id", ""))
	_guide_focus_btn.visible = not _guide_focus_room.is_empty()
	var sev := str(g.get("severity", "info"))
	var col := SiloUITheme.COL_CRIT if sev == "crit" else (SiloUITheme.COL_AMBER_HDR if sev == "warn" else (SiloUITheme.COL_INTEL if sev == "intel" else SiloUITheme.COL_OK))
	_guide_title_lbl.add_theme_color_override("font_color", col)
	_guide_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.05, 0.07, 0.09, 0.94), col, 2, 4, 12, 8))
	_refresh_contextual_hints()


func _refresh_contextual_hints() -> void:
	if _hint_strip == null or onboarding_hints == null:
		return
	if _hints_toggle_btn != null:
		_hints_toggle_btn.text = "HINTS: ON" if onboarding_hints.enabled else "HINTS: OFF"
		_hints_toggle_btn.modulate = SiloUITheme.COL_INTEL.lightened(0.20) if onboarding_hints.enabled else Color(0.68, 0.72, 0.76, 1.0)
	if world_state == null or (_workbench_modal != null and _workbench_modal.visible):
		_hint_strip.visible = false
		return
	_hint_strip.show_hint(onboarding_hints.evaluate_live(world_state))


func _on_hint_dismissed(hint_id: String) -> void:
	if onboarding_hints == null:
		return
	onboarding_hints.dismiss(hint_id)
	onboarding_hints.save_prefs()
	_refresh_contextual_hints()


func _on_hints_skip_all() -> void:
	if onboarding_hints == null:
		return
	onboarding_hints.skip_all()
	onboarding_hints.save_prefs()
	_refresh_contextual_hints()


func _on_hints_toggle_pressed() -> void:
	if onboarding_hints == null:
		return
	if onboarding_hints.enabled:
		onboarding_hints.set_enabled(false)
	else:
		onboarding_hints.reset_progress()
	onboarding_hints.save_prefs()
	_refresh_contextual_hints()


func _on_hint_action(action_id: String) -> void:
	match action_id:
		"lens_power":
			_apply_lens("power")
		"lens_water":
			_apply_lens("water")
		"lens_data":
			_apply_lens("data")
		"lens_heat":
			_apply_lens("heat")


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
		var z := clampf(minf(usable_w / maxf(_outer_rect.size.x, 1.0), usable_h / maxf(_outer_rect.size.y, 1.0)) * 0.94, 0.11, 0.55)
		var center := _outer_rect.get_center() + Vector2(220.0 / maxf(z, 0.12), 0.0)
		_overview_center = center
		_overview_zoom = z
		_camera.configure_bounds(_outer_rect, center, z)


func _apply_lens(lens_id: String) -> void:
	active_lens = lens_id
	var is_it := world_state != null and world_state.active_role_id == KnowledgeStore.ROLE_IT
	var is_qm := world_state != null and world_state.active_role_id == KnowledgeStore.ROLE_QM
	var has_h2o := world_state != null and world_state.fluid_net.has_water_network
	match lens_id:
		"normal":
			_net_overlay.show_power_graph = false
			_net_overlay.show_data_graph = false
			_net_overlay.show_air_overlay = false
			_net_overlay.show_water_graph = false
			_net_overlay.show_thermal_overlay = false
		"power":
			_net_overlay.show_power_graph = true
			_net_overlay.show_data_graph = false
			_net_overlay.show_air_overlay = true
			_net_overlay.show_water_graph = false
			_net_overlay.show_thermal_overlay = false
		"air":
			_net_overlay.show_power_graph = false
			_net_overlay.show_data_graph = false
			_net_overlay.show_air_overlay = true
			_net_overlay.show_water_graph = false
			_net_overlay.show_thermal_overlay = false
		"water":
			_net_overlay.show_power_graph = false
			_net_overlay.show_data_graph = false
			_net_overlay.show_air_overlay = false
			_net_overlay.show_water_graph = true
			_net_overlay.show_thermal_overlay = false
		"data":
			_net_overlay.show_power_graph = false
			_net_overlay.show_data_graph = true
			_net_overlay.show_air_overlay = true
			_net_overlay.show_water_graph = false
			_net_overlay.show_thermal_overlay = false
		"heat":
			_net_overlay.show_power_graph = false
			_net_overlay.show_data_graph = false
			_net_overlay.show_air_overlay = false
			_net_overlay.show_water_graph = false
			_net_overlay.show_thermal_overlay = true
		_:
			_net_overlay.show_power_graph = (not is_it) and (not (is_qm and has_h2o))
			_net_overlay.show_data_graph = is_it
			_net_overlay.show_air_overlay = not (is_qm and has_h2o)
			_net_overlay.show_water_graph = is_qm and has_h2o
			_net_overlay.show_thermal_overlay = false
	_net_overlay.queue_redraw()
	for lid in _lens_btns.keys():
		var b: Button = _lens_btns[lid]
		var active := (str(lid) == lens_id) or (lens_id == "role_default" and ((str(lid) == "data" and is_it) or (str(lid) == "water" and is_qm and has_h2o) or (str(lid) == "power" and not is_it and not (is_qm and has_h2o))))
		b.modulate = SiloUITheme.COL_INTEL.lightened(0.22) if active else Color(0.76, 0.80, 0.84, 1.0)


func _refresh_scenario_picker() -> void:
	_discovered_scenarios = ScenarioSchema.list_scenario_paths(true)
	if _scenario_opt == null:
		return
	_scenario_opt.clear()
	for i in range(_discovered_scenarios.size()):
		var p := _discovered_scenarios[i]
		var sc := _load_json(p)
		var short_lbl := str(sc.get("short_title", sc.get("title", p.get_file())))
		if short_lbl.length() > 28:
			short_lbl = short_lbl.substr(0, 27) + "…"
		if p.begins_with("user://"):
			short_lbl = "[USER] " + short_lbl
		_scenario_opt.add_item(short_lbl, i)
		if p == active_scenario_path:
			_scenario_opt.select(i)
	if active_scenario_path.is_empty() and world_state != null:
		var custom_lbl := "%s (%dR)" % [world_state.silo_name, world_state.room_order.size()]
		if custom_lbl.length() > 28:
			custom_lbl = custom_lbl.substr(0, 27) + "…"
		var cidx := _discovered_scenarios.size()
		_scenario_opt.add_item(custom_lbl, cidx)
		_scenario_opt.select(cidx)


func _find_scenario_for_blueprint(bp_id: String) -> String:
	for p in ScenarioSchema.list_scenario_paths(true):
		var sc := _load_json(p)
		if str(sc.get("blueprint_id", "")) == bp_id:
			return p
	return ""


func _on_role_button_pressed(role_id: String) -> void:
	if not active_observer_checkpoint_path.is_empty() and FileAccess.file_exists(active_observer_checkpoint_path):
		if role_id == KnowledgeStore.ROLE_OBSERVER:
			enter_from_fork_snapshot(active_observer_checkpoint_path, active_observer_checkpoint_path)
		else:
			enter_from_fork_snapshot(active_observer_checkpoint_path, active_observer_checkpoint_path, role_id)
		return
	if active_scenario_path.is_empty() and FileAccess.file_exists(SiloArchitectStage.ACTIVE_FORK_ENTRY_PATH):
		enter_from_fork_snapshot(SiloArchitectStage.ACTIVE_FORK_ENTRY_PATH, "", role_id)
		return
	start_role_scenario(role_id, -1, active_scenario_path)


func _sync_role_buttons() -> void:
	if world_state == null:
		return
	var r := world_state.active_role_id
	_refresh_scenario_picker()
	_eng_role_btn.modulate = SiloUITheme.COL_AMBER_HDR.lightened(0.24) if r == KnowledgeStore.ROLE_ENG else Color(0.68, 0.72, 0.76, 1.0)
	_it_role_btn.modulate = SiloUITheme.COL_INTEL.lightened(0.24) if r == KnowledgeStore.ROLE_IT else Color(0.68, 0.72, 0.76, 1.0)
	if _qm_role_btn != null:
		_qm_role_btn.modulate = QuartermasterPanelBuilder.COL_QM_GOLD.lightened(0.20) if r == KnowledgeStore.ROLE_QM else Color(0.68, 0.72, 0.76, 1.0)
	if _obs_role_btn != null:
		_obs_role_btn.modulate = SiloUITheme.COL_OK.lightened(0.24) if r == KnowledgeStore.ROLE_OBSERVER else Color(0.68, 0.72, 0.76, 1.0)


func _dispatch_cmd(cmd_type: String, payload: Dictionary) -> void:
	if world_state == null:
		return
	world_state.enqueue_command(cmd_type, payload)
	world_state.step_fixed(0.0)
	_refresh_visuals(0.0)
	_refresh_guide_banner()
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
		_refresh_guide_banner()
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
	var spd_txt := "PAUSED" if world_state.clock.paused else ("0.25x" if world_state.clock.tactical_slowmo else "%.0fx" % eff)
	if world_state.sys_campaign.enabled:
		_clock_lbl.text = "C%02d/%d · %s" % [mini(world_state.clock.total_cycles + 1, world_state.sys_campaign.target_cycles), world_state.sys_campaign.target_cycles, spd_txt]
	else:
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
		elif ke.keycode == KEY_F4:
			_apply_lens("water")
		elif ke.keycode == KEY_F5:
			_apply_lens("data")
		elif ke.keycode == KEY_F6:
			_apply_lens("heat")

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
	_refresh_guide_banner()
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
