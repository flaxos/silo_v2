class_name TacticalHUD
extends CanvasLayer
## Diegetic industrial HUD for SILO v2.
## 2-row top telemetry bezel (80px), bottom-left Alert Feed, right 560px Console + L1-L10 Rail.

signal command_requested(cmd_type: String, payload: Dictionary)
signal full_silo_view_requested()
signal level_jump_requested(level_num: int)
signal focus_room_requested(room_id: String)
signal focus_dweller_requested(dweller_id: int)
signal open_desk_incident_requested(room_id: String)
signal mode_requested(mode: String, unlock_all: bool)
signal scenario_launch_requested(mode: String, unlock_all: bool, seed_val: int, difficulty_id: String, population: int)
signal restart_requested()
signal display_settings_changed(brightness: float, ui_scale: float, touch_mode: bool)
signal lens_selected(lens_id: int)
signal ironman_next_toggled(enabled: bool)

const MAX_VISIBLE_ALERTS := 4

var inspector: InspectorPanel
var _overlays: HUDOverlays
var command_palette: CommandPalette

var _opening_prompt_panel: PanelContainer
var _outcome_overlay: PanelContainer
var _continue_endless_btn: Button
var _emergency_handover_btn: Button
var _mode_overlay: PanelContainer
var _handover_overlay: PanelContainer

var _ui_built: bool = false
var _touch_mode: bool = false
var _top_panel: PanelContainer
var _title_lbl: Label
var _clock_label: Label
var _phase_bar: ProgressBar
var _pause_btn: Button
var _mon_btn: Button
var _console_btn: Button
var _speed_buttons: Dictionary = {}
var _row1_btns: Array[Button] = []
var _fps_label: Label

var _metric_pills: Dictionary = {}
var _pop_lbl: RichTextLabel
var _act_lbl: Label

var _level_panel: PanelContainer
var _level_buttons: Array[Button] = []
var _lens_panel: PanelContainer
var _lens_buttons: Array[Button] = []
var _active_lens: int = 0
var _last_ws: WorldState
var _alert_box: VBoxContainer
var _alert_hash: String = ""


func _ready() -> void:
	layer = 10
	setup()


