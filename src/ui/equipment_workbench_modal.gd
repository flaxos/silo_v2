class_name EquipmentWorkbenchModal
extends PanelContainer
## Chief Engineer's tactile Equipment Cutaway Workbench (ADR-033, ADR-029).
## Automatically engages 0.25x Tactical Slow-Mo while open, presents physical symptom gauges
## (without spoiling the broken part), Safe Lockout vs. Risky Hot-Swap (25% arc risk), and
## >= 48px Touch-ergonomic component swap bays.

signal command_requested(cmd_type: String, payload: Dictionary)
signal closed()

var active_eq_id: String = ""
var _ws: WorldState
var _title_lbl: Label
var _slowmo_pill: Label
var _sprite_preview: TextureRect
var _comp_strip: HBoxContainer
var _state_badge: Label
var _gauges_rt: RichTextLabel
var _clues_rt: RichTextLabel
var _feedback_panel: PanelContainer
var _feedback_lbl: Label
var _lockout_btn: Button
var _breaker_btn: Button
var _pause_btn: Button
var _close_btn: Button
var _scroll: ScrollContainer
var _left_v: VBoxContainer
var _right_v: VBoxContainer
var _comp_box: VBoxContainer
var _swap_prog_panel: PanelContainer
var _swap_prog_lbl: Label
var _swap_prog_bar: ProgressBar
var _last_cards_sig: String = ""
var _built: bool = false


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	visible = false
	set_anchors_preset(Control.PRESET_CENTER_LEFT)
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_left = 48.0
	offset_right = 940.0
	offset_top = -318.0
	offset_bottom = 318.0
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_AMBER_HDR, 2, 4, 16, 14, 6))

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	add_child(root_v)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	root_v.add_child(hdr)

	var icon_r := TextureRect.new()
	icon_r.texture = SiloUITheme.icon("parts")
	icon_r.custom_minimum_size = Vector2(22.0, 22.0)
	icon_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_r.modulate = SiloUITheme.COL_AMBER_HDR
	hdr.add_child(icon_r)

	_title_lbl = Label.new()
	_title_lbl.text = "EQUIPMENT CUTAWAY WORKBENCH"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.clip_text = true
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_TITLE)
	_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	hdr.add_child(_title_lbl)

	_slowmo_pill = Label.new()
	_slowmo_pill.text = "TACTICAL FOCUS: 0.25x"
	_slowmo_pill.add_theme_font_override("font", SiloUITheme.mono_bold())
	_slowmo_pill.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_slowmo_pill.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	hdr.add_child(_slowmo_pill)

	_pause_btn = SiloUITheme.make_btn("PAUSE", SiloUITheme.COL_BORDER_STEEL, 34.0, SiloUITheme.FS_META, "Pause or resume the simulation while diagnosing.")
	_pause_btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_PAUSE, {}))
	hdr.add_child(_pause_btn)

	_close_btn = SiloUITheme.make_btn(SiloUITheme.label_for_input("CLOSE [ESC]", "CLOSE"), SiloUITheme.COL_CRIT_BORDER, 34.0, SiloUITheme.FS_META, "Close workbench and restore normal simulation speed.")
	_close_btn.pressed.connect(close_workbench)
	hdr.add_child(_close_btn)

	# Feedback Banner (Wrong component / Arc fault / Clean repair)
	_feedback_panel = PanelContainer.new()
	_feedback_panel.visible = false
	_feedback_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_CARD, SiloUITheme.COL_OK, 2, 3, 10, 6))
	root_v.add_child(_feedback_panel)
	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_feedback_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	_feedback_panel.add_child(_feedback_lbl)

	# Live Timed Swap Countdown Bar (pinned above ScrollContainer for 0-scroll visibility!)
	_swap_prog_panel = SiloUITheme.make_card(SiloUITheme.COL_INTEL, SiloUITheme.COL_BG_INSET)
	_swap_prog_panel.visible = false
	root_v.add_child(_swap_prog_panel)
	var spv := VBoxContainer.new()
	spv.add_theme_constant_override("separation", 4)
	_swap_prog_panel.add_child(spv)
	_swap_prog_lbl = Label.new()
	_swap_prog_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_swap_prog_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_swap_prog_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_swap_prog_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL.lightened(0.2))
	spv.add_child(_swap_prog_lbl)
	_swap_prog_bar = ProgressBar.new()
	_swap_prog_bar.custom_minimum_size = Vector2(0.0, 14.0)
	_swap_prog_bar.min_value = 0.0
	_swap_prog_bar.max_value = 100.0
	_swap_prog_bar.show_percentage = false
	spv.add_child(_swap_prog_bar)

	# Main 2-Column Body inside ScrollContainer (safe for compact/mobile viewports!)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(820.0, 420.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(_scroll)

	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	_scroll.add_child(cols)

	# Left Column: Cutaway Machine Visual + Physical Diagnostic Gauges
	_left_v = VBoxContainer.new()
	_left_v.custom_minimum_size = Vector2(360.0, 0.0)
	_left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_v.add_theme_constant_override("separation", 8)
	cols.add_child(_left_v)

	var img_card := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_INSET)
	_left_v.add_child(img_card)
	var img_v := VBoxContainer.new()
	img_v.alignment = BoxContainer.ALIGNMENT_CENTER
	img_v.add_theme_constant_override("separation", 6)
	img_card.add_child(img_v)

	_sprite_preview = TextureRect.new()
	_sprite_preview.custom_minimum_size = Vector2(148.0, 112.0)
	_sprite_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img_v.add_child(_sprite_preview)

	_state_badge = Label.new()
	_state_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state_badge.add_theme_font_override("font", SiloUITheme.mono_bold())
	_state_badge.add_theme_font_size_override("font_size", SiloUITheme.FS_CARD)
	img_v.add_child(_state_badge)

	_comp_strip = HBoxContainer.new()
	_comp_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	_comp_strip.add_theme_constant_override("separation", 8)
	img_v.add_child(_comp_strip)

	var gauge_card := SiloUITheme.make_card(SiloUITheme.COL_INTEL)
	_left_v.add_child(gauge_card)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 6)
	gauge_card.add_child(gv)
	gv.add_child(SiloUITheme.make_section_header("◈", "PHYSICAL DIAGNOSTIC GAUGES", SiloUITheme.COL_INTEL, "monitor"))
	_gauges_rt = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	gv.add_child(_gauges_rt)

	var clue_card := SiloUITheme.make_card(SiloUITheme.COL_WARN)
	_left_v.add_child(clue_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	clue_card.add_child(cv)
	cv.add_child(SiloUITheme.make_section_header("▲", "FIELD SYMPTOM CLUES", SiloUITheme.COL_WARN))
	_clues_rt = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	cv.add_child(_clues_rt)

	# Right Column: Lockout Switch + Component Swap Bays
	_right_v = VBoxContainer.new()
	_right_v.custom_minimum_size = Vector2(420.0, 0.0)
	_right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_v.add_theme_constant_override("separation", 8)
	cols.add_child(_right_v)

	var safe_card := SiloUITheme.make_card(SiloUITheme.COL_AMBER_HDR)
	_right_v.add_child(safe_card)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	safe_card.add_child(sv)
	sv.add_child(SiloUITheme.make_section_header("⚡", "STEP 1: ISOLATION & SAFETY", SiloUITheme.COL_AMBER_HDR, "power"))

	_lockout_btn = SiloUITheme.make_btn("ENGAGE SAFE LOCKOUT (0% ARC RISK)", SiloUITheme.COL_OK, 42.0, SiloUITheme.FS_BODY, "De-energize unit before opening casing for zero arc-fault risk.")
	_lockout_btn.pressed.connect(_on_toggle_lockout)
	sv.add_child(_lockout_btn)

	_breaker_btn = SiloUITheme.make_btn("UPSTREAM BREAKER: NOMINAL", SiloUITheme.COL_BORDER_STEEL, 40.0, SiloUITheme.FS_BODY, "Upstream feeder breaker status. When tripped, repair the overload fault then re-close here.")
	_breaker_btn.visible = true
	_breaker_btn.disabled = true
	_breaker_btn.pressed.connect(_on_reset_upstream_breaker)
	sv.add_child(_breaker_btn)

	var bays_hdr := SiloUITheme.make_section_header("⚙", "STEP 2: DIAGNOSE & SWAP COMPONENT", SiloUITheme.COL_OK, "parts")
	_right_v.add_child(bays_hdr)

	_comp_box = VBoxContainer.new()
	_comp_box.add_theme_constant_override("separation", 8)
	_right_v.add_child(_comp_box)
	fit_viewport()


func fit_viewport(vp_size: Vector2 = Vector2.ZERO) -> void:
	if not _built:
		return
	var vp := vp_size
	if vp.x < 10.0 or vp.y < 10.0:
		vp = get_viewport_rect().size if is_inside_tree() else Vector2(1600.0, 900.0)
	if vp.x < 10.0 or vp.y < 10.0:
		vp = Vector2(1600.0, 900.0)
	var compact := SiloUITheme.touch_mode or vp.x < 1420.0 or vp.y < 760.0
	var modal_w := clampf(vp.x - 28.0, 560.0, 892.0)
	var modal_h := clampf(vp.y - 24.0, 420.0, 636.0)
	var left_edge := clampf((vp.x - modal_w) * 0.5, 14.0, maxf(14.0, vp.x - modal_w - 14.0)) if compact else 48.0
	set_anchors_preset(Control.PRESET_CENTER_LEFT)
	offset_left = left_edge
	offset_right = left_edge + modal_w
	offset_top = -modal_h * 0.5
	offset_bottom = modal_h * 0.5
	custom_minimum_size = Vector2(modal_w, modal_h)
	if _scroll != null:
		_scroll.custom_minimum_size = Vector2(maxf(500.0, modal_w - 42.0), maxf(240.0, modal_h - 165.0))
	if _left_v != null:
		_left_v.custom_minimum_size.x = clampf(modal_w * 0.42, 236.0, 360.0)
	if _right_v != null:
		_right_v.custom_minimum_size.x = clampf(modal_w * 0.49, 270.0, 420.0)
	if _sprite_preview != null:
		_sprite_preview.custom_minimum_size = Vector2(118.0, 88.0) if compact else Vector2(148.0, 112.0)
	if _close_btn != null:
		_close_btn.text = SiloUITheme.label_for_input("CLOSE [ESC]", "CLOSE")
		_close_btn.custom_minimum_size.y = SiloUITheme.btn_h(34.0)
	if _pause_btn != null:
		_pause_btn.custom_minimum_size.y = SiloUITheme.btn_h(34.0)
	if _lockout_btn != null:
		_lockout_btn.custom_minimum_size.y = SiloUITheme.btn_h(42.0)
	if _breaker_btn != null:
		_breaker_btn.custom_minimum_size.y = SiloUITheme.btn_h(40.0)


func open_for_equipment(ws: WorldState, eq_id: String) -> void:
	if ws == null or not ws.equipment.instances.has(eq_id):
		return
	setup()
	fit_viewport()
	_ws = ws
	active_eq_id = eq_id
	_last_cards_sig = ""
	visible = true
	command_requested.emit(WorldState.CMD_SET_TACTICAL_SLOWMO, {"enabled": true})
	refresh(ws)


func close_workbench() -> void:
	if not visible:
		return
	visible = false
	active_eq_id = ""
	_last_cards_sig = ""
	command_requested.emit(WorldState.CMD_SET_TACTICAL_SLOWMO, {"enabled": false})
	closed.emit()


func refresh(ws: WorldState) -> void:
	if not visible or ws == null or active_eq_id.is_empty() or not ws.equipment.instances.has(active_eq_id):
		return
	_ws = ws
	var inst: Dictionary = ws.equipment.instances[active_eq_id]
	var gauges := ws.equipment.get_diagnostic_gauges(active_eq_id)

	_title_lbl.text = "WORKBENCH // %s" % str(inst["name"]).to_upper()
	_slowmo_pill.text = "PAUSED" if ws.clock.paused else ("TACTICAL FOCUS: 0.25x" if ws.clock.tactical_slowmo else "SPEED: %.1fx" % ws.clock.speed_multiplier)
	_pause_btn.text = "RESUME" if ws.clock.paused else "PAUSE"

	var asset_path := "res://assets/props/%s.png" % str(inst.get("asset_id", ""))
	if ResourceLoader.exists(asset_path):
		_sprite_preview.texture = load(asset_path) as Texture2D

	var st := str(inst["operational_state"]).to_upper()
	var st_col := SiloUITheme.COL_OK
	if st == "FAULTED":
		st_col = SiloUITheme.COL_CRIT
	elif st == "DEGRADED" or st == "OFF":
		st_col = SiloUITheme.COL_WARN
	elif st == "REPAIRED":
		st_col = SiloUITheme.COL_INTEL
	_state_badge.text = "STATUS: %s%s" % [st, " · LOCKED OUT" if bool(inst["isolated"]) else ""]
	_state_badge.add_theme_color_override("font_color", st_col)

	var p_pct := float(gauges.get("input_power_pct", 0.0))
	var draw_mw := float(gauges.get("actual_draw_mw", 0.0))
	var nom_mw := float(gauges.get("nominal_draw_mw", 0.0))
	var out_eff := float(gauges.get("output_efficiency_pct", 100.0))
	var vib := str(gauges.get("vibration", "NOMINAL"))
	var tel := str(gauges.get("telemetry_status", "CONSISTENT"))

	var draw_hex := SiloUITheme.HEX_CRIT if (nom_mw > 0.1 and draw_mw > nom_mw * 1.12) else SiloUITheme.HEX_OK
	var out_hex := SiloUITheme.HEX_CRIT if out_eff < 50.0 else (SiloUITheme.HEX_WARN if out_eff < 85.0 else SiloUITheme.HEX_OK)
	var vib_hex := SiloUITheme.HEX_CRIT if vib != "NOMINAL" else SiloUITheme.HEX_OK
	var tel_hex := SiloUITheme.HEX_WARN if tel != "CONSISTENT" else SiloUITheme.HEX_OK

	_gauges_rt.text = (
		"%s\n%s\n%s\n%s\n%s" % [
			SiloUITheme.bb_kv("Input Line Power", "%.0f%%" % p_pct, SiloUITheme.HEX_OK if p_pct >= 90.0 else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_kv("Motor Load Draw", "%.1f MW (Nominal %.1f MW)" % [draw_mw, nom_mw], draw_hex),
			SiloUITheme.bb_kv("Mechanical Efficiency", "%.0f%% Rated Output" % out_eff, out_hex),
			SiloUITheme.bb_kv("Shaft Vibration", vib, vib_hex),
			SiloUITheme.bb_kv("Sensor Telemetry", tel, tel_hex),
		]
	)

	var clues: Array = gauges.get("clues", [])
	var clue_lines: Array[String] = []
	for cl in clues:
		clue_lines.append("• %s" % str(cl))
	_clues_rt.text = "\n".join(clue_lines)

	var isolated := bool(inst["isolated"])
	var live_hot := bool(gauges.get("is_energized_live", false))
	var active_sw := ws.equipment.get_active_swap(active_eq_id)
	var swap_busy := not active_sw.is_empty()
	var all_healthy := ws.equipment.get_worst_component_health(active_eq_id) >= 85.0
	_lockout_btn.disabled = swap_busy
	if swap_busy:
		var sw_rem := maxf(0.0, float(active_sw.get("duration_s", 1.0)) - float(active_sw.get("elapsed_s", 0.0)))
		var sw_dur := maxf(float(active_sw.get("duration_s", 1.0)), 0.1)
		var sw_el := clampf(float(active_sw.get("elapsed_s", 0.0)), 0.0, sw_dur)
		var sw_comp := str((inst["components"] as Dictionary).get(str(active_sw.get("comp_id", "")), {}).get("name", "Component"))
		var sw_mode_lbl := "SAFE LOCKOUT (0% ARC)" if str(active_sw.get("mode", "lockout")) == "lockout" else "HOT-SWAP LIVE (25% ARC)"
		_lockout_btn.text = "SWAP UNDERWAY (%.1fs LEFT) — LOCKOUT HELD" % sw_rem
		_lockout_btn.modulate = SiloUITheme.COL_INTEL.lightened(0.15)
		_swap_prog_panel.visible = true
		_swap_prog_lbl.text = "SWAPPING %s · %s · %.1fs / %.1fs (CLOSE WORKBENCH FOR 1x-4x LIVE)" % [sw_comp.to_upper(), sw_mode_lbl, sw_el, sw_dur]
		_swap_prog_bar.value = clampf((sw_el / sw_dur) * 100.0, 0.0, 100.0)
	else:
		_swap_prog_panel.visible = false
		if isolated and all_healthy:
			_lockout_btn.text = "REPAIR DONE — CLICK TO CLEAR LOCKOUT & RE-ENERGIZE"
			_lockout_btn.modulate = SiloUITheme.COL_AMBER_HDR.lightened(0.18)
		elif isolated:
			_lockout_btn.text = "LOCKOUT ENGAGED (SAFE 0% ARC) — CLICK TO RE-ENERGIZE"
			_lockout_btn.modulate = SiloUITheme.COL_OK.lightened(0.15)
		elif live_hot:
			_lockout_btn.text = "LIVE ENERGIZED (HOT-SWAP 40% FASTER, 25% ARC) — ENGAGE LOCKOUT"
			_lockout_btn.modulate = SiloUITheme.COL_WARN.lightened(0.12)
		else:
			_lockout_btn.text = "LINE DEAD (BREAKER OPEN/TRIPPED) — ENGAGE SAFE LOCKOUT"
			_lockout_btn.modulate = SiloUITheme.COL_INTEL.lightened(0.12)

	var up_trip := _find_tripped_upstream_breaker(ws, active_eq_id)
	_breaker_btn.visible = true
	if not up_trip.is_empty():
		var brk_lock := float(ws.equipment.get_instance(up_trip).get("auto_reset_lockout_s", 0.0))
		_breaker_btn.disabled = false
		_breaker_btn.text = "%sRESET TRIPPED %s" % ["MANUAL OVERRIDE · " if brk_lock > 0.0 else "", _plain_breaker_name(up_trip).to_upper()]
		_breaker_btn.modulate = SiloUITheme.COL_CRIT.lightened(0.18)
	else:
		_breaker_btn.disabled = true
		_breaker_btn.text = "UPSTREAM BREAKER: NOMINAL"
		_breaker_btn.modulate = Color(0.76, 0.80, 0.86, 0.82)

	# Feedback Banner (suppress redundant in-progress banner when live ProgressBar is visible!)
	var fb := ws.last_repair_feedback
	if not fb.is_empty() and str(fb.get("eq_id", "")) == active_eq_id and not (swap_busy and bool(fb.get("in_progress", false))):
		_feedback_panel.visible = true
		var fb_col := SiloUITheme.COL_OK
		if bool(fb.get("arc_fault", false)) or not bool(fb.get("ok", true)):
			fb_col = SiloUITheme.COL_CRIT
		elif bool(fb.get("wrong_component", false)):
			fb_col = SiloUITheme.COL_WARN
		elif bool(fb.get("in_progress", false)):
			fb_col = SiloUITheme.COL_INTEL
		_feedback_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_CARD, fb_col, 2, 3, 10, 6))
		_feedback_lbl.text = str(fb.get("message", ""))
		_feedback_lbl.add_theme_color_override("font_color", fb_col.lightened(0.18))
	else:
		_feedback_panel.visible = false

	var sw_comp_id := str(active_sw.get("comp_id", ""))
	var cards_sig := _compute_cards_sig(ws, inst, live_hot, swap_busy, sw_comp_id)
	if cards_sig != _last_cards_sig:
		_last_cards_sig = cards_sig
		_rebuild_component_cards(ws, inst, live_hot, swap_busy, sw_comp_id)


