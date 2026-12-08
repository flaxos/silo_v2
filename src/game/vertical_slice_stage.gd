class_name VerticalSliceStage
extends Node2D
## Unified Systemic Silo Playable Stage (V3-2..V3-9, ADR-040..047).
## Runs full 31-room SILO-09, Sub-Sector 06, Hydro-Thermal Depot 07, Cold Reserve 09,
## and custom Architect blueprints with a pure diegetic gameplay Top Bar, Pause Operations Menu,
## unified collapsible Directive Card, tabbed OPS/SYSTEMS/LOG Role Console, and epistemic-safe
## screen-space Cutaway Alert Pins & Hover Tooltips!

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
static var pending_load_save_path: String = ""
static var pending_tutorial_mode: bool = false

var world_state: WorldState
var catalog: EquipmentCatalog
var active_scenario_path: String = SCENARIO_SUBSECTOR_06
var active_observer_checkpoint_path: String = ""
var selected_eq_id: String = ""
var selected_room_id: String = ""
var active_lens: String = "role_default" # "normal" | "power" | "air" | "water" | "data" | "heat" | "role_default"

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
var _cutaway_hud: CutawayHudOverlay
var _top_bar: PanelContainer
var _top_hbox: HBoxContainer
var _scenario_badge_lbl: Label
var _role_badge_lbl: Label
var _vitals_lbl: Label
var _clock_lbl: Label
var _speed_btns: Dictionary = {}
var _lens_btns: Dictionary = {}
var _drawer_toggle_btn: Button
var _directive_card: DirectiveCard
var _guide_panel: DirectiveCard # Compat alias for V3-4 UAT
var _guide_title_lbl: Label # Compat alias for V3-4 UAT
var _guide_body_lbl: Label # Compat alias for V3-4 UAT
var _guide_focus_btn: Button # Compat alias for V3-4 UAT
var _discovered_scenarios: Array[String] = []
var _menu_btn: Button
var _level_rail: GridContainer
var _lens_panel: PanelContainer
var _lens_flow: HFlowContainer
var _fit_btn: Button
var _role_panel: RoleSlicePanel
var _workbench_modal: EquipmentWorkbenchModal
var _tutorial_overlay: TutorialOverlay
var _outcome_modal: SystemicOutcomeModal
var _pause_menu: PauseMenuOverlay
var tutorial_director: TutorialDirector
var onboarding_hints: OnboardingHints
var _hints_toggle_btn: Button

var _elapsed: float = 0.0
var _ui_accum: float = 0.0
var _left_pressed: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO
var _hovered_eq_id: String = ""
var _hovered_room_id: String = ""
var _mouse_screen_pos: Vector2 = Vector2(-999.0, -999.0)
var _last_trace_count: int = 0
var _last_outcome: String = SystemicCampaign.OUTCOME_ACTIVE
var _tutorial_camera_interacted: bool = false
var _in_tutorial_transition: bool = false


func _ready() -> void:
	_sim_cfg = _load_json(SIM_CONFIG_PATH)
	_bal_cfg = _load_json(BALANCE_CONFIG_PATH)
	catalog = EquipmentCatalog.load_from_file()
	onboarding_hints = OnboardingHints.new()
	onboarding_hints.load_prefs()
	tutorial_director = TutorialDirector.new()
	tutorial_director.load_prefs()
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

	var launch_tut := pending_tutorial_mode
	var launch_load := pending_load_save_path
	var launch_fork := pending_fork_save_path
	var launch_obs_cp := pending_observer_checkpoint_path
	var launch_sc := pending_scenario_path if not pending_scenario_path.is_empty() else SCENARIO_SUBSECTOR_06
	var launch_role := pending_role_id
	pending_tutorial_mode = false
	pending_load_save_path = ""
	pending_fork_save_path = ""
	pending_observer_checkpoint_path = ""
	pending_scenario_path = ""
	pending_role_id = ""

	if launch_tut:
		start_guided_tutorial(1)
	elif not launch_load.is_empty() and FileAccess.file_exists(launch_load):
		world_state = WorldState.new(9001)
		if not load_slice_snapshot(launch_load):
			start_role_scenario(KnowledgeStore.ROLE_ENG, -1, SCENARIO_SILO_09)
	elif not launch_fork.is_empty() and FileAccess.file_exists(launch_fork):
		enter_from_fork_snapshot(launch_fork, launch_obs_cp, launch_role)
	else:
		var sc_meta := _load_json(launch_sc)
		if launch_role.is_empty():
			launch_role = str(sc_meta.get("default_role", KnowledgeStore.ROLE_ENG))
		start_role_scenario(launch_role, -1, launch_sc)


func _exit_tree() -> void:
	if world_state != null:
		world_state.dispose()
		world_state = null


func enter_from_fork_snapshot(save_path: String, observer_cp_path: String = "", override_role: String = "") -> bool:
	## Loads a v2 snapshot directly from Silo Architect / Observer Lab Checkpoint Fork (ADR-038, ADR-044).
	if _workbench_modal != null and _workbench_modal.visible:
		_workbench_modal.close_workbench()
	if world_state != null:
		world_state.dispose()
	world_state = WorldState.new(9001)
	if not SaveManager.load_from_file(world_state, save_path):
		return false
	if not override_role.is_empty():
		world_state.enter_role_from_observer(override_role, observer_cp_path if not observer_cp_path.is_empty() else "")
	world_state.dev_lab_enabled = false
	world_state.command_bus.enforce_authority = true
	world_state.command_bus.default_role_id = world_state.active_role_id
	world_state.command_bus.default_authority = "role"
	active_observer_checkpoint_path = observer_cp_path
	var bp_id := str(world_state.active_blueprint.get("blueprint_id", ""))
	active_scenario_path = _find_scenario_for_blueprint(bp_id)
	_last_trace_count = 0
	_last_outcome = world_state.sys_campaign.outcome
	if _outcome_modal != null:
		_outcome_modal.close_modal()
	if _cutaway_hud != null:
		_cutaway_hud.clear_effects()
	if _directive_card != null:
		_directive_card.set_collapsed(false)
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

	_sync_top_badges()
	_refresh_visuals(0.0)
	_refresh_guide_banner()
	_role_panel.set_active_tab(RoleSlicePanel.TAB_OPS)
	_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
	return true


func start_silo09_campaign(role_id: String = KnowledgeStore.ROLE_ENG, seed_val: int = 9001) -> Dictionary:
	return start_role_scenario(role_id, seed_val, SCENARIO_SILO_09)


func start_role_scenario(role_id: String, seed_val: int = -1, scenario_path: String = "") -> Dictionary:
	## Cleanly starts or restarts any data-driven scenario JSON (SILO-09, Sub-Sector 06, Cold Reserve, Hydro-Thermal, or custom).
	if _workbench_modal != null and _workbench_modal.visible:
		_workbench_modal.close_workbench()
	if _pause_menu != null and _pause_menu.visible:
		_pause_menu.visible = false
	if _outcome_modal != null and _outcome_modal.visible:
		_outcome_modal.close_modal()
	if not _in_tutorial_transition and tutorial_director != null and tutorial_director.active:
		tutorial_director.stop_tutorial()
		if _tutorial_overlay != null:
			_tutorial_overlay.visible = false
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
	_last_outcome = world_state.sys_campaign.outcome
	if _cutaway_hud != null:
		_cutaway_hud.clear_effects()
	if _directive_card != null:
		_directive_card.set_collapsed(false)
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

	_sync_top_badges()
	_refresh_visuals(0.0)
	_refresh_guide_banner()
	_role_panel.set_active_tab(RoleSlicePanel.TAB_OPS)
	_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
	return res


