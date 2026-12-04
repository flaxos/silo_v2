class_name SiloArchitectStage
extends Node2D
## Player-Facing Silo Architect Mode & Autonomous Observer Survival Laboratory (V3-6 / Phase P5, ADR-038, ADR-044).
## Strictly enforces architect & observer authority (ZERO developer fault-injection cheats!),
## reuses CutawayLayoutBuilder/NetworkGraphOverlay/CrowdRenderer/CutawayCamera 100%,
## supports 1x-20x accelerated survival testing with 15 Hz crowd throttling at 10x/20x,
## multi-seed comparison, and checkpoint-forked Committed Role Entry into VerticalSliceStage!

const DEFAULT_START_BP := "res://data/blueprints/cold_reserve_09.json"
const SILO09_BP := "res://data/blueprints/silo_09_canonical.json"
const SIM_CONFIG_PATH := "res://data/sim_config.json"
const BALANCE_CONFIG_PATH := "res://data/balance_config.json"
const ACTIVE_FORK_ENTRY_PATH := "user://saves/lab_entry_active.json"
const HIGH_SPEED_MAX_STEPS_PER_FRAME := 40
const HIGH_SPEED_VISUAL_INTERVAL := 1.0 / 15.0

const TOOL_SELECT := "select"
const TOOL_ADD_ROOM := "add_room"
const TOOL_PLACE_EQ := "place_eq"
const TOOL_WIRE_POWER := "wire_power"
const TOOL_WIRE_DATA := "wire_data"
const TOOL_WIRE_WATER := "wire_water"
const TOOL_DELETE := "delete"

static var pending_blueprint_path: String = ""

var service: BlueprintService
var catalog: EquipmentCatalog
var world_state: WorldState
var observer_lab_active: bool = false
var active_tool: String = TOOL_SELECT
var selected_room_id: String = ""
var selected_eq_id: String = ""
var last_checkpoint_path: String = ""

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
var _outer_rect: Rect2 = Rect2()

var _ui_layer: CanvasLayer
var _top_bar: PanelContainer
var _title_lbl: Label
var _edit_row: HBoxContainer
var _lab_row: HBoxContainer
var _quick_lab_btn: Button
var _clock_lbl: Label
var _tool_btns: Dictionary = {}
var _speed_btns: Dictionary = {}
var _arch_panel: ArchitectPanel
var _lab_panel: ObserverLabPanel
var onboarding_hints: OnboardingHints
var _hint_strip: ContextualHintStrip
var _hints_toggle_btn: Button

var _elapsed: float = 0.0
var _visual_accum: float = 0.0
var _left_pressed: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO
var _hovered_eq_id: String = ""


func _ready() -> void:
	_sim_cfg = _load_json(SIM_CONFIG_PATH)
	_bal_cfg = _load_json(BALANCE_CONFIG_PATH)
	catalog = EquipmentCatalog.load_from_file()
	service = BlueprintService.new(catalog)
	onboarding_hints = OnboardingHints.new()
	onboarding_hints.load_prefs()

	var init_bp := pending_blueprint_path if not pending_blueprint_path.is_empty() else DEFAULT_START_BP
	pending_blueprint_path = ""
	if FileAccess.file_exists(init_bp):
		service.load_from_file(init_bp)
	else:
		create_starter_blueprint("blank_4l")

	_light_tex = CutawayLayoutBuilder.create_radial_light_texture()
	_unshaded_add_mat = CutawayLayoutBuilder.create_unshaded_add_material()

	_ambient_modulate = CanvasModulate.new()
	_ambient_modulate.color = Color(0.56, 0.60, 0.66, 1.0)
	add_child(_ambient_modulate)

	_cutaway_root = Node2D.new()
	_cutaway_root.name = "CutawayRoot"
	add_child(_cutaway_root)

	_grid_overlay = GridSnapOverlay.new()
	add_child(_grid_overlay)

	_net_overlay = NetworkGraphOverlay.new()
	add_child(_net_overlay)

	_camera = CutawayCamera.new()
	add_child(_camera)
	_camera.make_current()

	_build_ui()
	_rebuild_cutaway(true)
	_arch_panel.refresh_blueprint_library(service.source_path)
	_arch_panel.sync_stock_from_blueprint(service.blueprint)
	set_active_tool(TOOL_SELECT)
	_refresh_architect_ui()


