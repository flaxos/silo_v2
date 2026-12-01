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

const MAX_VISIBLE_ALERTS := 4

var inspector: InspectorPanel
var _overlays: HUDOverlays

var _opening_prompt_panel: PanelContainer
var _outcome_overlay: PanelContainer
var _continue_endless_btn: Button
var _emergency_handover_btn: Button
var _mode_overlay: PanelContainer
var _handover_overlay: PanelContainer

var _ui_built: bool = false
var _clock_label: Label
var _phase_bar: ProgressBar
var _pause_btn: Button
var _speed_buttons: Dictionary = {}
var _fps_label: Label

var _hab_lbl: Label
var _unrest_lbl: Label
var _susp_lbl: Label
var _res_lbl: RichTextLabel
var _pop_lbl: RichTextLabel
var _act_lbl: Label

var _level_panel: PanelContainer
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

	# --- TOP 2-ROW TELEMETRY BEZEL (80px) ---
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_bottom = 80.0
	top_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 1, 2, 12, 5))
	root.add_child(top_panel)

	var top_vbox := VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 4)
	top_panel.add_child(top_vbox)

	# Row 1: Identity, Act, Watch Cycle Clock, Speed Controls, Action Buttons, FPS
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	top_vbox.add_child(row1)

	var title := Label.new()
	title.text = "SILO-09 // IT OPS"
	title.add_theme_font_override("font", SiloUITheme.sans_bold())
	title.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	title.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	row1.add_child(title)

	_act_lbl = _make_chip_label("ACT I · C01/30", SiloUITheme.COL_INTEL, "Current Campaign Act & Cycle progress (30 Cycles to complete First Watch, or endless generations in Endless Mode).", SiloUITheme.FS_META, true)
	row1.add_child(_act_lbl)

	var cbox := VBoxContainer.new()
	cbox.custom_minimum_size = Vector2(260.0, 0.0)
	cbox.add_theme_constant_override("separation", 2)
	row1.add_child(cbox)
	_clock_label = _make_chip_label("", SiloUITheme.COL_OK, "Watch Cycle Clock: 1 Cycle = 1 Silo Month (12 Cycles = 1 Year).\nLighting shifts through Work Shift, Evening Rush, and Night Maintenance.", SiloUITheme.FS_BODY, true)
	cbox.add_child(_clock_label)
	_phase_bar = ProgressBar.new()
	_phase_bar.min_value = 0.0
	_phase_bar.max_value = 1.0
	_phase_bar.show_percentage = false
	_phase_bar.custom_minimum_size = Vector2(252.0, 5.0)
	cbox.add_child(_phase_bar)

	_pause_btn = SiloUITheme.make_btn("PAUSE", SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Pause or resume the simulation [Space].\nYou can inspect rooms, queue Shadow-Ops, and browse dossiers while paused.")
	_pause_btn.custom_minimum_size = Vector2(78.0, 28.0)
	_pause_btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_PAUSE, {}))
	row1.add_child(_pause_btn)

	for spd in [0.5, 1.0, 2.0, 4.0]:
		var s_val: float = float(spd)
		var lbl := "%.1fx" % s_val if s_val < 1.0 else "%dx" % int(s_val)
		var b := SiloUITheme.make_btn(lbl, Color(0.14, 0.19, 0.23, 1.0), 28.0, SiloUITheme.FS_META, "Set Watch Cycle speed to %s. Use 0.5x for crises or 4x while training Shadows." % lbl)
		b.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SET_CLOCK_SPEED, {"speed": s_val}))
		_speed_buttons[s_val] = b
		row1.add_child(b)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(sp)

	var b_save := SiloUITheme.make_btn("SAVE", Color(0.14, 0.23, 0.19, 1.0), 28.0, SiloUITheme.FS_META, "Save complete world snapshot (800 dwellers, Shadows, Vault dossiers, RNG seed) to slot_1.json.")
	b_save.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SAVE_SNAPSHOT, {}))
	row1.add_child(b_save)
	var b_load := SiloUITheme.make_btn("LOAD", Color(0.15, 0.21, 0.25, 1.0), 28.0, SiloUITheme.FS_META, "Restore saved world snapshot from slot_1.json cleanly.")
	b_load.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_LOAD_SNAPSHOT, {}))
	row1.add_child(b_load)
	var b_mode := SiloUITheme.make_btn("MODE", Color(0.22, 0.19, 0.13, 1.0), 28.0, SiloUITheme.FS_META, "Switch between First Watch 30-Cycle Campaign (Vault Decryption) and Endless Sandbox Mode.")
	b_mode.pressed.connect(func() -> void: _overlays.toggle_mode_menu())
	row1.add_child(b_mode)
	var b_full := SiloUITheme.make_btn("FULL [0]", Color(0.15, 0.20, 0.24, 1.0), 28.0, SiloUITheme.FS_META, "Zoom out to the full 10-level Silo cutaway overview [Hotkey: 0 or Home].")
	b_full.pressed.connect(func() -> void: full_silo_view_requested.emit())
	row1.add_child(b_full)
	var b_ops := SiloUITheme.make_btn("CONSOLE [Tab]", Color(0.15, 0.23, 0.21, 1.0), 28.0, SiloUITheme.FS_META, "Show or hide the right-side IT Operations Console [Hotkey: Tab].")
	b_ops.pressed.connect(toggle_inspector)
	row1.add_child(b_ops)

	_fps_label = Label.new()
	_fps_label.text = "60 FPS"
	_fps_label.custom_minimum_size = Vector2(58.0, 0.0)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.add_theme_font_override("font", SiloUITheme.mono_regular())
	_fps_label.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_fps_label.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	row1.add_child(_fps_label)

	# Row 2: 3 Core Pressures, 5 Semantic Resources, Population / Shadow Summary
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	top_vbox.add_child(row2)

	_hab_lbl = _make_chip_label("HAB 94%", SiloUITheme.COL_OK, "Habitat Integrity (0-100%): Driven by Power, Water/Air, Rations & Citizen Health.\nReaching 12% triggers Dark Silo life-support collapse.", SiloUITheme.FS_BODY, false)
	_unrest_lbl = _make_chip_label("UNREST 16%", SiloUITheme.COL_WARN, "Civil Unrest (0-100%): Driven by shortages, dark rooms, unmasked faults & Agitators.\nReaching 100% triggers Open Rebellion on The Spine.", SiloUITheme.FS_BODY, false)
	_susp_lbl = _make_chip_label("IT SUSP 10%", SiloUITheme.COL_INTEL, "IT Suspicion (0-100%): Raised by Spoofs, Frames, Rigging, Overrides & Whistleblowers.\nReaching 100% triggers a Security raid on IT Core.", SiloUITheme.FS_BODY, false)
	row2.add_child(_hab_lbl)
	row2.add_child(_unrest_lbl)
	row2.add_child(_susp_lbl)
	row2.add_child(VSeparator.new())

	_res_lbl = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	_res_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_res_lbl.custom_minimum_size = Vector2(540.0, 22.0)
	_res_lbl.tooltip_text = "Silo Resources:\n• PWR: Generator output vs room demand (deficits cause brownouts)\n• H2O/AIR: Deep Pumps & Air Scrubbers\n• RAT: Agro-Farm & Porter deliveries\n• PARTS: Consumed by Engineering to repair wear\n• CMP: IT Compute budget for Shadow-Ops & Covert Network"
	row2.add_child(_res_lbl)
	row2.add_child(VSeparator.new())

	_pop_lbl = SiloUITheme.make_rich(SiloUITheme.FS_META)
	_pop_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_pop_lbl.custom_minimum_size = Vector2(360.0, 20.0)
	_pop_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pop_lbl.tooltip_text = "Current IT Director Generation, tracked Population & Porters, active IT Shadow, Covert Informants (INF), and Emergent Flashpoints (FLASH)."
	row2.add_child(_pop_lbl)

	# --- RIGHT DOCKABLE 560px INSPECTOR & OPS CONSOLE ---
	inspector = InspectorPanel.new()
	inspector.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	inspector.offset_left = -568.0
	inspector.offset_right = -8.0
	inspector.offset_top = 86.0
	inspector.offset_bottom = -12.0
	inspector.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	inspector.focus_room_requested.connect(func(rid: String) -> void: focus_room_requested.emit(rid))
	inspector.focus_dweller_requested.connect(func(did: int) -> void: focus_dweller_requested.emit(did))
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
	for lvl in range(1, 11):
		var l_i := lvl
		var tip := "Jump camera to Level %d [Hotkey: %d]" % [lvl, lvl] if lvl <= 9 else "Jump camera to Level 10 Deep Sump & Generator floor [Hotkey: G]"
		var lb := SiloUITheme.make_btn("L%d" % lvl, Color(0.12, 0.16, 0.20, 1.0), 31.0, SiloUITheme.FS_META, tip)
		lb.custom_minimum_size = Vector2(36.0, 31.0)
		lb.pressed.connect(func() -> void: level_jump_requested.emit(l_i))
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
	root.add_child(_overlays)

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


