class_name TacticalHUD
extends CanvasLayer
## Diegetic industrial HUD for SILO v2 Sprint 1 Playable Core Loop.
## Top bar: Watch Cycle clock, 3 Global Pressures, 5 Resources, speed controls.
## Bottom-left: Clickable 2-line Alert Feed. Right: Dockable Inspector & Shadow-Ops Console + L1-L10 Rail.

signal command_requested(cmd_type: String, payload: Dictionary)
signal full_silo_view_requested()
signal level_jump_requested(level_num: int)
signal focus_room_requested(room_id: String)
signal focus_dweller_requested(dweller_id: int)
signal mode_requested(mode: String, unlock_all: bool)
signal restart_requested()

const MAX_VISIBLE_ALERTS := 4

var inspector: InspectorPanel

var _clock_label: Label
var _phase_bar: ProgressBar
var _pause_btn: Button
var _speed_buttons: Dictionary = {}
var _fps_label: Label

var _hab_lbl: Label
var _unrest_lbl: Label
var _susp_lbl: Label
var _res_lbl: Label
var _pop_lbl: Label
var _act_lbl: Label

var _level_panel: PanelContainer
var _alert_box: VBoxContainer
var _alert_hash: String = ""
var _outcome_overlay: PanelContainer
var _outcome_title: Label
var _outcome_desc: Label
var _continue_endless_btn: Button
var _emergency_handover_btn: Button

var _mode_overlay: PanelContainer

var _handover_overlay: PanelContainer
var _handover_portrait: TextureRect
var _handover_title: Label
var _handover_desc: Label