func _build_ui() -> void:
	var is_mobile := OS.has_feature("mobile") or OS.has_feature("android")
	if is_mobile:
		SiloUITheme.touch_mode = true

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "ArchitectUI"
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = SiloUITheme.build_theme()
	_ui_layer.add_child(root)

	# Top Bar (swaps cleanly between Silo Architect tools & Observer Survival Lab 1x-20x transport!)
	_top_bar = PanelContainer.new()
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.offset_bottom = SiloUITheme.btn_h(56.0) + 8.0
	_top_bar.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_AMBER_HDR, 2, 0, 8, 6))
	root.add_child(_top_bar)

	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 5)
	_top_bar.add_child(tb)

	var b_menu := SiloUITheme.make_btn("← TITLE", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "Return to the SILO v2 Title Screen.")
	b_menu.pressed.connect(func() -> void:
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/title_stage.tscn")
	)
	tb.add_child(b_menu)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_CARD)
	_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	tb.add_child(_title_lbl)

	# Architect Mode Tools Row
	_edit_row = HBoxContainer.new()
	_edit_row.add_theme_constant_override("separation", 4)
	tb.add_child(_edit_row)
	for spec in [
		[TOOL_SELECT, "SELECT"],
		[TOOL_ADD_ROOM, "+ROOM"],
		[TOOL_PLACE_EQ, "+MACHINE"],
		[TOOL_WIRE_POWER, "WIRE PWR"],
		[TOOL_WIRE_DATA, "WIRE DATA"],
		[TOOL_WIRE_WATER, "WIRE H2O"],
		[TOOL_DELETE, "DEL"],
	]:
		var tid := str(spec[0])
		var b := SiloUITheme.make_btn(str(spec[1]), SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META)
		b.pressed.connect(func() -> void: set_active_tool(tid))
		_edit_row.add_child(b)
		_tool_btns[tid] = b

	var b_undo := SiloUITheme.make_btn("UNDO", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META)
	b_undo.pressed.connect(_do_undo)
	_edit_row.add_child(b_undo)

	var b_redo := SiloUITheme.make_btn("REDO", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META)
	b_redo.pressed.connect(_do_redo)
	_edit_row.add_child(b_redo)

	var b_dev := SiloUITheme.make_btn("DEV LAB", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "Open Developer Blueprint Workbench & Fault-Injection Sim Lab.")
	b_dev.pressed.connect(func() -> void:
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/tools_runtime/silo_workbench.tscn")
	)
	_edit_row.add_child(b_dev)

	# Observer Survival Lab Transport Row (1x / 2x / 4x / 10x / 20x!)
	_lab_row = HBoxContainer.new()
	_lab_row.add_theme_constant_override("separation", 4)
	_lab_row.visible = false
	tb.add_child(_lab_row)

	var b_back_arch := SiloUITheme.make_btn("◀ ARCHITECT", SiloUITheme.COL_AMBER_HDR, 34.0, SiloUITheme.FS_META, "Stop Survival Lab and return to Silo Architect to adjust rooms or wiring.")
	b_back_arch.pressed.connect(exit_observer_lab)
	_lab_row.add_child(b_back_arch)

	var b_pause := SiloUITheme.make_btn("PAUSE/PLAY", SiloUITheme.COL_INTEL, 34.0, SiloUITheme.FS_META)
	b_pause.pressed.connect(func() -> void:
		if world_state != null:
			world_state.enqueue_command(WorldState.CMD_TOGGLE_PAUSE)
	)
	_lab_row.add_child(b_pause)

	var b_step := SiloUITheme.make_btn("STEP +1", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META)
	b_step.pressed.connect(step_observer_once)
	_lab_row.add_child(b_step)

	for spd in [1.0, 2.0, 4.0, 10.0, 20.0]:
		var sv := float(spd)
		var sb := SiloUITheme.make_btn("%dx" % int(sv), SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META)
		sb.pressed.connect(func() -> void: set_observer_speed(sv))
		_lab_row.add_child(sb)
		_speed_btns[int(sv)] = sb

	for lspec in [["PWR", "power"], ["AIR", "air"], ["H2O", "water"], ["HEAT", "heat"], ["DATA", "data"]]:
		var lid := str(lspec[1])
		var lb := SiloUITheme.make_btn(str(lspec[0]), SiloUITheme.COL_INTEL, 34.0, SiloUITheme.FS_META)
		lb.pressed.connect(func() -> void: _toggle_lab_overlay(lid))
		_lab_row.add_child(lb)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.add_child(sp)

	_quick_lab_btn = SiloUITheme.make_btn("▶ SURVIVAL LAB", SiloUITheme.COL_OK, 34.0, SiloUITheme.FS_META, "Launch 1x-20x Autonomous Observer Survival Laboratory on this silo.")
	_quick_lab_btn.pressed.connect(func() -> void: enter_observer_lab())
	tb.add_child(_quick_lab_btn)

	_clock_lbl = Label.new()
	_clock_lbl.text = ""
	_clock_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_clock_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_clock_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	tb.add_child(_clock_lbl)

	# Right Architect Drawer
	_arch_panel = ArchitectPanel.new()
	_arch_panel.anchor_left = 1.0
	_arch_panel.anchor_right = 1.0
	_arch_panel.anchor_top = 0.0
	_arch_panel.anchor_bottom = 1.0
	_arch_panel.offset_left = -416.0
	_arch_panel.offset_top = _top_bar.offset_bottom
	root.add_child(_arch_panel)
	_arch_panel.room_template_selected.connect(func(_t: String) -> void: _refresh_architect_ui())
	_arch_panel.equipment_def_selected.connect(func(_d: String) -> void: _refresh_architect_ui())
	_arch_panel.diagnostic_focus_requested.connect(_focus_target)
	_arch_panel.delete_selected_requested.connect(_delete_selected)
	_arch_panel.starter_requested.connect(create_starter_blueprint)
	_arch_panel.blueprint_load_requested.connect(load_blueprint_file)
	_arch_panel.blueprint_save_requested.connect(save_custom_blueprint)
	_arch_panel.metadata_changed.connect(_on_silo_name_changed)
	_arch_panel.equipment_tuned.connect(_on_equipment_tuned)
	_arch_panel.stock_changed.connect(_on_stock_changed)
	_arch_panel.launch_observer_requested.connect(enter_observer_lab)
	_arch_panel.launch_role_requested.connect(launch_role_directly)

	# Right Observer Survival Lab Drawer
	_lab_panel = ObserverLabPanel.new()
	_lab_panel.anchor_left = 1.0
	_lab_panel.anchor_right = 1.0
	_lab_panel.anchor_top = 0.0
	_lab_panel.anchor_bottom = 1.0
	_lab_panel.offset_left = -416.0
	_lab_panel.offset_top = _top_bar.offset_bottom
	_lab_panel.visible = false
	root.add_child(_lab_panel)
	_lab_panel.focus_target_requested.connect(_focus_target)
	_lab_panel.compare_seeds_requested.connect(run_multi_seed_comparison)
	_lab_panel.enter_role_requested.connect(enter_role_from_lab)
	_lab_panel.back_to_architect_requested.connect(exit_observer_lab)

	# Bottom-Left Skippable Contextual Onboarding Strip + Toggle (V3-8)
	_hint_strip = ContextualHintStrip.new()
	_hint_strip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint_strip.offset_left = 14.0
	_hint_strip.offset_right = 694.0
	_hint_strip.offset_bottom = -14.0
	_hint_strip.offset_top = -(SiloUITheme.btn_h(40.0) + 74.0)
	_hint_strip.hint_dismissed.connect(func(hid: String) -> void:
		if onboarding_hints != null:
			onboarding_hints.dismiss(hid)
			onboarding_hints.save_prefs()
			_refresh_contextual_hints()
	)
	_hint_strip.skip_all_requested.connect(func() -> void:
		if onboarding_hints != null:
			onboarding_hints.skip_all()
			onboarding_hints.save_prefs()
			_refresh_contextual_hints()
	)
	root.add_child(_hint_strip)

	_hints_toggle_btn = SiloUITheme.make_btn("HINTS: ON", SiloUITheme.COL_INTEL, 36.0, SiloUITheme.FS_META, "Toggle or reset skippable Silo Architect & Survival Lab tips.")
	_hints_toggle_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hints_toggle_btn.offset_left = 706.0
	_hints_toggle_btn.offset_right = 824.0
	_hints_toggle_btn.offset_bottom = -14.0
	_hints_toggle_btn.offset_top = -(SiloUITheme.btn_h(36.0) + 14.0)
	_hints_toggle_btn.pressed.connect(func() -> void:
		if onboarding_hints == null:
			return
		if onboarding_hints.enabled:
			onboarding_hints.set_enabled(false)
		else:
			onboarding_hints.reset_progress()
		onboarding_hints.save_prefs()
		_refresh_contextual_hints()
	)
	root.add_child(_hints_toggle_btn)


