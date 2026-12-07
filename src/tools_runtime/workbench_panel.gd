class_name WorkbenchPanel
extends PanelContainer
## Right-hand contextual Inspector, Palette & Live TopologyValidator drawer for SiloWorkbench (ADR-031).
## Styled with SiloUITheme (>= 12px fonts, >= 48px touch targets).

signal room_template_selected(template_id: String)
signal equipment_def_selected(def_id: String)
signal diagnostic_focus_requested(room_id: String, entity_id: String)
signal delete_selected_requested()
signal sim_command_requested(cmd_type: String, payload: Dictionary)
signal demo_seal_fault_requested()

var _scroll: ScrollContainer
var _root_vb: VBoxContainer
var _mode_lbl: Label
var _palette_box: VBoxContainer
var _inspect_box: VBoxContainer
var _diag_box: VBoxContainer
var _status_lbl: Label

var active_room_template: String = "deep_mechanical"
var active_eq_def: String = "eq_def_breaker_panel"
var _last_sig: String = ""


func _ready() -> void:
	setup()


func setup() -> void:
	if _root_vb != null:
		return
	custom_minimum_size = Vector2(400.0, 0.0)
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 2, 0))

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
	_root_vb.add_theme_constant_override("separation", 10)
	margin.add_child(_root_vb)

	_mode_lbl = Label.new()
	_mode_lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	_mode_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	_mode_lbl.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	_root_vb.add_child(_mode_lbl)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_override("font", SiloUITheme.sans_regular())
	_status_lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_status_lbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	_root_vb.add_child(_status_lbl)

	_palette_box = VBoxContainer.new()
	_palette_box.add_theme_constant_override("separation", 6)
	_root_vb.add_child(_palette_box)

	_inspect_box = VBoxContainer.new()
	_inspect_box.add_theme_constant_override("separation", 6)
	_root_vb.add_child(_inspect_box)

	_diag_box = VBoxContainer.new()
	_diag_box.add_theme_constant_override("separation", 6)
	_root_vb.add_child(_diag_box)


