class_name ObserverLabPanel
extends PanelContainer
## Right-hand Survival Report Card, Architectural Diagnostics, Multi-Seed Comparison &
## Committed Role Entry panel for the Observer Survival Laboratory (ADR-038, ADR-044).
## Strictly Observer authority: ZERO fault-injection or cheat buttons!

signal focus_target_requested(room_id: String, eq_id: String)
signal compare_seeds_requested()
signal enter_role_requested(role_id: String)
signal back_to_architect_requested()

var _scroll: ScrollContainer
var _root_vb: VBoxContainer
var _banner_lbl: Label
var _grade_lbl: Label
var _metrics_rt: RichTextLabel
var _collapse_card: PanelContainer
var _collapse_rt: RichTextLabel
var _hints_box: VBoxContainer
var _compare_btn: Button
var _compare_rt: RichTextLabel
var _causal_rt: RichTextLabel
var _enter_eng_btn: Button
var _enter_it_btn: Button
var _last_sig: String = ""
var _built: bool = false


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	clip_contents = true
	custom_minimum_size = Vector2(416.0, 0.0)
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_INTEL, 2, 0))

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 14)
	_scroll.add_child(margin)

	_root_vb = VBoxContainer.new()
	_root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vb.add_theme_constant_override("separation", 8)
	margin.add_child(_root_vb)

	# Distinct Observer Ground-Truth Telemetry Banner
	var ban_card := SiloUITheme.make_card(SiloUITheme.COL_INTEL, Color(0.05, 0.12, 0.16, 0.96))
	ban_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vb.add_child(ban_card)
	_banner_lbl = Label.new()
	_banner_lbl.text = "OBSERVER SURVIVAL LAB · FULL TELEMETRY"
	_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_banner_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_banner_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_CARD)
	_banner_lbl.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	ban_card.add_child(_banner_lbl)

	# 1. Live Survival Report Card
	var r_card := SiloUITheme.make_card(SiloUITheme.COL_OK)
	r_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vb.add_child(r_card)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 6)
	r_card.add_child(rv)

	var r_hdr := HBoxContainer.new()
	r_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_hdr.add_theme_constant_override("separation", 8)
	rv.add_child(r_hdr)
	var r_title := Label.new()
	r_title.text = "SURVIVAL REPORT CARD"
	r_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_title.clip_text = true
	r_title.add_theme_font_override("font", SiloUITheme.sans_bold())
	r_title.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	r_title.add_theme_color_override("font_color", SiloUITheme.COL_OK)
	r_hdr.add_child(r_title)

	_grade_lbl = Label.new()
	_grade_lbl.text = "GRADE: S"
	_grade_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_grade_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	_grade_lbl.add_theme_color_override("font_color", SiloUITheme.COL_OK)
	r_hdr.add_child(_grade_lbl)

	_metrics_rt = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	rv.add_child(_metrics_rt)

	# Collapse Cause Card (hidden unless collapsed)
	_collapse_card = SiloUITheme.make_card(SiloUITheme.COL_CRIT, Color(0.18, 0.05, 0.05, 0.96))
	_collapse_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_collapse_card.visible = false
	_root_vb.add_child(_collapse_card)
	_collapse_rt = SiloUITheme.make_rich(SiloUITheme.FS_META)
	_collapse_card.add_child(_collapse_rt)

	# 2. Architectural Bottleneck Diagnostics
	_add_sec_hdr("ARCHITECTURAL BOTTLENECK DIAGNOSTICS", SiloUITheme.COL_AMBER_HDR)
	_hints_box = VBoxContainer.new()
	_hints_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hints_box.add_theme_constant_override("separation", 6)
	_root_vb.add_child(_hints_box)

	# 3. Multi-Seed Stress Comparison
	_add_sec_hdr("MULTI-SEED STRESS COMPARISON", SiloUITheme.COL_INTEL)
	_compare_btn = SiloUITheme.make_btn("COMPARE 3 SEEDS (3 CYCLES)", SiloUITheme.COL_INTEL, SiloUITheme.btn_h(36.0), SiloUITheme.FS_META, "Run three deterministic seeds headlessly on this exact blueprint to verify reliability across different fault timings.")
	_compare_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_btn.clip_text = true
	_compare_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_compare_btn.pressed.connect(func() -> void: compare_seeds_requested.emit())
	_root_vb.add_child(_compare_btn)

	_compare_rt = SiloUITheme.make_rich(SiloUITheme.FS_META)
	_compare_rt.text = "[color=#8899A6]Click above to compare Seed, Seed+1, and Seed+2 across 3 full Watch Cycles.[/color]"
	_root_vb.add_child(_compare_rt)

	# 4. Recent Causal Event Chain
	_add_sec_hdr("CAUSAL DIAGNOSTIC TIMELINE", SiloUITheme.COL_PROSE)
	var c_card := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL)
	c_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vb.add_child(c_card)
	_causal_rt = SiloUITheme.make_rich(SiloUITheme.FS_META)
	c_card.add_child(_causal_rt)

	# 5. Committed Role Entry (Auto-Forked Checkpoint!) & Iterate in Architect
	_add_sec_hdr("STEP INTO THIS LIVING SILO", SiloUITheme.COL_OK)
	var note := Label.new()
	note.text = "Entering a department auto-saves an Observer checkpoint and enforces strict role blind spots with zero ground-truth leaks."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	note.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	_root_vb.add_child(note)

	var ent_row := HBoxContainer.new()
	ent_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ent_row.add_theme_constant_override("separation", 6)
	_root_vb.add_child(ent_row)

	_enter_eng_btn = SiloUITheme.make_btn("ENTER AS ENGINEER", SiloUITheme.COL_AMBER_HDR, SiloUITheme.btn_h(44.0), SiloUITheme.FS_META, "Auto-save checkpoint and assume control as Chief Engineer at this exact cycle.")
	_enter_eng_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enter_eng_btn.clip_text = true
	_enter_eng_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_enter_eng_btn.pressed.connect(func() -> void: enter_role_requested.emit(KnowledgeStore.ROLE_ENG))
	ent_row.add_child(_enter_eng_btn)

	_enter_it_btn = SiloUITheme.make_btn("ENTER AS HEAD OF IT", SiloUITheme.COL_INTEL, SiloUITheme.btn_h(44.0), SiloUITheme.FS_META, "Auto-save checkpoint and assume control as Head of IT at this exact cycle.")
	_enter_it_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enter_it_btn.clip_text = true
	_enter_it_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_enter_it_btn.pressed.connect(func() -> void: enter_role_requested.emit(KnowledgeStore.ROLE_IT))
	ent_row.add_child(_enter_it_btn)

	var b_enter_qm := SiloUITheme.make_btn("ENTER AS QUARTERMASTER (SUPPLY & CRAFTING)", QuartermasterPanelBuilder.COL_QM_GOLD, SiloUITheme.btn_h(42.0), SiloUITheme.FS_META, "Auto-save checkpoint and step in as Quartermaster managing Porter squads, quotas & Workshop crafting.")
	b_enter_qm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_enter_qm.clip_text = true
	b_enter_qm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b_enter_qm.pressed.connect(func() -> void: enter_role_requested.emit(KnowledgeStore.ROLE_QM))
	_root_vb.add_child(b_enter_qm)

	var b_back := SiloUITheme.make_btn("◀ BACK TO ARCHITECT (FIX & RE-RUN)", SiloUITheme.COL_BORDER_STEEL, SiloUITheme.btn_h(40.0), SiloUITheme.FS_META)
	b_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_back.clip_text = true
	b_back.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b_back.pressed.connect(func() -> void: back_to_architect_requested.emit())
	_root_vb.add_child(b_back)


