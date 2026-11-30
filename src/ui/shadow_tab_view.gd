class_name ShadowTabView
extends VBoxContainer
## Modular UI tab for IT Director status, IT Shadow training/Vault access,
## real-population Shadow Candidate Browser, and Generational Succession Handover.

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_dweller_requested(dweller_id: int)

var _filter_mode: String = "balanced"
var _filter_buttons: Dictionary = {}
var _dir_portrait: TextureRect
var _dir_title: Label
var _dir_stats: Label

var _shadow_card: PanelContainer
var _shadow_body: VBoxContainer
var _candidates_box: VBoxContainer
var _log_box: VBoxContainer

var _last_shadow_sig: String = ""
var _last_cand_sig: String = ""
var _last_log_count: int = -1
var _portrait_cache: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_build_ui()


func _build_ui() -> void:
	# 1. Active IT Director Header Card
	var dir_card := PanelContainer.new()
	dir_card.add_theme_stylebox_override("panel", _panel_style(Color(0.075, 0.11, 0.12, 0.96), Color(0.27, 0.84, 0.54, 0.85)))
	add_child(dir_card)
	var dm := _margin(8, 6)
	dir_card.add_child(dm)
	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 8)
	dm.add_child(dh)

	_dir_portrait = TextureRect.new()
	_dir_portrait.custom_minimum_size = Vector2(52.0, 52.0)
	_dir_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dir_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dh.add_child(_dir_portrait)

	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 2)
	dh.add_child(dv)
	_dir_title = Label.new()
	_dir_title.add_theme_font_size_override("font_size", 12)
	_dir_title.add_theme_color_override("font_color", Color(0.32, 0.90, 0.62, 1.0))
	dv.add_child(_dir_title)
	_dir_stats = Label.new()
	_dir_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dir_stats.add_theme_font_size_override("font_size", 10)
	_dir_stats.add_theme_color_override("font_color", Color(0.76, 0.84, 0.88, 1.0))
	dv.add_child(_dir_stats)

	# 2. Active IT Shadow Card
	_shadow_card = PanelContainer.new()
	_shadow_card.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.105, 0.13, 0.96), Color(0.24, 0.34, 0.42, 1.0)))
	add_child(_shadow_card)
	var sm := _margin(8, 6)
	_shadow_card.add_child(sm)
	_shadow_body = VBoxContainer.new()
	_shadow_body.add_theme_constant_override("separation", 6)
	sm.add_child(_shadow_body)

	# 3. Real-Population Shadow Candidate Browser
	var sec := Label.new()
	sec.text = "IT SHADOW CANDIDATE BROWSER (800+ CITIZENS)"
	sec.add_theme_font_size_override("font_size", 11)
	sec.add_theme_color_override("font_color", Color(0.92, 0.70, 0.34, 1.0))
	add_child(sec)

	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 4)
	add_child(frow)
	for pair in [
		["balanced", "ALL", "Rank all 800+ eligible citizens by overall balanced IT Shadow aptitude."],
		["tech", "TECH", "Prioritize highest Technical Skill (boosts starting Readiness)."],
		["discretion", "DISC", "Prioritize highest Discretion (larger Suspicion drop on Succession & Field Runs)."],
		["loyalty", "TRUST", "Prioritize highest Trust in IT & lower Ambition (safer Legacy Vault access)."],
	]:
		var fkey: String = pair[0]
		var fb := _make_btn(pair[1], Color(0.14, 0.19, 0.24, 1.0), pair[2])
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.pressed.connect(func() -> void:
			_filter_mode = fkey
			_last_cand_sig = ""
		)
		_filter_buttons[fkey] = fb
		frow.add_child(fb)

	_candidates_box = VBoxContainer.new()
	_candidates_box.add_theme_constant_override("separation", 5)
	add_child(_candidates_box)

	# 4. Generational Legacy Vault Handover Log
	_log_box = VBoxContainer.new()
	_log_box.add_theme_constant_override("separation", 4)
	add_child(_log_box)


func refresh(ws: WorldState) -> void:
	var pd := ws.heads.player_director
	_dir_portrait.texture = _load_tex(str(pd.get("portrait", "")))
	_dir_title.text = "GEN %d DIRECTOR: %s" % [int(pd.get("generation", 1)), str(pd.get("name", "Rowan Mercer")).to_upper()]
	_dir_stats.text = "Age %d / Retires %d  ·  Tech %d  ·  Discretion %d" % [
		int(pd.get("age", 42)),
		int(pd.get("retirement_age", 62)),
		int(pd.get("tech_skill", 78)),
		int(pd.get("discretion", 74)),
	]

	for k in _filter_buttons.keys():
		(_filter_buttons[k] as Button).modulate = Color(0.48, 1.0, 0.72, 1.0) if k == _filter_mode else Color.WHITE

	var sh := ws.network.it_shadow
	var s_sig := "none"
	if not sh.is_empty():
		s_sig = "%d_%d_%d_%s_%s_%d" % [
			int(sh["dweller_id"]),
			int(floor(float(sh["readiness"]))),
			int(floor(float(sh["trust"]))),
			str(sh["task"]),
			str(sh["vault_access"]),
			int(ws.habitat.it_compute >= 16.0),
		]
	if s_sig != _last_shadow_sig:
		_last_shadow_sig = s_sig
		_rebuild_shadow_card(ws, sh)

	var cand_sig := "%s_%d_%d" % [_filter_mode, int(sh.get("dweller_id", -1)), ws.clock.total_cycles]
	if cand_sig != _last_cand_sig:
		_last_cand_sig = cand_sig
		_rebuild_candidates(ws)

	if ws.network.vault_handover_log.size() != _last_log_count:
		_last_log_count = ws.network.vault_handover_log.size()
		_rebuild_log(ws)


