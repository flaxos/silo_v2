class_name CutawayHudOverlay
extends Control
## Screen-Space Cutaway Alert Pins, Hover Tooltips, Action Floaters & Focus Reticle (V3-9, ADR-047).
## Projects world coordinates to crisp, always-legible >=12px screen-space UI even at 0.25x overview zoom.
## Strictly obeys the Epistemic Boundary (WorldState.get_role_view) — NEVER leaks hidden faults across IT blind spots!

signal pin_activated(pin_data: Dictionary)

const MAX_PINS := 6
const FLOATER_LIFETIME := 1.75
const PULSE_LIFETIME := 0.95

var active_pins: Array[Dictionary] = []

var _pin_pool: Array[Button] = []
var _pin_data_by_btn: Array[Dictionary] = []
var _tooltip_panel: PanelContainer
var _tooltip_title: Label
var _tooltip_body: Label
var _floaters: Array[Dictionary] = [] # {world_pos, text, col, age}
var _pulses: Array[Dictionary] = [] # {world_pos, col, age}
var _last_xform: Transform2D = Transform2D.IDENTITY
var _elapsed: float = 0.0
var _built: bool = false


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

	# Fixed pool of clickable screen-space Alert Pin buttons (zero per-frame allocations!)
	_pin_pool.clear()
	_pin_data_by_btn.clear()
	for i in range(MAX_PINS):
		var b := Button.new()
		b.visible = false
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.add_theme_font_override("font", SiloUITheme.sans_bold())
		b.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		b.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
		var cap_i := i
		b.pressed.connect(func() -> void: _on_pin_pressed(cap_i))
		add_child(b)
		_pin_pool.append(b)
		_pin_data_by_btn.append({})

	# Screen-space non-blocking Hover Tooltip card
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.visible = false
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.z_index = 10
	_tooltip_panel.add_theme_stylebox_override("panel", SiloUITheme.panel_style(Color(0.038, 0.056, 0.076, 0.96), SiloUITheme.COL_INTEL, 1, 5, 10, 7))
	add_child(_tooltip_panel)

	var tv := VBoxContainer.new()
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 2)
	_tooltip_panel.add_child(tv)

	_tooltip_title = Label.new()
	_tooltip_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_title.add_theme_font_override("font", SiloUITheme.sans_bold())
	_tooltip_title.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	_tooltip_title.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	tv.add_child(_tooltip_title)

	_tooltip_body = Label.new()
	_tooltip_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_body.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	_tooltip_body.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
	tv.add_child(_tooltip_body)


func spawn_floater(world_pos: Vector2, text: String, col: Color = SiloUITheme.COL_OK) -> void:
	if text.is_empty():
		return
	_floaters.append({
		"world_pos": world_pos,
		"text": text,
		"col": col,
		"age": 0.0,
	})
	if _floaters.size() > 8:
		_floaters.pop_front()
	queue_redraw()


func pulse_target(world_pos: Vector2, col: Color = SiloUITheme.COL_AMBER_HDR) -> void:
	_pulses.append({
		"world_pos": world_pos,
		"col": col,
		"age": 0.0,
	})
	if _pulses.size() > 4:
		_pulses.pop_front()
	queue_redraw()


func clear_effects() -> void:
	_floaters.clear()
	_pulses.clear()
	queue_redraw()


func update_overlay(
	ws: WorldState,
	canvas_xform: Transform2D,
	room_rects: Dictionary,
	eq_views: Dictionary,
	safe_rect: Rect2,
	avoid_rect: Rect2,
	hovered_eq_id: String,
	hovered_room_id: String,
	mouse_screen_pos: Vector2,
	modal_blocking: bool,
	delta: float
) -> void:
	setup()
	_elapsed += delta
	_last_xform = canvas_xform

	# Advance floaters & focus pulses
	var need_draw := false
	for i in range(_floaters.size() - 1, -1, -1):
		_floaters[i]["age"] = float(_floaters[i]["age"]) + delta
		if float(_floaters[i]["age"]) >= FLOATER_LIFETIME:
			_floaters.remove_at(i)
		need_draw = true
	for i in range(_pulses.size() - 1, -1, -1):
		_pulses[i]["age"] = float(_pulses[i]["age"]) + delta
		if float(_pulses[i]["age"]) >= PULSE_LIFETIME:
			_pulses.remove_at(i)
		need_draw = true

	if ws == null or not ws.blueprint_mode or modal_blocking:
		active_pins.clear()
		for b in _pin_pool:
			b.visible = false
		_tooltip_panel.visible = false
		if need_draw:
			queue_redraw()
		return

	active_pins = collect_role_pins(ws, room_rects, eq_views)
	_layout_pins(canvas_xform, safe_rect, avoid_rect)
	_update_hover_tooltip(ws, hovered_eq_id, hovered_room_id, mouse_screen_pos, safe_rect)
	if need_draw or not active_pins.is_empty():
		queue_redraw()


