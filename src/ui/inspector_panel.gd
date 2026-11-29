class_name InspectorPanel
extends PanelContainer
## Right-side diegetic tactical Inspector & Shadow-Ops Console (3 tabs: INSPECT / SHADOW OPS / HEADS).
## Strictly read-only presentation: emits command signals for SiloStage -> WorldState.enqueue_command().

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_room_requested(room_id: String)

const TAB_INSPECT := 0
const TAB_OPS := 1
const TAB_HEADS := 2

var _active_tab: int = TAB_INSPECT
var _tab_buttons: Array[Button] = []
var _inspect_box: VBoxContainer
var _ops_box: VBoxContainer
var _heads_box: VBoxContainer

# Inspect widgets
var _ins_title: Label
var _ins_sub: Label
var _ins_stats: RichTextLabel
var _ins_actions_box: VBoxContainer
var _last_inspected_key: String = ""

# Global Shadow-Ops widgets
var _frame_status_lbl: Label
var _frame_buttons: Dictionary = {}
var _bias_buttons: Dictionary = {} # axis -> Array[Button]

# Department Heads widgets
var _head_cards: Dictionary = {} # dept_id -> {loyalty_bar, susp_bar, directive_lbl}


func _ready() -> void:
	custom_minimum_size = Vector2(364.0, 0.0)
	add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.072, 0.088, 0.95), Color(0.24, 0.31, 0.36, 1.0)))
	_build_layout()
	set_tab(TAB_INSPECT)


func set_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 2)
	_inspect_box.visible = (_active_tab == TAB_INSPECT)
	_ops_box.visible = (_active_tab == TAB_OPS)
	_heads_box.visible = (_active_tab == TAB_HEADS)
	for i in range(_tab_buttons.size()):
		_tab_buttons[i].modulate = Color(0.55, 1.0, 0.76, 1.0) if i == _active_tab else Color(0.84, 0.87, 0.90, 1.0)


func refresh(ws: WorldState, selected_room_id: String, selected_dweller_id: int) -> void:
	if _heads_box.get_child_count() == 0 and not ws.heads.head_order.is_empty():
		_populate_heads_cards(ws)

	if _active_tab == TAB_INSPECT:
		_refresh_inspect(ws, selected_room_id, selected_dweller_id)
	elif _active_tab == TAB_OPS:
		_refresh_ops(ws)
	else:
		_refresh_heads(ws)