func setup() -> void:
	if _ui_built:
		return
	_ui_built = true
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = SiloUITheme.build_theme()
	add_child(root)

	# --- TOP 2-ROW TELEMETRY BEZEL (86px desktop / 116px touch) ---
	_top_panel = PanelContainer.new()
	_top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_panel.offset_bottom = 86.0
	var top_sb := SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_RIVET_STEEL, 1, 2, 10, 5, 3)
	top_sb.border_width_bottom = 2
	_top_panel.add_theme_stylebox_override("panel", top_sb)
	root.add_child(_top_panel)

	var top_vbox := VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 4)
	_top_panel.add_child(top_vbox)

	# Row 1: Identity, Act, Watch Cycle Clock, Speed Controls, Action Buttons, FPS
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	top_vbox.add_child(row1)

	_title_lbl = Label.new()
	_title_lbl.text = "SILO-09 // IT OPS"
	_title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	row1.add_child(_title_lbl)

	_act_lbl = _make_chip_label("ACT I · C01/30", SiloUITheme.COL_INTEL, "Current Campaign Act & Cycle progress (30 Cycles to complete First Watch, or endless generations in Endless Mode).", SiloUITheme.FS_META, true)
	row1.add_child(_act_lbl)

	var cbox := VBoxContainer.new()
	cbox.custom_minimum_size = Vector2(220.0, 0.0)
	cbox.add_theme_constant_override("separation", 2)
	row1.add_child(cbox)
	_clock_label = _make_chip_label("", SiloUITheme.COL_OK, "Watch Cycle Clock: 1 Cycle = 1 Silo Month (12 Cycles = 1 Year).\nLighting shifts through Work Shift, Evening Rush, and Night Maintenance.", SiloUITheme.FS_BODY, true)
	cbox.add_child(_clock_label)
	_phase_bar = ProgressBar.new()
	_phase_bar.min_value = 0.0
	_phase_bar.max_value = 1.0
	_phase_bar.show_percentage = false
	_phase_bar.custom_minimum_size = Vector2(210.0, 5.0)
	cbox.add_child(_phase_bar)

	_pause_btn = SiloUITheme.make_btn("PAUSE", SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Pause or resume the simulation [Space].\nYou can inspect rooms, queue Shadow-Ops, and browse dossiers while paused.")
	_pause_btn.custom_minimum_size = Vector2(74.0, 28.0)
	_pause_btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_PAUSE, {}))
	row1.add_child(_pause_btn)
	_row1_btns.append(_pause_btn)

	for spd in [0.5, 1.0, 2.0, 4.0]:
		var s_val: float = float(spd)
		var lbl := "%.1fx" % s_val if s_val < 1.0 else "%dx" % int(s_val)
		var b := SiloUITheme.make_btn(lbl, Color(0.14, 0.19, 0.23, 1.0), 28.0, SiloUITheme.FS_META, "Set Watch Cycle speed to %s. Use 0.5x for crises or 4x while training Shadows." % lbl)
		b.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SET_CLOCK_SPEED, {"speed": s_val}))
		_speed_buttons[s_val] = b
		_row1_btns.append(b)
		row1.add_child(b)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(sp)

	var r1_actions := [
		["SAVE", Color(0.14, 0.23, 0.19, 1.0), "Save complete world snapshot (dwellers, Shadows, Vault dossiers, RNG seed) to slot_1.json.", func() -> void: command_requested.emit(WorldState.CMD_SAVE_SNAPSHOT, {})],
		["LOAD", Color(0.15, 0.21, 0.25, 1.0), "Restore saved world snapshot from slot_1.json cleanly.", func() -> void: command_requested.emit(WorldState.CMD_LOAD_SNAPSHOT, {})],
		["MODE", Color(0.22, 0.19, 0.13, 1.0), "Open Watch Mode, Difficulty, Population, Seed & Display Brightness/Touch Settings.", func() -> void: _overlays.toggle_mode_menu()],
		["FIND", SiloUITheme.COL_INTEL, "Open Fuzzy Search & Command Palette [Ctrl+K] to jump to any room, citizen, Head, or lens.", toggle_command_palette],
		["FULL [0]", Color(0.15, 0.20, 0.24, 1.0), "Zoom out to the full 10-level Silo cutaway overview [Hotkey: 0 or Home].", func() -> void: full_silo_view_requested.emit()],
	]
	for spec in r1_actions:
		var ab := SiloUITheme.make_btn(str(spec[0]), spec[1] as Color, 28.0, SiloUITheme.FS_META, str(spec[2]))
		ab.pressed.connect(spec[3] as Callable)
		_row1_btns.append(ab)
		row1.add_child(ab)
	_mon_btn = SiloUITheme.make_btn("MON [M]", SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META, "Open dedicated IT Systems Monitor for live telemetry trends, root causes, and logs [Hotkey: M].", "monitor")
	_mon_btn.pressed.connect(func() -> void: open_monitor_channel("power"))
	_row1_btns.append(_mon_btn)
	row1.add_child(_mon_btn)
	_console_btn = SiloUITheme.make_btn("CONSOLE [Tab]", Color(0.15, 0.23, 0.21, 1.0), 28.0, SiloUITheme.FS_META, "Show or hide the IT Operations Console [Hotkey: Tab].")
	_console_btn.pressed.connect(toggle_inspector)
	_row1_btns.append(_console_btn)
	row1.add_child(_console_btn)

	_fps_label = Label.new()
	_fps_label.text = "60 FPS"
	_fps_label.custom_minimum_size = Vector2(54.0, 0.0)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.add_theme_font_override("font", SiloUITheme.mono_regular())
	_fps_label.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_fps_label.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	row1.add_child(_fps_label)

	# Row 2: 8 Clickable Pictogram Metric Pills (tap any pill -> IT Systems Monitor deep dive!)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 5)
	top_vbox.add_child(row2)

	var pill_defs := [
		["power", "Power Output / Demand (MW) — Click/Tap to inspect Power Grid Monitor."],
		["water", "Water & Air Supply (%) — Click/Tap to inspect Life-Support Monitor."],
		["rations", "Rations Distribution (%) — Click/Tap to inspect Rations & Porter Monitor."],
		["parts", "Spare Parts Reserve — Click/Tap to inspect Foundry & Maintenance Monitor."],
		["compute", "IT Compute Budget — Click/Tap to inspect IT Core Compute Monitor."],
		["habitat", "Habitat Integrity (%) — Click/Tap to inspect overall Silo stability."],
		["unrest", "Civil Unrest (%) — Click/Tap to inspect grievances & Flashpoints."],
		["suspicion", "IT Suspicion (%) — Click/Tap to inspect audit exposure & Raid risk."],
	]
	_metric_pills.clear()
	for pdef in pill_defs:
		var ch := str(pdef[0])
		var pb := SiloUITheme.make_btn("--", SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, str(pdef[1]), ch)
		var cap := ch
		pb.pressed.connect(func() -> void: open_monitor_channel(cap))
		row2.add_child(pb)
		_metric_pills[ch] = pb

	_pop_lbl = SiloUITheme.make_rich(SiloUITheme.FS_META)
	_pop_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_pop_lbl.clip_contents = true
	_pop_lbl.custom_minimum_size = Vector2(200.0, 20.0)
	_pop_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pop_lbl.tooltip_text = "Director Generation, Population, Difficulty Preset, Deterministic World Seed & Covert Assets."
	row2.add_child(_pop_lbl)

	# --- RIGHT DOCKABLE 560px INSPECTOR & OPS CONSOLE ---
	inspector = InspectorPanel.new()
	inspector.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	inspector.offset_left = -568.0
	inspector.offset_right = -8.0
	inspector.offset_top = 92.0
	inspector.offset_bottom = -12.0
	inspector.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	inspector.focus_room_requested.connect(func(rid: String) -> void: focus_room_requested.emit(rid))
	inspector.focus_dweller_requested.connect(func(did: int) -> void: focus_dweller_requested.emit(did))
	inspector.close_requested.connect(func() -> void:
		inspector.visible = false
		_reposition_level_rail()
	)
	root.add_child(inspector)

	# --- LEVEL QUICK-JUMP RAIL ---
	_level_panel = PanelContainer.new()
	_level_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_level_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_level_panel.offset_top = 0.0
	_level_panel.offset_bottom = 0.0
	_level_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.043, 0.063, 0.082, 0.90), SiloUITheme.COL_BORDER_STEEL, 1, 3, 4, 4))
	root.add_child(_level_panel)
	_reposition_level_rail()

	var lvbox := VBoxContainer.new()
	lvbox.add_theme_constant_override("separation", 3)
	_level_panel.add_child(lvbox)
	_level_buttons.clear()
	for lvl in range(1, 11):
		var l_i := lvl
		var tip := "Jump camera to Level %d [Hotkey: %d]" % [lvl, lvl] if lvl <= 9 else "Jump camera to Level 10 Deep Sump & Generator floor [Hotkey: G]"
		var lb := SiloUITheme.make_btn("L%d" % lvl, Color(0.12, 0.16, 0.20, 1.0), 31.0, SiloUITheme.FS_META, tip)
		lb.custom_minimum_size = Vector2(36.0, 31.0)
		lb.pressed.connect(func() -> void: level_jump_requested.emit(l_i))
		_level_buttons.append(lb)
		lvbox.add_child(lb)

	# --- BOTTOM-LEFT CLICKABLE LIVE ALERT FEED ---
	_alert_box = VBoxContainer.new()
	_alert_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_alert_box.offset_left = 12.0
	_alert_box.offset_right = 490.0
	_alert_box.offset_top = -260.0
	_alert_box.offset_bottom = -12.0
	_alert_box.alignment = BoxContainer.ALIGNMENT_END
	_alert_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_box.add_theme_constant_override("separation", 5)
	root.add_child(_alert_box)

	# --- EXTRACTED MODALS & CYCLE-1 OPENING PROMPT ---
	_overlays = HUDOverlays.new()
	_overlays.setup()
	_overlays.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	_overlays.open_desk_requested.connect(func(_rid: String) -> void: open_desk_from_prompt())
	_overlays.mode_requested.connect(func(m: String, u: bool) -> void: mode_requested.emit(m, u))
	_overlays.scenario_launch_requested.connect(func(m: String, u: bool, s: int, d: String, p: int) -> void: scenario_launch_requested.emit(m, u, s, d, p))
	_overlays.restart_requested.connect(func() -> void: restart_requested.emit())
	_overlays.display_settings_changed.connect(func(b: float, u: float, t: bool) -> void: display_settings_changed.emit(b, u, t))
	_overlays.ironman_next_toggled.connect(func(en: bool) -> void: ironman_next_toggled.emit(en))
	_overlays.progressive_toggled.connect(func(en: bool) -> void:
		inspector.set_progressive_disclosure(en)
		if _last_ws != null: inspector._update_tab_badges(_last_ws)
	)
	root.add_child(_overlays)

	# --- BOTTOM-CENTER STRATEGIC CUTAWAY LENS BAR (Hotkeys F1-F6) ---
	_lens_panel = PanelContainer.new()
	_lens_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_lens_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_lens_panel.offset_left = 440.0; _lens_panel.offset_right = -640.0; _lens_panel.offset_top = -46.0; _lens_panel.offset_bottom = -8.0
	_lens_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.043, 0.063, 0.082, 0.92), SiloUITheme.COL_BORDER_STEEL, 1, 3, 6, 4))
	root.add_child(_lens_panel)
	var lrow := HBoxContainer.new()
	lrow.alignment = BoxContainer.ALIGNMENT_CENTER
	lrow.add_theme_constant_override("separation", 4)
	_lens_panel.add_child(lrow)
	_lens_buttons.clear()
	for lspec in [[0, "Normal", "", "Normal Atmospheric View [F1]."], [1, "Power", "power", "Power & Breakers Lens [F2]."], [2, "Water", "water", "Machinery Wear & Water Lens [F3]."], [3, "Unrest", "unrest", "Unrest & Grievance Heatmap [F4]."], [4, "CCTV", "suspicion", "CCTV & Blind Spots Lens [F5]."], [5, "Intel", "informant", "Suspicion, Wiretaps & Locks Lens [F6]."]]:
		var lid := int(lspec[0])
		var lb_lens := SiloUITheme.make_btn(str(lspec[1]), SiloUITheme.COL_BORDER_STEEL, 26.0, SiloUITheme.FS_META, str(lspec[3]), str(lspec[2]))
		lb_lens.pressed.connect(func() -> void: lens_selected.emit(lid))
		_lens_buttons.append(lb_lens)
		lrow.add_child(lb_lens)
	set_active_lens_visual(0)

	command_palette = CommandPalette.new()
	command_palette.setup()
	command_palette.focus_room_requested.connect(func(rid: String) -> void: focus_room_requested.emit(rid))
	command_palette.focus_dweller_requested.connect(func(did: int) -> void: focus_dweller_requested.emit(did))
	command_palette.open_tab_requested.connect(open_tab)
	command_palette.lens_requested.connect(func(lid: int) -> void: lens_selected.emit(lid))
	root.add_child(command_palette)

	_opening_prompt_panel = _overlays.opening_prompt_panel
	_outcome_overlay = _overlays.outcome_overlay
	_continue_endless_btn = _overlays.continue_endless_btn
	_emergency_handover_btn = _overlays.emergency_handover_btn
	_mode_overlay = _overlays.mode_overlay
	_handover_overlay = _overlays.handover_overlay


