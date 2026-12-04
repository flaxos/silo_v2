class_name HUDOverlays
extends Control
## Extracted modal overlays & Cycle-1 Opening Orientation Prompt banner for TacticalHUD.
## Uses SiloUITheme >= 12px typography and auto-sizing PanelContainers (zero fixed-height clipping).

signal command_requested(cmd_type: String, payload: Dictionary)
signal open_desk_requested(room_id: String)
signal mode_requested(mode: String, unlock_all: bool)
signal scenario_launch_requested(mode: String, unlock_all: bool, seed_val: int, difficulty_id: String, population: int)
signal restart_requested()
signal display_settings_changed(brightness: float, ui_scale: float, touch_mode: bool)
signal ironman_next_toggled(enabled: bool)
signal progressive_toggled(enabled: bool)

var opening_prompt_panel: PanelContainer
var outcome_overlay: PanelContainer
var continue_endless_btn: Button
var emergency_handover_btn: Button
var mode_overlay: PanelContainer
var handover_overlay: PanelContainer

var _built: bool = false
var _opening_prompt_title: Label
var _opening_prompt_body: RichTextLabel
var _outcome_title: Label
var _outcome_desc: Label
var _handover_portrait: TextureRect
var _handover_title: Label
var _handover_desc: Label
var _sel_difficulty: String = "director"
var _sel_population: int = 800
var _diff_btns: Dictionary = {}
var _pop_btns: Dictionary = {}
var _seed_edit: LineEdit
var _seed_seq: int = 4242
var _brightness: float = 1.0
var _ui_scale: float = 1.0
var _touch_mode: bool = false
var _bright_btns: Dictionary = {}
var _scale_btns: Dictionary = {}
var _layout_btns: Dictionary = {}
var save_panel: SaveSlotsPanel
var _last_ws: WorldState


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_outcome_modal()
	_build_mode_modal()
	_build_handover_modal()
	_build_opening_prompt()


func toggle_mode_menu() -> void:
	if mode_overlay != null:
		mode_overlay.visible = not mode_overlay.visible
		if mode_overlay.visible and save_panel != null and _last_ws != null:
			save_panel.refresh(_last_ws)


func refresh(ws: WorldState) -> void:
	if ws == null or not _built:
		return
	_last_ws = ws
	if mode_overlay.visible and save_panel != null:
		save_panel.refresh(ws)
	var h := ws.habitat
	var inc_act := str(ws.it_ops.active_incident.get("state", ITOperations.STATE_NONE)) == ITOperations.STATE_ACTIVE
	opening_prompt_panel.visible = inc_act and not ws.it_ops.opening_prompt_dismissed and h.outcome == HabitatSim.OUTCOME_ACTIVE
	if opening_prompt_panel.visible:
		_opening_prompt_title.text = ws.it_ops.opening_prompt_title
		_opening_prompt_body.text = ws.it_ops.opening_prompt_body

	var ho := ws.network.pending_handover
	if not ho.is_empty():
		handover_overlay.visible = true
		_handover_title.text = "LEGACY VAULT HANDOVER — GENERATION %d" % int(ho["incoming_gen"])
		var perk_lbl := ws.dynasty.get_perk_label(str(ho.get("inherited_perk", "")))
		var bag: Dictionary = ho.get("inherited_baggage", {})
		var bag_txt := str(bag.get("summary", "Hardware wear carries over"))
		_handover_desc.text = "%s passed the air-gapped Vault key to %s (Age %d).\nInherited Tech %d · Discretion %d · Perk: %s.\nFresh leadership reset IT Suspicion by -%d%%.\nInherited Baggage: %s.\nSelect your next IT Shadow inside the SHADOW [U] tab." % [
			str(ho["outgoing_name"]), str(ho["incoming_name"]), int(ho["incoming_age"]),
			int(ho["tech_skill"]), int(ho["discretion"]), perk_lbl, int(ho["suspicion_dropped"]), bag_txt,
		]
		var hp := str(ho.get("incoming_portrait", ""))
		if ResourceLoader.exists(hp):
			_handover_portrait.texture = load(hp)
	else:
		handover_overlay.visible = false

	if not mode_overlay.visible:
		_sel_difficulty = ws.difficulty_id
		_sel_population = ws.population_target
		if _seed_edit != null and _seed_edit.text.strip_edges().is_empty():
			_seed_edit.text = str(ws.scenario_seed)
		_sync_mode_btn_styles()

	if h.outcome != HabitatSim.OUTCOME_ACTIVE:
		outcome_overlay.visible = true
		var is_win := (h.outcome == HabitatSim.OUTCOME_VICTORY)
		continue_endless_btn.visible = is_win
		emergency_handover_btn.visible = (
			h.outcome == HabitatSim.OUTCOME_PURGED
			and ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_CONTRABAND)
			and ws.network.can_emergency_purge_succession()
		)
		var border_col := SiloUITheme.COL_OK if is_win else SiloUITheme.COL_CRIT_BORDER
		var bg_col := Color(0.055, 0.085, 0.08, 0.98) if is_win else Color(0.09, 0.045, 0.05, 0.98)
		outcome_overlay.add_theme_stylebox_override("panel", SiloUITheme.panel_style(bg_col, border_col, 2, 4))
		_outcome_title.add_theme_color_override("font_color", border_col.lightened(0.15))

		var es := ws.campaign.ending_stats
		if not es.is_empty():
			_outcome_title.text = "%s — %s" % [str(es.get("title", "")), str(es.get("subtitle", "")).to_upper()]
			_outcome_desc.text = (
				"%s\n\nDIRECTOR: %s (GEN %d)  ·  CYCLES: %d  ·  POP: %d\n"
				+ "HABITAT: %d%%  ·  UNREST: %d%%  ·  IT SUSPICION: %d%%\n"
				+ "SMOKE & MIRRORS PLAYS: %d  ·  BURIED SECRETS: %d  ·  OVERRIDES: %d  ·  PROTOCOLS: %d"
			) % [
				str(es.get("summary", "")), str(es.get("director_name", "")), int(es.get("generation", 1)),
				int(es.get("cycles_survived", 0)), int(es.get("population", 800)), int(es.get("habitat", 0)),
				int(es.get("unrest", 0)), int(es.get("suspicion", 0)), int(es.get("plays_completed", 0)),
				int(es.get("buried_secrets", 0)), int(es.get("hard_overrides", 0)), int(es.get("protocols_decrypted", 0)),
			]
		else:
			_outcome_title.text = "WATCH CONCLUDED"
			_outcome_desc.text = "Outcome: %s" % h.outcome
	else:
		outcome_overlay.visible = false
		continue_endless_btn.visible = false
		emergency_handover_btn.visible = false