func collect_role_pins(ws: WorldState, room_rects: Dictionary, eq_views: Dictionary) -> Array[Dictionary]:
	## Collects strictly role-epistemic cutaway pins (NEVER bypasses WorldState.get_role_view!).
	var out: Array[Dictionary] = []
	var role_id := ws.active_role_id

	if role_id == KnowledgeStore.ROLE_ENG:
		_collect_engineer_pins(ws, room_rects, eq_views, out)
		_collect_porter_pins(ws, room_rects, out, 84)
	elif role_id == KnowledgeStore.ROLE_IT:
		_collect_it_pins(ws, room_rects, eq_views, out)
	elif role_id == KnowledgeStore.ROLE_QM:
		_collect_quartermaster_pins(ws, room_rects, eq_views, out)
		_collect_porter_pins(ws, room_rects, out, 90)
	else:
		# Observer AI sees high-level operational pins + active Spine Porters
		_collect_engineer_pins(ws, room_rects, eq_views, out)
		_collect_it_pins(ws, room_rects, eq_views, out)
		_collect_porter_pins(ws, room_rects, out, 88)

	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("priority", 0)) > int(b.get("priority", 0))
	)
	if out.size() > MAX_PINS:
		out.resize(MAX_PINS)
	return out


func _collect_engineer_pins(ws: WorldState, room_rects: Dictionary, eq_views: Dictionary, out: Array[Dictionary]) -> void:
	for iid in ws.equipment.order:
		var inst: Dictionary = ws.equipment.instances[iid]
		var ev := ws.get_role_view(KnowledgeStore.ROLE_ENG, iid)
		var rid := str(inst.get("room_id", ""))
		var wpos := _entity_world_pos(iid, rid, room_rects, eq_views)
		var prole := str(inst.get("power_role", "none"))
		var ename := _short_label(str(inst.get("name", iid)), 22)

		if prole == "breaker" and bool(ev.get("breaker_tripped", false)):
			out.append({
				"id": "br_" + iid,
				"kind": "breaker",
				"eq_id": iid,
				"room_id": rid,
				"world_pos": wpos,
				"label": "⚡ TRIPPED: %s" % ename.replace(" Breaker", ""),
				"tooltip": "Switchboard breaker tripped from downstream overload. Click to focus.",
				"col": SiloUITheme.COL_CRIT,
				"bg": SiloUITheme.COL_CRIT_BG,
				"priority": 100,
			})
		elif bool(inst.get("isolated", false)) and str(inst.get("owner_dept", "engineering")) == "engineering":
			var is_fixed := ws.equipment.get_worst_component_health(iid) >= 55.0
			out.append({
				"id": "iso_" + iid,
				"kind": "workbench",
				"eq_id": iid,
				"room_id": rid,
				"world_pos": wpos,
				"label": "🔓 RE-ENERGIZE %s" % ename if is_fixed else "🔒 LOCKED OUT: %s" % ename,
				"tooltip": "Safe Lockout active on %s. Click to focus or re-energize." % str(inst.get("name", "")),
				"col": SiloUITheme.COL_AMBER_HDR,
				"bg": Color(0.14, 0.10, 0.03, 0.96),
				"priority": 94 if is_fixed else 86,
			})
		elif str(ev.get("operational_state", "")) == EquipmentStore.STATE_FAULTED or ws.equipment.get_worst_component_health(iid) < 48.0:
			if prole != "breaker" and str(inst.get("data_role", "none")) == "none":
				out.append({
					"id": "flt_" + iid,
					"kind": "workbench",
					"eq_id": iid,
					"room_id": rid,
					"world_pos": wpos,
					"label": "! FAULT: %s" % ename,
					"tooltip": "Click to zoom to %s and open its Diagnostic Workbench." % str(inst.get("name", "")),
					"col": SiloUITheme.COL_CRIT,
					"bg": SiloUITheme.COL_CRIT_BG,
					"priority": 96,
				})

	for lrid in ws.fluid_net.room_water_leak.keys():
		if not bool(ws.fluid_net.room_water_leak[lrid]):
			continue
		var rid_s := str(lrid)
		if room_rects.has(rid_s):
			var rname := _short_label(str(ws.rooms.get(rid_s, {}).get("name", "Water Bay")), 20)
			out.append({
				"id": "leak_" + rid_s,
				"kind": "room",
				"eq_id": "",
				"room_id": rid_s,
				"world_pos": (room_rects[rid_s] as Rect2).get_center() + Vector2(0.0, -70.0),
				"label": "💧 LEAK: %s" % rname,
				"tooltip": "Active water pipe pressure leak. Isolate valve or repair pump.",
				"col": SiloUITheme.COL_INTEL,
				"bg": Color(0.04, 0.10, 0.16, 0.96),
				"priority": 91,
			})


