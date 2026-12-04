class_name CommandPalette
extends PanelContainer
## Unified Fuzzy Command & Search Palette (Ctrl+K or Top-Bar FIND button, Sprint 7B).
## Instantly locates rooms, Department Heads, Shadows, Informants, Agitators, Citizens,
## Vault dossiers/cold cases/coalitions, and Strategic Cutaway Lenses.

signal focus_room_requested(room_id: String)
signal focus_dweller_requested(dweller_id: int)
signal open_tab_requested(tab_idx: int)
signal lens_requested(lens_id: int)

var search_edit: LineEdit
var results_box: VBoxContainer
var _close_btn: Button
var _last_ws: WorldState
var _top_entry: Dictionary = {}
var _built: bool = false


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -310.0
	offset_right = 310.0
	offset_top = -240.0
	offset_bottom = 240.0
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_INTEL, 2, 4, 14, 12, 6))

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	root.add_child(hdr)
	var title := Label.new()
	title.text = "SEARCH & COMMAND PALETTE [Ctrl+K]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", SiloUITheme.sans_bold())
	title.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	title.add_theme_color_override("font_color", SiloUITheme.COL_INTEL)
	hdr.add_child(title)
	_close_btn = SiloUITheme.make_btn("CLOSE", SiloUITheme.COL_BORDER_STEEL, 30.0, SiloUITheme.FS_META)
	_close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(_close_btn)

	search_edit = LineEdit.new()
	search_edit.placeholder_text = "Type room, citizen, Head, Shadow, dossier, or lens..."
	search_edit.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	search_edit.text_changed.connect(func(_t: String) -> void: _rebuild_results())
	search_edit.text_submitted.connect(func(_t: String) -> void: execute_top_match())
	root.add_child(search_edit)

	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(560.0, 340.0)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(sc)

	results_box = VBoxContainer.new()
	results_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	results_box.add_theme_constant_override("separation", 4)
	sc.add_child(results_box)


func open_palette(ws: WorldState) -> void:
	_last_ws = ws
	visible = true
	apply_touch_layout(SiloUITheme.touch_mode)
	search_edit.text = ""
	_rebuild_results()
	search_edit.grab_focus()


func set_query(q: String, ws: WorldState = null) -> void:
	if ws != null:
		_last_ws = ws
	search_edit.text = q
	_rebuild_results()


func execute_top_match() -> void:
	if not _top_entry.is_empty():
		_activate_entry(_top_entry)


func apply_touch_layout(enabled: bool) -> void:
	if not _built:
		return
	_close_btn.custom_minimum_size.y = 48.0 if enabled else 30.0
	for c in results_box.get_children():
		if c is Button:
			(c as Button).custom_minimum_size.y = 48.0 if enabled else 32.0


func _activate_entry(entry: Dictionary) -> void:
	visible = false
	var rid := str(entry.get("room_id", ""))
	if not rid.is_empty():
		focus_room_requested.emit(rid)
	var did := int(entry.get("dweller_id", -1))
	if did >= 0:
		focus_dweller_requested.emit(did)
	var lid := int(entry.get("lens_id", -1))
	if lid >= 0:
		lens_requested.emit(lid)
	var tid := int(entry.get("tab_id", -1))
	if tid >= 0:
		open_tab_requested.emit(tid)