func save_slice_snapshot(path: String = SLICE_SAVE_PATH) -> bool:
	if world_state == null:
		return false
	var ok := SaveManager.save_to_file(world_state, path)
	if _pause_menu != null:
		_pause_menu.sync_state(onboarding_hints.enabled, FileAccess.file_exists(SLICE_SAVE_PATH))
		_pause_menu.show_status("SNAPSHOT SAVED (v2)" if ok else "SAVE FAILED", SiloUITheme.COL_OK if ok else SiloUITheme.COL_CRIT)
	if ok and _cutaway_hud != null:
		_cutaway_hud.spawn_floater(_outer_rect.get_center(), "SNAPSHOT SAVED", SiloUITheme.COL_OK)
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
		if next_bp_id != prev_bp_id or _room_views.is_empty():
			_rebuild_cutaway(true)
			_rebuild_level_rail()
		_net_overlay.view_role_id = world_state.active_role_id
		_apply_lens("role_default")
		_last_outcome = world_state.sys_campaign.outcome
		if _outcome_modal != null:
			if _last_outcome != SystemicCampaign.OUTCOME_ACTIVE:
				_outcome_modal.open_outcome(world_state)
			else:
				_outcome_modal.close_modal()
		_sync_top_badges()
		_refresh_visuals(0.0)
		_refresh_guide_banner()
		_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
		if _workbench_modal.visible:
			_workbench_modal.refresh(world_state)
	if _pause_menu != null:
		_pause_menu.sync_state(onboarding_hints.enabled, FileAccess.file_exists(SLICE_SAVE_PATH))
		_pause_menu.show_status("SNAPSHOT RESTORED" if ok else "NO SAVED SNAPSHOT", SiloUITheme.COL_INTEL if ok else SiloUITheme.COL_WARN)
	return ok


func _sync_outcome_modal() -> void:
	if world_state == null or _outcome_modal == null or not world_state.sys_campaign.enabled:
		return
	var cur := world_state.sys_campaign.outcome
	if cur != _last_outcome:
		_last_outcome = cur
		if cur != SystemicCampaign.OUTCOME_ACTIVE:
			close_equipment_workbench()
			if _pause_menu != null and _pause_menu.visible:
				_pause_menu.visible = false
			if not world_state.clock.paused:
				world_state.clock.set_paused(true)
			_outcome_modal.open_outcome(world_state)
			_refresh_guide_banner()
			if _role_panel != null:
				_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
		else:
			_outcome_modal.close_modal()


func _on_continue_endless_pressed() -> void:
	if world_state == null:
		return
	_dispatch_cmd(WorldState.CMD_CONTINUE_ENDLESS, {})
	_last_outcome = world_state.sys_campaign.outcome
	if _outcome_modal != null:
		_outcome_modal.close_modal()
	if world_state.sys_campaign.outcome == SystemicCampaign.OUTCOME_ACTIVE and world_state.clock.paused:
		world_state.clock.set_paused(false)
	if _cutaway_hud != null:
		_cutaway_hud.spawn_floater(_outer_rect.get_center(), "ENDLESS WATCH ENGAGED", SiloUITheme.COL_OK)
	_refresh_visuals(0.0)
	_refresh_guide_banner()
	if _role_panel != null:
		_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)


func open_pause_menu() -> void:
	if _pause_menu != null and not _pause_menu.visible:
		_pause_menu.open_menu(world_state, active_scenario_path, onboarding_hints.enabled)


func close_pause_menu() -> void:
	if _pause_menu != null and _pause_menu.visible:
		_pause_menu.close_menu(world_state)


func _get_drawer_width(vp_x: float = 0.0) -> float:
	if vp_x < 10.0:
		vp_x = get_viewport_rect().size.x if is_inside_tree() else 1600.0
	if vp_x < 10.0:
		vp_x = 1600.0
	if not SiloUITheme.touch_mode and vp_x >= 1480.0:
		return 450.0
	return clampf(vp_x * 0.35, 360.0, 420.0)


func _get_active_drawer_width(vp_x: float = 0.0) -> float:
	return _get_drawer_width(vp_x) if (_role_panel != null and _role_panel.visible) else 0.0


func focus_room(room_id: String) -> void:
	if room_id.is_empty() or not _room_rect_map.has(room_id) or _camera == null:
		return
	var r: Rect2 = _room_rect_map[room_id]
	var target_zoom := 0.56 if world_state.resolver.level_count >= 6 else 0.48
	var offset_x := (_get_active_drawer_width() * 0.5) / maxf(target_zoom, 0.25)
	_camera.fly_to(r.get_center() + Vector2(offset_x, 0.0), target_zoom)
	if _cutaway_hud != null:
		_cutaway_hud.pulse_target(r.get_center(), SiloUITheme.COL_INTEL)


func fly_to_level(lvl: int) -> void:
	if world_state == null or _camera == null:
		return
	var grid: Dictionary = world_state.active_blueprint.get("grid", BlueprintSchema.DEFAULT_GRID)
	var lh := float(grid.get("level_height", 576.0))
	var sg := float(grid.get("slab_gap", 18.0))
	var y_mid := float(lvl - 1) * (lh + sg) + lh * 0.5
	var z := 0.34
	var offset_x := (_get_active_drawer_width() * 0.5) / z
	_camera.fly_to(Vector2(offset_x, y_mid), z)


func focus_haul_route(src_room_id: String, dst_room_id: String) -> void:
	## Frames the Double-Helix Spine stair span between warehouse and destination bay
	## so the player watches the glowing Porter climb down the stairs!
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
	var span := maxf(1.0, absf(float(dst_lvl - src_lvl)) + 1.4)
	var z := clampf(0.84 / span, 0.22, 0.36)
	var offset_x := (_get_active_drawer_width() * 0.5) / z
	_camera.fly_to(Vector2(offset_x, y_mid), z)
	if _cutaway_hud != null:
		_cutaway_hud.pulse_target(Vector2(0.0, y_mid), SiloUITheme.COL_AMBER_HDR)


func fly_to_overview() -> void:
	if _camera != null:
		_camera.fly_to(_overview_center, _overview_zoom)


func open_equipment_workbench(eq_id: String) -> void:
	if world_state == null or world_state.active_role_id != KnowledgeStore.ROLE_ENG:
		return
	if _workbench_modal != null and world_state.equipment.instances.has(eq_id):
		selected_eq_id = eq_id
		_workbench_modal.open_for_equipment(world_state, eq_id)
		_evaluate_tutorial_live()


func start_guided_tutorial(start_act: int = 1) -> void:
	## Launches the interactive 3-Act teaching tutorial (Chief Engineer -> Head of IT -> Quartermaster).
	if tutorial_director == null:
		tutorial_director = TutorialDirector.new()
	var step := tutorial_director.start_tutorial(start_act)
	_apply_tutorial_step(step, true)


func exit_guided_tutorial() -> void:
	if tutorial_director != null:
		tutorial_director.stop_tutorial()
	if _tutorial_overlay != null:
		_tutorial_overlay.visible = false
	_refresh_guide_banner()


func _on_tutorial_manual_advance() -> void:
	if tutorial_director == null or not tutorial_director.active:
		return
	var res := tutorial_director.advance_step("STEP COMPLETED")
	if bool(res.get("advanced", false)):
		_apply_tutorial_step(res["step"], bool(res.get("needs_scene_reload", false)))
		var cel := tutorial_director.consume_celebration()
		if not cel.is_empty() and _tutorial_overlay != null:
			_tutorial_overlay.show_celebration(cel)


