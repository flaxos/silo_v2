class_name TitleStage
extends Node2D
## Atmospheric Live-Cutaway Start Screen for SILO v2 (V3-9, ADR-047).
## Renders the live animated SILO-09 cutaway in the background (real lighting, double-helix Spine,
## and live MultiMesh dwellers) behind a clean hierarchy: Continue, Play SILO-09 Campaign,
## Scenarios & Roles, Silo Architect, and subtle Classic IT Mode.

const SIM_CONFIG_PATH := "res://data/sim_config.json"
const BALANCE_CONFIG_PATH := "res://data/balance_config.json"

static var pending_open_picker: bool = false

var world_state: WorldState
var catalog: EquipmentCatalog
var scenario_picker: ScenarioRolePicker

var _light_tex: Texture2D
var _unshaded_add_mat: CanvasItemMaterial
var _ambient_modulate: CanvasModulate
var _cutaway_root: Node2D
var _room_views: Dictionary = {}
var _room_rect_map: Dictionary = {}
var _equipment_views: Dictionary = {}
var _spine_view: SpineShaftView
var _crowd_renderer: CrowdRenderer
var _outer_rect: Rect2 = Rect2()
var _camera: Camera2D

var _ui_layer: CanvasLayer
var _continue_btn: Button
var _tutorial_btn: Button
var _play_btn: Button
var _scenarios_btn: Button
var _architect_btn: Button
var _classic_btn: Button
var _quit_btn: Button
var _save_meta: Dictionary = {}
var _elapsed: float = 0.0
var _pan_base_x: float = -340.0
var _pan_min_y: float = 900.0
var _pan_max_y: float = 4200.0


func _ready() -> void:
	catalog = EquipmentCatalog.load_from_file()
	_light_tex = CutawayLayoutBuilder.create_radial_light_texture()
	_unshaded_add_mat = CutawayLayoutBuilder.create_unshaded_add_material()

	_ambient_modulate = CanvasModulate.new()
	_ambient_modulate.name = "TitleAmbient"
	_ambient_modulate.color = Color(0.56, 0.61, 0.67, 1.0)
	add_child(_ambient_modulate)

	SiloUITheme.apply_mobile_display_settings(self, _ambient_modulate, Color(0.56, 0.61, 0.67, 1.0))

	_cutaway_root = Node2D.new()
	_cutaway_root.name = "LiveCutawayBackdrop"
	add_child(_cutaway_root)

	_camera = Camera2D.new()
	_camera.name = "TitleCamera"
	add_child(_camera)
	_camera.make_current()

	_boot_live_backdrop()
	_save_meta = peek_saved_slice_metadata(VerticalSliceStage.SLICE_SAVE_PATH)
	_build_ui()
	_refresh_backdrop_visuals()
	if pending_open_picker:
		pending_open_picker = false
		call_deferred("open_scenarios_picker")


func _exit_tree() -> void:
	if world_state != null:
		world_state.dispose()
		world_state = null