func create_starter_blueprint(kind: String) -> Dictionary:
	if observer_lab_active:
		exit_observer_lab()
	if kind == "clone_silo09":
		var lr := service.load_from_file(SILO09_BP)
		if bool(lr.get("ok", false)):
			var cid := "custom_silo09_%d" % (_arch_panel.starting_seed % 1000 if _arch_panel != null else 101)
			service.set_metadata({"blueprint_id": cid, "silo_name": "CUSTOM SILO-09 CLONE"})
			service.source_path = ""
	elif kind == "clone_cold":
		var lr := service.load_from_file(DEFAULT_START_BP)
		if bool(lr.get("ok", false)):
			var cid := "custom_cold_%d" % (_arch_panel.starting_seed % 1000 if _arch_panel != null else 102)
			service.set_metadata({"blueprint_id": cid, "silo_name": "CUSTOM COLD RESERVE"})
			service.source_path = ""
	else:
		# Brand-new clean 4-level starter using our new Empty Concrete Bay Shell ready for expansion!
		service.create_blank_blueprint("custom_silo_4l", "CUSTOM SILO ALPHA", 4, 1, false)
		var ops := [
			{"op": "set_metadata", "patch": {"grid": {"wing_slots": 1, "wall_margin": 340, "crown_cap_height": 240, "bedrock_floor_height": 240}, "spine": {"spine_levels": 4, "has_generator_gantry": false}}},
			{"op": "add_room", "id": "arch_l01_hab", "level": 1, "wing": "left", "slot": 0, "template": "habitation", "tags": ["housing", "hab_mid"], "lighting_breaker_eq": "arch_brk_life"},
			{"op": "add_room", "id": "arch_l01_it", "level": 1, "wing": "right", "slot": 0, "template": "it_core", "tags": ["it_core", "workplace_it"], "lighting_breaker_eq": "arch_brk_ops"},
			{"op": "add_room", "id": "arch_l02_supply", "level": 2, "wing": "left", "slot": 0, "template": "supply", "tags": ["supply_warehouse", "workplace_mid"], "lighting_breaker_eq": "arch_brk_ops"},
			{"op": "add_room", "id": "arch_l02_shell", "level": 2, "wing": "right", "slot": 0, "template": "modular_shell", "tags": ["engineering_shop", "foundry", "workplace_deep"], "lighting_breaker_eq": "arch_brk_ops"},
			{"op": "add_room", "id": "arch_l03_life", "level": 3, "wing": "left", "slot": 0, "template": "modular_shell", "tags": ["air_scrubber", "workplace_deep"], "lighting_breaker_eq": "arch_brk_life"},
			{"op": "add_room", "id": "arch_l03_switch", "level": 3, "wing": "right", "slot": 0, "template": "modular_shell", "tags": ["power_control", "workplace_deep"], "lighting_breaker_eq": "arch_brk_main"},
			{"op": "add_room", "id": "arch_l04_gen", "level": 4, "wing": "right", "slot": 0, "template": "foundry", "tags": ["power_gen", "workplace_deep"], "lighting_breaker_eq": "arch_brk_main"},
			{"op": "place_equipment", "instance_id": "arch_it_core", "def_id": "eq_def_it_mainframe", "room_id": "arch_l01_it", "local_pos": [0.10, 0.24], "label": "IT Mainframe"},
			{"op": "place_equipment", "instance_id": "arch_rack", "def_id": "eq_def_supply_rack", "room_id": "arch_l02_supply", "local_pos": [-0.08, 0.24], "label": "Supply Rack"},
			{"op": "place_equipment", "instance_id": "arch_relay", "def_id": "eq_def_data_relay", "room_id": "arch_l02_shell", "local_pos": [0.28, -0.14], "label": "Spine Data Relay"},
			{"op": "place_equipment", "instance_id": "arch_scrubber", "def_id": "eq_def_cold_reserve_scrubber", "room_id": "arch_l03_life", "local_pos": [0.0, 0.24], "label": "Cryo Air Scrubber"},
			{"op": "place_equipment", "instance_id": "arch_brk_main", "def_id": "eq_def_breaker_panel", "room_id": "arch_l03_switch", "local_pos": [-0.28, 0.24], "initial_state": {"closed": true, "trip_rating_mw": 48.0}, "label": "Main Switchboard"},
			{"op": "place_equipment", "instance_id": "arch_brk_life", "def_id": "eq_def_breaker_panel", "room_id": "arch_l03_switch", "local_pos": [0.02, 0.24], "initial_state": {"closed": true, "trip_rating_mw": 24.0}, "label": "Life-Support Breaker"},
			{"op": "place_equipment", "instance_id": "arch_brk_ops", "def_id": "eq_def_breaker_panel", "room_id": "arch_l03_switch", "local_pos": [0.32, 0.24], "initial_state": {"closed": true, "trip_rating_mw": 24.0}, "label": "Operations Breaker"},
			{"op": "place_equipment", "instance_id": "arch_gen", "def_id": "eq_def_generator_turbine", "room_id": "arch_l04_gen", "local_pos": [0.0, 0.24], "initial_state": {"rated_supply_mw": 46.0}, "label": "Primary Turbine"},
			{"op": "connect_ports", "network": "power", "from_eq": "arch_gen", "from_port": "pwr_out", "to_eq": "arch_brk_main", "to_port": "pwr_in", "rated_mw": 50.0},
			{"op": "connect_ports", "network": "power", "from_eq": "arch_brk_main", "from_port": "pwr_out_a", "to_eq": "arch_brk_life", "to_port": "pwr_in", "rated_mw": 28.0},
			{"op": "connect_ports", "network": "power", "from_eq": "arch_brk_main", "from_port": "pwr_out_b", "to_eq": "arch_brk_ops", "to_port": "pwr_in", "rated_mw": 28.0},
			{"op": "connect_ports", "network": "power", "from_eq": "arch_brk_life", "from_port": "pwr_out_a", "to_eq": "arch_scrubber", "to_port": "pwr_in", "rated_mw": 22.0},
			{"op": "connect_ports", "network": "power", "from_eq": "arch_brk_ops", "from_port": "pwr_out_a", "to_eq": "arch_it_core", "to_port": "pwr_in", "rated_mw": 16.0},
			{"op": "connect_ports", "network": "power", "from_eq": "arch_brk_ops", "from_port": "pwr_out_b", "to_eq": "arch_relay", "to_port": "pwr_in", "rated_mw": 8.0},
			{"op": "connect_ports", "network": "data", "from_eq": "arch_it_core", "from_port": "data_trunk_a", "to_eq": "arch_rack", "to_port": "data_tap"},
			{"op": "connect_ports", "network": "data", "from_eq": "arch_it_core", "from_port": "data_trunk_b", "to_eq": "arch_relay", "to_port": "data_in"},
			{"op": "connect_ports", "network": "data", "from_eq": "arch_relay", "from_port": "data_out", "to_eq": "arch_scrubber", "to_port": "data_tap"},
			{"op": "connect_ports", "network": "data", "from_eq": "arch_relay", "from_port": "data_out", "to_eq": "arch_gen", "to_port": "data_tap"},
			{"op": "set_initial_inventory", "room_id": "arch_l02_supply", "max_slots": 24, "items": {"part_seal": 4, "part_relay": 4, "part_coil": 2, "crate_rations": 6}},
		]
		service.apply_ops_batch(ops, true)

	selected_room_id = ""
	selected_eq_id = ""
	_rebuild_cutaway(true)
	if _arch_panel != null:
		_arch_panel.sync_stock_from_blueprint(service.blueprint)
		_arch_panel.refresh_blueprint_library(service.source_path)
		_arch_panel.set_status_message("Loaded '%s'. Customize bays/machinery or run Survival Lab!" % str(service.blueprint.get("silo_name", "")), SiloUITheme.COL_OK)
		_arch_panel.invalidate_cache()
		_refresh_architect_ui()
	return {"ok": true}


