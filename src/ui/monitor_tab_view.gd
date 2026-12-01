class_name MonitorTabView
extends VBoxContainer
## Dedicated IT Systems Monitor & Telemetry Diagnostics tab (Sprint 7A).
## Drills into any subsystem's 12-cycle history sparkline, live drivers, root causes, and logs.

signal focus_room_requested(room_id: String)

const SUBSYSTEMS: Array = [
	["power", "Power", "power"],
	["water", "Water/Air", "water"],
	["rations", "Rations", "rations"],
	["parts", "Parts", "parts"],
	["compute", "Compute", "compute"],
	["habitat", "Habitat", "habitat"],
	["unrest", "Unrest", "unrest"],
	["suspicion", "Suspicion", "suspicion"],
]

var active_channel: String = "power"
var _log_filter_this_only: bool = false
var _last_ws: WorldState
var _built: bool = false

var _sys_buttons: Dictionary = {}
var _meta_rt: RichTextLabel
var _guide_rt: RichTextLabel
var _sparkline: SparklineGraph
var _drivers_box: VBoxContainer
var _logs_box: VBoxContainer
var _flt_all_btn: Button
var _flt_this_btn: Button


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_build_layout()


func set_channel(ch: String) -> void:
	if ch in TelemetryMonitor.CHANNELS:
		active_channel = ch
	if _last_ws != null:
		refresh(_last_ws)


func refresh(ws: WorldState) -> void:
	if ws == null:
		return
	_last_ws = ws
	if not _built:
		_build_layout()
	ws.telemetry.ensure_diagnostics_fresh(ws)

	for ch in _sys_buttons.keys():
		var b: Button = _sys_buttons[ch]
		b.modulate = SiloUITheme.COL_OK.lightened(0.18) if str(ch) == active_channel else Color(0.84, 0.88, 0.92, 1.0)

	var guide := ws.telemetry.get_metric_guide(active_channel)
	var cur_val := _current_display_value(ws, active_channel)
	var d_rate := float(ws.telemetry.delta_per_cycle.get(active_channel, 0.0))
	var accent := _channel_color(ws, active_channel)
	var acc_hex := "#" + accent.to_html(false)
	var diff_lbl := str(ws.dynasty.get_difficulty_spec(ws).get("label", ws.difficulty_id.to_upper()))

	_meta_rt.text = "[color=%s]Gen %d · %d Citizens · %s · Seed #%d · %s[/color]" % [
		SiloUITheme.HEX_MUTED, int(ws.heads.player_director.get("generation", 1)),
		ws.dwellers.count, diff_lbl, ws.scenario_seed, ws.clock.format_label(),
	]

	_guide_rt.text = "[b][color=%s]%s[/color][/b]  ·  Current: [b][color=%s]%s[/color][/b]  ·  Trend: [b]%+.1f / cycle[/b]\n[color=%s]%s[/color]" % [
		acc_hex, str(guide.get("name", active_channel.capitalize())),
		acc_hex, cur_val, d_rate, SiloUITheme.HEX_PROSE, str(guide.get("summary", "")),
	]

	var samples: Array = ws.telemetry.history.get(active_channel, [])
	_sparkline.configure_trace(
		samples,
		float(guide.get("min_val", 0.0)),
		float(guide.get("max_val", 100.0)),
		float(guide.get("warn_level", 65.0)),
		float(guide.get("crit_level", 35.0)),
		bool(guide.get("higher_is_good", true)),
		accent,
		str(guide.get("unit", ""))
	)

	_rebuild_drivers(ws)
	_rebuild_logs(ws)