func refresh(ws: WorldState, selected_room_id: String = "", selected_dweller_id: int = -1, fps: int = 60) -> void:
	update_hud(ws, selected_room_id, selected_dweller_id, fps)


func update_hud(ws: WorldState, selected_room_id: String, selected_dweller_id: int, fps: int) -> void:
	if ws == null or not _ui_built:
		return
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
	_hab_lbl.text = "HAB %d%%" % int(round(h.habitat_integrity))
	_hab_lbl.add_theme_color_override("font_color", SiloUITheme.metric_color(h.habitat_integrity, true))
	_unrest_lbl.text = "UNREST %d%%" % int(round(h.civil_unrest))
	_unrest_lbl.add_theme_color_override("font_color", SiloUITheme.metric_color(h.civil_unrest, false))
	_susp_lbl.text = "IT SUSP %d%%" % int(round(h.it_suspicion))
	_susp_lbl.add_theme_color_override("font_color", SiloUITheme.metric_color(h.it_suspicion, false))

	var pwr_margin := h.power_output_mw - h.power_demand_mw
	var pwr_hex := SiloUITheme.HEX_CRIT if pwr_margin < 0.0 else (SiloUITheme.HEX_WARN if pwr_margin < 10.0 else SiloUITheme.HEX_OK)
	var parts_hex := SiloUITheme.HEX_CRIT if h.spare_parts < 4.0 else (SiloUITheme.HEX_WARN if h.spare_parts < 8.0 else SiloUITheme.HEX_OK)
	var cmp_hex := SiloUITheme.HEX_WARN if h.it_compute < 10.0 else SiloUITheme.HEX_INTEL
	_res_lbl.text = "[color=%s]PWR[/color] [b][color=%s]%d/%d MW[/color][/b]  ·  [color=%s]H2O/AIR[/color] [b][color=%s]%d%%[/color][/b]  ·  [color=%s]RAT[/color] [b][color=%s]%d%%[/color][/b]  ·  [color=%s]PARTS[/color] [b][color=%s]%.1f[/color][/b]  ·  [color=%s]CMP[/color] [b][color=%s]%d[/color][/b]" % [
		SiloUITheme.HEX_MUTED, pwr_hex, int(round(h.power_output_mw)), int(round(h.power_demand_mw)),
		SiloUITheme.HEX_MUTED, SiloUITheme.metric_hex(h.water_air_pct, true), int(round(h.water_air_pct)),
		SiloUITheme.HEX_MUTED, SiloUITheme.metric_hex(h.rations_pct, true), int(round(h.rations_pct)),
		SiloUITheme.HEX_MUTED, parts_hex, h.spare_parts,
		SiloUITheme.HEX_MUTED, cmp_hex, int(round(h.it_compute)),
	]

	var gen_num := int(ws.heads.player_director.get("generation", 1))
	var sh_name := str(ws.network.it_shadow.get("name", "NONE"))
	var raid_bb := " [b][color=%s]· ⚠ RAID %d%%![/color][/b]" % [SiloUITheme.HEX_CRIT, int(round(ws.vault.audit_progress))] if ws.vault.audit_active else ""
	var diff_tag := str(ws.dynasty.get_difficulty_spec(ws).get("label", ws.difficulty_id.to_upper()))
	_pop_lbl.text = "[color=%s]GEN %d · POP %d · %s · SEED #%d · SHADOW: [color=%s]%s[/color] · INF %d · FLASH %d · VAULT %d[/color]%s" % [
		SiloUITheme.HEX_MUTED, gen_num, ws.dwellers.count, diff_tag, ws.scenario_seed, SiloUITheme.HEX_PROSE, sh_name.to_upper(),
		ws.network.informants.size(), ws.network.agitators.size(),
		ws.vault.get_active_dossier_count() + ws.vault.relics.size(), raid_bb,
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


func _reposition_level_rail() -> void:
	if inspector.visible:
		_level_panel.offset_left = -622.0
		_level_panel.offset_right = -576.0
	else:
		_level_panel.offset_left = -54.0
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