func _compute_cards_sig(ws: WorldState, inst: Dictionary, live_hot: bool, swap_busy: bool, sw_comp: String) -> String:
	var eq_room_id := str(inst["room_id"])
	var parts_sig := PackedStringArray([active_eq_id, str(int(live_hot)), str(int(swap_busy)), sw_comp, str(int(ws.standing_policies.is_strained()))])
	var comps: Dictionary = inst["components"]
	for cid_raw in inst["component_order"]:
		var cid := str(cid_raw)
		var part_id := str((comps[cid] as Dictionary).get("repair_item", "part_relay"))
		parts_sig.append("%d:%d:%d" % [
			ws.logistics.get_room_available(eq_room_id, part_id),
			ws.logistics.get_silo_available(part_id),
			int(_has_active_haul_for(ws, part_id, eq_room_id)),
		])
	return "|".join(parts_sig)


func _rebuild_component_cards(ws: WorldState, inst: Dictionary, live_hot: bool, swap_busy: bool = false, sw_comp: String = "") -> void:
	for c in _comp_box.get_children():
		_comp_box.remove_child(c)
		c.queue_free()
	if _comp_strip != null:
		for sc_node in _comp_strip.get_children():
			_comp_strip.remove_child(sc_node)
			sc_node.queue_free()

	var comps: Dictionary = inst["components"]
	var eq_room_id := str(inst["room_id"])
	for cid_raw in inst["component_order"]:
		var cid := str(cid_raw)
		var comp: Dictionary = comps[cid]
		var part_id := str(comp.get("repair_item", "part_relay"))
		var part_name := DwellerStore.item_display_name(part_id)
		var comp_art_path := EquipmentCatalog.get_component_art_path(str(comp.get("art_id", "")), cid)
		var comp_tex: Texture2D = load(comp_art_path) as Texture2D if (not comp_art_path.is_empty() and ResourceLoader.exists(comp_art_path)) else null
		var local_stock := ws.logistics.get_room_available(eq_room_id, part_id)
		var silo_stock := ws.logistics.get_silo_available(part_id)
		var haul_in_flight := _has_active_haul_for(ws, part_id, eq_room_id)
		var sym: Dictionary = comp.get("symptom", {})
		var sym_lbl := str(sym.get("label", "Internal assembly"))

		# Left-pane Cutaway Assembly Schematic chip (neutral steel framing — never spoils hidden fault health!)
		if _comp_strip != null and comp_tex != null:
			var bay_chip := PanelContainer.new()
			bay_chip.add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.06, 0.08, 0.10, 0.96), SiloUITheme.COL_BORDER_STEEL, 1, 3, 5, 4))
			bay_chip.tooltip_text = "%s — Internal assembly" % str(comp["name"])
			_comp_strip.add_child(bay_chip)
			var bv := VBoxContainer.new()
			bv.alignment = BoxContainer.ALIGNMENT_CENTER
			bv.add_theme_constant_override("separation", 2)
			bay_chip.add_child(bv)
			var btr := TextureRect.new()
			btr.texture = comp_tex
			btr.custom_minimum_size = Vector2(44.0, 44.0)
			btr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			btr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			bv.add_child(btr)
			var blbl := Label.new()
			var name_parts := str(comp["name"]).split(" ", false)
			blbl.text = (name_parts[name_parts.size() - 1] if not name_parts.is_empty() else str(comp["name"])).to_upper()
			blbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			blbl.add_theme_font_override("font", SiloUITheme.mono_bold())
			blbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
			blbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
			bv.add_child(blbl)

		var card := SiloUITheme.make_card(SiloUITheme.COL_OK if local_stock > 0 else SiloUITheme.COL_BORDER_STEEL, SiloUITheme.COL_BG_CARD)
		_comp_box.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		var body_h := HBoxContainer.new()
		body_h.add_theme_constant_override("separation", 10)
		cv.add_child(body_h)

		if comp_tex != null:
			var art_frame := PanelContainer.new()
			art_frame.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_INSET, SiloUITheme.COL_BORDER_STEEL, 1, 3, 4, 4))
			body_h.add_child(art_frame)
			var art_tr := TextureRect.new()
			art_tr.texture = comp_tex
			art_tr.custom_minimum_size = Vector2(58.0, 58.0)
			art_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			art_frame.add_child(art_tr)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 3)
		body_h.add_child(info_v)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 6)
		info_v.add_child(top_r)

		var p_icon := SiloUITheme.icon("item_" + part_id)
		if p_icon != null:
			var tr_p := TextureRect.new()
			tr_p.texture = p_icon
			tr_p.custom_minimum_size = Vector2(18.0, 18.0)
			tr_p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr_p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr_p.modulate = SiloUITheme.COL_OK if local_stock > 0 else SiloUITheme.COL_AMBER_HDR
			top_r.add_child(tr_p)

		var nl := Label.new()
		nl.text = str(comp["name"]).to_upper()
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.add_theme_font_override("font", SiloUITheme.sans_bold())
		nl.add_theme_font_size_override("font_size", SiloUITheme.FS_CARD)
		nl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
		top_r.add_child(nl)

		var is_this_swapping := swap_busy and cid == sw_comp
		var pl := Label.new()
		if is_this_swapping:
			pl.text = "%s: TECHNICIAN SWAPPING..." % part_name
			pl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
		elif local_stock > 0:
			pl.text = "%s: %d ON SITE" % [part_name, local_stock]
			pl.add_theme_color_override("font_color", SiloUITheme.COL_OK)
		elif haul_in_flight:
			pl.text = "%s: PORTER EN ROUTE" % part_name
			pl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
		else:
			pl.text = "%s: 0 on site (%d in Silo Reserves)" % [part_name, silo_stock]
			pl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR if silo_stock > 0 else SiloUITheme.COL_CRIT)
		pl.add_theme_font_override("font", SiloUITheme.mono_bold())
		pl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		info_v.add_child(pl)

		var sl := Label.new()
		sl.text = "Failure signature: %s" % sym_lbl
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		sl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
		info_v.add_child(sl)

		var cap_cid := cid
		var cap_part := part_id
		var fatigue := ws.standing_policies.crew_overtime_fatigue if ws.standing_policies != null else 0.0
		var lock_dur_s := ws.equipment.compute_swap_duration_s(active_eq_id, cap_cid, "lockout", fatigue)
		var hot_dur_s := ws.equipment.compute_swap_duration_s(active_eq_id, cap_cid, "hot_swap", fatigue)
		var cap_mode := "hot_swap" if live_hot else "lockout"
		if is_this_swapping:
			var b_sw := SiloUITheme.make_btn(
				"TECHNICIAN SWAPPING %s..." % str(comp["name"]).to_upper(),
				SiloUITheme.COL_INTEL, 44.0, SiloUITheme.FS_META,
				"Technician is currently swapping this assembly; see countdown bar above.",
				"item_" + part_id
			)
			b_sw.disabled = true
			cv.add_child(b_sw)
		elif local_stock > 0:
			if live_hot:
				var sw_row := HBoxContainer.new()
				sw_row.add_theme_constant_override("separation", 6)
				cv.add_child(sw_row)

				var b_lock := SiloUITheme.make_btn(
					"SAFE LOCKOUT (%.1fs · 0%% ARC)" % lock_dur_s,
					SiloUITheme.COL_OK, 44.0, SiloUITheme.FS_META,
					"Isolate bay (0%% power during %.1fs swap) for guaranteed zero arc fault." % lock_dur_s,
					"item_" + part_id
				)
				b_lock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_lock.disabled = swap_busy
				b_lock.pressed.connect(func() -> void:
					command_requested.emit(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
						"eq_id": active_eq_id,
						"comp_id": cap_cid,
						"mode": "lockout",
						"require_local_part": true,
						"timed": true,
					})
				)
				sw_row.add_child(b_lock)

				var b_hot := SiloUITheme.make_btn(
					"HOT-SWAP (%.1fs · 25%% ARC)" % hot_dur_s,
					SiloUITheme.COL_WARN, 44.0, SiloUITheme.FS_META,
					"40%% faster emergency swap keeping bay online — 25%% arc-trip risk!"
				)
				b_hot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_hot.disabled = swap_busy
				b_hot.pressed.connect(func() -> void:
					command_requested.emit(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
						"eq_id": active_eq_id,
						"comp_id": cap_cid,
						"mode": "hot_swap",
						"require_local_part": true,
						"timed": true,
					})
				)
				sw_row.add_child(b_hot)
			else:
				var btn := SiloUITheme.make_btn(
					"SAFE LOCKOUT SWAP (%.1fs · 0%% ARC)" % lock_dur_s,
					SiloUITheme.COL_OK, 44.0, SiloUITheme.FS_META,
					"Swap %s safely using on-site %s (+1 Reclaimed Scrap salvaged)." % [str(comp["name"]), part_name],
					"item_" + part_id
				)
				btn.disabled = swap_busy
				btn.pressed.connect(func() -> void:
					command_requested.emit(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
						"eq_id": active_eq_id,
						"comp_id": cap_cid,
						"mode": "lockout",
						"require_local_part": true,
						"timed": true,
					})
				)
				cv.add_child(btn)
		else:
			var btn_row := HBoxContainer.new()
			btn_row.add_theme_constant_override("separation", 6)
			cv.add_child(btn_row)
			var haul_lbl := "PORTER HAULING %s..." % part_name.to_upper() if haul_in_flight else "DISPATCH PORTER: HAUL %s" % part_name.to_upper()
			var b_haul := SiloUITheme.make_btn(haul_lbl, SiloUITheme.COL_INTEL if haul_in_flight else SiloUITheme.COL_AMBER_HDR, 42.0, SiloUITheme.FS_META, "Send a Porter to carry 1x %s down the Spine to this bay." % part_name, "item_" + part_id)
			b_haul.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_haul.disabled = haul_in_flight or silo_stock <= 0
			b_haul.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_DISPATCH_HAUL_PART, {
					"item_id": cap_part,
					"to_room_id": eq_room_id,
				})
			)
			btn_row.add_child(b_haul)

			var b_auto := SiloUITheme.make_btn("CREW REPAIR (%.1fs)" % lock_dur_s, SiloUITheme.COL_OK, 42.0, SiloUITheme.FS_META, "Queue Porter haul + Engineering Technician swap automatically.")
			b_auto.disabled = silo_stock <= 0 or swap_busy
			b_auto.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_DISPATCH_REPAIR_JOB, {
					"eq_id": active_eq_id,
					"comp_id": cap_cid,
					"mode": cap_mode,
				})
			)
			btn_row.add_child(b_auto)


