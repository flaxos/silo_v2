class_name SaveSlotsPanel
extends VBoxContainer
## Named Manual Save Slots, Rolling Autosave List, Smart Auto-Pause & Ironman Controls (Sprint 7B).

signal command_requested(cmd_type: String, payload: Dictionary)
signal ironman_toggled(enabled: bool)
signal progressive_toggled(enabled: bool)

var slot_edit: LineEdit
var slots_box: VBoxContainer
var _ap_toggle_btn: Button
var _ap_rule_btns: Dictionary = {}
var _iron_btn: Button
var _prog_btn: Button

var _ironman_next: bool = false
var _progressive_on: bool = true
var _built: bool = false


func _ready() -> void:
	setup()


func setup() -> void:
	if _built:
		return
	_built = true
	add_theme_constant_override("separation", 6)

	var hdr := Label.new()
	hdr.text = "NAMED SAVE SLOTS, AUTOSAVES & SMART AUTO-PAUSE"
	hdr.add_theme_font_override("font", SiloUITheme.sans_bold())
	hdr.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	hdr.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	add_child(hdr)

	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 6)
	add_child(s_row)
	slot_edit = LineEdit.new()
	slot_edit.text = "watch_manual"
	slot_edit.placeholder_text = "Named save slot..."
	slot_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_edit.add_theme_font_size_override("font_size", SiloUITheme.FS_BODY)
	s_row.add_child(slot_edit)
	var b_save := SiloUITheme.make_btn("SAVE NAMED", SiloUITheme.COL_OK, 30.0, SiloUITheme.FS_META, "Save current watch into a dedicated named JSON slot.")
	b_save.pressed.connect(func() -> void:
		command_requested.emit(WorldState.CMD_SAVE_NAMED_SLOT, {"name": slot_edit.text})
	)
	s_row.add_child(b_save)

	slots_box = VBoxContainer.new()
	slots_box.add_theme_constant_override("separation", 4)
	add_child(slots_box)

	var ap_row := HBoxContainer.new()
	ap_row.add_theme_constant_override("separation", 4)
	add_child(ap_row)
	_ap_toggle_btn = SiloUITheme.make_btn("AUTO-PAUSE: OFF", SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Pause Watch Clock once when critical thresholds trigger.")
	_ap_toggle_btn.pressed.connect(func() -> void:
		command_requested.emit(WorldState.CMD_SET_AUTO_PAUSE, {"enabled": _ap_toggle_btn.text.ends_with("OFF")})
	)
	ap_row.add_child(_ap_toggle_btn)

	for rspec in [
		["pump_critical", "PUMP >=70%"],
		["agitator_emerged", "AGITATOR"],
		["suspicion_high", "SUSP >=75%"],
		["succession_ready", "HEIR READY"],
	]:
		var rk := str(rspec[0])
		var rb := SiloUITheme.make_btn(str(rspec[1]), SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META)
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap := rk
		rb.pressed.connect(func() -> void:
			var cur := not bool(rb.get_meta("active", true))
			command_requested.emit(WorldState.CMD_SET_AUTO_PAUSE, {"enabled": true, "rules": {cap: cur}})
		)
		ap_row.add_child(rb)
		_ap_rule_btns[rk] = rb

	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 6)
	add_child(opt_row)
	_iron_btn = SiloUITheme.make_btn("IRONMAN: OFF", SiloUITheme.COL_BORDER_STEEL, 28.0, SiloUITheme.FS_META, "Single rotating Ironman save slot when starting a new Campaign or Endless watch.")
	_iron_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_iron_btn.pressed.connect(func() -> void:
		_ironman_next = not _ironman_next
		_iron_btn.text = "IRONMAN: ON" if _ironman_next else "IRONMAN: OFF"
		_iron_btn.modulate = SiloUITheme.COL_CRIT.lightened(0.2) if _ironman_next else Color(0.75, 0.78, 0.82, 1.0)
		ironman_toggled.emit(_ironman_next)
	)
	opt_row.add_child(_iron_btn)

	_prog_btn = SiloUITheme.make_btn("GUIDED TABS: ON", SiloUITheme.COL_INTEL, 28.0, SiloUITheme.FS_META, "Stage advanced tabs cleanly across Campaign Cycles 1-4 (all tabs remain clickable anytime).")
	_prog_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prog_btn.pressed.connect(func() -> void:
		_progressive_on = not _progressive_on
		_prog_btn.text = "GUIDED TABS: ON" if _progressive_on else "GUIDED TABS: ALL"
		progressive_toggled.emit(_progressive_on)
	)
	opt_row.add_child(_prog_btn)


func refresh(ws: WorldState) -> void:
	if not _built or ws == null:
		return
	var ap := ws.auto_pause
	_ap_toggle_btn.text = "AUTO-PAUSE: ON" if ap.enabled else "AUTO-PAUSE: OFF"
	_ap_toggle_btn.modulate = SiloUITheme.COL_OK.lightened(0.2) if ap.enabled else Color(0.75, 0.78, 0.82, 1.0)
	for rk in _ap_rule_btns.keys():
		var rb: Button = _ap_rule_btns[rk]
		var on := bool(ap.rules.get(str(rk), true))
		rb.set_meta("active", on)
		rb.modulate = SiloUITheme.COL_AMBER_HDR.lightened(0.2) if on else Color(0.55, 0.58, 0.62, 1.0)

	for c in slots_box.get_children():
		slots_box.remove_child(c)
		c.queue_free()
	var slots := SaveManager.list_save_slots()
	if slots.is_empty():
		var lbl := Label.new()
		lbl.text = "No saved slots in user://saves/ yet."
		lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		lbl.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
		slots_box.add_child(lbl)
		return
	for i in range(mini(slots.size(), 5)):
		var s: Dictionary = slots[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		slots_box.add_child(row)
		var tag := " [IRON]" if bool(s.get("ironman", false)) else (" [AUTO]" if bool(s.get("is_autosave", false)) else "")
		var info := Label.new()
		info.text = "%s (%s · %s)%s" % [str(s["name"]), str(s["cycle_label"]), str(s["difficulty"]).capitalize(), tag]
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		info.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
		row.add_child(info)
		var spath := str(s["path"])
		var b_ld := SiloUITheme.make_btn("LOAD", SiloUITheme.COL_INTEL, 26.0, SiloUITheme.FS_META, "Restore %s." % spath.get_file())
		b_ld.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_LOAD_NAMED_SLOT, {"path": spath})
		)
		row.add_child(b_ld)