func _boot_live_backdrop() -> void:
	var sim_cfg := _load_json(SIM_CONFIG_PATH)
	var bal_cfg := _load_json(BALANCE_CONFIG_PATH)
	world_state = WorldState.new(9001)
	world_state.load_scenario(VerticalSliceStage.SCENARIO_SILO_09, KnowledgeStore.ROLE_OBSERVER, 9001, sim_cfg, bal_cfg)
	world_state.clock.set_speed(1.0)

	var built := CutawayLayoutBuilder.build_cutaway(_cutaway_root, world_state.active_blueprint, catalog, _light_tex, _unshaded_add_mat)
	_spine_view = built["spine_view"]
	_room_views = built["room_views"]
	_room_rect_map = built["room_rect_map"]
	_equipment_views = built["equipment_views"]
	_outer_rect = built["outer_rect"]

	_crowd_renderer = CrowdRenderer.new()
	_crowd_renderer.name = "TitleCrowdRenderer"
	_cutaway_root.add_child(_crowd_renderer)
	_crowd_renderer.setup(world_state.room_order, _room_rect_map, world_state.rooms, _spine_view, maxi(world_state.dwellers.count, 48))

	# Frame the glowing central Spine & lit decks cleanly on the right ~68% of the screen!
	var z := 0.34
	_camera.zoom = Vector2(z, z)
	_pan_base_x = _outer_rect.get_center().x - (240.0 / z)
	_pan_min_y = _outer_rect.position.y + 1320.0
	_pan_max_y = maxf(_pan_min_y + 400.0, _outer_rect.end.y - 1250.0)
	_camera.position = Vector2(_pan_base_x, lerpf(_pan_min_y, _pan_max_y, 0.30))


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "TitleUI"
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = SiloUITheme.build_theme()
	_ui_layer.add_child(root)

	# Atmospheric left vignette gradient so menu typography is razor-sharp over the live cutaway
	var scrim := _TitleScrim.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scrim)

	# Left Title Column (Scroll-safe on compact/mobile viewports so nothing ever clips!)
	var compact_title := SiloUITheme.touch_mode or (get_viewport_rect().size.y > 10.0 and get_viewport_rect().size.y < 760.0)
	var col_wrap := MarginContainer.new()
	col_wrap.anchor_left = 0.0
	col_wrap.anchor_top = 0.0
	col_wrap.anchor_right = 0.0
	col_wrap.anchor_bottom = 1.0
	col_wrap.offset_left = 26.0 if compact_title else 54.0
	col_wrap.offset_right = 490.0 if compact_title else 510.0
	col_wrap.offset_top = 18.0 if compact_title else 56.0
	col_wrap.offset_bottom = -16.0 if compact_title else -42.0
	root.add_child(col_wrap)

	var col_scroll := ScrollContainer.new()
	col_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col_wrap.add_child(col_scroll)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8 if compact_title else 12)
	col_scroll.add_child(col)

	var eyebrow := Label.new()
	eyebrow.text = "SUBTERRANEAN INSTITUTIONAL SURVIVAL"
	eyebrow.add_theme_font_override("font", SiloUITheme.mono_bold())
	eyebrow.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	eyebrow.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	col.add_child(eyebrow)

	var title_lbl := Label.new()
	title_lbl.text = "SILO v2"
	title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	title_lbl.add_theme_font_size_override("font_size", 46)
	title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	col.add_child(title_lbl)

	var tagline := Label.new()
	tagline.text = "Keep the grid alive, control what the decks see, and haul every spare part up the Double-Helix Spine."
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	tagline.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
	col.add_child(tagline)

	var sp_top := Control.new()
	sp_top.custom_minimum_size = Vector2(0.0, 14.0)
	col.add_child(sp_top)

	# Menu Card Container
	var menu_card := PanelContainer.new()
	menu_card.add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.043, 0.063, 0.082, 0.90), SiloUITheme.COL_BORDER_STEEL, 1, 6, 16, 16))
	col.add_child(menu_card)

	var mv := VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.add_theme_constant_override("separation", 10)
	menu_card.add_child(mv)

	# 1. CONTINUE (shown when a saved snapshot exists)
	var has_save := bool(_save_meta.get("exists", false))
	var cont_label := "CONTINUE SAVED SILO"
	if has_save:
		var sname := str(_save_meta.get("silo_name", "SILO-09"))
		var rname := ScenarioRolePicker._role_title(str(_save_meta.get("role_id", KnowledgeStore.ROLE_ENG)))
		var cyc := int(_save_meta.get("cycle", 1))
		cont_label = "CONTINUE · %s (%s · C%02d)" % [sname.to_upper(), rname.to_upper(), cyc]
	_continue_btn = SiloUITheme.make_btn(cont_label, SiloUITheme.COL_OK, 50.0, SiloUITheme.FS_CARD, "Resume your last saved v2 Silo snapshot right where you left off.")
	_continue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_continue_btn.clip_text = true
	_continue_btn.visible = has_save
	_continue_btn.pressed.connect(continue_saved_game)
	mv.add_child(_continue_btn)

	# 2. Interactive Guided Tutorial (highlighted for new players!)
	var td := TutorialDirector.new()
	td.load_prefs()
	var tut_lbl := "REPLAY GUIDED TUTORIAL (5 MIN)" if td.completed else "PLAY GUIDED TUTORIAL (NEW PLAYERS)"
	_tutorial_btn = SiloUITheme.make_btn(tut_lbl, SiloUITheme.COL_OK, 50.0, SiloUITheme.FS_CARD, "Learn SILO v2 hands-on in 5 minutes: cutaway lenses, Zero-Lift Spine hauls, Safe Lockout repair, IT Blind Spots & Quartermaster Supply.", "habitat")
	_tutorial_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tutorial_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tutorial_btn.pressed.connect(start_guided_tutorial)
	mv.add_child(_tutorial_btn)

	# 3. Primary CTA: PLAY SILO-09 CAMPAIGN
	_play_btn = SiloUITheme.make_btn("PLAY SILO-09 CAMPAIGN", SiloUITheme.COL_AMBER_HDR, 54.0, SiloUITheme.FS_H2, "Launch the flagship 10-level, 31-room SILO-09 30-Cycle Campaign as Chief Engineer.", "power")
	_play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_play_btn.pressed.connect(play_flagship_campaign)
	mv.add_child(_play_btn)

	# 3. SCENARIOS & ROLES (Quick Intro Sub-Sector 06, SILO-09, Hydro-Thermal 07, Cold Reserve, all 4 roles)
	_scenarios_btn = SiloUITheme.make_btn("SCENARIOS & ROLES", SiloUITheme.COL_INTEL, 48.0, SiloUITheme.FS_CARD, "Start Sub-Sector 06 Quick Intro, Hydro-Thermal Depot 07, Cold Reserve 09, or play as Head of IT, Quartermaster, or Observer AI.", "monitor")
	_scenarios_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scenarios_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_scenarios_btn.pressed.connect(open_scenarios_picker)
	mv.add_child(_scenarios_btn)

	# 4. SILO ARCHITECT
	_architect_btn = SiloUITheme.make_btn("SILO ARCHITECT", SiloUITheme.COL_PROSE, 46.0, SiloUITheme.FS_BODY, "Design custom multi-level silos, wire power/data/water networks, and stress-test them in the Observer Survival Lab.", "parts")
	_architect_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_architect_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_architect_btn.pressed.connect(open_silo_architect)
	mv.add_child(_architect_btn)

	var sep := HSeparator.new()
	mv.add_child(sep)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 8)
	mv.add_child(sub_row)

	# 5. Subtle Classic IT Mode + Quit
	_classic_btn = SiloUITheme.make_btn("Classic IT Mode", SiloUITheme.COL_BORDER_STEEL, 38.0, SiloUITheme.FS_META, "Open the original v2 Head of IT institutional thriller stage.")
	_classic_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_classic_btn.pressed.connect(open_classic_it_mode)
	sub_row.add_child(_classic_btn)

	_quit_btn = SiloUITheme.make_btn("Quit", SiloUITheme.COL_BORDER_STEEL, 38.0, SiloUITheme.FS_META, "Exit SILO v2.")
	_quit_btn.custom_minimum_size.x = 96.0
	_quit_btn.visible = not (OS.has_feature("mobile") or OS.has_feature("android"))
	_quit_btn.pressed.connect(func() -> void:
		if get_tree() != null:
			get_tree().quit()
	)
	sub_row.add_child(_quit_btn)

	var sp_bot := Control.new()
	sp_bot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp_bot)

	var ver_lbl := Label.new()
	ver_lbl.text = "v3.0 SYSTEMIC CUTAWAY · ZERO-LIFT DOUBLE-HELIX SPINE"
	ver_lbl.add_theme_font_override("font", SiloUITheme.mono_regular())
	ver_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	ver_lbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	col.add_child(ver_lbl)

	# Bottom-Right subtle live camera feed badge
	var feed_panel := PanelContainer.new()
	feed_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	feed_panel.offset_right = -24.0
	feed_panel.offset_bottom = -20.0
	feed_panel.offset_left = -380.0
	feed_panel.offset_top = -56.0
	feed_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.035, 0.050, 0.068, 0.82), SiloUITheme.COL_BORDER_STEEL, 1, 4, 12, 6))
	root.add_child(feed_panel)

	var feed_lbl := Label.new()
	feed_lbl.text = "LIVE CUTAWAY · SILO-09 · 800 DWELLERS · 10 DECKS"
	feed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	feed_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	feed_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	feed_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	feed_panel.add_child(feed_lbl)

	# Shared Scenarios & Roles Modal
	scenario_picker = ScenarioRolePicker.new()
	scenario_picker.setup()
	scenario_picker.launch_requested.connect(_on_picker_launch)
	root.add_child(scenario_picker)