func _ready() -> void:
	layer = 10
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _build_hud_theme()
	add_child(root)

	# --- TOP TELEMETRY BAR ---
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_bottom = 58.0
	top_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.072, 0.088, 0.95), Color(0.24, 0.30, 0.35, 1.0)))
	root.add_child(top_panel)

	var top_m := MarginContainer.new()
	top_m.add_theme_constant_override("margin_left", 12)
	top_m.add_theme_constant_override("margin_right", 12)
	top_m.add_theme_constant_override("margin_top", 5)
	top_m.add_theme_constant_override("margin_bottom", 5)
	top_panel.add_child(top_m)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	top_m.add_child(hbox)

	var title := Label.new()
	title.text = "SILO-09 // IT OPS"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.91, 0.64, 0.29, 1.0))
	hbox.add_child(title)

	_act_lbl = _make_chip_label("ACT I · C01/30", Color(0.42, 0.86, 0.92, 1.0), "Current Campaign Act & Cycle progress (30 Cycles to complete First Watch, or endless generations in Endless Mode).")
	_act_lbl.add_theme_font_size_override("font_size", 11)
	hbox.add_child(_act_lbl)

	# Clock + shift progress
	var cbox := VBoxContainer.new()
	cbox.custom_minimum_size = Vector2(236.0, 0.0)
	cbox.add_theme_constant_override("separation", 2)
	hbox.add_child(cbox)
	_clock_label = Label.new()
	_clock_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_clock_label.tooltip_text = "Watch Cycle Clock: 1 Cycle = 1 Silo Month (12 Cycles = 1 Year).\nLighting shifts through Work Shift, Evening Rush, and Night Maintenance."
	_clock_label.add_theme_font_size_override("font_size", 12)
	_clock_label.add_theme_color_override("font_color", Color(0.27, 0.84, 0.54, 1.0))
	cbox.add_child(_clock_label)
	_phase_bar = ProgressBar.new()
	_phase_bar.min_value = 0.0
	_phase_bar.max_value = 1.0
	_phase_bar.show_percentage = false
	_phase_bar.custom_minimum_size = Vector2(228.0, 5.0)
	cbox.add_child(_phase_bar)

	# Speed buttons
	_pause_btn = _make_btn("PAUSE", Color(0.22, 0.26, 0.30, 1.0), "Pause or resume the simulation [Space].\nYou can inspect rooms, queue Shadow-Ops, and browse dossiers while paused.")
	_pause_btn.custom_minimum_size = Vector2(74.0, 0.0)
	_pause_btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_PAUSE, {}))
	hbox.add_child(_pause_btn)

	for spd in [0.5, 1.0, 2.0, 4.0]:
		var s_val: float = float(spd)
		var lbl := "%.1fx" % s_val if s_val < 1.0 else "%dx" % int(s_val)
		var b := _make_btn(lbl, Color(0.15, 0.20, 0.24, 1.0), "Set Watch Cycle speed to %s. Use 0.5x for crises or 4x while training Shadows." % lbl)
		b.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SET_CLOCK_SPEED, {"speed": s_val}))
		_speed_buttons[s_val] = b
		hbox.add_child(b)

	hbox.add_child(VSeparator.new())

	# 3 Core Pressures
	_hab_lbl = _make_chip_label("HAB 94%", Color(0.32, 0.86, 0.56, 1.0), "Habitat Integrity (0-100%): Driven by Power, Water/Air, Rations & Citizen Health.\nReaching 12% triggers Dark Silo life-support collapse.")
	_unrest_lbl = _make_chip_label("UNREST 16%", Color(0.92, 0.68, 0.32, 1.0), "Civil Unrest (0-100%): Driven by shortages, dark rooms, unmasked faults & Agitators.\nReaching 100% triggers Open Rebellion on The Spine.")
	_susp_lbl = _make_chip_label("IT SUSP 10%", Color(0.42, 0.82, 0.88, 1.0), "IT Suspicion (0-100%): Raised by Spoofs, Frames, Rigging, Overrides & Whistleblowers.\nReaching 100% triggers a Security raid on IT Core.")
	hbox.add_child(_hab_lbl)
	hbox.add_child(_unrest_lbl)
	hbox.add_child(_susp_lbl)

	hbox.add_child(VSeparator.new())

	# 5 Resources + Pop summary
	var res_vbox := VBoxContainer.new()
	res_vbox.add_theme_constant_override("separation", 1)
	hbox.add_child(res_vbox)
	_res_lbl = Label.new()
	_res_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_res_lbl.tooltip_text = "Silo Resources:\n• PWR: Generator output vs room demand (deficits cause brownouts)\n• H2O/AIR: Deep Pumps & Air Scrubbers\n• RAT: Agro-Farm & Porter deliveries\n• PARTS: Consumed by Engineering to repair wear\n• CMP: IT Compute budget for Shadow-Ops & Covert Network"
	_res_lbl.add_theme_font_size_override("font_size", 11)
	_res_lbl.add_theme_color_override("font_color", Color(0.88, 0.91, 0.93, 1.0))
	res_vbox.add_child(_res_lbl)
	_pop_lbl = Label.new()
	_pop_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_pop_lbl.tooltip_text = "Current IT Director Generation, tracked Population & Porters, active IT Shadow, Covert Informants (INF), and Emergent Flashpoints (FLASH)."
	_pop_lbl.add_theme_font_size_override("font_size", 10)
	_pop_lbl.add_theme_color_override("font_color", Color(0.62, 0.72, 0.78, 1.0))
	res_vbox.add_child(_pop_lbl)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(sp)

	var b_save := _make_btn("SAVE", Color(0.15, 0.24, 0.20, 1.0), "Save complete world snapshot (800 dwellers, Shadows, Vault dossiers, RNG seed) to slot_1.json.")
	b_save.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SAVE_SNAPSHOT, {}))
	hbox.add_child(b_save)

	var b_load := _make_btn("LOAD", Color(0.16, 0.22, 0.26, 1.0), "Restore saved world snapshot from slot_1.json cleanly.")
	b_load.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_LOAD_SNAPSHOT, {}))
	hbox.add_child(b_load)

	var b_mode := _make_btn("MODE", Color(0.22, 0.19, 0.14, 1.0), "Switch between First Watch 30-Cycle Campaign (Vault Decryption) and Endless Sandbox Mode.")
	b_mode.pressed.connect(func() -> void: _mode_overlay.visible = not _mode_overlay.visible)
	hbox.add_child(b_mode)

	var b_full := _make_btn("FULL [0]", Color(0.16, 0.21, 0.25, 1.0), "Zoom out to the full 10-level Silo cutaway overview [Hotkey: 0 or Home].")
	b_full.pressed.connect(func() -> void: full_silo_view_requested.emit())
	hbox.add_child(b_full)

	var b_ops := _make_btn("CONSOLE [Tab]", Color(0.16, 0.24, 0.22, 1.0), "Show or hide the right-side IT Operations Console [Hotkey: Tab].")
	b_ops.pressed.connect(toggle_inspector)
	hbox.add_child(b_ops)

	_fps_label = Label.new()
	_fps_label.text = "60 FPS"
	_fps_label.add_theme_font_size_override("font_size", 11)
	_fps_label.add_theme_color_override("font_color", Color(0.66, 0.74, 0.78, 1.0))
	hbox.add_child(_fps_label)

	# --- RIGHT DOCKABLE INSPECTOR & OPS CONSOLE ---
	inspector = InspectorPanel.new()
	inspector.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	inspector.offset_left = -424.0
	inspector.offset_right = -8.0
	inspector.offset_top = 66.0
	inspector.offset_bottom = -12.0
	inspector.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	inspector.focus_room_requested.connect(func(rid: String) -> void: focus_room_requested.emit(rid))
	inspector.focus_dweller_requested.connect(func(did: int) -> void: focus_dweller_requested.emit(did))
	root.add_child(inspector)

	# --- LEVEL QUICK-JUMP RAIL (sits cleanly left of the dockable Inspector) ---
	_level_panel = PanelContainer.new()
	_level_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_level_panel.offset_top = -186.0
	_level_panel.offset_bottom = 186.0
	_level_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.072, 0.088, 0.88), Color(0.22, 0.28, 0.33, 1.0)))
	root.add_child(_level_panel)
	_reposition_level_rail()

	var lvbox := VBoxContainer.new()
	lvbox.add_theme_constant_override("separation", 3)
	_level_panel.add_child(lvbox)
	for lvl in range(1, 11):
		var l_i := lvl
		var tip := "Jump camera to Level %d [Hotkey: %d]" % [lvl, lvl] if lvl <= 9 else "Jump camera to Level 10 Deep Sump & Generator floor [Hotkey: G]"
		var lb := _make_btn("L%d" % lvl, Color(0.13, 0.17, 0.21, 1.0), tip)
		lb.custom_minimum_size = Vector2(36.0, 31.0)
		lb.pressed.connect(func() -> void: level_jump_requested.emit(l_i))
		lvbox.add_child(lb)

	# --- BOTTOM-LEFT CLICKABLE LIVE ALERT FEED ---
	var alert_holder := VBoxContainer.new()
	alert_holder.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	alert_holder.offset_left = 12.0
	alert_holder.offset_right = 460.0
	alert_holder.offset_top = -238.0
	alert_holder.offset_bottom = -12.0
	alert_holder.alignment = BoxContainer.ALIGNMENT_END
	alert_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alert_holder.add_theme_constant_override("separation", 5)
	root.add_child(alert_holder)

	_alert_box = alert_holder

	# --- CRISIS / VICTORY 5-ENDING POST-MORTEM MODAL OVERLAY ---
	_outcome_overlay = PanelContainer.new()
	_outcome_overlay.visible = false
	_outcome_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_outcome_overlay.offset_left = -300.0
	_outcome_overlay.offset_right = 300.0
	_outcome_overlay.offset_top = -180.0
	_outcome_overlay.offset_bottom = 180.0
	_outcome_overlay.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.075, 0.09, 0.98), Color(0.90, 0.25, 0.24, 1.0)))
	root.add_child(_outcome_overlay)

	var om := MarginContainer.new()
	om.add_theme_constant_override("margin_left", 22)
	om.add_theme_constant_override("margin_right", 22)
	om.add_theme_constant_override("margin_top", 18)
	om.add_theme_constant_override("margin_bottom", 18)
	_outcome_overlay.add_child(om)

	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 10)
	ov.alignment = BoxContainer.ALIGNMENT_CENTER
	om.add_child(ov)

	_outcome_title = Label.new()
	_outcome_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outcome_title.add_theme_font_size_override("font_size", 20)
	_outcome_title.add_theme_color_override("font_color", Color(0.95, 0.32, 0.28, 1.0))
	ov.add_child(_outcome_title)

	_outcome_desc = Label.new()
	_outcome_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outcome_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outcome_desc.add_theme_font_size_override("font_size", 12)
	ov.add_child(_outcome_desc)

	_continue_endless_btn = _make_btn(
		"CONTINUE INTO MULTI-GENERATIONAL ENDLESS MODE",
		Color(0.14, 0.36, 0.24, 1.0),
		"Carry your Silo, Legacy Vault, and groomed Shadow seamlessly into Multi-Generational Endless survival!"
	)
	_continue_endless_btn.visible = false
	_continue_endless_btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_CONTINUE_ENDLESS, {}))
	ov.add_child(_continue_endless_btn)

	_emergency_handover_btn = _make_btn(
		"EMERGENCY VAULT HANDOVER — PLAY AS SHADOW",
		Color(0.14, 0.34, 0.24, 1.0),
		"Step down and continue the watch as your Vault-cleared IT Shadow (resets IT Suspicion by 42%+)."
	)
	_emergency_handover_btn.visible = false
	_emergency_handover_btn.pressed.connect(func() -> void:
		command_requested.emit(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "purge_escape"})
	)
	ov.add_child(_emergency_handover_btn)

	var restart_btn := _make_btn("RESTART WATCH", Color(0.28, 0.16, 0.16, 1.0), "Reset the Silo simulation to Year 142 Cycle 01.")
	restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	ov.add_child(restart_btn)

	# --- CAMPAIGN / ENDLESS MODE MENU OVERLAY ---
	_mode_overlay = PanelContainer.new()
	_mode_overlay.visible = false
	_mode_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_mode_overlay.offset_left = -250.0
	_mode_overlay.offset_right = 250.0
	_mode_overlay.offset_top = -145.0
	_mode_overlay.offset_bottom = 145.0
	_mode_overlay.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.078, 0.095, 0.98), Color(0.32, 0.84, 0.64, 1.0)))
	root.add_child(_mode_overlay)

	var mm := MarginContainer.new()
	mm.add_theme_constant_override("margin_left", 18)
	mm.add_theme_constant_override("margin_right", 18)
	mm.add_theme_constant_override("margin_top", 16)
	mm.add_theme_constant_override("margin_bottom", 16)
	_mode_overlay.add_child(mm)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 8)
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	mm.add_child(mv)

	var m_title := Label.new()
	m_title.text = "SILO-09 // WATCH MODE & SNAPSHOTS"
	m_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_title.add_theme_font_size_override("font_size", 15)
	m_title.add_theme_color_override("font_color", Color(0.92, 0.70, 0.34, 1.0))
	mv.add_child(m_title)

	var b_camp := _make_btn("NEW: FIRST WATCH CAMPAIGN (30 CYCLES · VAULT TREE)", Color(0.14, 0.28, 0.24, 1.0), "3-Act 30-Cycle campaign with progressive Legacy Vault protocol decryption and 5 distinct endings.")
	b_camp.pressed.connect(func() -> void:
		_mode_overlay.visible = false
		mode_requested.emit(CampaignDirector.MODE_CAMPAIGN, false)
	)
	mv.add_child(b_camp)

	var b_end := _make_btn("NEW: ENDLESS GENERATIONS (ALL PROTOCOLS UNLOCKED)", Color(0.14, 0.22, 0.30, 1.0), "Open multi-generational Endless survival with all Shadowcraft & Vault protocols unlocked from Cycle 1.")
	b_end.pressed.connect(func() -> void:
		_mode_overlay.visible = false
		mode_requested.emit(CampaignDirector.MODE_ENDLESS, true)
	)
	mv.add_child(b_end)

	var b_mload := _make_btn("LOAD SAVED SNAPSHOT (slot_1.json)", Color(0.18, 0.24, 0.20, 1.0), "Restore your last saved Silo watch snapshot.")
	b_mload.pressed.connect(func() -> void:
		_mode_overlay.visible = false
		command_requested.emit(WorldState.CMD_LOAD_SNAPSHOT, {})
	)
	mv.add_child(b_mload)

	var b_mclose := _make_btn("RESUME CURRENT WATCH", Color(0.22, 0.24, 0.28, 1.0), "Close this menu and keep playing.")
	b_mclose.pressed.connect(func() -> void: _mode_overlay.visible = false)
	mv.add_child(b_mclose)

	# --- LEGACY VAULT SUCCESSION HANDOVER MODAL ---
	_handover_overlay = PanelContainer.new()
	_handover_overlay.visible = false
	_handover_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_handover_overlay.offset_left = -280.0
	_handover_overlay.offset_right = 280.0
	_handover_overlay.offset_top = -150.0
	_handover_overlay.offset_bottom = 150.0
	_handover_overlay.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.095, 0.09, 0.98), Color(0.28, 0.88, 0.58, 1.0)))
	root.add_child(_handover_overlay)

	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 20)
	hm.add_theme_constant_override("margin_right", 20)
	hm.add_theme_constant_override("margin_top", 16)
	hm.add_theme_constant_override("margin_bottom", 16)
	_handover_overlay.add_child(hm)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 10)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hm.add_child(hv)

	_handover_title = Label.new()
	_handover_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_handover_title.add_theme_font_size_override("font_size", 18)
	_handover_title.add_theme_color_override("font_color", Color(0.32, 0.94, 0.64, 1.0))
	hv.add_child(_handover_title)

	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hh.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_child(hh)

	_handover_portrait = TextureRect.new()
	_handover_portrait.custom_minimum_size = Vector2(96.0, 96.0)
	_handover_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_handover_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hh.add_child(_handover_portrait)

	_handover_desc = Label.new()
	_handover_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_handover_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_handover_desc.add_theme_font_size_override("font_size", 12)
	_handover_desc.add_theme_color_override("font_color", Color(0.88, 0.94, 0.92, 1.0))
	hh.add_child(_handover_desc)

	var ack_btn := _make_btn("ASSUME IT CORE COMMAND", Color(0.16, 0.36, 0.24, 1.0))
	ack_btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_ACK_HANDOVER, {}))
	hv.add_child(ack_btn)