func _collect_it_pins(ws: WorldState, room_rects: Dictionary, eq_views: Dictionary, out: Array[Dictionary]) -> void:
	# 1. Offline Data Relays (known directly by IT infrastructure topology)
	for iid in ws.equipment.order:
		var inst: Dictionary = ws.equipment.instances[iid]
		var drole := str(inst.get("data_role", "none"))
		if drole in ["bus", "leaf"] and not ws.data_net.is_equipment_online(iid):
			var rid := str(inst.get("room_id", ""))
			var wpos := _entity_world_pos(iid, rid, room_rects, eq_views)
			out.append({
				"id": "rel_" + iid,
				"kind": "it_relay",
				"eq_id": iid,
				"room_id": rid,
				"world_pos": wpos,
				"label": "📡 RELAY DOWN: %s" % _short_label(str(inst.get("name", "Data Relay")), 20),
				"tooltip": "Data trunk severed here. Click to focus and restore with Compute.",
				"col": SiloUITheme.COL_CRIT,
				"bg": SiloUITheme.COL_CRIT_BG,
				"priority": 100,
			})

	# 2. Multi-fault Disclosures & Blind Spots — STRICTLY via get_role_view(ROLE_IT, ...) so blind spots NEVER leak faults!
	var targets := ws.get_prioritized_fault_targets(4)
	var seen_blind_rooms: Dictionary = {}
	var disc_added := 0
	for target_eq in targets:
		if not ws.equipment.instances.has(target_eq):
			continue
		var tview := ws.get_role_view(KnowledgeStore.ROLE_IT, target_eq)
		var tsig := str(tview.get("signal_status", KnowledgeStore.SIG_NO_SIGNAL))
		var trid := str(ws.equipment.instances[target_eq].get("room_id", ""))
		var trname := _short_label(str(ws.rooms.get(trid, {}).get("name", "Deck Bay")), 20)
		var wpos := _entity_world_pos(target_eq, trid, room_rects, eq_views)
		if tsig == KnowledgeStore.SIG_NO_SIGNAL:
			if seen_blind_rooms.has(trid) or seen_blind_rooms.size() >= 2:
				continue
			seen_blind_rooms[trid] = true
			out.append({
				"id": "blind_" + trid,
				"kind": "it_blind",
				"eq_id": target_eq,
				"room_id": trid,
				"world_pos": wpos,
				"label": "📡 BLIND SPOT: %s" % trname,
				"tooltip": "No live sensor signal from this bay. Restore the upstream Data Relay or ask an Informant.",
				"col": SiloUITheme.COL_CRIT,
				"bg": SiloUITheme.COL_CRIT_BG,
				"priority": 95,
			})
		elif not ws.knowledge.has_filed_report_for(target_eq) and disc_added < 3:
			var h_est := float(tview.get("worst_health_est", 100.0))
			var st_est := str(tview.get("operational_state", ""))
			if h_est < 65.0 or st_est in [EquipmentStore.STATE_FAULTED, EquipmentStore.STATE_DEGRADED] or target_eq == str(ws.sys_campaign.ticket_01.get("target_eq_id", "")):
				disc_added += 1
				out.append({
					"id": "disc_" + target_eq,
					"kind": "it_disclosure",
					"eq_id": target_eq,
					"room_id": trid,
					"world_pos": wpos,
					"label": "◆ FILE DISCLOSURE: %s" % _short_label(str(tview.get("name", "Bay")), 18),
					"tooltip": "Verified sensor anomaly ready for IT disclosure choice in OPS console.",
					"col": SiloUITheme.COL_AMBER_HDR,
					"bg": Color(0.14, 0.10, 0.03, 0.96),
					"priority": 94 - disc_added,
				})