func _build_layout() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	# Tab selector strip
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root.add_child(tabs)
	for idx in range(3):
		var names := ["INSPECT", "SHADOW OPS", "HEADS"]
		var b := _make_btn(names[idx], Color(0.14, 0.19, 0.23, 1.0))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tab_i := idx
		b.pressed.connect(func() -> void: set_tab(tab_i))
		_tab_buttons.append(b)
		tabs.add_child(b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var content_holder := VBoxContainer.new()
	content_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_holder.add_theme_constant_override("separation", 8)
	scroll.add_child(content_holder)

	# --- TAB 0: INSPECT ---
	_inspect_box = VBoxContainer.new()
	_inspect_box.add_theme_constant_override("separation", 8)
	content_holder.add_child(_inspect_box)

	_ins_title = Label.new()
	_ins_title.text = "SELECT A ROOM OR CITIZEN"
	_ins_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ins_title.add_theme_font_size_override("font_size", 15)
	_ins_title.add_theme_color_override("font_color", Color(0.92, 0.70, 0.34, 1.0))
	_inspect_box.add_child(_ins_title)

	_ins_sub = Label.new()
	_ins_sub.text = "Left-click any worker, Porter, or room bay in the cutaway."
	_ins_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ins_sub.add_theme_font_size_override("font_size", 11)
	_ins_sub.add_theme_color_override("font_color", Color(0.62, 0.72, 0.78, 1.0))
	_inspect_box.add_child(_ins_sub)

	_ins_stats = RichTextLabel.new()
	_ins_stats.bbcode_enabled = true
	_ins_stats.fit_content = true
	_ins_stats.scroll_active = false
	_ins_stats.add_theme_font_size_override("normal_font_size", 12)
	_inspect_box.add_child(_ins_stats)

	_ins_actions_box = VBoxContainer.new()
	_ins_actions_box.add_theme_constant_override("separation", 6)
	_inspect_box.add_child(_ins_actions_box)

	# --- TAB 1: GLOBAL SHADOW OPS ---
	_ops_box = VBoxContainer.new()
	_ops_box.add_theme_constant_override("separation", 10)
	content_holder.add_child(_ops_box)
	_build_global_ops_ui()

	# --- TAB 2: DEPARTMENT HEADS ---
	_heads_box = VBoxContainer.new()
	_heads_box.add_theme_constant_override("separation", 8)
	content_holder.add_child(_heads_box)


func _build_global_ops_ui() -> void:
	var sec1 := Label.new()
	sec1.text = "FRAME / SPIN INCIDENT REPORT"
	sec1.add_theme_font_size_override("font_size", 13)
	sec1.add_theme_color_override("font_color", Color(0.92, 0.70, 0.34, 1.0))
	_ops_box.add_child(sec1)

	_frame_status_lbl = Label.new()
	_frame_status_lbl.text = "Leak doctored logs to deflect Civil Unrest onto a rival department (-11.5 Unrest | 24 Compute | +6 Susp)"
	_frame_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_frame_status_lbl.add_theme_font_size_override("font_size", 11)
	_frame_status_lbl.add_theme_color_override("font_color", Color(0.72, 0.78, 0.82, 1.0))
	_ops_box.add_child(_frame_status_lbl)

	var frame_grid := GridContainer.new()
	frame_grid.columns = 2
	frame_grid.add_theme_constant_override("h_separation", 6)
	frame_grid.add_theme_constant_override("v_separation", 6)
	_ops_box.add_child(frame_grid)

	for pair in [
		["council", "BLAME COUNCIL"],
		["engineering", "BLAME ENGINEERING"],
		["security", "BLAME SECURITY"],
		["deep_labor", "BLAME DEEP LABOR"],
	]:
		var dept_id: String = pair[0]
		var btn := _make_btn(pair[1], Color(0.26, 0.20, 0.14, 1.0))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_FRAME_DEPARTMENT, {"department": dept_id})
		)
		_frame_buttons[dept_id] = btn
		frame_grid.add_child(btn)

	var div := HSeparator.new()
	_ops_box.add_child(div)

	var sec2 := Label.new()
	sec2.text = "ALGORITHMIC BIAS (10 COMPUTE · +2.5 SUSP)"
	sec2.add_theme_font_size_override("font_size", 13)
	sec2.add_theme_color_override("font_color", Color(0.28, 0.86, 0.56, 1.0))
	_ops_box.add_child(sec2)

	var bias_specs := [
		["ration", "RATION LEDGER WEIGHT", ["BALANCED", "FAVOR CROWN", "FAVOR DEEP"]],
		["porter", "PORTER DISPATCH PRIORITY", ["BALANCED", "SPARE PARTS", "RATIONS"]],
		["maintenance", "MAINTENANCE QUEUE WEIGHT", ["BALANCED", "GEN + IT", "WATER + AIR"]],
	]
	for spec in bias_specs:
		var axis: String = spec[0]
		var lbl := Label.new()
		lbl.text = str(spec[1])
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.86, 1.0))
		_ops_box.add_child(lbl)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_ops_box.add_child(row)
		var btns: Array[Button] = []
		var labels: Array = spec[2]
		for m in range(3):
			var mode_i := m
			var b := _make_btn(str(labels[m]), Color(0.14, 0.19, 0.23, 1.0))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_SET_ALGO_BIAS, {"axis": axis, "mode": mode_i})
			)
			btns.append(b)
			row.add_child(b)
		_bias_buttons[axis] = btns