func load_blueprint_file(bp_path: String) -> Dictionary:
	if observer_lab_active:
		exit_observer_lab()
	var res := service.load_from_file(bp_path)
	if not bool(res.get("ok", false)):
		_arch_panel.set_status_message(str(res.get("error", "Could not open blueprint.")), SiloUITheme.COL_CRIT)
		return res
	selected_room_id = ""
	selected_eq_id = ""
	_rebuild_cutaway(true)
	_arch_panel.sync_stock_from_blueprint(service.blueprint)
	_arch_panel.refresh_blueprint_library(bp_path)
	_arch_panel.set_status_message("Opened blueprint '%s'." % str(service.blueprint.get("silo_name", "")), SiloUITheme.COL_INTEL)
	_arch_panel.invalidate_cache()
	_refresh_architect_ui()
	return res


func save_custom_blueprint(custom_name: String = "", explicit_path: String = "") -> Dictionary:
	var sname := custom_name if not custom_name.is_empty() else str(service.blueprint.get("silo_name", "CUSTOM SILO"))
	var slug := _slugify(sname)
	if slug.is_empty():
		slug = "custom_silo"
	service.set_metadata({"blueprint_id": slug, "silo_name": sname.to_upper()})
	var target := explicit_path
	if target.is_empty():
		target = "user://blueprints/%s.json" % slug
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target.get_base_dir()))
	var res := service.save_to_file(target, true)
	if bool(res.get("ok", false)):
		_arch_panel.refresh_blueprint_library(target)
		_arch_panel.set_status_message("Saved custom blueprint to library (%s)." % target.get_file(), SiloUITheme.COL_OK)
	else:
		_arch_panel.set_status_message(str(res.get("error", "Fix validation errors before saving.")), SiloUITheme.COL_CRIT)
	_arch_panel.invalidate_cache()
	_refresh_architect_ui()
	return res


