class_name QuartermasterPanelBuilder
extends RefCounted
## Modular builder for the Role #3 Quartermaster (Supply & Logistics) console cards (V3-7 / V3-9).
## Routes active Requisitions & Porter Spine Squads into the OPS tab, and Workshop Fabrication
## & Warehouse Reserve Quotas into the SYSTEMS tab — zero truncated button labels, >= 48px Touch.

const COL_QM_GOLD := Color(0.84, 0.78, 0.34, 1.0)
const HEX_QM_GOLD := "#D6C757"


static func build_cards(
	ws: WorldState,
	ops_urgent_box: VBoxContainer,
	ops_secondary_box: VBoxContainer,
	sys_box: VBoxContainer,
	_selected_eq_id: String,
	_selected_room_id: String,
	emit_cmd: Callable,
	emit_focus_route: Callable,
	_emit_focus_room: Callable
) -> void:
	var qm := ws.quartermaster
	var wh_rid := ws.get_primary_warehouse_room()

	# 1. OPS TAB: URGENT SUPPLY REQUISITIONS & RATION RELIEF
	var rcard := SiloUITheme.make_card(COL_QM_GOLD)
	ops_urgent_box.add_child(rcard)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 6)
	rcard.add_child(rv)
	rv.add_child(SiloUITheme.make_section_header("▣", "URGENT SUPPLY REQUISITIONS", COL_QM_GOLD, "item_part_seal"))

	var reqs := qm.get_open_requisitions(ws)
	if reqs.is_empty():
		var ok_l := Label.new()
		ok_l.text = "All active bay requisitions fulfilled — keep reserves stocked and Porters moving."
		ok_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ok_l.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		ok_l.add_theme_color_override("font_color", SiloUITheme.COL_OK)
		rv.add_child(ok_l)
	else:
		var shown := 0
		for req in reqs:
			if shown >= 3:
				break
			shown += 1
			var r_kind := str(req["kind"])
			var item_id := str(req["item_id"])
			var item_name := str(req["item_name"])
			var dst_rid := str(req["room_id"])
			var dst_name := str(req["room_name"])
			var dst_lvl := int(ws.rooms.get(dst_rid, {}).get("level", 0))
			var rl := Label.new()
			rl.text = "• %s" % str(req["reason"])
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
			rl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
			rv.add_child(rl)

			if r_kind == "repair_part":
				var avail := int(req.get("in_stock", 0))
				var short_dst := _compact_bay(dst_name, dst_lvl)
				var short_part := _compact_part(item_name)
				var btn_lbl := "SEND %s → %s" % [short_part, short_dst] if avail > 0 else "OUT OF %s (CRAFT IN SYSTEMS)" % short_part
				var b_req := _fit_btn(SiloUITheme.make_btn(
					btn_lbl,
					SiloUITheme.COL_OK if avail > 0 else SiloUITheme.COL_CRIT_BORDER,
					40.0, SiloUITheme.FS_META,
					"Send a Porter down the Spine with 1x %s for %s." % [item_name, dst_name],
					"item_" + item_id
				))
				b_req.disabled = avail <= 0
				var c_item := item_id
				var c_dst := dst_rid
				var c_src := wh_rid
				b_req.pressed.connect(func() -> void:
					emit_cmd.call(WorldState.CMD_DISPATCH_HAUL_PART, {"item_id": c_item, "to_room_id": c_dst})
					emit_focus_route.call(c_src, c_dst)
				)
				rv.add_child(b_req)

	var bottler_st := qm.get_equipment_status_by_def(ws, "eq_def_ration_station", true)
	var desk_st := qm.get_equipment_status_by_def(ws, "eq_def_cargo_dispatch", false)
	var b_ok := bool(bottler_st.get("active", false))
	var d_ok := bool(desk_st.get("active", false))
	if bool(bottler_st.get("found", false)) or bool(desk_st.get("found", false)):
		var fac_rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
		var b_txt := "ONLINE (Potable)" if b_ok else "STALLED (%s)" % str(bottler_st.get("reason", "offline")).to_upper()
		var d_txt := "ONLINE (+10% Spine Speed)" if d_ok else "OFFLINE (%s)" % str(desk_st.get("reason", "offline")).to_upper()
		fac_rt.text = "%s\n%s" % [
			SiloUITheme.bb_kv("Ration Bottling", b_txt, SiloUITheme.HEX_OK if b_ok else SiloUITheme.HEX_CRIT),
			SiloUITheme.bb_kv("Cargo Desk", d_txt, SiloUITheme.HEX_OK if d_ok else SiloUITheme.HEX_WARN),
		]
		rv.add_child(fac_rt)

	var rat_avail := ws.logistics.get_silo_available("crate_rations")
	var b_rat := _fit_btn(SiloUITheme.make_btn(
		"DISPATCH RATION RELIEF (%d CRATES)" % rat_avail,
		SiloUITheme.COL_INTEL, 40.0, SiloUITheme.FS_META,
		"Send a Porter with 1x Ration Supply Crate to habitation/canteen decks (+8% Rations, -5% Civil Unrest).",
		"item_crate_rations"
	))
	b_rat.disabled = rat_avail <= 0
	b_rat.pressed.connect(func() -> void:
		emit_cmd.call(WorldState.CMD_QM_DISPATCH_RATIONS, {"item_id": "crate_rations"})
	)
	rv.add_child(b_rat)

	# 2. OPS TAB: PORTER SPINE ROUTE SQUADS & PRIORITY LANES
	var scard := SiloUITheme.make_card(SiloUITheme.COL_INTEL)
	ops_secondary_box.add_child(scard)
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 6)
	scard.add_child(sv)
	sv.add_child(SiloUITheme.make_section_header("▲", "PORTER SPINE SQUADS & LANE PRIORITY", SiloUITheme.COL_INTEL, "population"))

	var spd_rt := SiloUITheme.make_rich(SiloUITheme.FS_META)
	spd_rt.text = "Active Lane: [b][color=%s]%s[/color][/b]  ·  Parts: [b]%.2fx[/b] · Rations: [b]%.2fx[/b]" % [
		HEX_QM_GOLD,
		qm.priority_lane.replace("_", " ").to_upper(),
		qm.get_haul_speed_multiplier("part_seal", ws),
		qm.get_haul_speed_multiplier("crate_rations", ws),
	]
	sv.add_child(spd_rt)

	var lane_grid := GridContainer.new()
	lane_grid.columns = 2
	lane_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lane_grid.add_theme_constant_override("h_separation", 6)
	lane_grid.add_theme_constant_override("v_separation", 6)
	sv.add_child(lane_grid)
	for lspec in [
		[QuartermasterState.LANE_BALANCED, "BALANCED LANES"],
		[QuartermasterState.LANE_PARTS_EXPRESS, "PARTS EXPRESS"],
		[QuartermasterState.LANE_RATIONS_RELIEF, "RATIONS RELIEF"],
		[QuartermasterState.LANE_MEDICAL_URGENT, "MEDICAL URGENT"],
	]:
		var lid := str(lspec[0])
		var active := (qm.priority_lane == lid)
		var lb := _fit_btn(SiloUITheme.make_btn(
			str(lspec[1]),
			COL_QM_GOLD if active else SiloUITheme.COL_BORDER_STEEL,
			36.0, SiloUITheme.FS_META,
			"Prioritize Spine stair traffic for %s hauls." % str(lspec[1]).to_lower()
		))
		var c_lid := lid
		lb.pressed.connect(func() -> void:
			emit_cmd.call(WorldState.CMD_QM_SET_PRIORITY_LANE, {"lane_id": c_lid})
		)
		lane_grid.add_child(lb)

	for sspec in [
		[QuartermasterState.SQUAD_UPPER, "Upper Supply Run (L01-L04)"],
		[QuartermasterState.SQUAD_DEEP, "Deep Mechanical Express (L05+)"],
		[QuartermasterState.SQUAD_RAPID, "Emergency Rapid Squad (+Speed)"],
	]:
		var sid := str(sspec[0])
		var cnt := int(qm.squad_allocations.get(sid, 1))
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 6)
		sv.add_child(row)
		var sl := Label.new()
		sl.text = "%s: %d" % [str(sspec[1]), cnt]
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.clip_text = true
		sl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		sl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
		row.add_child(sl)
		var b_sub := SiloUITheme.make_btn("-", SiloUITheme.COL_BORDER_STEEL, 32.0, SiloUITheme.FS_META)
		b_sub.custom_minimum_size.x = 48.0 if SiloUITheme.touch_mode else 38.0
		var c_sid := sid
		b_sub.pressed.connect(func() -> void:
			emit_cmd.call(WorldState.CMD_QM_ASSIGN_SQUAD, {"squad_id": c_sid, "delta": -1})
		)
		row.add_child(b_sub)
		var b_add := SiloUITheme.make_btn("+", SiloUITheme.COL_OK, 32.0, SiloUITheme.FS_META)
		b_add.custom_minimum_size.x = 48.0 if SiloUITheme.touch_mode else 38.0
		b_add.pressed.connect(func() -> void:
			emit_cmd.call(WorldState.CMD_QM_ASSIGN_SQUAD, {"squad_id": c_sid, "delta": 1})
		)
		row.add_child(b_add)

	# 3. SYSTEMS TAB: WORKSHOP PART FABRICATION (LATHE) & WAREHOUSE QUOTAS
	var wcard := SiloUITheme.make_card(SiloUITheme.COL_OK)
	sys_box.add_child(wcard)
	var wv := VBoxContainer.new()
	wv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wv.add_theme_constant_override("separation", 6)
	wcard.add_child(wv)
	wv.add_child(SiloUITheme.make_section_header("⚙", "WORKSHOP PART FABRICATION", SiloUITheme.COL_OK, "parts"))

	var st := qm.find_crafting_station(ws)
	var st_ok := not st.is_empty() and bool(st.get("powered", false))
	var scrap_n := ws.logistics.get_silo_available("scrap_stock")
	var q_line := "Idle — ready to fabricate."
	if not qm.craft_queue.is_empty():
		var head: Dictionary = qm.craft_queue[0]
		var pct := int(round(clampf(float(head["elapsed_s"]) / maxf(float(head["duration_s"]), 1.0) * 100.0, 0.0, 100.0)))
		q_line = "%s %s (%d%%)%s" % [
			"PAUSED (NO POWER):" if bool(head.get("paused_no_power", false)) else "Crafting",
			DwellerStore.item_display_name(str(head["output_item"])),
			pct,
			" (+%d queued)" % (qm.craft_queue.size() - 1) if qm.craft_queue.size() > 1 else "",
		]
	var wrt := SiloUITheme.make_rich(SiloUITheme.FS_META)
	wrt.text = "%s\n%s  ·  %s\n[color=%s]%s[/color]" % [
		SiloUITheme.bb_kv("Station", "%s (%s)" % [str(st.get("name", "Workshop")), "POWERED" if st_ok else "OFFLINE"], SiloUITheme.HEX_OK if st_ok else SiloUITheme.HEX_CRIT),
		SiloUITheme.bb_kv("Scrap Stock", "%d" % scrap_n, HEX_QM_GOLD),
		SiloUITheme.bb_kv("Crafted", "%d done" % qm.completed_crafts, SiloUITheme.HEX_OK),
		SiloUITheme.HEX_INTEL,
		q_line,
	]
	wv.add_child(wrt)

	var c_grid := GridContainer.new()
	c_grid.columns = 2
	c_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_grid.add_theme_constant_override("h_separation", 6)
	c_grid.add_theme_constant_override("v_separation", 6)
	wv.add_child(c_grid)
	for cspec in [
		["part_seal", "SEAL (1 SCRAP)", "scrap_stock", 1],
		["part_relay", "RELAY (1 SCRAP)", "scrap_stock", 1],
		["part_coil", "COIL (2 SCRAP)", "scrap_stock", 2],
		["kit_medical", "MEDKIT (1 RAT)", "crate_rations", 1],
	]:
		var oid := str(cspec[0])
		var in_id := str(cspec[2])
		var in_q := int(cspec[3])
		var can_craft := st_ok and ws.logistics.get_silo_available(in_id) >= in_q and qm.craft_queue.size() < QuartermasterState.MAX_CRAFT_QUEUE
		var cb := _fit_btn(SiloUITheme.make_btn(
			str(cspec[1]),
			SiloUITheme.COL_OK if can_craft else SiloUITheme.COL_BORDER_STEEL,
			38.0, SiloUITheme.FS_META,
			"Fabricate 1x %s in the powered Workshop (strict conservation)." % DwellerStore.item_display_name(oid),
			"item_" + oid
		))
		cb.disabled = not can_craft
		var c_oid := oid
		cb.pressed.connect(func() -> void:
			emit_cmd.call(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": c_oid})
		)
		c_grid.add_child(cb)

	# 4. SYSTEMS TAB: WAREHOUSE SLOT RESERVE QUOTAS
	var qcard := SiloUITheme.make_card(SiloUITheme.COL_BORDER_STEEL)
	sys_box.add_child(qcard)
	var qv := VBoxContainer.new()
	qv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qv.add_theme_constant_override("separation", 5)
	qcard.add_child(qv)
	qv.add_child(SiloUITheme.make_section_header("◈", "WAREHOUSE RESERVE QUOTAS", SiloUITheme.COL_PROSE))

	for qspec in [
		["part_seal", "Seals"],
		["part_relay", "Relays"],
		["part_coil", "Coils"],
		["crate_rations", "Ration Crates"],
	]:
		var iid_q := str(qspec[0])
		var stored_q := ws.logistics.get_silo_stored(iid_q)
		var quota_q := int(qm.reserve_quotas.get(iid_q, 2))
		var qrow := HBoxContainer.new()
		qrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qrow.add_theme_constant_override("separation", 6)
		qv.add_child(qrow)
		var ql := Label.new()
		ql.text = "%s: %d stored (Quota %d)" % [str(qspec[1]), stored_q, quota_q]
		ql.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ql.clip_text = true
		ql.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		ql.add_theme_color_override("font_color", SiloUITheme.COL_OK if stored_q >= quota_q else SiloUITheme.COL_WARN)
		qrow.add_child(ql)
		var c_iq := iid_q
		var c_qq := quota_q
		var b_qdec := SiloUITheme.make_btn("-", SiloUITheme.COL_BORDER_STEEL, 30.0, SiloUITheme.FS_META)
		b_qdec.custom_minimum_size.x = 48.0 if SiloUITheme.touch_mode else 36.0
		b_qdec.pressed.connect(func() -> void:
			emit_cmd.call(WorldState.CMD_QM_SET_RESERVE_QUOTA, {"item_id": c_iq, "qty": maxi(0, c_qq - 1)})
		)
		qrow.add_child(b_qdec)
		var b_qinc := SiloUITheme.make_btn("+", SiloUITheme.COL_INTEL, 30.0, SiloUITheme.FS_META)
		b_qinc.custom_minimum_size.x = 48.0 if SiloUITheme.touch_mode else 36.0
		b_qinc.pressed.connect(func() -> void:
			emit_cmd.call(WorldState.CMD_QM_SET_RESERVE_QUOTA, {"item_id": c_iq, "qty": mini(12, c_qq + 1)})
		)
		qrow.add_child(b_qinc)


static func _fit_btn(b: Button) -> Button:
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return b


static func _compact_part(part_name: String) -> String:
	var u := part_name.to_upper()
	if u.find("SEAL") != -1:
		return "SEAL"
	if u.find("RELAY") != -1:
		return "RELAY"
	if u.find("COIL") != -1:
		return "COIL"
	return _short(u, 12)


static func _compact_bay(bay_name: String, lvl: int) -> String:
	var clean := (
		bay_name.replace(" & Chiller Bay", "")
		.replace(" & Scrubber Bay", "")
		.replace(" & Scrubbers", "")
		.replace(" & Deep Pumps", "")
		.replace("2-Story ", "")
		.strip_edges()
	)
	var prefix := "L%02d " % lvl if lvl > 0 and clean.find("L%02d" % lvl) == -1 else ""
	return _short((prefix + clean).to_upper(), 24)


static func _short(s: String, max_len: int) -> String:
	return s if s.length() <= max_len else (s.left(max_len - 1).strip_edges() + "…")