func _collect_quartermaster_pins(ws: WorldState, room_rects: Dictionary, eq_views: Dictionary, out: Array[Dictionary]) -> void:
	var reqs := ws.quartermaster.get_open_requisitions(ws)
	for req in reqs:
		if str(req.get("kind", "")) != "repair_part":
			continue
		var rid := str(req.get("room_id", ""))
		if not room_rects.has(rid):
			continue
		var part_short := QuartermasterPanelBuilder._compact_part(str(req.get("item_name", "PART")))
		var lvl := int(ws.rooms.get(rid, {}).get("level", 0))
		out.append({
			"id": "req_" + rid + "_" + str(req.get("item_id", "")),
			"kind": "room",
			"eq_id": "",
			"room_id": rid,
			"world_pos": (room_rects[rid] as Rect2).get_center() + Vector2(0.0, -56.0),
			"label": "▣ NEEDS %s (L%02d)" % [part_short, lvl],
			"tooltip": str(req.get("reason", "Bay awaiting spare part delivery.")),
			"col": QuartermasterPanelBuilder.COL_QM_GOLD,
			"bg": Color(0.12, 0.11, 0.04, 0.96),
			"priority": 96,
		})
	var st := ws.quartermaster.find_crafting_station(ws)
	if not st.is_empty() and not bool(st.get("powered", false)):
		var sid := str(st.get("eq_id", ""))
		var srid := str(st.get("room_id", ""))
		out.append({
			"id": "lathe_" + sid,
			"kind": "room",
			"eq_id": sid,
			"room_id": srid,
			"world_pos": _entity_world_pos(sid, srid, room_rects, eq_views),
			"label": "⚙ LATHE OFFLINE",
			"tooltip": "Workshop Fabrication Lathe lacks power — crafting is paused.",
			"col": SiloUITheme.COL_CRIT,
			"bg": SiloUITheme.COL_CRIT_BG,
			"priority": 89,
		})


func _collect_porter_pins(ws: WorldState, room_rects: Dictionary, out: Array[Dictionary], priority_val: int) -> void:
	var jobs := ws.logistics.get_active_jobs()
	var added := 0
	for aj in jobs:
		if str(aj.get("kind", "")) != LogisticsSim.JOB_HAUL_PART:
			continue
		var wid := int(aj.get("worker_id", -1))
		if wid < 0 or wid >= ws.dwellers.count:
			continue
		var src_rid := str(aj.get("src_room_id", ""))
		var dst_rid := str(aj.get("dst_room_id", ""))
		var cur_ridx: int = ws.dwellers.current_room_idx[wid]
		var dst_ridx: int = ws.dwellers.target_room_idx[wid]
		var wpos := Vector2.ZERO
		if cur_ridx >= 0 and cur_ridx < ws.room_order.size() and dst_ridx >= 0 and dst_ridx < ws.room_order.size() and cur_ridx != dst_ridx:
			var r_a := ws.room_order[cur_ridx]
			var r_b := ws.room_order[dst_ridx]
			var ya := (room_rects[r_a] as Rect2).get_center().y if room_rects.has(r_a) else 0.0
			var yb := (room_rects[r_b] as Rect2).get_center().y if room_rects.has(r_b) else ya
			wpos = Vector2(0.0, lerpf(ya, yb, clampf(ws.dwellers.travel_progress[wid], 0.0, 1.0)))
		elif room_rects.has(dst_rid):
			wpos = (room_rects[dst_rid] as Rect2).get_center()
		else:
			continue
		var dst_lvl := int(ws.rooms.get(dst_rid, {}).get("level", 0))
		var pshort := QuartermasterPanelBuilder._compact_part(DwellerStore.item_display_name(str(aj.get("item_id", "part_seal"))))
		var pct := int(round(clampf(ws.dwellers.travel_progress[wid], 0.0, 1.0) * 100.0))
		out.append({
			"id": "haul_%d" % wid,
			"kind": "porter",
			"eq_id": "",
			"room_id": dst_rid,
			"src_room_id": src_rid,
			"world_pos": wpos,
			"label": "▲ PORTER: %s → L%02d (%d%%)" % [pshort, dst_lvl, pct],
			"tooltip": "%s hauling %s along the Double-Helix Spine. Click to frame route." % [ws.dwellers.names[wid], DwellerStore.item_display_name(str(aj.get("item_id", "")))],
			"col": SiloUITheme.COL_AMBER_HDR,
			"bg": Color(0.14, 0.10, 0.03, 0.96),
			"priority": priority_val,
		})
		added += 1
		if added >= 2:
			break