func _on_tutorial_jump_act(act_num: int) -> void:
	if tutorial_director == null or not tutorial_director.active:
		return
	if _tutorial_overlay != null:
		_tutorial_overlay.clear_celebration()
	var res := tutorial_director.jump_to_act(act_num)
	_apply_tutorial_step(res["step"], bool(res.get("needs_scene_reload", false)))


func _apply_tutorial_step(step: Dictionary, reload_scene: bool) -> void:
	if step.is_empty():
		return
	_tutorial_camera_interacted = false
	if reload_scene:
		_in_tutorial_transition = true
		var sc_p := str(step.get("scenario", TutorialDirector.SCENARIO_ACT1))
		var r_id := str(step.get("role", KnowledgeStore.ROLE_ENG))
		var sd := int(step.get("seed", 6001))
		start_role_scenario(r_id, sd, sc_p)
		_in_tutorial_transition = false
	if tutorial_director != null:
		tutorial_director.on_step_entered(world_state, active_lens)
	if _role_panel != null:
		_role_panel.visible = true
		var sid := str(step.get("id", ""))
		if sid in ["tut_send_porter", "tut_open_workbench", "tut_it_blindspot", "tut_it_disclosure", "tut_qm_supply"]:
			_role_panel.set_active_tab(RoleSlicePanel.TAB_OPS)
	_refresh_guide_banner()
	if _tutorial_overlay != null:
		_tutorial_overlay.refresh_step(tutorial_director, _tutorial_live_progress_suffix())


func _evaluate_tutorial_live() -> void:
	if tutorial_director == null or not tutorial_director.active or world_state == null:
		return
	var ui_ctx := {
		"active_lens": active_lens,
		"workbench_open": _workbench_modal != null and _workbench_modal.visible,
		"active_tab": _role_panel.active_tab if _role_panel != null else "",
		"camera_interacted": _tutorial_camera_interacted,
	}
	var res := tutorial_director.evaluate_live(world_state, ui_ctx)
	if bool(res.get("advanced", false)):
		var cel := tutorial_director.consume_celebration()
		if _tutorial_overlay != null and not cel.is_empty():
			_tutorial_overlay.show_celebration(cel)
		if _cutaway_hud != null and not cel.is_empty():
			_cutaway_hud.spawn_floater(_outer_rect.get_center(), cel, SiloUITheme.COL_OK)
		_apply_tutorial_step(res["step"], bool(res.get("needs_scene_reload", false)))
	elif _tutorial_overlay != null:
		_tutorial_overlay.refresh_step(tutorial_director, _tutorial_live_progress_suffix())


func _tutorial_live_progress_suffix() -> String:
	if tutorial_director == null or not tutorial_director.active or world_state == null:
		return ""
	var sid := str(tutorial_director.get_current_step().get("id", ""))
	if sid == "tut_wait_delivery":
		var jobs := world_state.logistics.get_active_jobs()
		if not jobs.is_empty():
			var wid := int(jobs[0].get("worker_id", -1))
			if wid >= 0 and wid < world_state.dwellers.count:
				var pct := int(round(clampf(world_state.dwellers.travel_progress[wid], 0.0, 1.0) * 100.0))
				return "Live: %s carrying Impeller Seal down the Spine (%d%%)" % [world_state.dwellers.names[wid], pct]
		return "Live: Porter picking up Impeller Seal from L02 Supply Bay..."
	return ""