func _refresh_inspect(ws: WorldState, selected_room_id: String, selected_dweller_id: int) -> void:
	if selected_dweller_id >= 0 and selected_dweller_id < ws.dwellers.count:
		var dos := ws.dwellers.get_citizen_dossier(selected_dweller_id, ws.shadow_ops.get_rumor_lookup())
		var porter_tag := "  [PORTER BRIGADE]" if bool(dos["is_porter"]) else ""
		_ins_title.text = "%s%s" % [str(dos["name"]).to_upper(), porter_tag]
		_ins_sub.text = "ID #%04d · AGE %d · %s · %s" % [
			int(dos["id"]), int(dos["age"]), str(dos["stratum"]), str(dos["department"]).to_upper()
		]
		var badge_txt := "[color=#e85454]REVOKED[/color]" if bool(dos["badge_revoked"]) else "[color=#45d68a]ACTIVE[/color]"
		var transit_txt := "In transit -> %s" % _room_name(ws, str(dos["target_room"])) if bool(dos["in_transit"]) else "Inside %s" % _room_name(ws, str(dos["current_room"]))
		_ins_stats.text = (
			"[color=#a8b8c2]STATUS:[/color] %s\n"
			+ "[color=#a8b8c2]BADGE:[/color] %s  (Last swipe: %s · C%d)\n"
			+ "[color=#a8b8c2]HEALTH:[/color] %d%%   [color=#a8b8c2]MORALE:[/color] %d%%\n"
			+ "[color=#a8b8c2]GRIEVANCE:[/color] [color=#f0a442]%d%%[/color]   [color=#a8b8c2]IT TRUST:[/color] %d%%\n"
			+ "[color=#a8b8c2]HOME:[/color] %s\n"
			+ "[color=#a8b8c2]WORK:[/color] %s\n"
			+ "[color=#a8b8c2]RUMOR:[/color] [i][color=#8fd4c6]\"%s\"[/color][/i]"
		) % [
			transit_txt,
			badge_txt,
			_room_name(ws, str(dos["last_badge_room"])),
			int(dos["last_badge_cycle"]),
			int(round(float(dos["health"]))),
			int(round(float(dos["morale"]))),
			int(round(float(dos["grievance"]))),
			int(round(float(dos["trust_in_it"]))),
			_room_name(ws, str(dos["home_room"])),
			_room_name(ws, str(dos["work_room"])),
			str(dos["rumor_text"]),
		]
		var key := "cit_%d_%s" % [selected_dweller_id, str(dos["badge_revoked"])]
		if key != _last_inspected_key:
			_last_inspected_key = key
			_clear_actions()
			var b_lbl := "OVERRIDE: RESTORE BADGE (12 CMP)" if bool(dos["badge_revoked"]) else "OVERRIDE: REVOKE BADGE (12 CMP · +7.5 SUSP)"
			var btn := _make_btn(b_lbl, Color(0.42, 0.16, 0.18, 1.0))
			var cid := selected_dweller_id
			btn.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_TOGGLE_BADGE, {"dweller_id": cid})
			)
			_ins_actions_box.add_child(btn)

			var b_home := _make_btn("LOCATE HOME DECK", Color(0.16, 0.22, 0.26, 1.0))
			var h_rid := str(dos["home_room"])
			b_home.pressed.connect(func() -> void: focus_room_requested.emit(h_rid))
			_ins_actions_box.add_child(b_home)
		return

	if not selected_room_id.is_empty() and ws.rooms.has(selected_room_id):
		var r: Dictionary = ws.rooms[selected_room_id]
		var occ := ws.dwellers.get_room_occupant_count(selected_room_id)
		var staff := ws.dwellers.get_room_staff_count(selected_room_id)
		var avg_g := ws.dwellers.get_room_avg_grievance(selected_room_id)
		var locked := bool(r.get("door_locked", false))
		var cut := bool(r.get("breaker_cut", false))
		var mask_t := float(r.get("spoof_mask_cycles", 0.0))
		var haz_t := float(r.get("fake_hazard_cycles", 0.0))

		_ins_title.text = str(r["name"]).to_upper()
		_ins_sub.text = "LEVEL %02d · %s · %s" % [int(r["level"]), str(r["tier"]).to_upper(), str(r["department"]).to_upper()]

		var lines := (
			"[color=#a8b8c2]POWER:[/color] [color=#e8a24a]%s[/color]   [color=#a8b8c2]DOORS:[/color] %s\n"
			+ "[color=#a8b8c2]OCCUPANTS:[/color] %d   [color=#a8b8c2]AVG GRIEVANCE:[/color] %d%%\n"
		) % [
			str(r["power_state"]).to_upper(),
			"[color=#e85454]SEALED[/color]" if locked else "[color=#45d68a]OPEN[/color]",
			occ,
			int(round(avg_g)),
		]
		if ws.habitat.machines.has(selected_room_id):
			var m: Dictionary = ws.habitat.machines[selected_room_id]
			var wear := float(m["wear"])
			var wcol := "#e85454" if wear >= 70.0 else ("#f0a442" if wear >= 45.0 else "#45d68a")
			lines += "[color=#a8b8c2]MACHINE WEAR:[/color] [color=%s]%d%%[/color]  (EFF: %d%%)\n" % [
				wcol, int(round(wear)), int(round(float(m["efficiency"]) * 100.0))
			]
			lines += "[color=#a8b8c2]ACTIVE CREW:[/color] %d / %d\n" % [staff, int(m["staff_needed"])]
		if mask_t > 0.0:
			lines += "[color=#4bc8d6]● TELEMETRY MASK ACTIVE (%.1f cyc)[/color]\n" % mask_t
		if haz_t > 0.0:
			lines += "[color=#f0a442]● FAKE HAZARD ALARM ACTIVE (%.1f cyc)[/color]\n" % haz_t
		_ins_stats.text = lines

		var key := "room_%s_%s_%s" % [selected_room_id, str(locked), str(cut)]
		if key != _last_inspected_key:
			_last_inspected_key = key
			_clear_actions()
			var rid := selected_room_id

			var b_mask := _make_btn("SPOOF: MASK FAULT (18 CMP · +5 SUSP)", Color(0.14, 0.27, 0.30, 1.0))
			b_mask.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SPOOF_MASK_FAULT, {"room_id": rid}))
			_ins_actions_box.add_child(b_mask)

			var b_haz := _make_btn("SPOOF: FAKE HAZARD ALARM (22 CMP · +7 SUSP)", Color(0.32, 0.24, 0.12, 1.0))
			b_haz.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SPOOF_FAKE_HAZARD, {"room_id": rid}))
			_ins_actions_box.add_child(b_haz)

			var b_door := _make_btn(
				"OVERRIDE: UNLOCK DOORS (4 CMP)" if locked else "OVERRIDE: LOCK BLAST DOORS (14 CMP · +11.5 SUSP)",
				Color(0.42, 0.15, 0.15, 1.0)
			)
			b_door.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": rid}))
			_ins_actions_box.add_child(b_door)

			var b_brk := _make_btn(
				"OVERRIDE: RESTORE BREAKER (2 CMP)" if cut else "OVERRIDE: CUT BREAKER (10 CMP · +8.5 SUSP)",
				Color(0.36, 0.16, 0.22, 1.0)
			)
			b_brk.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_BREAKER, {"room_id": rid}))
			_ins_actions_box.add_child(b_brk)