func _layout_pins(canvas_xform: Transform2D, safe_rect: Rect2, avoid_rect: Rect2 = Rect2()) -> void:
	var placed_rects: Array[Rect2] = []
	var avoid_pad := avoid_rect.grow(8.0) if (avoid_rect.size.x > 1.0 and avoid_rect.size.y > 1.0) else Rect2()
	var btn_h := 48.0 if SiloUITheme.touch_mode else 30.0
	var pulse_boost := 0.5 + 0.5 * sin(_elapsed * 5.0)
	var min_x := safe_rect.position.x + 6.0
	var min_y := safe_rect.position.y + 6.0

	for i in range(MAX_PINS):
		var b: Button = _pin_pool[i]
		if i >= active_pins.size():
			b.visible = false
			_pin_data_by_btn[i] = {}
			continue
		var pin := active_pins[i]
		var wpos: Vector2 = pin["world_pos"]
		var spos := canvas_xform * wpos
		# Hide cleanly if target is well outside the visible safe viewport
		if not safe_rect.grow(36.0).has_point(spos):
			b.visible = false
			_pin_data_by_btn[i] = {}
			continue

		var col: Color = pin["col"]
		var bg: Color = pin["bg"]
		b.text = str(pin["label"])
		b.tooltip_text = str(pin.get("tooltip", ""))
		b.custom_minimum_size = Vector2(0.0, btn_h)
		var border_col := col.lightened(0.20 * pulse_boost) if int(pin.get("priority", 0)) >= 92 else col
		b.add_theme_stylebox_override("normal", SiloUITheme.panel_style(bg, border_col, 2, 14, 10, 4))
		b.add_theme_stylebox_override("hover", SiloUITheme.panel_style(bg.lightened(0.12), col.lightened(0.25), 2, 14, 10, 4))
		b.add_theme_stylebox_override("pressed", SiloUITheme.panel_style(bg.darkened(0.1), col, 2, 14, 10, 4))
		b.add_theme_color_override("font_color", col.lightened(0.32))
		b.reset_size()

		var bw := maxf(b.get_combined_minimum_size().x, 128.0)
		var bh := maxf(b.get_combined_minimum_size().y, btn_h)
		var max_x := maxf(min_x, safe_rect.end.x - bw - 6.0)
		var max_y := maxf(min_y, safe_rect.end.y - bh - 6.0)
		var px := clampf(spos.x - bw * 0.5, min_x, max_x)
		var py := clampf(spos.y - bh - 12.0, min_y, max_y)
		var rect := Rect2(px, py, bw, bh)

		# Keep pins clear of DirectiveCard (`avoid_pad`) and stacked sibling pins without bouncing back into avoid_pad
		for tries in range(6):
			var hit := false
			if avoid_pad.size.x > 1.0 and rect.grow(2.0).intersects(avoid_pad):
				var below_y := avoid_pad.end.y + 6.0
				var right_x := avoid_pad.end.x + 8.0
				if below_y <= max_y:
					rect.position.y = below_y
				elif right_x <= max_x:
					rect.position.x = right_x
				hit = true
			if not hit:
				for pr in placed_rects:
					if rect.grow(3.0).intersects(pr):
						var cand_down := pr.end.y + 6.0
						var cand_up := pr.position.y - bh - 6.0
						var up_hits_avoid := avoid_pad.size.x > 1.0 and Rect2(rect.position.x, cand_up, bw, bh).grow(2.0).intersects(avoid_pad)
						if cand_down <= max_y:
							rect.position.y = cand_down
						elif cand_up >= min_y and not up_hits_avoid:
							rect.position.y = cand_up
						elif pr.end.x + 8.0 <= max_x:
							rect.position.x = pr.end.x + 8.0
						else:
							rect.position.x = clampf(pr.position.x - bw - 8.0, min_x, max_x)
						hit = true
						break
			if not hit:
				break

		rect.position.x = clampf(rect.position.x, min_x, max_x)
		rect.position.y = clampf(rect.position.y, min_y, max_y)
		b.position = rect.position
		b.size = rect.size
		b.visible = true
		placed_rects.append(rect)
		var enriched := pin.duplicate()
		enriched["screen_pos"] = spos
		enriched["btn_rect"] = rect
		_pin_data_by_btn[i] = enriched