func _rebuild_shadow_card(ws: WorldState, sh: Dictionary) -> void:
	for c in _shadow_body.get_children():
		c.queue_free()

	if sh.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "NO IT SHADOW DESIGNATED\nPick an apprentice below (14 CMP) to train inside IT Core and carry your Legacy Vault into the next generation."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 11)
		empty_lbl.add_theme_color_override("font_color", Color(0.86, 0.68, 0.36, 1.0))
		_shadow_body.add_child(empty_lbl)
		return

	var sid := int(sh["dweller_id"])
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	_shadow_body.add_child(hdr)

	var p := TextureRect.new()
	p.custom_minimum_size = Vector2(54.0, 54.0)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.texture = _load_tex(str(sh.get("portrait", "")))
	hdr.add_child(p)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	hdr.add_child(info)

	var top := HBoxContainer.new()
	info.add_child(top)
	var nm := Label.new()
	nm.text = "IT SHADOW: %s" % str(sh["name"]).to_upper()
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.add_theme_font_size_override("font_size", 11)
	nm.add_theme_color_override("font_color", Color(0.32, 0.96, 0.68, 1.0))
	top.add_child(nm)

	var loc := _make_btn("LOCATE", Color(0.15, 0.24, 0.24, 1.0), "Fly camera directly to your IT Shadow on the cutaway and track them.")
	loc.pressed.connect(func() -> void: focus_dweller_requested.emit(sid))
	top.add_child(loc)

	var st1 := Label.new()
	st1.text = "Age %d · Tech %d · Disc %d · Amb %d" % [int(sh["age"]), int(sh["tech_skill"]), int(sh["discretion"]), int(sh["ambition"])]
	st1.add_theme_font_size_override("font_size", 10)
	st1.add_theme_color_override("font_color", Color(0.75, 0.84, 0.88, 1.0))
	info.add_child(st1)

	var st2 := Label.new()
	var vault_tag := "VAULT: GRANTED" if bool(sh["vault_access"]) else "VAULT: SEALED"
	st2.text = "READINESS %d%%  ·  TRUST %d%%  ·  %s" % [int(round(float(sh["readiness"]))), int(round(float(sh["trust"]))), vault_tag]
	st2.add_theme_font_size_override("font_size", 10)
	st2.add_theme_color_override("font_color", Color(0.92, 0.74, 0.38, 1.0))
	info.add_child(st2)

	# Shadowing Task Buttons
	var task_lbl := Label.new()
	task_lbl.text = "ACTIVE TRAINING ASSIGNMENT:"
	task_lbl.add_theme_font_size_override("font_size", 10)
	task_lbl.add_theme_color_override("font_color", Color(0.62, 0.74, 0.78, 1.0))
	_shadow_body.add_child(task_lbl)

	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 4)
	_shadow_body.add_child(trow)
	var cur_task := str(sh.get("task", ShadowNetwork.TASK_IDLE))
	for pair in [
		[ShadowNetwork.TASK_IDLE, "IDLE", "Passive observation: +3.5 Readiness/Cycle, +1.0 Trust/Cycle, 0 Compute drain."],
		[ShadowNetwork.TASK_TELEMETRY, "TELEM", "Telemetry Drills: +12 Readiness/Cycle, +3.5 Trust/Cycle (drains 5 CMP/Cycle)."],
		[ShadowNetwork.TASK_VAULT, "VAULT", "Legacy Vault Study (requires Vault Access): fastest +16 Readiness & +8.5 Trust/Cycle (4 CMP/Cycle)."],
		[ShadowNetwork.TASK_FIELD, "FIELD", "Covert Field Runs: +10.5 Readiness/Cycle and actively lowers IT Suspicion (-1.4/Cycle scaled by Discretion; 6 CMP/Cycle)."],
	]:
		var tid: String = pair[0]
		var tb := _make_btn(pair[1], Color(0.14, 0.21, 0.24, 1.0), pair[2])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.disabled = (tid == ShadowNetwork.TASK_VAULT and not bool(sh["vault_access"]))
		if tid == cur_task:
			tb.modulate = Color(0.45, 1.0, 0.72, 1.0)
		tb.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_SET_SHADOW_TASK, {"task": tid})
		)
		trow.add_child(tb)

	if not bool(sh["vault_access"]):
		var vb := _make_btn(
			"GRANT LEGACY VAULT ACCESS (16 CMP · +3.5 SUSP)",
			Color(0.20, 0.28, 0.22, 1.0),
			"Share the air-gapped Vault key with your Shadow (+14 Trust, +12 Readiness, unlocks VAULT training & Emergency Purge Handover)."
		)
		vb.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_GRANT_VAULT_ACCESS, {}))
		_shadow_body.add_child(vb)

	var can_succ := ws.network.can_voluntary_succession()
	var succ_txt := "STEP DOWN & PLAY AS SHADOW (-SUSP)" if can_succ else "HANDOVER LOCKED (NEED 50%% READINESS)"
	var succ_tip := "Retire your current Director and assume command as your IT Shadow (Gen +1, inherits portrait & traits, resets IT Suspicion)." if can_succ else "Train your IT Shadow using TELEM, VAULT, or FIELD tasks until Readiness reaches 50% to unlock voluntary succession."
	var sb := _make_btn(succ_txt, Color(0.28, 0.22, 0.12, 1.0), succ_tip)
	sb.disabled = not can_succ
	sb.pressed.connect(func() -> void:
		command_requested.emit(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "voluntary"})
	)
	_shadow_body.add_child(sb)