func enter_observer_lab(seed_val: int = -1, pop_target: int = -1) -> Dictionary:
	var val := service.validate(true)
	if not bool(val["ok"]):
		_arch_panel.set_status_message("Fix %d validation error(s) before launching Survival Lab." % int(val["error_count"]), SiloUITheme.COL_CRIT)
		return {"ok": false, "validation": val}

	var use_seed := seed_val if seed_val > 0 else _arch_panel.starting_seed
	var use_pop := pop_target if pop_target > 0 else _arch_panel.starting_pop
	if world_state != null:
		world_state.dispose()
	world_state = WorldState.new(use_seed)
	# Strictly OBSERVER authority (enable_dev_lab = false!) — ZERO dev fault injection cheats!
	world_state.load_blueprint(service.blueprint, catalog, _sim_cfg, _bal_cfg, use_pop, false, KnowledgeStore.ROLE_OBSERVER)

	observer_lab_active = true
	_visual_accum = 0.0
	_grid_overlay.active = false
	_net_overlay.wire_active = false
	_net_overlay.show_ports = false
	_net_overlay.view_role_id = KnowledgeStore.ROLE_OBSERVER
	_net_overlay.show_power_graph = true
	_net_overlay.show_air_overlay = true
	_net_overlay.show_data_graph = false

	if _crowd_renderer != null and is_instance_valid(_crowd_renderer):
		_crowd_renderer.queue_free()
	_crowd_renderer = CrowdRenderer.new()
	_crowd_renderer.name = "ObserverCrowd"
	_cutaway_root.add_child(_crowd_renderer)
	_crowd_renderer.setup(world_state.room_order, _room_rect_map, world_state.rooms, _spine_view, maxi(world_state.dwellers.count, 48))

	_edit_row.visible = false
	_lab_row.visible = true
	if _quick_lab_btn != null:
		_quick_lab_btn.visible = false
	_arch_panel.visible = false
	_lab_panel.visible = true
	_lab_panel.clear_comparison()
	_top_bar.add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.04, 0.08, 0.11, 0.98), SiloUITheme.COL_INTEL, 2, 0, 8, 6))
	_update_title()
	set_observer_speed(4.0)
	_refresh_lab_visuals(0.0)
	_refresh_contextual_hints()
	return {"ok": true, "seed": use_seed, "dwellers": world_state.dwellers.count}


func exit_observer_lab() -> void:
	observer_lab_active = false
	if _crowd_renderer != null and is_instance_valid(_crowd_renderer):
		_crowd_renderer.queue_free()
		_crowd_renderer = null
	if world_state != null:
		world_state.dispose()
		world_state = null
	_edit_row.visible = true
	_lab_row.visible = false
	if _quick_lab_btn != null:
		_quick_lab_btn.visible = true
	_arch_panel.visible = true
	_lab_panel.visible = false
	_top_bar.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_AMBER_HDR, 2, 0, 8, 6))
	_clock_lbl.text = ""
	_grid_overlay.active = true
	_net_overlay.show_ports = (active_tool == TOOL_WIRE_POWER or active_tool == TOOL_WIRE_DATA or active_tool == TOOL_WIRE_WATER)
	_rebuild_cutaway(false)
	_arch_panel.invalidate_cache()
	_refresh_architect_ui()
	_refresh_contextual_hints()


func set_observer_speed(speed_val: float) -> void:
	if world_state == null:
		return
	world_state.clock.set_paused(false)
	world_state.clock.set_speed(speed_val)
	for k in _speed_btns.keys():
		var b: Button = _speed_btns[k]
		b.modulate = SiloUITheme.COL_INTEL.lightened(0.24) if int(k) == int(round(speed_val)) else Color(0.74, 0.78, 0.82, 1.0)


func step_observer_once() -> void:
	if world_state == null:
		return
	world_state.clock.set_paused(false)
	world_state.step_fixed(WorldState.FIXED_STEP_SECONDS)
	world_state.clock.set_paused(true)
	_refresh_lab_visuals(0.0)


func run_multi_seed_comparison(cycles_per_seed: int = 3) -> Array[Dictionary]:
	var s0 := world_state.scenario_seed if world_state != null else _arch_panel.starting_seed
	var pop := world_state.dwellers.count if world_state != null else _arch_panel.starting_pop
	var seeds: Array[int] = [s0, s0 + 1, s0 + 2]
	var results := SurvivalReport.compare_seeds(service.blueprint, catalog, seeds, cycles_per_seed, pop, _sim_cfg, _bal_cfg)
	_lab_panel.set_seed_comparison_results(results)
	return results


func enter_role_from_lab(target_role: String, transition_scene: bool = true) -> Dictionary:
	## Auto-saves Observer checkpoint, transitions WorldState to strict role authority, and enters VerticalSliceStage!
	if not observer_lab_active or world_state == null:
		return {"ok": false, "error": "observer_lab_inactive"}
	var res := world_state.enter_role_from_observer(target_role)
	if not bool(res.get("ok", false)):
		return res
	last_checkpoint_path = str(res.get("checkpoint_path", ""))
	var saved_active := SaveManager.save_to_file(world_state, ACTIVE_FORK_ENTRY_PATH)
	res["active_entry_path"] = ACTIVE_FORK_ENTRY_PATH if saved_active else ""
	if transition_scene and saved_active and get_tree() != null:
		VerticalSliceStage.pending_fork_save_path = ACTIVE_FORK_ENTRY_PATH
		VerticalSliceStage.pending_observer_checkpoint_path = last_checkpoint_path
		get_tree().change_scene_to_file("res://src/game/vertical_slice_stage.tscn")
	return res


func launch_role_directly(target_role: String, seed_val: int, pop_target: int, transition_scene: bool = true) -> Dictionary:
	var val := service.validate(true)
	if not bool(val["ok"]):
		_arch_panel.set_status_message("Fix %d validation error(s) before entering." % int(val["error_count"]), SiloUITheme.COL_CRIT)
		return {"ok": false, "validation": val}
	var ws := WorldState.new(seed_val)
	ws.load_blueprint(service.blueprint, catalog, _sim_cfg, _bal_cfg, pop_target, false, target_role)
	var saved_ok := SaveManager.save_to_file(ws, ACTIVE_FORK_ENTRY_PATH)
	ws.dispose()
	if transition_scene and saved_ok and get_tree() != null:
		VerticalSliceStage.pending_fork_save_path = ACTIVE_FORK_ENTRY_PATH
		VerticalSliceStage.pending_observer_checkpoint_path = ""
		get_tree().change_scene_to_file("res://src/game/vertical_slice_stage.tscn")
	return {"ok": saved_ok, "role_id": target_role, "entry_path": ACTIVE_FORK_ENTRY_PATH}