func _resolve_tutorial_spotlight_rect() -> Rect2:
	if tutorial_director == null or not tutorial_director.active:
		return Rect2()
	var step := tutorial_director.get_current_step()
	var key := str(step.get("spotlight", ""))
	if key.is_empty():
		return Rect2()
	match key:
		"cutaway_fault_pin":
			if _cutaway_hud != null:
				for b in _cutaway_hud._pin_pool:
					if (b as Button).visible:
						return (b as Button).get_global_rect()
			if _room_rect_map.has("r_scrubber_bay"):
				var r: Rect2 = _room_rect_map["r_scrubber_bay"]
				var xform := get_canvas_transform()
				var p0 := xform * r.position
				var p1 := xform * r.end
				return Rect2(p0, p1 - p0)
		"lens_air":
			if _lens_btns.has("air"):
				return (_lens_btns["air"] as Control).get_global_rect()
		"ops_panel":
			if _role_panel != null and _role_panel.visible:
				if _role_panel.active_tab == RoleSlicePanel.TAB_OPS and _role_panel._ops_urgent_box != null:
					var ur := _role_panel._ops_urgent_box.get_global_rect()
					if ur.size.y > 10.0:
						return ur
				elif _role_panel._tab_btns.has(RoleSlicePanel.TAB_OPS):
					return (_role_panel._tab_btns[RoleSlicePanel.TAB_OPS] as Control).get_global_rect()
		"speed_controls":
			if _speed_btns.has(2) and _speed_btns.has(4):
				var r2 := (_speed_btns[2] as Control).get_global_rect()
				var r4 := (_speed_btns[4] as Control).get_global_rect()
				return r2.merge(r4)
		"workbench_lockout":
			if _workbench_modal != null and _workbench_modal.visible and _workbench_modal._lockout_btn != null:
				return _workbench_modal._lockout_btn.get_global_rect()
			if _role_panel != null and _role_panel._ops_urgent_box != null:
				return _role_panel._ops_urgent_box.get_global_rect()
		"workbench_components":
			if _workbench_modal != null and _workbench_modal.visible and _workbench_modal._comp_box != null:
				return _workbench_modal._comp_box.get_global_rect()
		"workbench_lockout_or_ops":
			var sc_iso := world_state != null and bool(world_state.equipment.get_instance("eq_scrubber_01").get("isolated", false))
			if _workbench_modal != null and _workbench_modal.visible and sc_iso and _workbench_modal._lockout_btn != null:
				return _workbench_modal._lockout_btn.get_global_rect()
			if _role_panel != null and _role_panel._ops_urgent_box != null and _role_panel.active_tab == RoleSlicePanel.TAB_OPS:
				return _role_panel._ops_urgent_box.get_global_rect()
		"systems_tab":
			if _role_panel != null and _role_panel.visible:
				if _role_panel.active_tab != RoleSlicePanel.TAB_SYSTEMS and _role_panel._tab_btns.has(RoleSlicePanel.TAB_SYSTEMS):
					return (_role_panel._tab_btns[RoleSlicePanel.TAB_SYSTEMS] as Control).get_global_rect()
				if world_state != null and world_state.active_role_id == KnowledgeStore.ROLE_QM and _role_panel._sys_controls_box != null:
					return _role_panel._sys_controls_box.get_global_rect()
				if _role_panel._policy_box != null:
					return _role_panel._policy_box.get_global_rect()
	return Rect2()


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
	SiloUITheme.apply_mobile_display_settings(self, _ambient_modulate, Color(0.58, 0.62, 0.68, 1.0))

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "SliceUI"
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = SiloUITheme.build_theme()
	_ui_layer.add_child(root)

	# 0. Screen-Space Cutaway Alert Pins, Hover Tooltips, Action Floaters & Focus Reticle (underneath HUD chrome!)
	_cutaway_hud = CutawayHudOverlay.new()
	_cutaway_hud.name = "CutawayHudOverlay"
	_cutaway_hud.setup()
	_cutaway_hud.pin_activated.connect(_on_cutaway_pin_activated)
	root.add_child(_cutaway_hud)

	# 1. Pure Diegetic Gameplay Top Bar (ZERO dev EDITOR or destructive role-reset buttons!)
	_top_bar = PanelContainer.new()
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_bottom = SiloUITheme.btn_h(52.0) + 10.0
	_top_bar.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 1, 0, 10, 6))
	root.add_child(_top_bar)

	_top_hbox = HBoxContainer.new()
	_top_hbox.add_theme_constant_override("separation", 6 if SiloUITheme.touch_mode else 10)
	_top_bar.add_child(_top_hbox)

	_menu_btn = SiloUITheme.make_btn(SiloUITheme.label_for_input("MENU [ESC]", "MENU"), SiloUITheme.COL_BORDER_STEEL, 36.0, SiloUITheme.FS_META, "Pause operations, Save/Load, switch Scenario or Role, or return to Title.")
	_menu_btn.pressed.connect(open_pause_menu)
	_top_hbox.add_child(_menu_btn)

	_scenario_badge_lbl = Label.new()
	_scenario_badge_lbl.text = "SILO-09"
	_scenario_badge_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_scenario_badge_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_CARD)
	_scenario_badge_lbl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
	_top_hbox.add_child(_scenario_badge_lbl)

	var role_pill := PanelContainer.new()
	role_pill.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_CARD, SiloUITheme.COL_AMBER_HDR, 1, 4, 10, 4))
	_top_hbox.add_child(role_pill)

	_role_badge_lbl = Label.new()
	_role_badge_lbl.text = "CHIEF ENGINEER"
	_role_badge_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_role_badge_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_role_badge_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	role_pill.add_child(_role_badge_lbl)

	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_hbox.add_child(sp_l)

	_vitals_lbl = Label.new()
	_vitals_lbl.text = ""
	_vitals_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_vitals_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_vitals_lbl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
	_top_hbox.add_child(_vitals_lbl)

	var sp_r := Control.new()
	sp_r.custom_minimum_size = Vector2(8.0 if SiloUITheme.touch_mode else 12.0, 0.0)
	_top_hbox.add_child(sp_r)

	_clock_lbl = Label.new()
	_clock_lbl.text = "C01/30 · 1x"
	_clock_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_clock_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_clock_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	_top_hbox.add_child(_clock_lbl)

	var b_pause := SiloUITheme.make_btn("||", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "Pause / Resume (Space)")
	b_pause.pressed.connect(func() -> void: _dispatch_cmd(WorldState.CMD_TOGGLE_PAUSE, {}))
	_top_hbox.add_child(b_pause)
	_speed_btns["pause"] = b_pause

	for sv_val in [1.0, 2.0, 4.0]:
		var sv := float(sv_val)
		var sb := SiloUITheme.make_btn("%dx" % int(sv), SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META)
		sb.pressed.connect(func() -> void: _dispatch_cmd(WorldState.CMD_SET_CLOCK_SPEED, {"speed": sv}))
		_top_hbox.add_child(sb)
		_speed_btns[int(sv)] = sb

	_drawer_toggle_btn = SiloUITheme.make_btn("CONSOLE", SiloUITheme.COL_INTEL, 36.0, SiloUITheme.FS_META, "Show or hide the department console drawer.")
	_drawer_toggle_btn.pressed.connect(func() -> void:
		_role_panel.visible = not _role_panel.visible
		_relayout_responsive()
	)
	_top_hbox.add_child(_drawer_toggle_btn)

	# 2. Unified Compact Top-Left Directive Card (replaces BOTH old Objective Banner & bottom Hint Strip!)
	_directive_card = DirectiveCard.new()
	_directive_card.name = "DirectiveCard"
	_directive_card.anchor_left = 0.0
	_directive_card.anchor_right = 0.0
	_directive_card.anchor_top = 0.0
	_directive_card.anchor_bottom = 0.0
	_directive_card.offset_left = 74.0
	_directive_card.offset_top = _top_bar.offset_bottom + 10.0
	_directive_card.offset_right = 610.0
	_directive_card.setup()
	_directive_card.focus_room_requested.connect(focus_room)
	_directive_card.hint_dismissed.connect(_on_hint_dismissed)
	_directive_card.skip_all_requested.connect(_on_hints_skip_all)
	_directive_card.action_requested.connect(_on_hint_action)
	root.add_child(_directive_card)
	_guide_panel = _directive_card
	_guide_title_lbl = _directive_card.guide_title_lbl
	_guide_body_lbl = _directive_card.guide_body_lbl
	_guide_focus_btn = _directive_card._focus_btn
	_discovered_scenarios = ScenarioSchema.list_scenario_paths(true)

	# 3. Left Floor Jump Rail (2-col compact in touch/short viewports so 48px touch buttons never hit Lens Bar!)
	_level_rail = GridContainer.new()
	_level_rail.columns = 2 if SiloUITheme.touch_mode else 1
	_level_rail.anchor_left = 0.0
	_level_rail.anchor_top = 0.0
	_level_rail.offset_left = 10.0
	_level_rail.offset_top = _top_bar.offset_bottom + 10.0
	_level_rail.offset_right = 118.0 if SiloUITheme.touch_mode else 64.0
	_level_rail.add_theme_constant_override("h_separation", 4)
	_level_rail.add_theme_constant_override("v_separation", 4)
	root.add_child(_level_rail)

	# 4. Bottom Strategic Lens Bar (HFlowContainer wraps cleanly above bottom margin without overlapping Console!)
	_lens_panel = PanelContainer.new()
	_lens_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_lens_panel.offset_left = 14.0
	_lens_panel.offset_bottom = -14.0
	_lens_panel.offset_top = -(SiloUITheme.btn_h(40.0) + 28.0)
	_lens_panel.offset_right = 870.0
	_lens_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 1, 4, 8, 6))
	root.add_child(_lens_panel)

	_lens_flow = HFlowContainer.new()
	_lens_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lens_flow.add_theme_constant_override("h_separation", 6)
	_lens_flow.add_theme_constant_override("v_separation", 6)
	_lens_panel.add_child(_lens_flow)
	for spec in [
		["normal", "F1 NORMAL", "NORMAL", ""],
		["power", "F2 POWER", "POWER", "power"],
		["air", "F3 AIR", "AIR", "habitat"],
		["water", "F4 WATER", "WATER", "water"],
		["data", "F5 DATA", "DATA", "monitor"],
		["heat", "F6 HEAT", "HEAT", "unrest"],
	]:
		var lid := str(spec[0])
		var lb := SiloUITheme.make_btn(SiloUITheme.label_for_input(str(spec[1]), str(spec[2])), SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "", str(spec[3]))
		lb.set_meta("desk_lbl", str(spec[1]))
		lb.set_meta("touch_lbl", str(spec[2]))
		lb.pressed.connect(func() -> void: _apply_lens(lid))
		_lens_flow.add_child(lb)
		_lens_btns[lid] = lb

	_fit_btn = SiloUITheme.make_btn("FULL VIEW", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "Zoom out to see the entire Silo cutaway.")
	_fit_btn.pressed.connect(fly_to_overview)
	_lens_flow.add_child(_fit_btn)

	_hints_toggle_btn = SiloUITheme.make_btn("TIPS: ON", SiloUITheme.COL_INTEL, 34.0, SiloUITheme.FS_META, "Toggle or reset inline cutaway tips inside the Directive Card.")
	_hints_toggle_btn.pressed.connect(_on_hints_toggle_pressed)
	_lens_flow.add_child(_hints_toggle_btn)

	# 5. Right-Side Tabbed Role Console Drawer (OPS | SYSTEMS | LOG)
	_role_panel = RoleSlicePanel.new()
	_role_panel.anchor_left = 1.0
	_role_panel.anchor_right = 1.0
	_role_panel.anchor_top = 0.0
	_role_panel.anchor_bottom = 1.0
	_role_panel.offset_left = -_get_drawer_width()
	_role_panel.offset_top = _top_bar.offset_bottom
	_role_panel.setup()
	_role_panel.command_requested.connect(_dispatch_cmd)
	_role_panel.open_workbench_requested.connect(open_equipment_workbench)
	_role_panel.trace_signal_requested.connect(func(tid: String) -> void: trace_signal_to(tid))
	_role_panel.focus_room_requested.connect(focus_room)
	_role_panel.focus_haul_route_requested.connect(focus_haul_route)
	_role_panel.close_drawer_requested.connect(func() -> void:
		_role_panel.visible = false
		_relayout_responsive()
	)
	root.add_child(_role_panel)

	# 6. Centered Chief Engineer Equipment Cutaway Workbench Modal
	_workbench_modal = EquipmentWorkbenchModal.new()
	_workbench_modal.setup()
	_workbench_modal.command_requested.connect(_dispatch_cmd)
	_workbench_modal.closed.connect(func() -> void:
		if world_state != null:
			_refresh_guide_banner()
			_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
	)
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_relayout_responsive):
		get_viewport().size_changed.connect(_relayout_responsive)
	call_deferred("_relayout_responsive")
	root.add_child(_workbench_modal)

	# 7. Interactive Teaching Tutorial Overlay & Live UI Spotlights (renders cleanly over Workbench without stealing clicks!)
	_tutorial_overlay = TutorialOverlay.new()
	_tutorial_overlay.name = "TutorialOverlay"
	_tutorial_overlay.setup()
	_tutorial_overlay.focus_room_requested.connect(func(rid: String) -> void:
		_tutorial_camera_interacted = true
		focus_room(rid)
		_evaluate_tutorial_live()
	)
	_tutorial_overlay.next_step_requested.connect(_on_tutorial_manual_advance)
	_tutorial_overlay.skip_step_requested.connect(_on_tutorial_manual_advance)
	_tutorial_overlay.jump_act_requested.connect(_on_tutorial_jump_act)
	_tutorial_overlay.exit_tutorial_requested.connect(exit_guided_tutorial)
	_tutorial_overlay.launch_silo09_requested.connect(func() -> void:
		exit_guided_tutorial()
		start_silo09_campaign(KnowledgeStore.ROLE_ENG, 9001)
	)
	_tutorial_overlay.open_scenarios_requested.connect(func() -> void:
		exit_guided_tutorial()
		TitleStage.pending_open_picker = true
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/title_stage.tscn")
	)
	root.add_child(_tutorial_overlay)

	# 7b. Epistemic-Safe End-of-Watch / Collapse / Endless Modal
	_outcome_modal = SystemicOutcomeModal.new()
	_outcome_modal.name = "SystemicOutcomeModal"
	_outcome_modal.setup()
	_outcome_modal.continue_endless_requested.connect(_on_continue_endless_pressed)
	_outcome_modal.replay_requested.connect(func() -> void:
		if _outcome_modal != null:
			_outcome_modal.close_modal()
		start_role_scenario(world_state.active_role_id if world_state != null else KnowledgeStore.ROLE_ENG, -1, active_scenario_path)
	)
	_outcome_modal.switch_role_requested.connect(func() -> void:
		if _outcome_modal != null:
			_outcome_modal.close_modal()
		open_pause_menu()
		if _pause_menu != null:
			_pause_menu._on_open_picker()
	)
	_outcome_modal.return_to_title_requested.connect(func() -> void:
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/title_stage.tscn")
	)
	root.add_child(_outcome_modal)

	# 8. Clean Diegetic Pause Operations Menu (topmost)
	_pause_menu = PauseMenuOverlay.new()
	_pause_menu.name = "PauseMenuOverlay"
	_pause_menu.setup()
	_pause_menu.save_requested.connect(func() -> void: save_slice_snapshot())
	_pause_menu.load_requested.connect(func() -> void:
		if load_slice_snapshot():
			close_pause_menu()
	)
	_pause_menu.switch_scenario_requested.connect(func(sc_p: String, r_id: String) -> void:
		active_observer_checkpoint_path = ""
		start_role_scenario(r_id, -1, sc_p)
	)
	_pause_menu.toggle_hints_requested.connect(_on_hints_toggle_pressed)
	_pause_menu.start_tutorial_requested.connect(func() -> void: start_guided_tutorial(1))
	_pause_menu.open_architect_requested.connect(func() -> void:
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/tools_runtime/silo_architect_stage.tscn")
	)
	_pause_menu.return_to_title_requested.connect(func() -> void:
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/title_stage.tscn")
	)
	root.add_child(_pause_menu)