func set_status_message(msg: String, col: Color = SiloUITheme.COL_INTEL) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func refresh_edit_mode(
	tool_id: String,
	service: BlueprintService,
	validation: Dictionary,
	sel_room_id: String,
	sel_eq_id: String
) -> void:
	var sig := "edit|%s|%s|%s|%s|%s|%d|%d|%s" % [
		tool_id, active_room_template, active_eq_def, sel_room_id, sel_eq_id,
		int(validation.get("error_count", 0)), int(validation.get("warning_count", 0)),
		service.get_hash().substr(0, 10)
	]
	if sig == _last_sig:
		return
	_last_sig = sig

	_mode_lbl.text = "AUTHORING WORKBENCH · EDIT MODE"
	_clear_box(_palette_box)
	_clear_box(_inspect_box)
	_clear_box(_diag_box)

	if tool_id == "add_room":
		_add_section_hdr(_palette_box, "ROOM TEMPLATE PALETTE (CLICK EMPTY GRID CELL)")
		for tid in BlueprintSchema.ROOM_TEMPLATES.keys():
			var tmpl: Dictionary = BlueprintSchema.ROOM_TEMPLATES[tid]
			var is_sel := (str(tid) == active_room_template)
			var btn := SiloUITheme.make_btn(
				"%s  (%s)" % [str(tmpl["name"]).to_upper(), str(tid)],
				SiloUITheme.COL_OK if is_sel else SiloUITheme.COL_BORDER_STEEL,
				SiloUITheme.btn_h(32.0),
				SiloUITheme.FS_META
			)
			var cap_tid := str(tid)
			btn.pressed.connect(func() -> void:
				active_room_template = cap_tid
				_last_sig = ""
				room_template_selected.emit(cap_tid)
			)
			_palette_box.add_child(btn)
	elif tool_id == "place_eq":
		_add_section_hdr(_palette_box, "EQUIPMENT CATALOG (CLICK INSIDE ANY ROOM)")
		for did in service.catalog.def_order:
			var d := service.catalog.get_def(did)
			var is_sel := (did == active_eq_def)
			var btn := SiloUITheme.make_btn(
				"%s  [%s]" % [str(d.get("name", did)), str(d.get("power_role", "util")).to_upper()],
				SiloUITheme.COL_OK if is_sel else SiloUITheme.COL_BORDER_STEEL,
				SiloUITheme.btn_h(32.0),
				SiloUITheme.FS_META
			)
			var cap_did := did
			btn.pressed.connect(func() -> void:
				active_eq_def = cap_did
				_last_sig = ""
				equipment_def_selected.emit(cap_did)
			)
			_palette_box.add_child(btn)
	elif tool_id == "wire_power" or tool_id == "wire_data":
		_add_section_hdr(_palette_box, "PORT WIRING (%s)" % ("POWER CONDUIT" if tool_id == "wire_power" else "DATA CABLE"))
		_add_body(_palette_box, "Click an OUT port socket (amber/cyan) on source equipment, then click a matching IN port socket on target equipment. Press Esc to cancel.")

	# Inspector Card
	var resolver := BlueprintResolver.new()
	resolver.bind(service.blueprint)
	if not sel_eq_id.is_empty() and resolver.equipment_by_id.has(sel_eq_id):
		var eq: Dictionary = resolver.equipment_by_id[sel_eq_id]
		var eq_def := service.catalog.get_def(str(eq.get("def_id", "")))
		_add_section_hdr(_inspect_box, "SELECTED EQUIPMENT: %s" % sel_eq_id)
		_add_body(_inspect_box, "%s\nRoom: %s  |  Role: %s\nRated Supply: %.1f MW  |  Demand: %.1f MW" % [
			str(eq_def.get("name", "")),
			str(eq.get("room_id", "")),
			str(eq_def.get("power_role", "none")).to_upper(),
			float((eq.get("initial_state", {}) as Dictionary).get("rated_supply_mw", eq_def.get("rated_supply_mw", 0.0))),
			float(eq_def.get("power_demand_mw", 0.0)),
		])
		var port_lines: Array[String] = []
		for p in eq_def.get("ports", []):
			port_lines.append("• %s (%s %s)" % [str(p["id"]), str(p["type"]).to_upper(), str(p["dir"]).to_upper()])
		if not port_lines.is_empty():
			_add_body(_inspect_box, "Ports:\n" + "\n".join(port_lines))
		var del_b := SiloUITheme.make_btn("DELETE EQUIPMENT", SiloUITheme.COL_CRIT, SiloUITheme.btn_h(34.0), SiloUITheme.FS_BODY)
		del_b.pressed.connect(func() -> void: delete_selected_requested.emit())
		_inspect_box.add_child(del_b)
	elif not sel_room_id.is_empty() and resolver.rooms_by_id.has(sel_room_id):
		var rm: Dictionary = resolver.rooms_by_id[sel_room_id]
		_add_section_hdr(_inspect_box, "SELECTED ROOM: %s" % sel_room_id)
		_add_body(_inspect_box, "%s\nLevel L%02d · %s Wing · Slot %d\nTags: %s\nLight Feeder: %s (%.1f MW)" % [
			str(rm.get("name", "")),
			int(rm.get("level", 1)),
			str(rm.get("wing", "")).capitalize(),
			int(rm.get("slot", 0)),
			", ".join(PackedStringArray(rm.get("tags", []))),
			str(rm.get("lighting_breaker_eq", "auto")),
			float(rm.get("room_light_mw", 1.5)),
		])
		var del_r := SiloUITheme.make_btn("DELETE ROOM", SiloUITheme.COL_CRIT, SiloUITheme.btn_h(34.0), SiloUITheme.FS_BODY)
		del_r.pressed.connect(func() -> void: delete_selected_requested.emit())
		_inspect_box.add_child(del_r)

	# Live TopologyValidator Diagnostics
	var errs := int(validation.get("error_count", 0))
	var warns := int(validation.get("warning_count", 0))
	var hdr_col := SiloUITheme.COL_OK if errs == 0 else SiloUITheme.COL_CRIT
	_add_section_hdr(_diag_box, "TOPOLOGY VALIDATOR · %d ERR / %d WARN" % [errs, warns], hdr_col)
	var diags: Array = validation.get("diagnostics", [])
	if diags.is_empty():
		_add_body(_diag_box, "Blueprint topology valid! Ready to save or launch TEST RUN.", SiloUITheme.COL_OK)
	else:
		for d in diags:
			var sev := str(d.get("severity", "WARNING"))
			var col := SiloUITheme.COL_CRIT if sev == "ERROR" else SiloUITheme.COL_WARN
			var dbtn := SiloUITheme.make_btn(
				"[%s] %s\n%s" % [str(d.get("code", "")), str(d.get("entity_id", "")), str(d.get("message", ""))],
				col, SiloUITheme.btn_h(44.0), SiloUITheme.FS_META
			)
			dbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var cap_rid := str(d.get("room_id", ""))
			var cap_eid := str(d.get("entity_id", ""))
			dbtn.pressed.connect(func() -> void: diagnostic_focus_requested.emit(cap_rid, cap_eid))
			_diag_box.add_child(dbtn)