func toggle_inspector() -> void:
	inspector.visible = not inspector.visible
	_reposition_level_rail()


func open_tab(tab_idx: int) -> void:
	inspector.visible = true
	inspector.set_tab(tab_idx)
	_reposition_level_rail()


func update_hud(ws: WorldState, selected_room_id: String, selected_dweller_id: int, fps: int) -> void:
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
	_hab_lbl.add_theme_color_override("font_color", _metric_color(h.habitat_integrity, true))

	_unrest_lbl.text = "UNREST %d%%" % int(round(h.civil_unrest))
	_unrest_lbl.add_theme_color_override("font_color", _metric_color(h.civil_unrest, false))

	_susp_lbl.text = "IT SUSP %d%%" % int(round(h.it_suspicion))
	_susp_lbl.add_theme_color_override("font_color", _metric_color(h.it_suspicion, false))

	_res_lbl.text = "PWR %d/%d MW  ·  H2O/AIR %d%%  ·  RAT %d%%  ·  PARTS %.1f  ·  CMP %d" % [
		int(round(h.power_output_mw)),
		int(round(h.power_demand_mw)),
		int(round(h.water_air_pct)),
		int(round(h.rations_pct)),
		h.spare_parts,
		int(round(h.it_compute)),
	]
	var gen_num := int(ws.heads.player_director.get("generation", 1))
	var sh_name := str(ws.network.it_shadow.get("name", "NONE"))
	var raid_str := " · ⚠ RAID %d%%!" % int(round(ws.vault.audit_progress)) if ws.vault.audit_active else ""
	_pop_lbl.text = "GEN %d · POP %d · SHADOW: %s · INF %d · FLASH %d · VAULT %d%s" % [
		gen_num,
		ws.dwellers.count,
		sh_name.to_upper(),
		ws.network.informants.size(),
		ws.network.agitators.size(),
		ws.vault.get_active_dossier_count() + ws.vault.relics.size(),
		raid_str,
	]

	if inspector.visible:
		inspector.refresh(ws, selected_room_id, selected_dweller_id)

	_refresh_alerts(ws)

	# Legacy Vault Succession Handover modal
	var ho := ws.network.pending_handover
	if not ho.is_empty():
		_handover_overlay.visible = true
		_handover_title.text = "LEGACY VAULT HANDOVER — GENERATION %d" % int(ho["incoming_gen"])
		_handover_desc.text = "%s passed the air-gapped Vault key to %s (Age %d).\nInherited Tech %d · Discretion %d.\nFresh leadership reset IT Suspicion by -%d%%.\nSelect your next IT Shadow inside the SHADOW [U] tab." % [
			str(ho["outgoing_name"]), str(ho["incoming_name"]), int(ho["incoming_age"]),
			int(ho["tech_skill"]), int(ho["discretion"]), int(ho["suspicion_dropped"]),
		]
		var hp := str(ho.get("incoming_portrait", ""))
		if ResourceLoader.exists(hp):
			_handover_portrait.texture = load(hp)
	else:
		_handover_overlay.visible = false

	# 5-Ending Post-Mortem & Crisis Outcome Modal
	if h.outcome != HabitatSim.OUTCOME_ACTIVE:
		_outcome_overlay.visible = true
		var is_win := (h.outcome == HabitatSim.OUTCOME_VICTORY)
		_continue_endless_btn.visible = is_win
		var can_emg := (
			h.outcome == HabitatSim.OUTCOME_PURGED
			and ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_CONTRABAND)
			and ws.network.can_emergency_purge_succession()
		)
		_emergency_handover_btn.visible = can_emg
		var border_col := Color(0.28, 0.88, 0.58, 1.0) if is_win else Color(0.90, 0.25, 0.24, 1.0)
		_outcome_overlay.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.085, 0.08, 0.98) if is_win else Color(0.09, 0.045, 0.05, 0.98), border_col))
		_outcome_title.add_theme_color_override("font_color", border_col.lightened(0.15))

		var es := ws.campaign.ending_stats
		if not es.is_empty():
			_outcome_title.text = "%s — %s" % [str(es.get("title", "")), str(es.get("subtitle", "")).to_upper()]
			_outcome_desc.text = (
				"%s\n\n"
				+ "DIRECTOR: %s (GEN %d)  ·  CYCLES: %d  ·  POP: %d\n"
				+ "HABITAT: %d%%  ·  UNREST: %d%%  ·  IT SUSPICION: %d%%\n"
				+ "SMOKE & MIRRORS PLAYS: %d  ·  BURIED SECRETS: %d  ·  OVERRIDES: %d  ·  PROTOCOLS: %d"
			) % [
				str(es.get("summary", "")),
				str(es.get("director_name", "")),
				int(es.get("generation", 1)),
				int(es.get("cycles_survived", 0)),
				int(es.get("population", 800)),
				int(es.get("habitat", 0)),
				int(es.get("unrest", 0)),
				int(es.get("suspicion", 0)),
				int(es.get("plays_completed", 0)),
				int(es.get("buried_secrets", 0)),
				int(es.get("hard_overrides", 0)),
				int(es.get("protocols_decrypted", 0)),
			]
		else:
			_outcome_title.text = "WATCH CONCLUDED"
			_outcome_desc.text = "Outcome: %s" % h.outcome
	else:
		_outcome_overlay.visible = false
		_continue_endless_btn.visible = false
		_emergency_handover_btn.visible = false


