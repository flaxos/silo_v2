class_name SystemicOutcomeModal
extends ColorRect
## Epistemic-Safe End-of-Watch / Collapse / Dismissal / Endless Transition Overlay (V3-11, BUG-02).
## Closes the systemic campaign loop across Victory, Life-Support Collapse, Purge, and Dismissal,
## wiring SurvivalReport grading, Causal Autopsy highlights, and CMD_CONTINUE_ENDLESS!

signal continue_endless_requested()
signal replay_requested()
signal switch_role_requested()
signal return_to_title_requested()

var _built: bool = false
var _frame: PanelContainer
var _scroll: ScrollContainer
var _title_lbl: Label
var _grade_lbl: Label
var _reason_lbl: Label
var _stats_rt: RichTextLabel
var _notes_rt: RichTextLabel
var _endless_btn: Button
var _replay_btn: Button
var _switch_btn: Button
var _title_btn: Button


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.015, 0.024, 0.032, 0.84)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_frame = PanelContainer.new()
	_frame.custom_minimum_size = Vector2(560.0, 0.0)
	_frame.add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_OK, 2, 6, 22, 18))
	center.add_child(_frame)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_frame.add_child(_scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	_scroll.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", 10)
	v.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.text = "WATCH CONCLUDED"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_title_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_TITLE)
	_title_lbl.add_theme_color_override("font_color", SiloUITheme.COL_OK)
	hdr.add_child(_title_lbl)

	_grade_lbl = Label.new()
	_grade_lbl.text = "GRADE S"
	_grade_lbl.add_theme_font_override("font", SiloUITheme.mono_bold())
	_grade_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	_grade_lbl.add_theme_color_override("font_color", SiloUITheme.COL_OK)
	hdr.add_child(_grade_lbl)

	_reason_lbl = Label.new()
	_reason_lbl.text = ""
	_reason_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reason_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	_reason_lbl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
	v.add_child(_reason_lbl)

	v.add_child(HSeparator.new())

	_stats_rt = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	_stats_rt.custom_minimum_size = Vector2(516.0, 0.0)
	v.add_child(_stats_rt)

	_notes_rt = SiloUITheme.make_rich(SiloUITheme.FS_META)
	_notes_rt.custom_minimum_size = Vector2(516.0, 0.0)
	v.add_child(_notes_rt)

	v.add_child(HSeparator.new())

	_endless_btn = SiloUITheme.make_btn(
		"CONTINUE INTO ENDLESS MODE",
		SiloUITheme.COL_OK, 48.0, SiloUITheme.FS_CARD,
		"Keep running this live Silo past Cycle %d into open-ended operations."
	)
	_endless_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_endless_btn.pressed.connect(func() -> void: continue_endless_requested.emit())
	v.add_child(_endless_btn)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	_replay_btn = SiloUITheme.make_btn("REPLAY SCENARIO", SiloUITheme.COL_AMBER_HDR, 44.0, SiloUITheme.FS_BODY, "Restart this scenario cleanly from Cycle 01.")
	_replay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_replay_btn.pressed.connect(func() -> void: replay_requested.emit())
	row.add_child(_replay_btn)

	_switch_btn = SiloUITheme.make_btn("SWITCH ROLE", SiloUITheme.COL_INTEL, 44.0, SiloUITheme.FS_BODY, "Open Scenarios & Roles to replay from another department's eyes.")
	_switch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_switch_btn.pressed.connect(func() -> void: switch_role_requested.emit())
	row.add_child(_switch_btn)

	_title_btn = SiloUITheme.make_btn("RETURN TO TITLE SCREEN", SiloUITheme.COL_BORDER_STEEL, 42.0, SiloUITheme.FS_META)
	_title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_btn.pressed.connect(func() -> void: return_to_title_requested.emit())
	v.add_child(_title_btn)


func fit_viewport(vp_size: Vector2 = Vector2.ZERO) -> void:
	if not _built or _frame == null:
		return
	var vp := vp_size
	if vp.x < 10.0 or vp.y < 10.0:
		vp = get_viewport_rect().size if is_inside_tree() else Vector2(1600.0, 900.0)
	if vp.x < 10.0 or vp.y < 10.0:
		vp = Vector2(1600.0, 900.0)
	var fw := clampf(vp.x - 32.0, 460.0, 560.0)
	var fh := clampf(vp.y - 32.0, 420.0, 620.0)
	_frame.custom_minimum_size = Vector2(fw, 0.0)
	if _scroll != null:
		_scroll.custom_minimum_size = Vector2(fw - 44.0, minf(480.0, fh - 40.0))
	if _stats_rt != null:
		_stats_rt.custom_minimum_size.x = fw - 48.0
	if _notes_rt != null:
		_notes_rt.custom_minimum_size.x = fw - 48.0