func apply_display_settings(p_touch: bool, p_ui_scale: float = -1.0) -> void:
	SiloUITheme.touch_mode = p_touch or SiloUITheme.is_mobile_device()
	SiloUITheme.apply_mobile_display_settings(self, _ambient_modulate, Color(0.58, 0.62, 0.68, 1.0), p_ui_scale)
	if _directive_card != null:
		_directive_card.apply_touch_metrics()
	if _tutorial_overlay != null:
		_tutorial_overlay.apply_touch_metrics()
	if _role_panel != null and _role_panel._close_btn != null:
		_role_panel._close_btn.custom_minimum_size.y = SiloUITheme.btn_h(30.0)
	if world_state != null:
		_rebuild_level_rail()
		_refresh_guide_banner()
		if _role_panel != null:
			_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
	_relayout_responsive()


func _relayout_responsive() -> void:
	if _top_bar == null:
		return
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(1600.0, 900.0)
	if vp.x < 10.0 or vp.y < 10.0:
		vp = Vector2(1600.0, 900.0)
	var drawer_w := _get_drawer_width(vp.x)
	var active_drawer_w := _get_active_drawer_width(vp.x)
	var compact_vp := SiloUITheme.touch_mode or vp.x < 1420.0 or vp.y < 760.0

	_top_bar.offset_bottom = SiloUITheme.btn_h(52.0) + 10.0
	if _top_hbox != null:
		_top_hbox.add_theme_constant_override("separation", 6 if compact_vp else 10)
	if _menu_btn != null:
		_menu_btn.text = SiloUITheme.label_for_input("MENU [ESC]", "MENU")
		_menu_btn.custom_minimum_size.y = SiloUITheme.btn_h(36.0)
	if _drawer_toggle_btn != null:
		_drawer_toggle_btn.custom_minimum_size.y = SiloUITheme.btn_h(36.0)
	for sk in _speed_btns.keys():
		var sb: Button = _speed_btns[sk]
		if sb != null:
			sb.custom_minimum_size.y = SiloUITheme.btn_h(34.0)
			if sk is String and sk == "pause":
				sb.tooltip_text = SiloUITheme.adapt_copy_for_input("Pause / Resume (Space)")

	if _role_panel != null:
		_role_panel.offset_left = -drawer_w
		_role_panel.offset_top = _top_bar.offset_bottom
		if _role_panel._close_btn != null:
			_role_panel._close_btn.custom_minimum_size.y = SiloUITheme.btn_h(30.0)
		for tid in _role_panel._tab_btns.keys():
			(_role_panel._tab_btns[tid] as Button).custom_minimum_size.y = SiloUITheme.btn_h(34.0)

	var two_col_rail := SiloUITheme.touch_mode or vp.y < 760.0
	if _level_rail != null:
		_level_rail.columns = 2 if two_col_rail else 1
		_level_rail.offset_top = _top_bar.offset_bottom + 10.0
		_level_rail.offset_right = 118.0 if two_col_rail else 64.0
		for child in _level_rail.get_children():
			if child is Button:
				var cb := child as Button
				cb.custom_minimum_size = Vector2(52.0 if two_col_rail else 46.0, SiloUITheme.btn_h(30.0 if cb.text == "ALL" else 28.0))

	var rail_open := _level_rail != null and _level_rail.visible
	var left_edge := (128.0 if two_col_rail else 74.0) if rail_open else 14.0
	var right_limit := vp.x - active_drawer_w - 14.0
	if _directive_card != null:
		_directive_card.offset_left = left_edge
		_directive_card.offset_top = _top_bar.offset_bottom + 10.0
		_directive_card.set_available_width(maxf(320.0, right_limit - left_edge))

	for lid in _lens_btns.keys():
		var lb: Button = _lens_btns[lid]
		if lb != null:
			lb.text = SiloUITheme.label_for_input(str(lb.get_meta("desk_lbl", lb.text)), str(lb.get_meta("touch_lbl", lb.text)))
			lb.custom_minimum_size.y = SiloUITheme.btn_h(34.0)
	if _fit_btn != null:
		_fit_btn.custom_minimum_size.y = SiloUITheme.btn_h(34.0)
	if _hints_toggle_btn != null:
		_hints_toggle_btn.custom_minimum_size.y = SiloUITheme.btn_h(34.0)

	if _lens_panel != null and _lens_flow != null:
		var avail_lens_w := maxf(340.0, right_limit - 14.0)
		var row1_w := 24.0
		for child in _lens_flow.get_children():
			if child is Control:
				row1_w += (child as Control).get_combined_minimum_size().x + 6.0
		var target_lens_w := minf(row1_w, avail_lens_w)
		_lens_panel.offset_left = 14.0
		_lens_panel.offset_bottom = -14.0
		_lens_flow.custom_minimum_size.x = maxf(320.0, target_lens_w - 18.0)
		_lens_panel.offset_right = _lens_panel.offset_left + target_lens_w
		var l_h := maxf(SiloUITheme.btn_h(40.0) + 20.0, _lens_panel.get_combined_minimum_size().y + 12.0)
		_lens_panel.offset_top = -l_h

	if _workbench_modal != null:
		_workbench_modal.fit_viewport(vp)
	if _pause_menu != null:
		_pause_menu.fit_viewport(vp)
		if _pause_menu.scenario_picker != null:
			_pause_menu.scenario_picker.fit_viewport(vp)
	if _outcome_modal != null:
		_outcome_modal.fit_viewport(vp)