func _build_outcome_modal() -> void:
	outcome_overlay = _make_modal(-320.0, 320.0, SiloUITheme.COL_CRIT_BORDER)
	var ov := _make_modal_vbox(outcome_overlay, 24, 20, 12)

	_outcome_title = Label.new()
	_outcome_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outcome_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outcome_title.add_theme_font_override("font", SiloUITheme.sans_bold())
	_outcome_title.add_theme_font_size_override("font_size", 20)
	_outcome_title.add_theme_color_override("font_color", SiloUITheme.COL_CRIT)
	ov.add_child(_outcome_title)

	_outcome_desc = Label.new()
	_outcome_desc.custom_minimum_size = Vector2(560.0, 0.0)
	_outcome_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outcome_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outcome_desc.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	ov.add_child(_outcome_desc)

	continue_endless_btn = SiloUITheme.make_btn("CONTINUE INTO MULTI-GENERATIONAL ENDLESS MODE", SiloUITheme.COL_OK, 34.0, SiloUITheme.FS_BODY, "Carry your Silo, Legacy Vault, and groomed Shadow seamlessly into Multi-Generational Endless survival!")
	continue_endless_btn.visible = false
	continue_endless_btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_CONTINUE_ENDLESS, {}))
	ov.add_child(continue_endless_btn)

	emergency_handover_btn = SiloUITheme.make_btn("EMERGENCY VAULT HANDOVER — PLAY AS SHADOW", SiloUITheme.COL_OK, 34.0, SiloUITheme.FS_BODY, "Step down and continue the watch as your Vault-cleared IT Shadow (resets IT Suspicion by 42%+).")
	emergency_handover_btn.visible = false
	emergency_handover_btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "purge_escape"}))
	ov.add_child(emergency_handover_btn)

	var restart_btn := SiloUITheme.make_btn("RESTART WATCH", SiloUITheme.COL_CRIT_BORDER, 34.0, SiloUITheme.FS_BODY, "Reset the Silo simulation to Year 142 Cycle 01.")
	restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	ov.add_child(restart_btn)