func set_active_tool(tool_id: String) -> void:
	active_tool = tool_id
	_net_overlay.wire_active = false
	_net_overlay.wire_from_port = {}
	_net_overlay.show_ports = (tool_id == TOOL_WIRE_POWER or tool_id == TOOL_WIRE_DATA or tool_id == TOOL_WIRE_WATER)
	_net_overlay.show_data_graph = (tool_id == TOOL_WIRE_DATA)
	_net_overlay.show_water_graph = (tool_id == TOOL_WIRE_WATER)
	_net_overlay.wire_network = "data" if tool_id == TOOL_WIRE_DATA else ("water" if tool_id == TOOL_WIRE_WATER else "power")
	_grid_overlay.show_empty_slots = (tool_id == TOOL_ADD_ROOM)
	_grid_overlay.show_subgrid_room_id = ""
	for tid in _tool_btns.keys():
		var b: Button = _tool_btns[tid]
		b.add_theme_stylebox_override("normal", SiloUITheme.panel_style(Color(0.08, 0.14, 0.18, 0.96), SiloUITheme.COL_OK if tid == tool_id else SiloUITheme.COL_BORDER_STEEL, 1, 3, 10, 6))
	_grid_overlay.queue_redraw()
	_net_overlay.queue_redraw()
	_arch_panel.invalidate_cache()
	_refresh_architect_ui()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.25) if DisplayServer.get_name() != "headless" else delta
	_elapsed += dt
	if observer_lab_active and world_state != null:
		var spd := world_state.clock.get_effective_speed()
		if spd >= 10.0 and not world_state.clock.paused:
			# Accelerated 10x-20x batching up to 40 fixed ticks/frame while throttling crowd visuals to 15 Hz!
			var steps := mini(HIGH_SPEED_MAX_STEPS_PER_FRAME, maxi(1, int(round((dt * spd) / WorldState.FIXED_STEP_SECONDS))))
			for _s in range(steps):
				world_state.step_fixed(WorldState.FIXED_STEP_SECONDS / maxf(spd, 1.0))
			_visual_accum += dt
			if _visual_accum >= HIGH_SPEED_VISUAL_INTERVAL:
				_visual_accum = 0.0
				_refresh_lab_visuals(dt)
		else:
			world_state.step_fixed(dt)
			_refresh_lab_visuals(dt)
	else:
		_update_edit_hover()
		_net_overlay.update_edit_time(_elapsed)


func _refresh_lab_visuals(_dt: float) -> void:
	if world_state == null:
		return
	for rid in _room_views.keys():
		var rv: RoomBayView = _room_views[rid]
		rv.update_lighting(world_state.get_room_power_state(rid), _elapsed, VaultAndCrises.CRISIS_NONE, false, true, false, 0.0, 0.0, world_state.is_room_door_locked(rid))
	for iid in _equipment_views.keys():
		(_equipment_views[iid] as EquipmentNodeView).update_from_sim(world_state.equipment.get_instance(iid), _elapsed)
	_net_overlay.update_from_world(world_state, _elapsed)
	if _crowd_renderer != null and is_instance_valid(_crowd_renderer):
		var interp_dt := 0.0 if world_state.clock.paused else world_state.sim_accumulator
		_crowd_renderer.update_crowd(world_state.dwellers, _elapsed, world_state.rooms, interp_dt)
	_clock_lbl.text = "YR %d · C%02d · %.0fx" % [world_state.clock.year, world_state.clock.cycle_in_year, world_state.clock.get_effective_speed()]
	_lab_panel.refresh(world_state)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_Z and ke.ctrl_pressed and not observer_lab_active:
			_do_undo()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_Y and ke.ctrl_pressed and not observer_lab_active:
			_do_redo()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_ESCAPE:
			_net_overlay.wire_active = false
			_net_overlay.wire_from_port = {}
			_net_overlay.queue_redraw()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_SPACE and observer_lab_active and world_state != null:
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
				if mb.position.distance_to(_left_press_pos) < 18.0 and not _camera.is_gesture_active():
					_handle_world_tap(get_global_mouse_position())
					get_viewport().set_input_as_handled()