func _rebuild_level_rail() -> void:
	if _level_rail == null or world_state == null:
		return
	for c in _level_rail.get_children():
		_level_rail.remove_child(c)
		c.queue_free()
	var lvls := world_state.resolver.level_count
	_level_rail.visible = lvls >= 6
	if not _level_rail.visible:
		_relayout_responsive()
		return
	var b_all := SiloUITheme.make_btn("ALL", SiloUITheme.COL_AMBER_HDR, 30.0, SiloUITheme.FS_META, "Overview of all %d levels." % lvls)
	b_all.pressed.connect(fly_to_overview)
	_level_rail.add_child(b_all)
	for lvl in range(1, lvls + 1):
		var cap_l := lvl
		var bl := SiloUITheme.make_btn("L%02d" % lvl, SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Jump camera to Level %02d." % lvl)
		bl.pressed.connect(func() -> void: fly_to_level(cap_l))
		_level_rail.add_child(bl)
	_relayout_responsive()


func _refresh_guide_banner() -> void:
	if _directive_card == null or world_state == null:
		return
	if _hints_toggle_btn != null and onboarding_hints != null:
		_hints_toggle_btn.text = "TIPS: ON" if onboarding_hints.enabled else "TIPS: OFF"
		_hints_toggle_btn.modulate = SiloUITheme.COL_INTEL.lightened(0.20) if onboarding_hints.enabled else Color(0.68, 0.72, 0.76, 1.0)
	if _pause_menu != null and onboarding_hints != null:
		_pause_menu.sync_state(onboarding_hints.enabled, FileAccess.file_exists(SLICE_SAVE_PATH))

	# While Guided Tutorial is active, TutorialOverlay owns the top-left slot (NEVER two competing banners!)
	if tutorial_director != null and tutorial_director.active:
		_directive_card.visible = false
		return

	var obj := world_state.sys_campaign.get_guided_objective(world_state)
	var hint: Dictionary = {}
	if onboarding_hints != null and not (_workbench_modal != null and _workbench_modal.visible):
		hint = onboarding_hints.evaluate_live(world_state)
	_directive_card.refresh_directive(obj, hint)


func _on_hint_dismissed(hint_id: String) -> void:
	if onboarding_hints == null:
		return
	onboarding_hints.dismiss(hint_id)
	onboarding_hints.save_prefs()
	_refresh_guide_banner()


func _on_hints_skip_all() -> void:
	if onboarding_hints == null:
		return
	onboarding_hints.skip_all()
	onboarding_hints.save_prefs()
	_refresh_guide_banner()


func _on_hints_toggle_pressed() -> void:
	if onboarding_hints == null:
		return
	if onboarding_hints.enabled:
		onboarding_hints.set_enabled(false)
	else:
		onboarding_hints.reset_progress()
	onboarding_hints.save_prefs()
	_refresh_guide_banner()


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


func _on_cutaway_pin_activated(pin_data: Dictionary) -> void:
	var kind := str(pin_data.get("kind", ""))
	var eq_id := str(pin_data.get("eq_id", ""))
	var room_id := str(pin_data.get("room_id", ""))
	if not eq_id.is_empty():
		selected_eq_id = eq_id
	if not room_id.is_empty():
		selected_room_id = room_id

	_role_panel.visible = true
	_role_panel.set_active_tab(RoleSlicePanel.TAB_OPS)

	if kind == "porter":
		focus_haul_route(str(pin_data.get("src_room_id", "")), room_id)
	elif kind == "workbench" and world_state.active_role_id == KnowledgeStore.ROLE_ENG and not eq_id.is_empty():
		focus_room(room_id)
		open_equipment_workbench(eq_id)
	elif kind in ["it_relay", "it_blind", "it_disclosure"]:
		if not room_id.is_empty():
			focus_room(room_id)
		var target := eq_id if not eq_id.is_empty() else room_id
		if not target.is_empty():
			trace_signal_to(target)
	else:
		if not room_id.is_empty():
			focus_room(room_id)

	_refresh_guide_banner()
	_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)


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
		var usable_w := maxf(vp.x - _get_active_drawer_width(vp.x) - 10.0, 480.0)
		var usable_h := maxf(vp.y - 120.0, 360.0)
		var z := clampf(minf(usable_w / maxf(_outer_rect.size.x, 1.0), usable_h / maxf(_outer_rect.size.y, 1.0)) * 0.94, 0.11, 0.55)
		var center := _outer_rect.get_center() + Vector2((_get_active_drawer_width(vp.x) * 0.5) / maxf(z, 0.12), 0.0)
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
	_evaluate_tutorial_live()


func _find_scenario_for_blueprint(bp_id: String) -> String:
	for p in ScenarioSchema.list_scenario_paths(true):
		var sc := _load_json(p)
		if str(sc.get("blueprint_id", "")) == bp_id:
			return p
	return ""


func switch_role_preserving_fork(role_id: String) -> void:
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