func open_desk_from_prompt() -> void:
	open_desk_incident_requested.emit("l06_water_reservoir_tanks")


func toggle_inspector() -> void:
	inspector.visible = not inspector.visible
	_reposition_level_rail()


func open_tab(tab_idx: int) -> void:
	inspector.visible = true
	inspector.set_tab(tab_idx)
	_reposition_level_rail()


func open_monitor_channel(channel: String) -> void:
	inspector.visible = true
	inspector.open_monitor_channel(channel)
	_reposition_level_rail()


func toggle_command_palette() -> void:
	if command_palette == null:
		return
	if command_palette.visible:
		command_palette.visible = false
	else:
		command_palette.open_palette(_last_ws)


func set_active_lens_visual(lens_id: int) -> void:
	_active_lens = lens_id
	for i in range(_lens_buttons.size()):
		var b := _lens_buttons[i]
		b.modulate = SiloUITheme.COL_OK.lightened(0.22) if i == _active_lens else Color(0.75, 0.80, 0.85, 1.0)


func apply_touch_layout(enabled: bool) -> void:
	_touch_mode = enabled
	if not _ui_built:
		return
	_title_lbl.visible = not enabled
	_fps_label.visible = not enabled
	_pop_lbl.visible = not enabled
	_console_btn.text = "OPS" if enabled else "CONSOLE [Tab]"
	_mon_btn.text = "MON" if enabled else "MON [M]"
	_top_panel.offset_bottom = 114.0 if enabled else 86.0
	for b in _row1_btns:
		b.custom_minimum_size.y = 48.0 if enabled else 28.0
	for ch in _metric_pills.keys():
		var pb: Button = _metric_pills[ch]
		pb.custom_minimum_size.y = 48.0 if enabled else 28.0
		pb.add_theme_constant_override("icon_max_width", 20 if enabled else 15)
	for lb in _level_buttons:
		lb.custom_minimum_size = Vector2(48.0, 48.0) if enabled else Vector2(36.0, 31.0)
	for lb_l in _lens_buttons:
		lb_l.custom_minimum_size.y = 48.0 if enabled else 26.0
	if _lens_panel != null:
		_lens_panel.offset_top = -62.0 if enabled else -44.0
		_lens_panel.offset_left = 180.0 if enabled else 440.0
		_lens_panel.offset_right = -180.0 if enabled else -640.0
	if command_palette != null:
		command_palette.apply_touch_layout(enabled)
	var vw := get_viewport().get_visible_rect().size.x if get_viewport() != null else 1600.0
	var cw := minf(580.0, maxf(440.0, vw - 70.0)) if enabled else 560.0
	inspector.custom_minimum_size.x = cw
	inspector.offset_left = -cw - 8.0
	inspector.offset_top = 120.0 if enabled else 92.0
	if enabled:
		inspector.visible = false
	inspector.apply_touch_layout(enabled)
	_reposition_level_rail()