func _build_layout() -> void:
	if _built:
		return
	_built = true

	var intro := SiloUITheme.make_card(SiloUITheme.COL_INTEL, SiloUITheme.COL_BG_INSET)
	add_child(intro)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 4)
	intro.add_child(iv)
	iv.add_child(SiloUITheme.make_section_header("◈", "IT Systems Telemetry & Diagnostics", SiloUITheme.COL_INTEL, "monitor"))
	_meta_rt = SiloUITheme.make_rich(SiloUITheme.FS_META)
	iv.add_child(_meta_rt)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	add_child(grid)
	for spec in SUBSYSTEMS:
		var ch := str(spec[0])
		var b := SiloUITheme.make_btn(str(spec[1]), SiloUITheme.COL_BORDER_STEEL, 32.0, SiloUITheme.FS_META, "Inspect real-time %s trend, production drivers, and logs." % str(spec[1]), str(spec[2]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap := ch
		b.pressed.connect(func() -> void: set_channel(cap))
		grid.add_child(b)
		_sys_buttons[ch] = b

	var trace_card := SiloUITheme.make_card(SiloUITheme.COL_AMBER_HDR, SiloUITheme.COL_BG_CARD)
	add_child(trace_card)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	trace_card.add_child(tv)
	tv.add_child(SiloUITheme.make_section_header("≈", "Live Fluctuation & Guide (12-Cycle Window)", SiloUITheme.COL_AMBER_HDR))
	_guide_rt = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	tv.add_child(_guide_rt)
	_sparkline = SparklineGraph.new()
	_sparkline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(_sparkline)

	add_child(SiloUITheme.make_section_header("⚙", "Live Production, Drain & Root Causes", SiloUITheme.COL_OK))
	_drivers_box = VBoxContainer.new()
	_drivers_box.add_theme_constant_override("separation", 4)
	add_child(_drivers_box)

	add_child(SiloUITheme.make_section_header("☰", "Chronological IT System Log", SiloUITheme.COL_INTEL))
	var flt_row := HBoxContainer.new()
	flt_row.add_theme_constant_override("separation", 6)
	add_child(flt_row)
	_flt_all_btn = SiloUITheme.make_btn("ALL SYSTEMS", SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META)
	_flt_all_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flt_all_btn.pressed.connect(func() -> void:
		_log_filter_this_only = false
		if _last_ws != null:
			refresh(_last_ws)
	)
	flt_row.add_child(_flt_all_btn)
	_flt_this_btn = SiloUITheme.make_btn("THIS SYSTEM ONLY", SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META)
	_flt_this_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flt_this_btn.pressed.connect(func() -> void:
		_log_filter_this_only = true
		if _last_ws != null:
			refresh(_last_ws)
	)
	flt_row.add_child(_flt_this_btn)

	_logs_box = VBoxContainer.new()
	_logs_box.add_theme_constant_override("separation", 4)
	add_child(_logs_box)


func _rebuild_drivers(ws: WorldState) -> void:
	_clear_box(_drivers_box)
	var drvs: Array = ws.telemetry.drivers.get(active_channel, [])
	for d in drvs:
		var sev := str(d.get("severity", "info"))
		var hex := _sev_hex(sev)
		var card := SiloUITheme.make_card(_sev_color(sev), SiloUITheme.COL_BG_INSET)
		_drivers_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		card.add_child(hb)
		var rt := SiloUITheme.make_rich(SiloUITheme.FS_BODY)
		rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rt.text = SiloUITheme.bb_kv(str(d.get("label", "")), str(d.get("value", "")), hex)
		hb.add_child(rt)
		var rid := str(d.get("room_id", ""))
		if not rid.is_empty() and ws.rooms.has(rid):
			var lvl := int(ws.get_room(rid).get("level", 1))
			var b := SiloUITheme.make_btn("GO L%02d" % lvl, SiloUITheme.COL_INTEL, 26.0, SiloUITheme.FS_META, "Focus camera on %s." % str(ws.get_room(rid).get("name", rid)))
			b.pressed.connect(func() -> void: focus_room_requested.emit(rid))
			hb.add_child(b)

	var causes: Array = ws.telemetry.root_causes.get(active_channel, [])
	for c in causes:
		var sev := str(c.get("severity", "info"))
		var col := _sev_color(sev)
		var card := SiloUITheme.make_card(col, SiloUITheme.COL_BG_CARD)
		_drivers_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		card.add_child(hb)
		var rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
		rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rt.text = "%s %s" % [SiloUITheme.bb_badge("ROOT CAUSE", "#" + col.to_html(false)), str(c.get("text", ""))]
		hb.add_child(rt)
		var crid := str(c.get("room_id", ""))
		if not crid.is_empty() and ws.rooms.has(crid):
			var lvl := int(ws.get_room(crid).get("level", 1))
			var b := SiloUITheme.make_btn("GO L%02d" % lvl, col, 26.0, SiloUITheme.FS_META, "Jump to room driving this condition.")
			b.pressed.connect(func() -> void: focus_room_requested.emit(crid))
			hb.add_child(b)


func _rebuild_logs(ws: WorldState) -> void:
	_clear_box(_logs_box)
	_flt_all_btn.modulate = SiloUITheme.COL_INTEL.lightened(0.2) if not _log_filter_this_only else Color.WHITE
	_flt_this_btn.modulate = SiloUITheme.COL_INTEL.lightened(0.2) if _log_filter_this_only else Color.WHITE
	var items := ws.telemetry.get_logs(active_channel if _log_filter_this_only else "all")
	if items.is_empty():
		var rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
		rt.text = "[color=%s]No events recorded for %s yet.[/color]" % [SiloUITheme.HEX_MUTED, active_channel.capitalize()]
		_logs_box.add_child(rt)
		return
	for i in range(mini(items.size(), 16)):
		var e: Dictionary = items[i]
		var sev := str(e.get("severity", "info"))
		var col := _sev_color(sev)
		var card := SiloUITheme.make_card(col, SiloUITheme.COL_BG_INSET)
		_logs_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		card.add_child(hb)
		var rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
		rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rt.text = "[color=%s]%s[/color] · %s\n[b]%s[/b]\n[color=%s]%s[/color]" % [
			SiloUITheme.HEX_MUTED, str(e.get("cycle", "")),
			SiloUITheme.bb_badge(str(e.get("channel", "system")).to_upper(), "#" + col.to_html(false)),
			str(e.get("title", "")), SiloUITheme.HEX_PROSE, str(e.get("detail", "")),
		]
		hb.add_child(rt)
		var rid := str(e.get("room_id", ""))
		if not rid.is_empty() and ws.rooms.has(rid):
			var lvl := int(ws.get_room(rid).get("level", 1))
			var b := SiloUITheme.make_btn("GO L%02d" % lvl, SiloUITheme.COL_BORDER_STEEL, 26.0, SiloUITheme.FS_META)
			b.pressed.connect(func() -> void: focus_room_requested.emit(rid))
			hb.add_child(b)


func _current_display_value(ws: WorldState, ch: String) -> String:
	var h := ws.habitat
	match ch:
		"power": return "%d/%d MW (%+.1f)" % [int(round(h.power_output_mw)), int(round(h.power_demand_mw)), h.power_output_mw - h.power_demand_mw]
		"water": return "%d%%" % int(round(h.water_air_pct))
		"rations": return "%d%%" % int(round(h.rations_pct))
		"parts": return "%.1f Parts" % h.spare_parts
		"compute": return "%d Compute" % int(round(h.it_compute))
		"habitat": return "%d%%" % int(round(h.habitat_integrity))
		"unrest": return "%d%%" % int(round(h.civil_unrest))
		"suspicion": return "%d%%" % int(round(h.it_suspicion))
	return ""


func _channel_color(ws: WorldState, ch: String) -> Color:
	var h := ws.habitat
	match ch:
		"power":
			var m := h.power_output_mw - h.power_demand_mw
			return SiloUITheme.COL_CRIT if m < 0.0 else (SiloUITheme.COL_WARN if m < 10.0 else SiloUITheme.COL_OK)
		"water": return SiloUITheme.metric_color(h.water_air_pct, true)
		"rations": return SiloUITheme.metric_color(h.rations_pct, true)
		"parts": return SiloUITheme.COL_CRIT if h.spare_parts < 4.0 else (SiloUITheme.COL_WARN if h.spare_parts < 8.0 else SiloUITheme.COL_OK)
		"compute": return SiloUITheme.COL_WARN if h.it_compute < 10.0 else SiloUITheme.COL_INTEL
		"habitat": return SiloUITheme.metric_color(h.habitat_integrity, true)
		"unrest": return SiloUITheme.metric_color(h.civil_unrest, false)
		"suspicion": return SiloUITheme.metric_color(h.it_suspicion, false)
	return SiloUITheme.COL_PROSE


func _sev_color(sev: String) -> Color:
	match sev:
		"crit", "critical": return SiloUITheme.COL_CRIT
		"warn": return SiloUITheme.COL_WARN
		"ok": return SiloUITheme.COL_OK
		"intel", "ops": return SiloUITheme.COL_INTEL
	return SiloUITheme.COL_BORDER_STEEL


func _sev_hex(sev: String) -> String:
	return "#" + _sev_color(sev).to_html(false)


func _clear_box(box: VBoxContainer) -> void:
	while box.get_child_count() > 0:
		var c := box.get_child(0)
		box.remove_child(c)
		c.queue_free()