func _handle_world_tap(wpos: Vector2) -> void:
	if observer_lab_active:
		var pr := _pick_room_at_world(wpos)
		if not pr.is_empty():
			_focus_target(pr, "")
		return
	match active_tool:
		TOOL_ADD_ROOM:
			var cell := _grid_overlay.pick_empty_cell_at_world(wpos)
			if bool(cell.get("ok", false)):
				var rid := service.generate_unique_room_id("r_%s" % _arch_panel.active_room_template.substr(0, 4))
				var res := service.add_room(rid, int(cell["level"]), str(cell["wing"]), int(cell["slot"]), _arch_panel.active_room_template)
				if bool(res["ok"]):
					selected_room_id = rid
					selected_eq_id = ""
					_rebuild_cutaway(false)
					_arch_panel.set_status_message("Built bay on Level %02d (%s wing)." % [int(cell["level"]), str(cell["wing"])], SiloUITheme.COL_OK)
				else:
					_arch_panel.set_status_message(str(res.get("error", "")), SiloUITheme.COL_CRIT)
				_arch_panel.invalidate_cache()
				_refresh_architect_ui()
		TOOL_PLACE_EQ:
			var rid := _pick_room_at_world(wpos)
			if not rid.is_empty():
				var rect: Rect2 = _room_rect_map[rid]
				var lx := clampf((wpos.x - rect.get_center().x) / maxf(rect.size.x, 1.0), -0.36, 0.36)
				var ly := clampf((wpos.y - rect.get_center().y) / maxf(rect.size.y, 1.0), -0.30, 0.26)
				var iid := service.generate_unique_equipment_id(_arch_panel.active_eq_def)
				var res := service.place_equipment(iid, _arch_panel.active_eq_def, rid, [lx, ly])
				if bool(res["ok"]):
					selected_eq_id = iid
					selected_room_id = rid
					_rebuild_cutaway(false)
					_arch_panel.set_status_message("Installed %s." % str(catalog.get_def(_arch_panel.active_eq_def).get("name", "machine")), SiloUITheme.COL_OK)
				else:
					_arch_panel.set_status_message(str(res.get("error", "")), SiloUITheme.COL_CRIT)
				_arch_panel.invalidate_cache()
				_refresh_architect_ui()
		TOOL_WIRE_POWER, TOOL_WIRE_DATA, TOOL_WIRE_WATER:
			var net := "data" if active_tool == TOOL_WIRE_DATA else ("water" if active_tool == TOOL_WIRE_WATER else "power")
			var pick_r := (42.0 if SiloUITheme.touch_mode else 30.0) / maxf(_camera.zoom.x, 0.30)
			var port := _net_overlay.pick_port_at_world(wpos, pick_r, net)
			if port.is_empty():
				_net_overlay.wire_active = false
				_net_overlay.wire_from_port = {}
				_net_overlay.queue_redraw()
				return
			if not _net_overlay.wire_active:
				if str(port["dir"]) != "out":
					_arch_panel.set_status_message("Tap an OUT socket first, then tap a matching IN socket.", SiloUITheme.COL_WARN)
					return
				_net_overlay.wire_active = true
				_net_overlay.wire_from_port = port
				_arch_panel.set_status_message("Source selected — now tap the target IN socket to connect.", SiloUITheme.COL_INTEL)
			else:
				var fp := _net_overlay.wire_from_port
				var res := service.connect_ports(net, str(fp["eq_id"]), str(fp["port_id"]), str(port["eq_id"]), str(port["port_id"]))
				_net_overlay.wire_active = false
				_net_overlay.wire_from_port = {}
				if bool(res["ok"]):
					_net_overlay.set_blueprint_edges(service.blueprint)
					_arch_panel.set_status_message("Connected %s line." % net, SiloUITheme.COL_OK)
				else:
					_arch_panel.set_status_message(str(res.get("error", "")), SiloUITheme.COL_CRIT)
				_arch_panel.invalidate_cache()
				_refresh_architect_ui()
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
				selected_eq_id = peq
				selected_room_id = (_equipment_views[peq] as EquipmentNodeView).room_id
			else:
				var pr := _pick_room_at_world(wpos)
				if not pr.is_empty():
					selected_room_id = pr
					selected_eq_id = ""
			_sync_selection_visuals()
			_arch_panel.invalidate_cache()
			_refresh_architect_ui()


func _rebuild_cutaway(reset_camera: bool = false) -> void:
	for c in _cutaway_root.get_children():
		c.queue_free()
	var built := CutawayLayoutBuilder.build_cutaway(_cutaway_root, service.blueprint, catalog, _light_tex, _unshaded_add_mat)
	_spine_view = built["spine_view"]
	_doors_overlay = built["doors_overlay"]
	_room_views = built["room_views"]
	_room_rect_map = built["room_rect_map"]
	_equipment_views = built["equipment_views"]
	_door_records = built["door_records"]
	_outer_rect = built["outer_rect"]

	var spine_w := float((service.blueprint.get("grid", {}) as Dictionary).get("spine_width", 768.0))
	_grid_overlay.configure(service.blueprint, _room_rect_map)
	_net_overlay.bind_scene(_equipment_views, _room_rect_map, spine_w)
	_net_overlay.set_blueprint_edges(service.blueprint)

	if reset_camera:
		var vp := get_viewport_rect().size
		if vp.x < 10.0 or vp.y < 10.0:
			vp = Vector2(1600.0, 900.0)
		var usable_w := maxf(vp.x - 440.0, 480.0)
		var usable_h := maxf(vp.y - 90.0, 360.0)
		var z := clampf(minf(usable_w / maxf(_outer_rect.size.x, 1.0), usable_h / maxf(_outer_rect.size.y, 1.0)) * 0.94, 0.11, 0.56)
		_camera.configure_bounds(_outer_rect, _outer_rect.get_center() + Vector2(210.0 / maxf(z, 0.12), 0.0), z)
	_sync_selection_visuals()
	_update_title()


func _update_edit_hover() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var wpos := get_global_mouse_position()
	if active_tool == TOOL_ADD_ROOM:
		_grid_overlay.set_hovered_cell(_grid_overlay.pick_empty_cell_at_world(wpos))
	elif active_tool == TOOL_PLACE_EQ:
		_grid_overlay.show_subgrid_room_id = _pick_room_at_world(wpos)
		_grid_overlay.queue_redraw()
	elif active_tool == TOOL_WIRE_POWER or active_tool == TOOL_WIRE_DATA or active_tool == TOOL_WIRE_WATER:
		var net := "data" if active_tool == TOOL_WIRE_DATA else ("water" if active_tool == TOOL_WIRE_WATER else "power")
		_net_overlay.wire_cursor_world = wpos
		var hp := _net_overlay.pick_port_at_world(wpos, 32.0 / maxf(_camera.zoom.x, 0.30), net)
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


func _on_silo_name_changed(new_name: String) -> void:
	if new_name.is_empty():
		return
	service.set_metadata({"silo_name": new_name.to_upper()})
	_update_title()