func _process(delta: float) -> void:
	_elapsed += delta
	if world_state != null:
		world_state.step_fixed(delta)
		_refresh_backdrop_visuals()
	if _camera != null:
		var t := 0.5 - 0.5 * cos(_elapsed * 0.14)
		_camera.position = Vector2(_pan_base_x, lerpf(_pan_min_y, _pan_max_y, t))


func _refresh_backdrop_visuals() -> void:
	if world_state == null:
		return
	for rid in _room_views.keys():
		var rv: RoomBayView = _room_views[rid]
		var rview := world_state.get_role_view(KnowledgeStore.ROLE_OBSERVER, rid)
		var pstate := str(rview.get("power_state", WorldState.POWER_POWERED))
		rv.set_selected(false)
		rv.update_lighting(pstate, _elapsed, VaultAndCrises.CRISIS_NONE, false, true, false, 0.0, 0.0, false)
	for iid in _equipment_views.keys():
		var ev: EquipmentNodeView = _equipment_views[iid]
		var eview := world_state.get_role_view(KnowledgeStore.ROLE_OBSERVER, iid)
		ev.update_from_role_view(eview, world_state.equipment.get_instance(iid), _elapsed)
	if _crowd_renderer != null and is_instance_valid(_crowd_renderer):
		_crowd_renderer.update_crowd(world_state.dwellers, _elapsed, world_state.rooms, world_state.sim_accumulator)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_ESCAPE and scenario_picker != null and scenario_picker.visible:
			scenario_picker.close_picker()