func _refresh_alerts(ws: WorldState) -> void:
	var alerts := ws.shadow_ops.alerts
	var sig := "%d_%s" % [alerts.size(), str(alerts[0].get("title", "")) if not alerts.is_empty() else ""]
	if sig == _alert_hash:
		return
	_alert_hash = sig

	for c in _alert_box.get_children():
		c.queue_free()

	var show_n := mini(alerts.size(), MAX_VISIBLE_ALERTS)
	for i in range(show_n - 1, -1, -1):
		var a: Dictionary = alerts[i]
		var sev := str(a.get("severity", "info"))
		var accent := Color(0.28, 0.84, 0.56, 1.0)
		if sev == "critical":
			accent = Color(0.92, 0.26, 0.24, 1.0)
		elif sev == "warn":
			accent = Color(0.92, 0.64, 0.28, 1.0)
		elif sev == "ops":
			accent = Color(0.32, 0.82, 0.88, 1.0)

		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%s\n%s" % [str(a.get("title", "")), str(a.get("detail", ""))]
		btn.add_theme_font_size_override("font_size", 11)
		btn.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96, 1.0))
		var sb := _panel_style(Color(0.055, 0.072, 0.088, 0.90), accent)
		sb.border_width_left = 4
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 5
		sb.content_margin_bottom = 5
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", _panel_style(Color(0.10, 0.13, 0.16, 0.96), accent.lightened(0.2)))
		var target_rid := str(a.get("room_id", ""))
		if not target_rid.is_empty():
			btn.tooltip_text = "Click to fly camera directly to this room."
			btn.pressed.connect(func() -> void: focus_room_requested.emit(target_rid))
		_alert_box.add_child(btn)