func _on_equipment_tuned(eq_id: String, patch: Dictionary) -> void:
	var res := service.update_equipment_state(eq_id, patch)
	if bool(res.get("ok", false)):
		_arch_panel.set_status_message("Updated machine parameters.", SiloUITheme.COL_OK)
		_arch_panel.invalidate_cache()
		_refresh_architect_ui()


func _on_stock_changed(seals: int, relays: int, coils: int) -> void:
	var wh := ""
	for r_raw in service.blueprint.get("rooms", []):
		if r_raw is Dictionary:
			var tags: Array = (r_raw as Dictionary).get("tags", [])
			if "supply_warehouse" in tags or "supply" in tags:
				wh = str((r_raw as Dictionary).get("id", ""))
				break
	if wh.is_empty() and not (service.blueprint.get("rooms", []) as Array).is_empty():
		wh = str((service.blueprint["rooms"][0] as Dictionary).get("id", ""))
	if not wh.is_empty():
		service.set_initial_inventory(wh, {"part_seal": seals, "part_relay": relays, "part_coil": coils, "crate_rations": 6}, 32)


func _toggle_lab_overlay(kind: String) -> void:
	if kind == "power":
		_net_overlay.show_power_graph = not _net_overlay.show_power_graph
	elif kind == "air":
		_net_overlay.show_air_overlay = not _net_overlay.show_air_overlay
	elif kind == "water":
		_net_overlay.show_water_graph = not _net_overlay.show_water_graph
	elif kind == "heat":
		_net_overlay.show_thermal_overlay = not _net_overlay.show_thermal_overlay
	elif kind == "data":
		_net_overlay.show_data_graph = not _net_overlay.show_data_graph
	_net_overlay.queue_redraw()


func _delete_selected() -> void:
	if observer_lab_active:
		return
	if not selected_eq_id.is_empty():
		if bool(service.delete_equipment(selected_eq_id).get("ok", false)):
			selected_eq_id = ""
			_rebuild_cutaway(false)
	elif not selected_room_id.is_empty():
		if bool(service.delete_room(selected_room_id).get("ok", false)):
			selected_room_id = ""
			_rebuild_cutaway(false)
	_arch_panel.invalidate_cache()
	_refresh_architect_ui()


func _do_undo() -> void:
	if not observer_lab_active and service.undo():
		_rebuild_cutaway(false)
		_arch_panel.invalidate_cache()
		_refresh_architect_ui()


func _do_redo() -> void:
	if not observer_lab_active and service.redo():
		_rebuild_cutaway(false)
		_arch_panel.invalidate_cache()
		_refresh_architect_ui()


func _focus_target(room_id: String, entity_id: String) -> void:
	if _equipment_views.has(entity_id):
		selected_eq_id = entity_id
		selected_room_id = (_equipment_views[entity_id] as EquipmentNodeView).room_id
		_sync_selection_visuals()
		_camera.fly_to((_equipment_views[entity_id] as EquipmentNodeView).global_position + Vector2(180.0, 0.0), 0.68)
	elif _room_rect_map.has(room_id):
		selected_room_id = room_id
		selected_eq_id = ""
		_sync_selection_visuals()
		_camera.fly_to((_room_rect_map[room_id] as Rect2).get_center() + Vector2(180.0, 0.0), 0.54)
	if not observer_lab_active:
		_arch_panel.invalidate_cache()
		_refresh_architect_ui()


func _refresh_architect_ui() -> void:
	if _arch_panel != null and not observer_lab_active:
		_arch_panel.refresh(active_tool, service, service.validate(true), selected_room_id, selected_eq_id)
	_refresh_contextual_hints()


func _refresh_contextual_hints() -> void:
	if _hint_strip == null or onboarding_hints == null:
		return
	if _hints_toggle_btn != null:
		_hints_toggle_btn.text = "HINTS: ON" if onboarding_hints.enabled else "HINTS: OFF"
		_hints_toggle_btn.modulate = SiloUITheme.COL_INTEL.lightened(0.20) if onboarding_hints.enabled else Color(0.68, 0.72, 0.76, 1.0)
	_hint_strip.show_hint(onboarding_hints.evaluate_architect(observer_lab_active))
	if _hints_toggle_btn != null:
		_hints_toggle_btn.offset_left = 706.0 if _hint_strip.visible else 14.0
		_hints_toggle_btn.offset_right = 824.0 if _hint_strip.visible else 132.0


func _sync_selection_visuals() -> void:
	for rid in _room_views.keys():
		(_room_views[rid] as RoomBayView).set_selected(rid == selected_room_id)
	for iid in _equipment_views.keys():
		(_equipment_views[iid] as EquipmentNodeView).set_selected(iid == selected_eq_id)


func _update_title() -> void:
	if _title_lbl == null:
		return
	var sname := str(service.blueprint.get("silo_name", "CUSTOM SILO"))
	if observer_lab_active:
		_title_lbl.text = "OBSERVER LAB · %s" % sname
		_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	else:
		_title_lbl.text = "ARCHITECT · %s%s" % [sname, " *" if service.dirty else ""]
		_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)


func _pick_equipment_at_world(wpos: Vector2) -> String:
	for iid in _equipment_views.keys():
		if (_equipment_views[iid] as EquipmentNodeView).get_world_hitbox().has_point(wpos):
			return str(iid)
	return ""


func _pick_room_at_world(wpos: Vector2) -> String:
	for rid in _room_views.keys():
		if (_room_views[rid] as RoomBayView).get_world_rect().has_point(wpos):
			return str(rid)
	return ""


static func _slugify(raw: String) -> String:
	var s := raw.to_lower().strip_edges()
	var out := ""
	for i in range(s.length()):
		var ch := s[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif ch == " " or ch == "-" or ch == "_":
			if not out.ends_with("_"):
				out += "_"
	return out.trim_prefix("_").trim_suffix("_")


static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return p as Dictionary if p is Dictionary else {}