func _refresh_ops(ws: WorldState) -> void:
	var cd := ws.shadow_ops.frame_cooldown_cycles
	if cd > 0.0:
		_frame_status_lbl.text = "Spin channels cooling down (%.1f Cycles remaining)..." % cd
	else:
		_frame_status_lbl.text = "Leak doctored logs to deflect Civil Unrest onto a rival department (-11.5 Unrest | 24 Compute | +6 Susp)"

	for dept_id in _frame_buttons.keys():
		var b: Button = _frame_buttons[dept_id]
		b.disabled = (cd > 0.0) or (ws.habitat.it_compute < 24.0)

	_highlight_bias("ration", ws.habitat.ration_bias)
	_highlight_bias("porter", ws.habitat.porter_bias)
	_highlight_bias("maintenance", ws.habitat.maintenance_bias)


func _highlight_bias(axis: String, current_mode: int) -> void:
	if not _bias_buttons.has(axis):
		return
	var btns: Array = _bias_buttons[axis]
	for i in range(btns.size()):
		var b: Button = btns[i]
		b.modulate = Color(0.48, 1.0, 0.72, 1.0) if i == current_mode else Color.WHITE


func _populate_heads_cards(ws: WorldState) -> void:
	for hid in ws.heads.head_order:
		var h: Dictionary = ws.heads.get_head(hid)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.105, 0.125, 0.96), Color(0.22, 0.28, 0.33, 1.0)))
		_heads_box.add_child(card)

		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 8)
		m.add_theme_constant_override("margin_right", 8)
		m.add_theme_constant_override("margin_top", 6)
		m.add_theme_constant_override("margin_bottom", 6)
		card.add_child(m)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		m.add_child(hbox)

		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(56.0, 56.0)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var p_path := str(h.get("portrait", ""))
		if ResourceLoader.exists(p_path):
			portrait.texture = load(p_path)
		hbox.add_child(portrait)

		var vbox := VBoxContainer.new()
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_theme_constant_override("separation", 3)
		hbox.add_child(vbox)

		var top_row := HBoxContainer.new()
		vbox.add_child(top_row)
		var n_lbl := Label.new()
		n_lbl.text = "%s · %s" % [str(h["name"]), str(h["title"]).to_upper()]
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.add_theme_font_size_override("font_size", 11)
		n_lbl.add_theme_color_override("font_color", Color(0.92, 0.72, 0.38, 1.0))
		top_row.add_child(n_lbl)

		var loc_btn := _make_btn("GO", Color(0.15, 0.21, 0.25, 1.0))
		var office_rid := str(h.get("office_room", ""))
		loc_btn.pressed.connect(func() -> void: focus_room_requested.emit(office_rid))
		top_row.add_child(loc_btn)

		var stat_lbl := Label.new()
		stat_lbl.add_theme_font_size_override("font_size", 10)
		stat_lbl.add_theme_color_override("font_color", Color(0.75, 0.84, 0.88, 1.0))
		vbox.add_child(stat_lbl)

		var dir_lbl := Label.new()
		dir_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dir_lbl.add_theme_font_size_override("font_size", 10)
		dir_lbl.add_theme_color_override("font_color", Color(0.62, 0.72, 0.76, 1.0))
		vbox.add_child(dir_lbl)

		_head_cards[hid] = {"stat_lbl": stat_lbl, "dir_lbl": dir_lbl}