func refresh_sim_lab(ws: WorldState, sel_room_id: String, sel_eq_id: String) -> void:
	if ws == null or not ws.blueprint_mode:
		return
	var sig := "sim|%d|%s|%s|%.1f|%.1f|%.1f|%d" % [
		ws.tick_count / 2, sel_room_id, sel_eq_id,
		ws.power_net.total_supply_mw, ws.power_net.total_demand_mw,
		ws.atmosphere.avg_air_quality_pct, ws.power_net.tripped_breakers.size()
	]
	if sig == _last_sig:
		return
	_last_sig = sig

	_mode_lbl.text = "SIM LAB · LIVE POWER & AIR TEST RUN"
	_clear_box(_palette_box)
	_clear_box(_inspect_box)
	_clear_box(_diag_box)

	# 1. Global Live Telemetry Summary + Demo Fault Shortcut
	_add_section_hdr(_palette_box, "LIVE GRID & ATMOSPHERE TELEMETRY", SiloUITheme.COL_INTEL)
	_add_body(_palette_box, "Clock: %s (%.1f sim-s)\nPower: %.1f MW Supply / %.1f MW Demand (%.1f MW Alloc)\nTripped Breakers: %d   |   Avg Air Quality: %.1f%%\nDwellers Active: %d (MultiMesh2D)" % [
		ws.clock.format_label(),
		ws.clock.sim_elapsed_seconds,
		ws.power_net.total_supply_mw,
		ws.power_net.total_demand_mw,
		ws.power_net.total_allocated_mw,
		ws.power_net.tripped_breakers.size(),
		ws.atmosphere.avg_air_quality_pct,
		ws.dwellers.count,
	], SiloUITheme.COL_PROSE)

	var demo_btn := SiloUITheme.make_btn(
		"DEV LAB: INJECT SCRUBBER SEAL FAULT",
		SiloUITheme.COL_CRIT, SiloUITheme.btn_h(38.0), SiloUITheme.FS_BODY,
		"Drops eq_scrubber_01 impeller_seal to 5%, spiking draw +25% to trip eq_breaker_life after 3.0 sim-s."
	)
	demo_btn.pressed.connect(func() -> void:
		_last_sig = ""
		demo_seal_fault_requested.emit()
	)
	_palette_box.add_child(demo_btn)

	# 2. Selected Equipment Live Controls
	if not sel_eq_id.is_empty() and ws.equipment.instances.has(sel_eq_id):
		var inst: Dictionary = ws.equipment.instances[sel_eq_id]
		var state := str(inst["operational_state"])
		var col := SiloUITheme.COL_CRIT if state == EquipmentStore.STATE_FAULTED else (SiloUITheme.COL_WARN if state == EquipmentStore.STATE_DEGRADED else SiloUITheme.COL_OK)
		_add_section_hdr(_inspect_box, "EQUIPMENT: %s [%s]" % [sel_eq_id, state.to_upper()], col)
		_add_body(_inspect_box, "%s\nPowered: %d%%  |  Draw: %.1f MW  |  Air Out: %.1f" % [
			str(inst["name"]),
			int(round(float(inst["powered_ratio"]) * 100.0)),
			ws.equipment.get_effective_power_draw_mw(sel_eq_id),
			ws.equipment.get_effective_air_output(sel_eq_id),
		])

		if str(inst["power_role"]) == "breaker":
			var tripped := bool(inst["breaker_tripped"])
			var closed := bool(inst["breaker_closed"])
			_add_body(_inspect_box, "Breaker Load: %.1f / %.1f MW  |  Overload Timer: %.1f / %.1f s" % [
				float(inst["last_load_mw"]), float(inst["trip_rating_mw"]),
				float(inst["overload_timer_s"]), float(inst["trip_delay_s"]),
			], SiloUITheme.COL_CRIT if tripped else SiloUITheme.COL_PROSE)
			var b_lbl := "RESET TRIPPED BREAKER" if tripped else ("OPEN BREAKER (CUT)" if closed else "CLOSE BREAKER (ENERGIZE)")
			var b_col := SiloUITheme.COL_OK if (tripped or not closed) else SiloUITheme.COL_WARN
			var brk_btn := SiloUITheme.make_btn(b_lbl, b_col, SiloUITheme.btn_h(38.0), SiloUITheme.FS_BODY)
			var cap_id := sel_eq_id
			brk_btn.pressed.connect(func() -> void:
				_last_sig = ""
				sim_command_requested.emit(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": cap_id})
			)
			_inspect_box.add_child(brk_btn)

		var iso := bool(inst["isolated"])
		var iso_btn := SiloUITheme.make_btn("RELEASE LOCKOUT" if iso else "SAFE ISOLATE (LOCKOUT)", SiloUITheme.COL_INTEL if iso else SiloUITheme.COL_BORDER_STEEL, SiloUITheme.btn_h(34.0), SiloUITheme.FS_META)
		var cap_iso_id := sel_eq_id
		iso_btn.pressed.connect(func() -> void:
			_last_sig = ""
			sim_command_requested.emit(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": cap_iso_id, "isolated": not iso})
		)
		_inspect_box.add_child(iso_btn)

		# Component slots with Swap & Dev Inject buttons
		var comps: Dictionary = inst["components"]
		for cid in inst["component_order"]:
			var c: Dictionary = comps[cid]
			var ch := float(c["health"])
			var cst := str(c["fault_state"])
			var ccol := SiloUITheme.COL_CRIT if cst == EquipmentStore.COMP_FAILED else (SiloUITheme.COL_WARN if cst == EquipmentStore.COMP_DEGRADED else SiloUITheme.COL_OK)
			_add_body(_inspect_box, "• %s: %d%% [%s]\n  %s" % [str(c["name"]), int(round(ch)), cst.to_upper(), str((c.get("symptom", {}) as Dictionary).get("label", ""))], ccol)
			var crow := HBoxContainer.new()
			crow.add_theme_constant_override("separation", 6)
			_inspect_box.add_child(crow)
			var cap_eq := sel_eq_id
			var cap_cid := str(cid)
			var rep_btn := SiloUITheme.make_btn("SWAP COMPONENT", SiloUITheme.COL_OK, SiloUITheme.btn_h(32.0), SiloUITheme.FS_META)
			rep_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rep_btn.pressed.connect(func() -> void:
				_last_sig = ""
				sim_command_requested.emit(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": cap_eq, "comp_id": cap_cid})
			)
			crow.add_child(rep_btn)
			var inj_btn := SiloUITheme.make_btn("FAULT (5%)", SiloUITheme.COL_CRIT, SiloUITheme.btn_h(32.0), SiloUITheme.FS_META)
			inj_btn.pressed.connect(func() -> void:
				_last_sig = ""
				sim_command_requested.emit(WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": cap_eq, "comp_id": cap_cid, "health": 5.0})
			)
			crow.add_child(inj_btn)

	# 3. Selected Room Air & Blast Door Control
	if not sel_room_id.is_empty() and ws.rooms.has(sel_room_id):
		var rd: Dictionary = ws.rooms[sel_room_id]
		var locked := bool(rd.get("door_locked", false))
		_add_section_hdr(_diag_box, "ROOM: %s" % str(rd.get("name", sel_room_id)), SiloUITheme.COL_AMBER_HDR)
		_add_body(_diag_box, "Power: %s (%d%%)  |  Air Quality: %.1f%%  |  Vents: %s" % [
			str(rd.get("power_state", "powered")).to_upper(),
			int(round(float(rd.get("power_ratio", 1.0)) * 100.0)),
			float(rd.get("air_quality_pct", 100.0)),
			"SEALED (DOOR LOCKED)" if locked else "OPEN EXCHANGE",
		])
		var door_btn := SiloUITheme.make_btn("UNLOCK BLAST DOOR" if locked else "SEAL BLAST DOOR (ISOLATE AIR)", SiloUITheme.COL_WARN if locked else SiloUITheme.COL_BORDER_STEEL, SiloUITheme.btn_h(34.0), SiloUITheme.FS_META)
		var cap_rid := sel_room_id
		door_btn.pressed.connect(func() -> void:
			_last_sig = ""
			sim_command_requested.emit(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": cap_rid})
		)
		_diag_box.add_child(door_btn)


func invalidate_cache() -> void:
	_last_sig = ""


func _add_section_hdr(parent: VBoxContainer, text: String, col: Color = SiloUITheme.COL_AMBER_HDR) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
	lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	lbl.add_theme_color_override("font_color", col)
	parent.add_child(lbl)


func _add_body(parent: VBoxContainer, text: String, col: Color = SiloUITheme.COL_PROSE) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font", SiloUITheme.sans_regular())
	lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	lbl.add_theme_color_override("font_color", col)
	parent.add_child(lbl)


func _clear_box(box: VBoxContainer) -> void:
	for c in box.get_children():
		c.queue_free()