func _reposition_level_rail() -> void:
	if inspector.visible:
		_level_panel.offset_left = -478.0
		_level_panel.offset_right = -432.0
	else:
		_level_panel.offset_left = -54.0
		_level_panel.offset_right = -8.0


func _metric_color(val: float, higher_is_good: bool) -> Color:
	var good := val if higher_is_good else (100.0 - val)
	if good >= 65.0:
		return Color(0.30, 0.86, 0.56, 1.0)
	if good >= 35.0:
		return Color(0.92, 0.68, 0.30, 1.0)
	return Color(0.94, 0.30, 0.28, 1.0)


func _make_chip_label(txt: String, col: Color, tip: String = "") -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	if not tip.is_empty():
		l.tooltip_text = tip
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", col)
	return l


func _make_btn(text_label: String, bg_col: Color, tip: String = "") -> Button:
	var btn := Button.new()
	btn.text = text_label
	btn.focus_mode = Control.FOCUS_NONE
	if not tip.is_empty():
		btn.tooltip_text = tip
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", Color(0.92, 0.95, 0.96, 1.0))
	var sb := _panel_style(bg_col, bg_col.lightened(0.26))
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", _panel_style(bg_col.lightened(0.14), Color(0.91, 0.64, 0.29, 0.9)))
	btn.add_theme_stylebox_override("pressed", _panel_style(bg_col.darkened(0.15), Color(0.27, 0.84, 0.54, 1.0)))
	return btn


func _build_hud_theme() -> Theme:
	var th := Theme.new()
	var tip_sb := _panel_style(Color(0.055, 0.080, 0.098, 0.97), Color(0.91, 0.64, 0.29, 0.92))
	tip_sb.content_margin_left = 10
	tip_sb.content_margin_right = 10
	tip_sb.content_margin_top = 7
	tip_sb.content_margin_bottom = 7
	th.set_stylebox("panel", "TooltipPanel", tip_sb)
	th.set_color("font_color", "TooltipLabel", Color(0.93, 0.95, 0.96, 1.0))
	th.set_font_size("font_size", "TooltipLabel", 11)
	return th


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	return sb