static func _has_active_haul_for(ws: WorldState, item_id: String, dst_rid: String) -> bool:
	for job in ws.logistics.get_active_jobs():
		if str(job["kind"]) == LogisticsSim.JOB_HAUL_PART and str(job["item_id"]) == item_id and str(job["dst_room_id"]) == dst_rid:
			return true
	return false


func _plain_breaker_name(eq_id: String) -> String:
	if _ws != null and _ws.equipment.instances.has(eq_id):
		return str(_ws.equipment.instances[eq_id].get("name", "Upstream Breaker"))
	return "Upstream Breaker"


func _on_toggle_lockout() -> void:
	if _ws == null or active_eq_id.is_empty() or not _ws.equipment.instances.has(active_eq_id):
		return
	var cur := bool(_ws.equipment.instances[active_eq_id]["isolated"])
	command_requested.emit(WorldState.CMD_SET_EQUIP_ISOLATED, {
		"eq_id": active_eq_id,
		"isolated": not cur,
	})


func _on_reset_upstream_breaker() -> void:
	if _ws == null or active_eq_id.is_empty():
		return
	var bid := _find_tripped_upstream_breaker(_ws, active_eq_id)
	if not bid.is_empty():
		command_requested.emit(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": bid})


func _find_tripped_upstream_breaker(ws: WorldState, eq_id: String) -> String:
	for edge in ws.power_net.edges:
		if str(edge["to_eq"]) == eq_id:
			var up := str(edge["from_eq"])
			if ws.equipment.instances.has(up) and bool(ws.equipment.instances[up]["breaker_tripped"]):
				return up
	return ""