func set_seed_comparison_results(results: Array[Dictionary]) -> void:
	if _compare_rt == null:
		return
	var lines: Array[String] = []
	for r in results:
		var gr := str(r.get("grade", "?"))
		var col_hex := SiloUITheme.HEX_OK if gr in ["S", "A"] else (SiloUITheme.HEX_WARN if gr in ["B", "C"] else SiloUITheme.HEX_CRIT)
		var st_txt := "COLLAPSED" if bool(r.get("collapsed", false)) else "SURVIVED"
		lines.append("[color=%s][b]Seed #%d · Grade %s (%s)[/b][/color]\n  Uptime %.0f%% · Min Air %.0f%% · Trips %d · Repairs %d" % [
			col_hex, int(r.get("seed", 0)), gr, st_txt,
			float(r.get("uptime_pct", 100.0)), float(r.get("lowest_air_pct", 100.0)),
			int(r.get("breaker_trips", 0)), int(r.get("completed_repairs", 0))
		])
	_compare_rt.text = "\n".join(lines)


func clear_comparison() -> void:
	_last_sig = ""
	if _compare_rt != null:
		_compare_rt.text = "[color=#8899A6]Click above to compare Seed, Seed+1, and Seed+2 across 3 full Watch Cycles.[/color]"


func refresh(ws: WorldState) -> void:
	if ws == null or not ws.blueprint_mode:
		return
	var summ := ws.survival_report.get_summary(ws)
	var sig := "%d|%s|%.1f|%.1f|%d|%d|%d|%s" % [
		ws.clock.total_cycles, str(summ["grade"]), float(summ["uptime_pct"]),
		float(summ["lowest_air_pct"]), int(summ["breaker_trips"]),
		int(summ["completed_repairs"]), ws.causal_log.events.size(), str(summ["collapsed"])
	]
	if sig == _last_sig:
		return
	_last_sig = sig

	var gr := str(summ["grade"])
	var gcol := SiloUITheme.COL_OK if gr in ["S", "A"] else (SiloUITheme.COL_WARN if gr in ["B", "C"] else SiloUITheme.COL_CRIT)
	_grade_lbl.text = "GRADE: %s" % gr
	_grade_lbl.add_theme_color_override("font_color", gcol)

	var air_hex := SiloUITheme.HEX_OK if float(summ["lowest_air_pct"]) >= 75.0 else (SiloUITheme.HEX_WARN if float(summ["lowest_air_pct"]) >= 45.0 else SiloUITheme.HEX_CRIT)
	var up_hex := SiloUITheme.HEX_OK if float(summ["uptime_pct"]) >= 95.0 else (SiloUITheme.HEX_WARN if float(summ["uptime_pct"]) >= 75.0 else SiloUITheme.HEX_CRIT)
	var env_line := SiloUITheme.bb_kv("Water & Thermal", "Min H2O %.0f%% · Peak %.1f°C" % [float(summ.get("lowest_water_pct", 100.0)), float(summ.get("peak_temp_c", 21.0))], SiloUITheme.HEX_OK if float(summ.get("peak_temp_c", 21.0)) < RoomAtmosphereSim.HEAT_WARN_C else SiloUITheme.HEX_WARN)
	_metrics_rt.text = "%s\n%s\n%s\n%s\n%s\n%s\n%s" % [
		SiloUITheme.bb_kv("Elapsed Survival", "Year %d · Cycle %02d (%.1f yrs)" % [ws.clock.year, ws.clock.cycle_in_year, float(summ["years_survived"])], SiloUITheme.HEX_INTEL),
		SiloUITheme.bb_kv("Grid Power Uptime", "%.1f%% (Peak %.0f%% · %.1f MW)" % [float(summ["uptime_pct"]), float(summ["peak_load_pct"]), float(summ["peak_load_mw"])], up_hex),
		SiloUITheme.bb_kv("Lowest Room Air", "%.0f%% (%s)" % [float(summ["lowest_air_pct"]), str(summ["worst_air_room_name"]) if not str(summ["worst_air_room_name"]).is_empty() else "All Bays"], air_hex),
		env_line,
		SiloUITheme.bb_kv("Breaker Trips", "%d trip(s)" % int(summ["breaker_trips"]), SiloUITheme.HEX_OK if int(summ["breaker_trips"]) == 0 else SiloUITheme.HEX_CRIT),
		SiloUITheme.bb_kv("Autonomous Upkeep", "%d hauls · %d repairs · %d crafted" % [int(summ["completed_hauls"]), int(summ["completed_repairs"]), ws.quartermaster.completed_crafts], SiloUITheme.HEX_OK),
		SiloUITheme.bb_kv("Active Population", "%d dwellers · Seed #%d" % [ws.dwellers.count, ws.scenario_seed], SiloUITheme.HEX_PROSE),
	]

	_collapse_card.visible = bool(summ["collapsed"])
	if _collapse_card.visible:
		var chain_txt := "\n".join(PackedStringArray(summ.get("collapse_chain", [])))
		_collapse_rt.text = "[color=#FF5C5C][b]SILO COLLAPSED[/b][/color]\n%s\n[color=#C8D2DC]%s[/color]" % [str(summ["collapse_cause"]), chain_txt]

	for c in _hints_box.get_children():
		c.queue_free()
	for h in summ.get("hints", []):
		if not (h is Dictionary):
			continue
		var sev := str(h.get("severity", "ok"))
		var hcol := SiloUITheme.COL_CRIT if sev == "crit" else (SiloUITheme.COL_WARN if sev == "warn" else SiloUITheme.COL_OK)
		var rid := str(h.get("room_id", ""))
		var eid := str(h.get("eq_id", ""))
		var hcard := SiloUITheme.make_card(hcol)
		hcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hv := VBoxContainer.new()
		hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hv.add_theme_constant_override("separation", 5)
		hcard.add_child(hv)
		var hl := Label.new()
		hl.text = str(h.get("text", ""))
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		hl.add_theme_color_override("font_color", hcol if sev == "crit" else SiloUITheme.COL_PROSE)
		hv.add_child(hl)
		if not rid.is_empty() or not eid.is_empty():
			var fbtn := SiloUITheme.make_btn("FOCUS BAY", hcol, SiloUITheme.btn_h(32.0), SiloUITheme.FS_META, "Zoom camera straight to this bottleneck bay.")
			fbtn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			fbtn.pressed.connect(func() -> void: focus_target_requested.emit(rid, eid))
			hv.add_child(fbtn)
		_hints_box.add_child(hcard)

	var ev_lines: Array[String] = []
	var recent := ws.causal_log.get_recent(5)
	for ev in recent:
		var sev := str(ev.get("severity", "info"))
		var hex := SiloUITheme.HEX_CRIT if sev == "crit" else (SiloUITheme.HEX_WARN if sev == "warn" else SiloUITheme.HEX_INTEL)
		ev_lines.append("[color=%s][b]%s[/b][/color] %s" % [hex, str(ev.get("id", "")), str(ev.get("title", ""))])
	_causal_rt.text = "\n".join(ev_lines) if not ev_lines.is_empty() else "[color=#8899A6]All systems nominal — autonomous departments patrolling.[/color]"


func _add_sec_hdr(text: String, col: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", SiloUITheme.sans_bold())
	l.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	l.add_theme_color_override("font_color", col)
	_root_vb.add_child(l)