func _rebuild_results() -> void:
	for c in results_box.get_children():
		results_box.remove_child(c)
		c.queue_free()
	_top_entry.clear()
	if _last_ws == null:
		return

	var q := search_edit.text.strip_edges().to_lower()
	var items: Array[Dictionary] = []

	var lens_names := [
		[0, "Lens: Normal Atmospheric View", "view lens reset f1"],
		[1, "Lens: Power Grid & Breakers", "power grid blackout brownout mw f2"],
		[2, "Lens: Water, Air & Wear", "water air pumps scrubbers wear f3"],
		[3, "Lens: Civil Unrest & Grievance Heatmap", "unrest grievance strike riot heatmap f4"],
		[4, "Lens: CCTV Coverage & Blind Spots", "cctv blind spot cameras surveillance f5"],
		[5, "Lens: IT Suspicion, Wiretaps & Locks", "suspicion wiretap intel locks f6"],
	]
	for ln in lens_names:
		var lbl := str(ln[1])
		if q.is_empty() or lbl.to_lower().find(q) != -1 or str(ln[2]).find(q) != -1:
			items.append({"label": lbl, "col": SiloUITheme.COL_INTEL, "icon": "monitor", "lens_id": int(ln[0])})

	for rid in _last_ws.room_order:
		var r := _last_ws.get_room(rid)
		var rname := str(r.get("name", rid))
		var tag := "L%02d · %s" % [int(r.get("level", 1)), rname]
		var haystack := (tag + " " + rid + " " + str(r.get("power_state", "")) + (" blind" if not bool(r.get("cctv_online", true)) else "")).to_lower()
		if q.is_empty() or haystack.find(q) != -1:
			items.append({"label": "Room: %s" % tag, "col": SiloUITheme.COL_AMBER_HDR, "icon": "power", "room_id": rid, "tab_id": InspectorPanel.TAB_INSPECT})

	for hid in _last_ws.heads.head_order:
		var h := _last_ws.heads.get_head(hid)
		var htxt := "Head: %s (%s)" % [str(h.get("name", hid)), str(h.get("title", hid))]
		if not q.is_empty() and htxt.to_lower().find(q) != -1:
			items.append({"label": htxt, "col": SiloUITheme.COL_OK, "icon": "shadow", "room_id": str(h.get("office_room", _last_ws.resolve_room_tag("council"))), "tab_id": InspectorPanel.TAB_HEADS})

	if not _last_ws.network.it_shadow.is_empty():
		var sh := _last_ws.network.it_shadow
		var stxt := "IT Shadow: %s (Readiness %d%%)" % [str(sh.get("name", "")), int(round(float(sh.get("readiness", 0.0))))]
		if q.is_empty() or stxt.to_lower().find(q) != -1:
			items.append({"label": stxt, "col": SiloUITheme.COL_OK, "icon": "shadow", "dweller_id": int(sh.get("dweller_id", -1)), "tab_id": InspectorPanel.TAB_SHADOW})

	for k in _last_ws.network.agitators.keys():
		var ag: Dictionary = _last_ws.network.agitators[k]
		var atxt := "Agitator: %s" % str(ag.get("name", ""))
		if q.is_empty() or atxt.to_lower().find(q) != -1:
			items.append({"label": atxt, "col": SiloUITheme.COL_CRIT, "icon": "unrest", "dweller_id": int(k), "tab_id": InspectorPanel.TAB_NETWORK})

	if not q.is_empty():
		var d_hits := 0
		for i in range(_last_ws.dwellers.count):
			var dname := _last_ws.dwellers.names[i]
			if dname.to_lower().find(q) != -1:
				var dept := DwellerStore.DEPT_NAMES[clampi(_last_ws.dwellers.department[i], 0, DwellerStore.DEPT_NAMES.size() - 1)]
				items.append({"label": "Citizen #%d: %s (%s)" % [i, dname, dept.capitalize()], "col": SiloUITheme.COL_PROSE, "icon": "population", "dweller_id": i, "tab_id": InspectorPanel.TAB_INSPECT})
				d_hits += 1
				if d_hits >= 8:
					break

	for dos in _last_ws.vault.dossiers:
		if str(dos.get("status", "active")) == "active":
			var dtxt := "Vault Dossier: %s" % str(dos.get("title", ""))
			if not q.is_empty() and dtxt.to_lower().find(q) != -1:
				items.append({"label": dtxt, "col": SiloUITheme.COL_INTEL, "icon": "vault", "tab_id": InspectorPanel.TAB_VAULT})

	if not _last_ws.dynasty.active_cold_case.is_empty():
		var ctxt := "Cold Case: %s" % str(_last_ws.dynasty.active_cold_case.get("title", ""))
		if q.is_empty() or ctxt.to_lower().find(q) != -1:
			items.append({"label": ctxt, "col": SiloUITheme.COL_CRIT, "icon": "vault", "tab_id": InspectorPanel.TAB_DESK})

	if items.is_empty():
		var empty := Label.new()
		empty.text = "No matching rooms, citizens, dossiers, or lenses."
		empty.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
		empty.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
		results_box.add_child(empty)
		return

	var shown := mini(items.size(), 18)
	for i in range(shown):
		var it := items[i]
		var b := SiloUITheme.make_btn(str(it["label"]), it["col"] as Color, 32.0, SiloUITheme.FS_BODY, "", str(it.get("icon", "")))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var cap := it
		b.pressed.connect(func() -> void: _activate_entry(cap))
		results_box.add_child(b)
		if i == 0:
			_top_entry = it