func continue_saved_game() -> void:
	if not FileAccess.file_exists(VerticalSliceStage.SLICE_SAVE_PATH):
		return
	VerticalSliceStage.pending_load_save_path = VerticalSliceStage.SLICE_SAVE_PATH
	VerticalSliceStage.pending_scenario_path = ""
	VerticalSliceStage.pending_role_id = ""
	VerticalSliceStage.pending_fork_save_path = ""
	VerticalSliceStage.pending_observer_checkpoint_path = ""
	if get_tree() != null:
		get_tree().change_scene_to_file("res://src/game/vertical_slice_stage.tscn")


func start_guided_tutorial() -> void:
	VerticalSliceStage.pending_tutorial_mode = true
	VerticalSliceStage.pending_load_save_path = ""
	VerticalSliceStage.pending_fork_save_path = ""
	VerticalSliceStage.pending_observer_checkpoint_path = ""
	VerticalSliceStage.pending_scenario_path = TutorialDirector.SCENARIO_ACT1
	VerticalSliceStage.pending_role_id = KnowledgeStore.ROLE_ENG
	if get_tree() != null:
		get_tree().change_scene_to_file("res://src/game/vertical_slice_stage.tscn")


func play_flagship_campaign() -> void:
	VerticalSliceStage.pending_tutorial_mode = false
	_launch_systemic(VerticalSliceStage.SCENARIO_SILO_09, KnowledgeStore.ROLE_ENG)


func open_scenarios_picker() -> void:
	if scenario_picker != null:
		scenario_picker.open_picker(VerticalSliceStage.SCENARIO_SUBSECTOR_06, KnowledgeStore.ROLE_ENG, false)


func open_silo_architect() -> void:
	if get_tree() != null:
		get_tree().change_scene_to_file("res://src/tools_runtime/silo_architect_stage.tscn")


func open_classic_it_mode() -> void:
	if get_tree() != null:
		get_tree().change_scene_to_file("res://src/game/silo_stage.tscn")


func _on_picker_launch(scenario_path: String, role_id: String) -> void:
	_launch_systemic(scenario_path, role_id)


func _launch_systemic(scenario_path: String, role_id: String) -> void:
	VerticalSliceStage.pending_tutorial_mode = false
	VerticalSliceStage.pending_load_save_path = ""
	VerticalSliceStage.pending_fork_save_path = ""
	VerticalSliceStage.pending_observer_checkpoint_path = ""
	VerticalSliceStage.pending_scenario_path = scenario_path
	VerticalSliceStage.pending_role_id = role_id
	if get_tree() != null:
		get_tree().change_scene_to_file("res://src/game/vertical_slice_stage.tscn")


static func peek_saved_slice_metadata(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"exists": false}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"exists": false}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {"exists": false}
	var d := parsed as Dictionary
	var meta: Dictionary = d.get("meta", {}) if d.get("meta", {}) is Dictionary else {}
	var clk: Dictionary = d.get("clock", {}) if d.get("clock", {}) is Dictionary else {}
	return {
		"exists": true,
		"silo_name": str(d.get("silo_name", meta.get("silo_name", "SILO-09"))),
		"role_id": str(d.get("active_role_id", KnowledgeStore.ROLE_ENG)),
		"cycle": int(clk.get("total_cycles", 0)) + 1,
	}


static func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}


class _TitleScrim extends Control:
	func _draw() -> void:
		var h := size.y
		var steps := 24
		var max_x := minf(size.x * 0.62, 760.0)
		var step_w := max_x / float(steps)
		for i in range(steps):
			var t := float(i) / float(steps - 1)
			var alpha := lerpf(0.94, 0.0, pow(t, 1.35))
			draw_rect(Rect2(float(i) * step_w, 0.0, step_w + 1.5, h), Color(0.020, 0.030, 0.042, alpha), true)