func _rebuild_candidates(ws: WorldState) -> void:
	for c in _candidates_box.get_children():
		c.queue_free()

	var cands := ws.dwellers.find_shadow_candidates(_filter_mode, 6)
	for cand in cands:
		var cid := int(cand["id"])
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.095, 0.115, 0.94), Color(0.19, 0.25, 0.30, 1.0)))
		_candidates_box.add_child(row)
		var m := _margin(6, 4)
		row.add_child(m)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		m.add_child(hb)

		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 1)
		hb.add_child(v)

		var l1 := Label.new()
		l1.text = "%s (%d) · %s %s" % [str(cand["name"]), int(cand["age"]), str(cand["stratum"]), str(cand["department"]).to_upper()]
		l1.add_theme_font_size_override("font_size", 11)
		l1.add_theme_color_override("font_color", Color(0.90, 0.93, 0.95, 1.0))
		v.add_child(l1)

		var l2 := Label.new()
		l2.text = "TECH %d · DISC %d · AMB %d · TRUST %d%%" % [int(cand["tech_skill"]), int(cand["discretion"]), int(cand["ambition"]), int(cand["trust_in_it"])]
		l2.add_theme_font_size_override("font_size", 10)
		l2.add_theme_color_override("font_color", Color(0.58, 0.78, 0.74, 1.0))
		v.add_child(l2)

		var go_b := _make_btn("GO", Color(0.14, 0.20, 0.24, 1.0), "Fly camera directly to this citizen in the cutaway and inspect their dossier.")
		go_b.pressed.connect(func() -> void: focus_dweller_requested.emit(cid))
		hb.add_child(go_b)

		var pick_b := _make_btn("PICK", Color(0.16, 0.30, 0.22, 1.0), "Designate %s as your IT Shadow (14 CMP).\nReassigns them to IT Core to train Readiness & inherit leadership." % str(cand["name"]))
		pick_b.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": cid})
		)
		hb.add_child(pick_b)


func _rebuild_log(ws: WorldState) -> void:
	for c in _log_box.get_children():
		c.queue_free()
	if ws.network.vault_handover_log.is_empty():
		return
	var hdr := Label.new()
	hdr.text = "LEGACY VAULT HANDOVER ARCHIVE"
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", Color(0.32, 0.86, 0.62, 1.0))
	_log_box.add_child(hdr)
	for rec in ws.network.vault_handover_log:
		var l := Label.new()
		l.text = "• Gen %d %s -> Gen %d %s (%s)" % [
			int(rec["outgoing_gen"]), str(rec["outgoing_name"]),
			int(rec["incoming_gen"]), str(rec["incoming_name"]),
			str(rec["cycle"]),
		]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 10)
		l.add_theme_color_override("font_color", Color(0.68, 0.78, 0.82, 1.0))
		_log_box.add_child(l)


func _load_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _portrait_cache.has(path):
		return _portrait_cache[path]
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		_portrait_cache[path] = tex
		return tex
	return null


func _margin(h: int, v: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", h)
	m.add_theme_constant_override("margin_right", h)
	m.add_theme_constant_override("margin_top", v)
	m.add_theme_constant_override("margin_bottom", v)
	return m


func _make_btn(text_label: String, bg_col: Color, tip: String = "") -> Button:
	var btn := Button.new()
	btn.text = text_label
	btn.focus_mode = Control.FOCUS_NONE
	if not tip.is_empty():
		btn.tooltip_text = tip
	btn.add_theme_font_size_override("font_size", 10)
	btn.add_theme_color_override("font_color", Color(0.92, 0.95, 0.96, 1.0))
	var sb := _panel_style(bg_col, bg_col.lightened(0.26))
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", _panel_style(bg_col.lightened(0.14), Color(0.91, 0.64, 0.29, 0.9)))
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