func sync_display_settings(brightness: float, p_ui_scale: float, p_touch: bool) -> void:
	if _overlays != null:
		_overlays.sync_display_settings(brightness, p_ui_scale, p_touch)


func refresh(ws: WorldState, selected_room_id: String = "", selected_dweller_id: int = -1, fps: int = 60) -> void:
	update_hud(ws, selected_room_id, selected_dweller_id, fps)


func update_hud(ws: WorldState, selected_room_id: String, selected_dweller_id: int, fps: int) -> void:
	if ws == null or not _ui_built:
		return
	_last_ws = ws
	_clock_label.text = ws.clock.format_label()
	_act_lbl.text = ws.campaign.get_act_label(ws)
	_phase_bar.value = ws.clock.phase
	_fps_label.text = "%d FPS" % fps
	_pause_btn.text = "RESUME" if ws.clock.paused else "PAUSE"

	for spd in _speed_buttons.keys():
		var b: Button = _speed_buttons[spd]
		var active := (not ws.clock.paused) and is_equal_approx(ws.clock.speed_multiplier, float(spd))
		b.modulate = Color(0.55, 1.0, 0.76, 1.0) if active else Color.WHITE

	var h := ws.habitat
	var pwr_margin := h.power_output_mw - h.power_demand_mw
	var pwr_col := SiloUITheme.COL_CRIT if pwr_margin < 0.0 else (SiloUITheme.COL_WARN if pwr_margin < 10.0 else SiloUITheme.COL_OK)
	var parts_col := SiloUITheme.COL_CRIT if h.spare_parts < 4.0 else (SiloUITheme.COL_WARN if h.spare_parts < 8.0 else SiloUITheme.COL_OK)
	var cmp_col := SiloUITheme.COL_WARN if h.it_compute < 10.0 else SiloUITheme.COL_INTEL

	_set_pill("power", "%d/%d MW" % [int(round(h.power_output_mw)), int(round(h.power_demand_mw))], pwr_col)
	_set_pill("water", "%d%%" % int(round(h.water_air_pct)) if _touch_mode else "Water %d%%" % int(round(h.water_air_pct)), SiloUITheme.metric_color(h.water_air_pct, true))
	_set_pill("rations", "%d%%" % int(round(h.rations_pct)) if _touch_mode else "Rations %d%%" % int(round(h.rations_pct)), SiloUITheme.metric_color(h.rations_pct, true))
	_set_pill("parts", "%.1f" % h.spare_parts if _touch_mode else "Parts %.1f" % h.spare_parts, parts_col)
	_set_pill("compute", "%d" % int(round(h.it_compute)) if _touch_mode else "Compute %d" % int(round(h.it_compute)), cmp_col)
	_set_pill("habitat", "%d%%" % int(round(h.habitat_integrity)) if _touch_mode else "Habitat %d%%" % int(round(h.habitat_integrity)), SiloUITheme.metric_color(h.habitat_integrity, true))
	_set_pill("unrest", "%d%%" % int(round(h.civil_unrest)) if _touch_mode else "Unrest %d%%" % int(round(h.civil_unrest)), SiloUITheme.metric_color(h.civil_unrest, false))
	_set_pill("suspicion", "%d%%" % int(round(h.it_suspicion)) if _touch_mode else "Suspicion %d%%" % int(round(h.it_suspicion)), SiloUITheme.metric_color(h.it_suspicion, false))

	var gen_num := int(ws.heads.player_director.get("generation", 1))
	var sh_name := str(ws.network.it_shadow.get("name", "NONE"))
	var raid_bb := " [b][color=%s]· ⚠ RAID %d%%![/color][/b]" % [SiloUITheme.HEX_CRIT, int(round(ws.vault.audit_progress))] if ws.vault.audit_active else ""
	var diff_tag := str(ws.dynasty.get_difficulty_spec(ws).get("label", ws.difficulty_id.to_upper()))
	_pop_lbl.text = "[color=%s]Gen %d · %d Citizens · %s · SEED #%d · Shadow: [color=%s]%s[/color] · Informants %d · Agitators %d[/color]%s" % [
		SiloUITheme.HEX_MUTED, gen_num, ws.dwellers.count, diff_tag, ws.scenario_seed, SiloUITheme.HEX_PROSE, sh_name,
		ws.network.informants.size(), ws.network.agitators.size(), raid_bb,
	]

	if inspector.visible:
		inspector.refresh(ws, selected_room_id, selected_dweller_id)
	_refresh_alerts(ws)
	_overlays.refresh(ws)