func open_outcome(ws: WorldState) -> void:
	if not _built:
		setup()
	fit_viewport()
	if ws == null:
		return
	var sc := ws.sys_campaign
	var is_win := sc.outcome == SystemicCampaign.OUTCOME_VICTORY
	var accent := SiloUITheme.COL_OK if is_win else SiloUITheme.COL_CRIT_BORDER
	var bg := Color(0.045, 0.085, 0.075, 0.98) if is_win else Color(0.095, 0.042, 0.048, 0.98)
	_frame.add_theme_stylebox_override("panel", SiloUITheme.panel_style(bg, accent, 2, 6, 22, 18))

	match sc.outcome:
		SystemicCampaign.OUTCOME_VICTORY:
			_title_lbl.text = "WATCH VICTORY — %d CYCLES SURVIVED" % sc.target_cycles
		SystemicCampaign.OUTCOME_COLLAPSE:
			_title_lbl.text = "SILO COLLAPSED — LIFE SUPPORT LOST"
		SystemicCampaign.OUTCOME_PURGED:
			_title_lbl.text = "IT CORE PURGED — SECURITY RAID"
		SystemicCampaign.OUTCOME_DISMISSED:
			_title_lbl.text = "RELIEVED OF DUTY — STANDING COLLAPSED"
		_:
			_title_lbl.text = "WATCH CONCLUDED"
	_title_lbl.add_theme_color_override("font_color", accent.lightened(0.16))

	var grade := ws.survival_report.compute_grade(ws)
	_grade_lbl.text = "GRADE %s" % grade
	_grade_lbl.add_theme_color_override("font_color", accent.lightened(0.18))
	_reason_lbl.text = sc.outcome_reason if not sc.outcome_reason.is_empty() else "Outcome: %s" % sc.outcome.to_upper()

	var n_ver := 0
	var n_alt := 0
	var n_sup := 0
	for rep in ws.knowledge.signed_reports:
		var ch := str(rep.get("choice", ""))
		if ch == KnowledgeStore.CHOICE_VERIFIED:
			n_ver += 1
		elif ch == KnowledgeStore.CHOICE_ALTER:
			n_alt += 1
		elif ch == KnowledgeStore.CHOICE_SUPPRESS:
			n_sup += 1

	var rtitle := ScenarioRolePicker._role_title(ws.active_role_id)
	var h2o_line := "  ·  Lowest H2O: [b]%.0f%%[/b]" % ws.survival_report.lowest_water_pct if ws.fluid_net.has_water_network else ""
	_stats_rt.text = "%s  ·  %s  ·  Cycle [b]%d[/b]\nLowest Air: [b]%.1f%%[/b]  ·  Peak Temp: [b]%.1f°C[/b]%s\nGrid Uptime: [b]%.1f%%[/b]  ·  Breaker Trips: [b]%d[/b]  ·  Hauls: [b]%d[/b]  ·  Repairs: [b]%d[/b]\nDisclosures: [b]%d[/b] Verified / [b]%d[/b] Altered / [b]%d[/b] Suppressed (%d Audits)  ·  Suspicion: [b]%d%%[/b]  ·  Eng: [b]%d%%[/b]  ·  QM: [b]%d%%[/b]" % [
		SiloUITheme.bb_kv("Silo", ws.silo_name, SiloUITheme.HEX_AMBER_HDR),
		SiloUITheme.bb_kv("Role", rtitle, SiloUITheme.HEX_INTEL),
		ws.clock.total_cycles,
		ws.survival_report.lowest_air_pct,
		ws.survival_report.peak_temp_c,
		h2o_line,
		ws.survival_report.get_uptime_pct(),
		ws.survival_report.breaker_trips_total,
		ws.logistics.completed_hauls,
		ws.logistics.completed_repairs,
		n_ver,
		n_alt,
		n_sup,
		ws.knowledge.discrepancies_detected,
		int(round(ws.habitat.it_suspicion)),
		int(round(ws.eng_standing)),
		int(round(ws.quartermaster.qm_standing)),
	]

	var notes: Array[String] = []
	if not is_win and not sc.outcome_reason.is_empty():
		notes.append("• %s" % sc.outcome_reason)
	var hints := ws.survival_report.build_bottleneck_hints(ws)
	for h in hints:
		var ht := str(h.get("text", ""))
		if not is_win and ht.find("Architecture holding steady") != -1:
			continue
		notes.append("• %s" % ht)
		if notes.size() >= 3:
			break
	if notes.is_empty():
		notes.append("• All primary corridors remained within safe structural tolerances.")
	_notes_rt.text = "[b]WATCH DEBRIEF[/b]\n" + "\n".join(notes)

	_endless_btn.visible = is_win
	_endless_btn.tooltip_text = "Continue running %s past Cycle %d into open-ended operations." % [ws.silo_name, sc.target_cycles]
	visible = true


func close_modal() -> void:
	visible = false