func _build_mode_modal() -> void:
	mode_overlay = _make_modal(-300.0, 300.0, SiloUITheme.COL_OK)
	var outer := _make_modal_vbox(mode_overlay, 16, 14, 8)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(560.0, 440.0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var mv := VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.add_theme_constant_override("separation", 8)
	sc.add_child(mv)

	var m_title := Label.new()
	m_title.text = "SILO-09 // WATCH MODE & SCENARIO SETUP"
	m_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_title.add_theme_font_override("font", SiloUITheme.sans_bold())
	m_title.add_theme_font_size_override("font_size", 16)
	m_title.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	mv.add_child(m_title)

	var dlbl := Label.new()
	dlbl.text = "DIFFICULTY PRESET (Wear / Unrest / Suspicion / Moles)"
	dlbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	dlbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	mv.add_child(dlbl)

	var d_row := HBoxContainer.new()
	d_row.add_theme_constant_override("separation", 6)
	mv.add_child(d_row)
	_diff_btns.clear()
	for did in ["archivist", "director", "puppetmaster"]:
		var db := SiloUITheme.make_btn(did.to_upper(), SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap := str(did)
		db.pressed.connect(func() -> void:
			_sel_difficulty = cap
			_sync_mode_btn_styles()
		)
		d_row.add_child(db)
		_diff_btns[cap] = db

	var plbl := Label.new()
	plbl.text = "INITIAL SILO POPULATION & DETERMINISTIC SEED"
	plbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	plbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	mv.add_child(plbl)

	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 6)
	mv.add_child(p_row)
	_pop_btns.clear()
	for pop_n in [500, 800, 1200]:
		var pb := SiloUITheme.make_btn("%d DWELLERS" % pop_n, SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pcap := int(pop_n)
		pb.pressed.connect(func() -> void:
			_sel_population = pcap
			_sync_mode_btn_styles()
		)
		p_row.add_child(pb)
		_pop_btns[pcap] = pb

	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 6)
	mv.add_child(s_row)
	_seed_edit = LineEdit.new()
	_seed_edit.text = "1337"
	_seed_edit.placeholder_text = "Seed (e.g. 1337)"
	_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_edit.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	s_row.add_child(_seed_edit)
	var b_rnd := SiloUITheme.make_btn("RND SEED", SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META, "Cycle to a fresh deterministic seed.")
	b_rnd.pressed.connect(func() -> void:
		_seed_seq = (_seed_seq * 1103 + 12345) % 99991 + 100
		_seed_edit.text = str(_seed_seq)
	)
	s_row.add_child(b_rnd)
	_sync_mode_btn_styles()

	var b_camp := SiloUITheme.make_btn("NEW: FIRST WATCH CAMPAIGN (30 CYCLES · VAULT TREE)", SiloUITheme.COL_OK, 34.0, SiloUITheme.FS_BODY, "3-Act 30-Cycle campaign with progressive Legacy Vault protocol decryption and 5 distinct endings.")
	b_camp.pressed.connect(func() -> void:
		mode_overlay.visible = false
		scenario_launch_requested.emit(CampaignDirector.MODE_CAMPAIGN, false, _parse_seed(), _sel_difficulty, _sel_population)
	)
	mv.add_child(b_camp)

	var b_end := SiloUITheme.make_btn("NEW: ENDLESS GENERATIONS (ALL PROTOCOLS UNLOCKED)", SiloUITheme.COL_INTEL, 34.0, SiloUITheme.FS_BODY, "Open multi-generational Endless survival with all Shadowcraft & Vault protocols unlocked from Cycle 1.")
	b_end.pressed.connect(func() -> void:
		mode_overlay.visible = false
		scenario_launch_requested.emit(CampaignDirector.MODE_ENDLESS, true, _parse_seed(), _sel_difficulty, _sel_population)
	)
	mv.add_child(b_end)

	var b_title := SiloUITheme.make_btn("← RETURN TO SILO v2 TITLE SCREEN", SiloUITheme.COL_AMBER_HDR, 36.0, SiloUITheme.FS_BODY, "Return to the SILO v2 live-cutaway Title Screen & Scenario/Role picker.")
	b_title.pressed.connect(func() -> void:
		mode_overlay.visible = false
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/title_stage.tscn")
	)
	mv.add_child(b_title)

	var b_silo09_sys := SiloUITheme.make_btn("PLAY FULL SILO-09 SYSTEMIC CAMPAIGN (31 ROOMS · 30 CYCLES)", SiloUITheme.COL_OK, 38.0, SiloUITheme.FS_BODY, "Play the full 31-room SILO-09 systemic cutaway as Chief Engineer (Standing Policies, Spine Hauls, Workbench), Head of IT (L06 Blind Spot & Disclosure), or Autonomous Observer AI!")
	b_silo09_sys.pressed.connect(func() -> void:
		mode_overlay.visible = false
		VerticalSliceStage.pending_scenario_path = VerticalSliceStage.SCENARIO_SILO_09
		VerticalSliceStage.pending_role_id = KnowledgeStore.ROLE_ENG
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/vertical_slice_stage.tscn")
	)
	mv.add_child(b_silo09_sys)

	var b_hydro := SiloUITheme.make_btn("PLAY HYDRO-THERMAL DEPOT 07 (WATER, HEAT & QUARTERMASTER)", QuartermasterPanelBuilder.COL_QM_GOLD, 38.0, SiloUITheme.FS_BODY, "Play 10-room Hydro-Thermal Depot 07 as Quartermaster (Porter Squads & Workshop Crafting), Chief Engineer (Water Pressure, Valves & Thermal Cooling), or Head of IT!")
	b_hydro.pressed.connect(func() -> void:
		mode_overlay.visible = false
		VerticalSliceStage.pending_scenario_path = "res://data/scenarios/hydro_thermal_07.json"
		VerticalSliceStage.pending_role_id = KnowledgeStore.ROLE_QM
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/vertical_slice_stage.tscn")
	)
	mv.add_child(b_hydro)

	var b_slice := SiloUITheme.make_btn("PLAY QUICK TUTORIAL SLICE · SUB-SECTOR 06 (7 ROOMS · SEED 6001)", SiloUITheme.COL_INTEL, 34.0, SiloUITheme.FS_BODY, "Play compact 7-room Sub-Sector 06 Seed 6001 as Chief Engineer, Head of IT, or Autonomous Observer AI!")
	b_slice.pressed.connect(func() -> void:
		mode_overlay.visible = false
		VerticalSliceStage.pending_scenario_path = VerticalSliceStage.SCENARIO_SUBSECTOR_06
		VerticalSliceStage.pending_role_id = KnowledgeStore.ROLE_ENG
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/game/vertical_slice_stage.tscn")
	)
	mv.add_child(b_slice)

	var b_arch := SiloUITheme.make_btn("SILO ARCHITECT & OBSERVER SURVIVAL LAB (BUILD CUSTOM SILOS)", SiloUITheme.COL_AMBER_HDR, 38.0, SiloUITheme.FS_BODY, "Design your own subterranean silo, stress-test it autonomously at 1x-20x speed, inspect your Survival Report Card, and enter as Chief Engineer or Head of IT!")
	b_arch.pressed.connect(func() -> void:
		mode_overlay.visible = false
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/tools_runtime/silo_architect_stage.tscn")
	)
	mv.add_child(b_arch)

	var b_wb := SiloUITheme.make_btn("DEV WORKBENCH & SCENARIO EDITOR (F9)", SiloUITheme.COL_BORDER_STEEL, 32.0, SiloUITheme.FS_META, "Launch the developer Blueprint Workbench, ScenarioEditor & fault-injection Sim Lab.")
	b_wb.pressed.connect(func() -> void:
		mode_overlay.visible = false
		if get_tree() != null:
			get_tree().change_scene_to_file("res://src/tools_runtime/silo_workbench.tscn")
	)
	mv.add_child(b_wb)

	var b_mload := SiloUITheme.make_btn("LOAD SAVED SNAPSHOT (slot_1.json)", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_BODY, "Restore your last saved Silo watch snapshot.")
	b_mload.pressed.connect(func() -> void:
		mode_overlay.visible = false
		command_requested.emit(WorldState.CMD_LOAD_SNAPSHOT, {})
	)
	mv.add_child(b_mload)

	var disp_lbl := Label.new()
	disp_lbl.text = "DISPLAY, BRIGHTNESS & TOUCH ERGONOMICS"
	disp_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	disp_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	disp_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	mv.add_child(disp_lbl)

	var br_row := HBoxContainer.new()
	br_row.add_theme_constant_override("separation", 4)
	mv.add_child(br_row)
	_bright_btns.clear()
	for bv in [0.85, 1.0, 1.2, 1.4, 1.6]:
		var b_val := float(bv)
		var b_btn := SiloUITheme.make_btn("BRT %d%%" % int(round(b_val * 100.0)), SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Adjust ambient lighting brightness for desktop or mobile screens.")
		b_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_btn.pressed.connect(func() -> void:
			_brightness = b_val
			display_settings_changed.emit(_brightness, _ui_scale, _touch_mode)
		)
		br_row.add_child(b_btn)
		_bright_btns[int(round(b_val * 100.0))] = b_btn

	var sc_row := HBoxContainer.new()
	sc_row.add_theme_constant_override("separation", 4)
	mv.add_child(sc_row)
	_scale_btns.clear()
	for sv in [1.0, 1.2, 1.4, 1.6]:
		var s_val := float(sv)
		var s_btn := SiloUITheme.make_btn("UI %d%%" % int(round(s_val * 100.0)), SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Scale HUD & Console panels cleanly for high-DPI or phone screens.")
		s_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_btn.pressed.connect(func() -> void:
			_ui_scale = s_val
			display_settings_changed.emit(_brightness, _ui_scale, _touch_mode)
		)
		sc_row.add_child(s_btn)
		_scale_btns[int(round(s_val * 100.0))] = s_btn

	var lay_row := HBoxContainer.new()
	lay_row.add_theme_constant_override("separation", 6)
	mv.add_child(lay_row)
	_layout_btns.clear()
	for spec in [[false, "DESKTOP LAYOUT"], [true, "TOUCH LAYOUT (>=48px)"]]:
		var is_t := bool(spec[0])
		var l_btn := SiloUITheme.make_btn(str(spec[1]), SiloUITheme.COL_BORDER_STEEL, 30.0, SiloUITheme.FS_META, "Toggle thumb-friendly >=48px touch controls and collapsible mobile drawer.")
		l_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_btn.pressed.connect(func() -> void:
			_touch_mode = is_t
			if _touch_mode and _ui_scale < 1.2:
				_ui_scale = 1.4
			if _touch_mode and _brightness < 1.15:
				_brightness = 1.18
			display_settings_changed.emit(_brightness, _ui_scale, _touch_mode)
		)
		lay_row.add_child(l_btn)
		_layout_btns[is_t] = l_btn

	save_panel = SaveSlotsPanel.new()
	save_panel.setup()
	save_panel.command_requested.connect(func(c: String, p: Dictionary) -> void:
		command_requested.emit(c, p)
		if _last_ws != null:
			save_panel.refresh(_last_ws)
	)
	save_panel.ironman_toggled.connect(func(en: bool) -> void: ironman_next_toggled.emit(en))
	save_panel.progressive_toggled.connect(func(en: bool) -> void: progressive_toggled.emit(en))
	mv.add_child(save_panel)

	var b_mclose := SiloUITheme.make_btn("RESUME CURRENT WATCH", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_BODY, "Close this menu and keep playing.")
	b_mclose.pressed.connect(func() -> void: mode_overlay.visible = false)
	mv.add_child(b_mclose)
	sync_display_settings(_brightness, _ui_scale, _touch_mode)


func _parse_seed() -> int:
	if _seed_edit == null:
		return 1337
	var s := _seed_edit.text.strip_edges()
	return maxi(1, s.to_int()) if s.is_valid_int() else maxi(1, absi(s.hash()) % 99991 + 1)


func sync_display_settings(brightness: float, p_ui_scale: float, p_touch: bool) -> void:
	_brightness = brightness
	_ui_scale = p_ui_scale
	_touch_mode = p_touch
	var b_pct := int(round(_brightness * 100.0))
	for k in _bright_btns.keys():
		var btn: Button = _bright_btns[k]
		btn.modulate = SiloUITheme.COL_AMBER_HDR.lightened(0.25) if absi(int(k) - b_pct) <= 8 else Color(0.75, 0.78, 0.82, 1.0)
	var s_pct := int(round(_ui_scale * 100.0))
	for sk in _scale_btns.keys():
		var sbtn: Button = _scale_btns[sk]
		sbtn.modulate = SiloUITheme.COL_OK.lightened(0.20) if absi(int(sk) - s_pct) <= 8 else Color(0.75, 0.78, 0.82, 1.0)
	for lk in _layout_btns.keys():
		var lbtn: Button = _layout_btns[lk]
		lbtn.modulate = SiloUITheme.COL_INTEL.lightened(0.22) if bool(lk) == _touch_mode else Color(0.75, 0.78, 0.82, 1.0)


func _sync_mode_btn_styles() -> void:
	for k in _diff_btns.keys():
		var b: Button = _diff_btns[k]
		b.modulate = SiloUITheme.COL_AMBER_HDR.lightened(0.25) if str(k) == _sel_difficulty else Color(0.72, 0.76, 0.80, 1.0)
	for pk in _pop_btns.keys():
		var pb: Button = _pop_btns[pk]
		pb.modulate = SiloUITheme.COL_OK.lightened(0.20) if int(pk) == _sel_population else Color(0.72, 0.76, 0.80, 1.0)


func _build_handover_modal() -> void:
	handover_overlay = _make_modal(-300.0, 300.0, SiloUITheme.COL_OK)
	var hv := _make_modal_vbox(handover_overlay, 22, 18, 12)

	_handover_title = Label.new()
	_handover_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_handover_title.add_theme_font_override("font", SiloUITheme.sans_bold())
	_handover_title.add_theme_font_size_override("font_size", 18)
	_handover_title.add_theme_color_override("font_color", SiloUITheme.COL_OK)
	hv.add_child(_handover_title)

	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hh.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_child(hh)

	_handover_portrait = TextureRect.new()
	_handover_portrait.custom_minimum_size = Vector2(104.0, 104.0)
	_handover_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_handover_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hh.add_child(_handover_portrait)

	_handover_desc = Label.new()
	_handover_desc.custom_minimum_size = Vector2(410.0, 0.0)
	_handover_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_handover_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_handover_desc.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	hh.add_child(_handover_desc)

	var ack_btn := SiloUITheme.make_btn("ASSUME IT CORE COMMAND", SiloUITheme.COL_OK, 34.0, SiloUITheme.FS_BODY)
	ack_btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_ACK_HANDOVER, {}))
	hv.add_child(ack_btn)


func _build_opening_prompt() -> void:
	opening_prompt_panel = PanelContainer.new()
	opening_prompt_panel.visible = false
	opening_prompt_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	opening_prompt_panel.offset_left = 14.0
	opening_prompt_panel.offset_right = 568.0
	opening_prompt_panel.offset_top = 86.0
	opening_prompt_panel.offset_bottom = 86.0
	var sb := SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_AMBER_HDR, 1, 3, 14, 10)
	sb.border_width_left = 3
	opening_prompt_panel.add_theme_stylebox_override("panel", sb)
	add_child(opening_prompt_panel)

	var op_v := VBoxContainer.new()
	op_v.add_theme_constant_override("separation", 8)
	opening_prompt_panel.add_child(op_v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	op_v.add_child(hdr)
	var icon_lbl := Label.new()
	icon_lbl.text = "◆"
	icon_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	icon_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	icon_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	hdr.add_child(icon_lbl)

	_opening_prompt_title = Label.new()
	_opening_prompt_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opening_prompt_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_opening_prompt_title.add_theme_font_override("font", SiloUITheme.sans_bold())
	_opening_prompt_title.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	_opening_prompt_title.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	hdr.add_child(_opening_prompt_title)

	_opening_prompt_body = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	_opening_prompt_body.custom_minimum_size = Vector2(520.0, 0.0)
	op_v.add_child(_opening_prompt_body)

	var op_btns := HBoxContainer.new()
	op_btns.add_theme_constant_override("separation", 8)
	op_v.add_child(op_btns)
	var b_open_desk := SiloUITheme.make_btn("OPEN TICKET DESK [T]", SiloUITheme.COL_AMBER_HDR, 32.0, SiloUITheme.FS_BODY, "Focus L06 Water Reservoir and open Ticket #01 in DESK [T].")
	b_open_desk.pressed.connect(func() -> void: open_desk_requested.emit(""))
	op_btns.add_child(b_open_desk)
	var b_dismiss := SiloUITheme.make_btn("DISMISS", SiloUITheme.COL_BORDER_STEEL, 32.0, SiloUITheme.FS_BODY, "Dismiss this Cycle-1 prompt cleanly.")
	b_dismiss.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_DISMISS_OPENING_PROMPT, {}))
	op_btns.add_child(b_dismiss)


func _make_modal(off_l: float, off_r: float, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.visible = false
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.offset_left = off_l
	p.offset_right = off_r
	p.offset_top = 0.0
	p.offset_bottom = 0.0
	p.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, border, 2, 4))
	add_child(p)
	return p


func _make_modal_vbox(parent: PanelContainer, pad_h: int, pad_v: int, sep: int) -> VBoxContainer:
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", pad_h)
	mc.add_theme_constant_override("margin_right", pad_h)
	mc.add_theme_constant_override("margin_top", pad_v)
	mc.add_theme_constant_override("margin_bottom", pad_v)
	parent.add_child(mc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", sep)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	mc.add_child(vb)
	return vb