func _update_hover_tooltip(ws: WorldState, hovered_eq_id: String, hovered_room_id: String, mouse_pos: Vector2, safe_rect: Rect2) -> void:
	if hovered_eq_id.is_empty() and hovered_room_id.is_empty():
		_tooltip_panel.visible = false
		return
	if not safe_rect.has_point(mouse_pos):
		_tooltip_panel.visible = false
		return

	var role_id := ws.active_role_id
	var target_id := hovered_eq_id if not hovered_eq_id.is_empty() else hovered_room_id
	var view := ws.get_role_view(role_id, target_id)
	if view.is_empty():
		_tooltip_panel.visible = false
		return

	var sig := str(view.get("signal_status", KnowledgeStore.SIG_LIVE))
	if role_id == KnowledgeStore.ROLE_IT and sig == KnowledgeStore.SIG_NO_SIGNAL:
		_tooltip_title.text = "%s · NO SIGNAL" % str(view.get("name", "Deck Bay"))
		_tooltip_title.add_theme_color_override("font_color", SiloUITheme.COL_CRIT)
		_tooltip_body.text = "Blind spot — restore upstream Data Relay or ask an Informant. Click to trace."
	elif str(view.get("entity_type", "")) == "equipment":
		var st := str(view.get("operational_state", "operating")).to_upper()
		var pwr := int(round(float(view.get("powered_ratio", 0.0)) * 100.0))
		var action_hint := "Click to open Workbench" if role_id == KnowledgeStore.ROLE_ENG and str(ws.equipment.get_instance(target_id).get("power_role", "")) != "breaker" else "Click to inspect"
		_tooltip_title.text = str(view.get("name", target_id))
		_tooltip_title.add_theme_color_override("font_color", SiloUITheme.COL_CRIT if st == "FAULTED" else (SiloUITheme.COL_WARN if st == "DEGRADED" else SiloUITheme.COL_AMBER_HDR))
		_tooltip_body.text = "%s · Power %d%% · %s" % [st, pwr, action_hint]
	else:
		var air_p := int(round(float(view.get("air_quality_pct", 100.0))))
		var pstate := str(view.get("power_state", "powered")).to_upper()
		var temp_c := float(ws.atmosphere.room_temp_c.get(target_id, 20.0))
		_tooltip_title.text = str(view.get("name", target_id))
		_tooltip_title.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
		_tooltip_body.text = "Power: %s · Air: %d%% · %.0f°C · Click to inspect" % [pstate, air_p, temp_c]

	_tooltip_panel.visible = true
	_tooltip_panel.reset_size()
	var tsz := _tooltip_panel.get_combined_minimum_size()
	var tx := clampf(mouse_pos.x + 18.0, safe_rect.position.x + 8.0, maxf(safe_rect.position.x + 8.0, safe_rect.end.x - tsz.x - 10.0))
	var ty := clampf(mouse_pos.y + 18.0, safe_rect.position.y + 8.0, maxf(safe_rect.position.y + 8.0, safe_rect.end.y - tsz.y - 10.0))
	_tooltip_panel.position = Vector2(tx, ty)