func _sync_top_badges() -> void:
	_discovered_scenarios = ScenarioSchema.list_scenario_paths(true)
	if world_state == null:
		return
	var sc_name := world_state.silo_name
	if not active_scenario_path.is_empty():
		var raw := _load_json(active_scenario_path)
		var sid := str(raw.get("scenario_id", ""))
		if ScenarioRolePicker.SCENARIO_META.has(sid):
			sc_name = str(ScenarioRolePicker.SCENARIO_META[sid]["name"])
		else:
			sc_name = str(raw.get("short_title", sc_name))
	if _scenario_badge_lbl != null:
		_scenario_badge_lbl.text = sc_name.to_upper()

	var r := world_state.active_role_id
	var r_title := ScenarioRolePicker._role_title(r).to_upper()
	var r_col := SiloUITheme.COL_AMBER_HDR
	if r == KnowledgeStore.ROLE_IT:
		r_col = SiloUITheme.COL_INTEL
	elif r == KnowledgeStore.ROLE_QM:
		r_col = QuartermasterPanelBuilder.COL_QM_GOLD
	elif r == KnowledgeStore.ROLE_OBSERVER:
		r_col = SiloUITheme.COL_OK
	if _role_badge_lbl != null:
		_role_badge_lbl.text = r_title
		_role_badge_lbl.add_theme_color_override("font_color", r_col)
		var pill := _role_badge_lbl.get_parent() as PanelContainer
		if pill != null:
			pill.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_CARD, r_col, 1, 4, 10, 4))


func _dispatch_cmd(cmd_type: String, payload: Dictionary) -> void:
	if world_state == null:
		return
	world_state.enqueue_command(cmd_type, payload)
	world_state.step_fixed(0.0)
	_emit_action_floater(cmd_type, payload)
	_refresh_visuals(0.0)
	_evaluate_tutorial_live()
	_refresh_guide_banner()
	_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)
	if _workbench_modal.visible:
		_workbench_modal.refresh(world_state)


func _emit_action_floater(cmd_type: String, payload: Dictionary) -> void:
	if _cutaway_hud == null or world_state == null:
		return
	var eq_id := str(payload.get("eq_id", ""))
	var rid := str(payload.get("to_room_id", payload.get("room_id", "")))
	if rid.is_empty() and not eq_id.is_empty():
		rid = str(world_state.equipment.get_instance(eq_id).get("room_id", ""))
	var wpos := CutawayHudOverlay._entity_world_pos(eq_id, rid, _room_rect_map, _equipment_views)
	if wpos == Vector2.ZERO:
		wpos = _outer_rect.get_center()

	match cmd_type:
		WorldState.CMD_DISPATCH_HAUL_PART:
			var pn := QuartermasterPanelBuilder._compact_part(DwellerStore.item_display_name(str(payload.get("item_id", "part_seal"))))
			_cutaway_hud.spawn_floater(wpos, "PORTER DISPATCHED · %s" % pn, SiloUITheme.COL_AMBER_HDR)
		WorldState.CMD_TOGGLE_EQUIP_BREAKER:
			var closed := bool(world_state.equipment.get_instance(eq_id).get("breaker_closed", true))
			_cutaway_hud.spawn_floater(wpos, "BREAKER ONLINE" if closed else "BREAKER OPENED", SiloUITheme.COL_OK if closed else SiloUITheme.COL_WARN)
		WorldState.CMD_TOGGLE_FLUID_VALVE:
			var vopen := bool(world_state.equipment.get_instance(eq_id).get("valve_open", true))
			_cutaway_hud.spawn_floater(wpos, "VALVE OPENED" if vopen else "VALVE ISOLATED", SiloUITheme.COL_INTEL if vopen else SiloUITheme.COL_WARN)
		WorldState.CMD_SET_EQUIP_ISOLATED:
			var iso := bool(payload.get("isolated", false))
			_cutaway_hud.spawn_floater(wpos, "SAFE LOCKOUT ENGAGED" if iso else "RE-ENERGIZED · ONLINE", SiloUITheme.COL_WARN if iso else SiloUITheme.COL_OK)
		WorldState.CMD_REPAIR_EQUIP_COMPONENT:
			_cutaway_hud.spawn_floater(wpos, "COMPONENT SWAPPED", SiloUITheme.COL_OK)
		WorldState.CMD_REPAIR_DATA_RELAY:
			_cutaway_hud.spawn_floater(wpos, "DATA RELAY RESTORED", SiloUITheme.COL_INTEL)
		WorldState.CMD_QUERY_INFORMANT:
			_cutaway_hud.spawn_floater(wpos, "INFORMANT EYES RECEIVED", SiloUITheme.COL_AMBER_HDR)
		WorldState.CMD_FILE_IT_DISCLOSURE:
			var ch := str(payload.get("choice", "")).to_upper()
			_cutaway_hud.spawn_floater(wpos, "DISCLOSURE FILED: %s" % ch, SiloUITheme.COL_AMBER_HDR)
		WorldState.CMD_QM_CRAFT_ITEM:
			_cutaway_hud.spawn_floater(wpos, "FABRICATION QUEUED", SiloUITheme.COL_OK)
		WorldState.CMD_QM_DISPATCH_RATIONS:
			_cutaway_hud.spawn_floater(wpos, "RATION RELIEF SENT", SiloUITheme.COL_INTEL)


func _process(delta: float) -> void:
	_elapsed += delta
	if world_state == null:
		return
	world_state.step_fixed(delta)
	_sync_outcome_modal()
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
		_evaluate_tutorial_live()
		_refresh_guide_banner()
		_role_panel.refresh(world_state, selected_eq_id, selected_room_id, false)
		if _workbench_modal.visible:
			_workbench_modal.refresh(world_state)