func _refresh_heads(ws: WorldState) -> void:
	for hid in _head_cards.keys():
		var h: Dictionary = ws.heads.get_head(hid)
		var w: Dictionary = _head_cards[hid]
		(w["stat_lbl"] as Label).text = "LOYALTY: %d%%   |   SUSPICION: %d%%" % [
			int(round(float(h.get("loyalty", 50.0)))),
			int(round(float(h.get("suspicion", 20.0)))),
		]
		(w["dir_lbl"] as Label).text = str(h.get("directive", ""))


func _clear_actions() -> void:
	for c in _ins_actions_box.get_children():
		c.queue_free()


func _room_name(ws: WorldState, rid: String) -> String:
	return str(ws.get_room(rid).get("name", rid))


func _make_btn(text_label: String, bg_col: Color) -> Button:
	var btn := Button.new()
	btn.text = text_label
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", Color(0.92, 0.95, 0.96, 1.0))
	var sb := _panel_style(bg_col, bg_col.lightened(0.26))
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", _panel_style(bg_col.lightened(0.14), Color(0.91, 0.64, 0.29, 0.9)))
	btn.add_theme_stylebox_override("pressed", _panel_style(bg_col.darkened(0.15), Color(0.27, 0.84, 0.54, 1.0)))
	return btn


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