func _draw() -> void:
	# 1. Subtle leader lines linking each visible Alert Pin down to its exact world anchor
	for i in range(MAX_PINS):
		var b: Button = _pin_pool[i]
		if not b.visible or _pin_data_by_btn[i].is_empty():
			continue
		var pin := _pin_data_by_btn[i]
		var anchor: Vector2 = pin.get("screen_pos", Vector2.ZERO)
		var r: Rect2 = pin.get("btn_rect", Rect2())
		var col: Color = pin.get("col", SiloUITheme.COL_AMBER_HDR)
		var from_pt := Vector2(r.get_center().x, r.end.y)
		if anchor.y < r.position.y:
			from_pt = Vector2(r.get_center().x, r.position.y)
		draw_line(from_pt, anchor, Color(col.r, col.g, col.b, 0.65), 1.5, true)
		draw_circle(anchor, 4.5, Color(col.r, col.g, col.b, 0.92))

	# 2. Expanding target reticle rings on Focus / Pin click
	for p in _pulses:
		var age := float(p["age"])
		var t := clampf(age / PULSE_LIFETIME, 0.0, 1.0)
		var col: Color = p["col"]
		var sc := _last_xform * (p["world_pos"] as Vector2)
		var rad := lerpf(16.0, 74.0, 1.0 - pow(1.0 - t, 2.0))
		var alpha := (1.0 - t) * 0.88
		draw_arc(sc, rad, 0.0, TAU, 36, Color(col.r, col.g, col.b, alpha), 2.5, true)
		draw_arc(sc, rad * 0.62, 0.0, TAU, 24, Color(col.r, col.g, col.b, alpha * 0.6), 1.5, true)

	# 3. Rising tactile action confirmation floaters
	var font := SiloUITheme.sans_bold()
	for f in _floaters:
		var age := float(f["age"])
		var t := clampf(age / FLOATER_LIFETIME, 0.0, 1.0)
		var alpha := 1.0 - pow(t, 2.0)
		var col: Color = f["col"]
		var sc := (_last_xform * (f["world_pos"] as Vector2)) + Vector2(0.0, -24.0 - t * 52.0)
		var txt := str(f["text"])
		var tsz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, SiloUITheme.FS_BODY)
		var box := Rect2(sc.x - tsz.x * 0.5 - 10.0, sc.y - tsz.y - 6.0, tsz.x + 20.0, tsz.y + 12.0)
		draw_rect(box, Color(0.035, 0.052, 0.070, 0.92 * alpha), true)
		draw_rect(box, Color(col.r, col.g, col.b, 0.95 * alpha), false, 1.5)
		draw_string(font, Vector2(box.position.x + 10.0, box.end.y - 7.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, SiloUITheme.FS_BODY, Color(col.r, col.g, col.b, alpha).lightened(0.25))


func _on_pin_pressed(idx: int) -> void:
	if idx < 0 or idx >= _pin_data_by_btn.size():
		return
	var data := _pin_data_by_btn[idx]
	if data.is_empty():
		return
	pulse_target(data.get("world_pos", Vector2.ZERO), data.get("col", SiloUITheme.COL_AMBER_HDR))
	pin_activated.emit(data)


static func _entity_world_pos(eq_id: String, room_id: String, room_rects: Dictionary, eq_views: Dictionary) -> Vector2:
	if not eq_id.is_empty() and eq_views.has(eq_id):
		var ev := eq_views[eq_id] as Node2D
		if ev != null and is_instance_valid(ev):
			return ev.global_position + Vector2(0.0, -28.0)
	if not room_id.is_empty() and room_rects.has(room_id):
		return (room_rects[room_id] as Rect2).get_center()
	return Vector2.ZERO


static func _short_label(s: String, max_len: int) -> String:
	var clean := (
		s.replace("2-Story ", "")
		.replace(" Tanks & Deep Pumps", "")
		.replace(" & Deep Pumps", "")
		.replace(" & Chiller Bay", "")
		.replace("Reservoir Data Relay", "Data Relay")
		.replace("Reservoir CCTV", "CCTV")
		.strip_edges()
	)
	var limit := maxi(max_len, 24)
	return clean if clean.length() <= limit else (clean.left(limit - 1).strip_edges() + "…")