func _refresh_visuals(delta: float) -> void:
	if world_state == null:
		return
	var role_id := world_state.active_role_id
	var room_max_wear: Dictionary = {}
	for eq_id_w in world_state.equipment.order:
		var inst_w: Dictionary = world_state.equipment.instances[eq_id_w]
		var w_rid := str(inst_w.get("room_id", ""))
		var w_pct := clampf(100.0 - world_state.equipment.get_worst_component_health(eq_id_w), 0.0, 100.0)
		room_max_wear[w_rid] = maxf(float(room_max_wear.get(w_rid, 0.0)), w_pct)

	for rid in _room_views.keys():
		var rv: RoomBayView = _room_views[rid]
		var rview := world_state.get_role_view(role_id, rid)
		var pstate := str(rview.get("power_state", WorldState.POWER_POWERED))
		if pstate == "unknown":
			pstate = WorldState.POWER_BLACKOUT
		var sig := str(rview.get("signal_status", KnowledgeStore.SIG_LIVE))
		var cctv_on := true if role_id != KnowledgeStore.ROLE_IT else (sig == KnowledgeStore.SIG_LIVE)
		var inf_eyes := (sig == KnowledgeStore.SIG_INFORMANT)
		var rdict := world_state.get_room(rid)
		var locked := bool(rdict.get("door_locked", false))
		var know_room := (role_id != KnowledgeStore.ROLE_IT) or cctv_on or inf_eyes
		var cstate := str(rdict.get("crisis_state", VaultAndCrises.CRISIS_NONE)) if know_room else VaultAndCrises.CRISIS_NONE
		var tapped := (float(rdict.get("wiretap_cycles", 0.0)) > 0.0) and (role_id in [KnowledgeStore.ROLE_IT, KnowledgeStore.ROLE_OBSERVER, KnowledgeStore.ROLE_DEV_LAB])
		var m_wear := float(room_max_wear.get(rid, 0.0)) if know_room else 0.0
		var avg_g := world_state.dwellers.get_room_avg_grievance(rid) if know_room else 0.0
		rv.set_selected(rid == selected_room_id)
		rv.update_lighting(pstate, _elapsed, cstate, tapped, cctv_on, inf_eyes, m_wear, avg_g, locked)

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

	# Update crisp Top Bar vitals + transport highlight
	if _vitals_lbl != null:
		if role_id == KnowledgeStore.ROLE_IT:
			_vitals_lbl.text = "CMP %d · LINKS %d/%d · SUSP %d%%" % [
				int(round(world_state.habitat.it_compute)),
				world_state.data_net.get_online_edge_count(),
				world_state.data_net.edges.size(),
				int(round(world_state.habitat.it_suspicion)),
			]
		elif role_id == KnowledgeStore.ROLE_QM:
			_vitals_lbl.text = "SCRAP %d · RATIONS %d%% · HAULS %d" % [
				world_state.logistics.get_silo_stored("scrap_stock"),
				int(round(world_state.habitat.rations_pct)),
				world_state.logistics.completed_hauls,
			]
		else:
			var h2o_seg := " · H2O %d%%" % int(round(world_state.fluid_net.avg_water_pressure_pct)) if world_state.fluid_net.has_water_network else ""
			_vitals_lbl.text = "PWR %.0f/%.0fMW · AIR %d%%%s" % [
				world_state.power_net.total_supply_mw,
				world_state.power_net.total_demand_mw,
				int(round(world_state.atmosphere.avg_air_quality_pct)),
				h2o_seg,
			]

	var eff := world_state.clock.get_effective_speed()
	var spd_txt := "PAUSED" if world_state.clock.paused else ("0.25x" if world_state.clock.tactical_slowmo else "%.0fx" % eff)
	if world_state.sys_campaign.enabled:
		if world_state.sys_campaign.endless_continued:
			_clock_lbl.text = "Y%d C%02d · ENDLESS · %s" % [world_state.clock.year, world_state.clock.cycle_in_year, spd_txt]
		else:
			_clock_lbl.text = "C%02d/%d · %s" % [mini(world_state.clock.total_cycles + 1, world_state.sys_campaign.target_cycles), world_state.sys_campaign.target_cycles, spd_txt]
	else:
		_clock_lbl.text = "SEED #%d · %.0fs · %s" % [world_state.scenario_seed, world_state.clock.sim_elapsed_seconds, spd_txt]

	for sk in _speed_btns.keys():
		var sb: Button = _speed_btns[sk]
		var is_cur: bool = (sk is String and sk == "pause" and world_state.clock.paused) or (sk is int and not world_state.clock.paused and int(round(eff)) == int(sk))
		sb.modulate = SiloUITheme.COL_AMBER_HDR.lightened(0.24) if is_cur else Color(0.76, 0.80, 0.84, 1.0)

	# Update Screen-Space Cutaway Alert Pins & Hover Tooltips
	if _cutaway_hud != null:
		var vp := get_viewport_rect().size
		if vp.x < 10.0 or vp.y < 10.0:
			vp = Vector2(1600.0, 900.0)
		var rail_cols_2 := _level_rail != null and _level_rail.columns >= 2
		var left_x := (124.0 if rail_cols_2 else 72.0) if (_level_rail != null and _level_rail.visible) else 14.0
		var right_x := vp.x - _get_active_drawer_width(vp.x) - 10.0
		var top_y := (_top_bar.offset_bottom + 8.0) if _top_bar != null else 68.0
		var bot_y := (_lens_panel.position.y - 8.0) if (_lens_panel != null and _lens_panel.visible and _lens_panel.position.y > 100.0) else (vp.y - (SiloUITheme.btn_h(40.0) + 34.0))
		var safe := Rect2(left_x, top_y, maxf(200.0, right_x - left_x), maxf(160.0, bot_y - top_y))
		var blocking := (_workbench_modal != null and _workbench_modal.visible) or (_pause_menu != null and _pause_menu.visible) or (_outcome_modal != null and _outcome_modal.visible)
		var avoid := _directive_card.get_global_rect() if (_directive_card != null and _directive_card.visible) else Rect2()
		if _tutorial_overlay != null and _tutorial_overlay.visible:
			avoid = _tutorial_overlay.get_card_rect()
		_cutaway_hud.update_overlay(
			world_state,
			get_canvas_transform(),
			_room_rect_map,
			_equipment_views,
			safe,
			avoid,
			_hovered_eq_id,
			_hovered_room_id,
			_mouse_screen_pos,
			blocking,
			delta
		)

	if _tutorial_overlay != null and tutorial_director != null and tutorial_director.active:
		var spot := _resolve_tutorial_spotlight_rect()
		var wb_open := _workbench_modal != null and _workbench_modal.visible
		var pause_open := _pause_menu != null and _pause_menu.visible
		_tutorial_overlay.visible = not pause_open
		if not pause_open:
			_tutorial_overlay.update_layout_and_spotlight(
				delta,
				_top_bar.offset_bottom if _top_bar != null else 62.0,
				_level_rail != null and _level_rail.visible,
				wb_open,
				spot
			)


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
		if ke.keycode == KEY_ESCAPE:
			if _workbench_modal.visible:
				close_equipment_workbench()
			elif _pause_menu != null and _pause_menu.visible:
				close_pause_menu()
			else:
				open_pause_menu()
			return
		if ke.keycode == KEY_E and ke.ctrl_pressed and ke.shift_pressed:
			# Hidden developer shortcut to SiloWorkbench (never exposed as a Campaign HUD button!)
			if get_tree() != null:
				get_tree().change_scene_to_file("res://src/tools_runtime/silo_workbench.tscn")
			return
		if _pause_menu != null and _pause_menu.visible:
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

	if _workbench_modal.visible or (_pause_menu != null and _pause_menu.visible) or (_outcome_modal != null and _outcome_modal.visible):
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_mouse_screen_pos = mm.position
		var wp := _screen_to_world(_mouse_screen_pos)
		_hovered_eq_id = _pick_equipment_at(wp)
		_hovered_room_id = _pick_room_at(wp)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if not st.pressed:
			_hovered_eq_id = ""
			_hovered_room_id = ""
			_mouse_screen_pos = Vector2(-999.0, -999.0)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_tutorial_camera_interacted = true
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			var tap_thresh := 22.0 if SiloUITheme.touch_mode else 12.0
			if mb.pressed:
				_left_pressed = true
				_left_press_pos = mb.position
			else:
				if _left_pressed and mb.position.distance_to(_left_press_pos) < tap_thresh and not _camera.is_gesture_active():
					_handle_world_click(_screen_to_world(mb.position))
				elif _left_pressed and (_camera.is_gesture_active() or mb.position.distance_to(_left_press_pos) >= tap_thresh):
					_tutorial_camera_interacted = true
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
	_role_panel.set_active_tab(RoleSlicePanel.TAB_OPS)
	_refresh_guide_banner()
	_role_panel.refresh(world_state, selected_eq_id, selected_room_id, true)


func _pick_equipment_at(world_pos: Vector2) -> String:
	var cam_z := _camera.zoom.x if _camera != null else 1.0
	var best_id := ""
	var best_dist_sq := INF
	for iid in _equipment_views.keys():
		var ev := _equipment_views[iid] as EquipmentNodeView
		if ev.get_world_hitbox(cam_z, SiloUITheme.touch_mode).has_point(world_pos):
			var d_sq := ev.global_position.distance_squared_to(world_pos)
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best_id = str(iid)
	return best_id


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