func _refresh_alerts(ws: WorldState) -> void:
	var alerts := ws.shadow_ops.alerts
	var sig := "%d_%s" % [alerts.size(), str(alerts[0].get("title", "")) if not alerts.is_empty() else ""]
	if sig == _alert_hash:
		return
	_alert_hash = sig
	for c in _alert_box.get_children():
		_alert_box.remove_child(c)
		c.queue_free()

	var show_n := mini(alerts.size(), MAX_VISIBLE_ALERTS)
	for i in range(show_n - 1, -1, -1):
		var a: Dictionary = alerts[i]
		var sev := str(a.get("severity", "info"))
		var accent := SiloUITheme.COL_CRIT if sev == "critical" else (SiloUITheme.COL_WARN if sev == "warn" else (SiloUITheme.COL_INTEL if sev == "ops" else SiloUITheme.COL_OK))
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = "%s\n%s" % [str(a.get("title", "")), str(a.get("detail", ""))]
		btn.add_theme_font_override("font", SiloUITheme.sans_regular())
		btn.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		btn.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
		var sb := SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, accent, 1, 3, 10, 6)
		sb.border_width_left = 4
		btn.add_theme_stylebox_override("normal", sb)
		var sb_hov := SiloUITheme.panel_style(SiloUITheme.COL_BG_CARD, accent.lightened(0.2), 1, 3, 10, 6)
		sb_hov.border_width_left = 4
		btn.add_theme_stylebox_override("hover", sb_hov)
		var target_rid := str(a.get("room_id", ""))
		if not target_rid.is_empty():
			btn.tooltip_text = "Click to fly camera directly to this room."
			btn.pressed.connect(func() -> void: focus_room_requested.emit(target_rid))
		_alert_box.add_child(btn)


func _set_pill(ch: String, txt: String, col: Color) -> void:
	if not _metric_pills.has(ch):
		return
	var b: Button = _metric_pills[ch]
	b.text = txt
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("icon_normal_color", col)
	b.add_theme_color_override("icon_hover_color", col.lightened(0.2))


func _reposition_level_rail() -> void:
	var rw := 54.0 if _touch_mode else 46.0
	if inspector.visible:
		var right_edge := inspector.offset_left - 8.0
		_level_panel.offset_left = right_edge - rw
		_level_panel.offset_right = right_edge
	else:
		_level_panel.offset_left = -rw - 8.0
		_level_panel.offset_right = -8.0


func _make_chip_label(txt: String, col: Color, tip: String = "", font_size: int = SiloUITheme.FS_BODY, use_mono: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	if not tip.is_empty():
		l.tooltip_text = tip
	l.add_theme_font_override("font", SiloUITheme.mono_bold() if use_mono else SiloUITheme.sans_bold())
	l.add_theme_font_size_override("font_size", maxi(font_size, SiloUITheme.FS_META))
	l.add_theme_color_override("font_color", col)
	return l
