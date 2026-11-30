class_name InspectorPanel
extends PanelContainer
## Right-side diegetic tactical Inspector & Shadow-Ops Console
## 6 tabs: INSPECT (I) | OPS (O) | VAULT (V) | SHADOW (U) | NET (N) | HEADS (H)
## Strictly read-only presentation: emits command signals for SiloStage -> WorldState.enqueue_command().

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_room_requested(room_id: String)
signal focus_dweller_requested(dweller_id: int)

const TAB_INSPECT := 0
const TAB_OPS := 1
const TAB_VAULT := 2
const TAB_SHADOW := 3
const TAB_NETWORK := 4
const TAB_HEADS := 5

var _active_tab: int = TAB_INSPECT
var _tab_buttons: Array[Button] = []
var _inspect_box: VBoxContainer
var _ops_box: VBoxContainer
var _vault_tab: VaultTabView
var _shadow_tab: ShadowTabView
var _network_tab: NetworkTabView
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
var _bias_buttons: Dictionary = {}

# Department Heads dynamic refresh signature & texture cache
var _last_heads_sig: String = ""
var _portrait_cache: Dictionary = {}


func _ready() -> void:
	custom_minimum_size = Vector2(416.0, 0.0)
	add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.072, 0.088, 0.95), Color(0.24, 0.31, 0.36, 1.0)))
	_build_layout()
	set_tab(TAB_INSPECT)


func set_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 5)
	_inspect_box.visible = (_active_tab == TAB_INSPECT)
	_ops_box.visible = (_active_tab == TAB_OPS)
	_vault_tab.visible = (_active_tab == TAB_VAULT)
	_shadow_tab.visible = (_active_tab == TAB_SHADOW)
	_network_tab.visible = (_active_tab == TAB_NETWORK)
	_heads_box.visible = (_active_tab == TAB_HEADS)
	for i in range(_tab_buttons.size()):
		_tab_buttons[i].modulate = Color(0.55, 1.0, 0.76, 1.0) if i == _active_tab else Color(0.84, 0.87, 0.90, 1.0)


func refresh(ws: WorldState, selected_room_id: String, selected_dweller_id: int) -> void:
	_update_tab_badges(ws)
	match _active_tab:
		TAB_INSPECT:
			_refresh_inspect(ws, selected_room_id, selected_dweller_id)
		TAB_OPS:
			_refresh_ops(ws)
		TAB_VAULT:
			_vault_tab.refresh(ws)
		TAB_SHADOW:
			_shadow_tab.refresh(ws)
		TAB_NETWORK:
			_network_tab.refresh(ws)
		TAB_HEADS:
			_refresh_heads(ws)


func _update_tab_badges(ws: WorldState) -> void:
	if _tab_buttons.size() < 6:
		return
	var v := ws.vault
	var urgent := v.audit_active or not v.active_topside_dilemma.is_empty()
	var vault_items := v.get_active_dossier_count() + v.relics.size()
	if urgent:
		_tab_buttons[TAB_VAULT].text = "VAULT!"
	elif vault_items > 0:
		_tab_buttons[TAB_VAULT].text = "VLT(%d)" % vault_items
	else:
		_tab_buttons[TAB_VAULT].text = "VAULT"

	if ws.network.it_shadow.is_empty():
		_tab_buttons[TAB_SHADOW].text = "SHAD*"
	elif ws.network.can_voluntary_succession():
		_tab_buttons[TAB_SHADOW].text = "SHAD✓"
	else:
		_tab_buttons[TAB_SHADOW].text = "SHADOW"

	var ag_n := ws.network.agitators.size()
	_tab_buttons[TAB_NETWORK].text = "NET(%d!)" % ag_n if ag_n > 0 else "NET"


func _build_layout() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 9)
	margin.add_theme_constant_override("margin_right", 9)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	# 6-tab selector strip
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	root.add_child(tabs)
	var tab_specs := [
		["INSPECT", "Inspect selected citizen or room [Hotkey: I].\nWiretap rooms, recruit Informants, designate an IT Shadow, or run Spoofs & Overrides."],
		["OPS", "Global Shadow-Ops [Hotkey: O].\nFrame rival departments to deflect Unrest and bias Ration, Porter, and Maintenance queues."],
		["VAULT", "Legacy Vault, Relics & Crises [Hotkey: V].\nCoerce/Leak/Bury Blackmail Dossiers, Plant/Barter Contraband Relics, resolve Topside Feed anomalies, and survive Security Raids."],
		["SHADOW", "IT Shadow & Succession [Hotkey: U].\nBrowse all 800+ citizens, train your IT Shadow, grant Legacy Vault access, and hand over leadership."],
		["NET", "Informants & Flashpoints [Hotkey: N].\nCommand recruited Informants and counter Emergent Agitators & Whistleblowers."],
		["HEADS", "Department Heads & Rival Shadows [Hotkey: H].\nTrack loyalty/suspicion and rig Aptitude Ledgers to flip rival department heirs."],
	]
	for idx in range(tab_specs.size()):
		var b := _make_btn(str(tab_specs[idx][0]), Color(0.14, 0.19, 0.23, 1.0), str(tab_specs[idx][1]))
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

	# TAB 0: INSPECT
	_inspect_box = VBoxContainer.new()
	_inspect_box.add_theme_constant_override("separation", 8)
	content_holder.add_child(_inspect_box)

	_ins_title = Label.new()
	_ins_title.text = "SELECT A ROOM OR CITIZEN"
	_ins_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ins_title.add_theme_font_size_override("font_size", 14)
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
	_ins_actions_box.add_theme_constant_override("separation", 5)
	_inspect_box.add_child(_ins_actions_box)

	# TAB 1: GLOBAL SHADOW OPS
	_ops_box = VBoxContainer.new()
	_ops_box.add_theme_constant_override("separation", 10)
	content_holder.add_child(_ops_box)
	_build_global_ops_ui()

	# TAB 2: LEGACY VAULT, BLACKMAIL DOSSIERS, RELICS & TOPSIDE FEED
	_vault_tab = VaultTabView.new()
	_vault_tab.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	_vault_tab.focus_room_requested.connect(func(rid: String) -> void: focus_room_requested.emit(rid))
	content_holder.add_child(_vault_tab)

	# TAB 3: IT SHADOW & SUCCESSION
	_shadow_tab = ShadowTabView.new()
	_shadow_tab.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	_shadow_tab.focus_dweller_requested.connect(func(did: int) -> void: focus_dweller_requested.emit(did))
	content_holder.add_child(_shadow_tab)

	# TAB 3: INFORMANT NETWORK & AGITATORS
	_network_tab = NetworkTabView.new()
	_network_tab.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	_network_tab.focus_dweller_requested.connect(func(did: int) -> void: focus_dweller_requested.emit(did))
	content_holder.add_child(_network_tab)

	# TAB 4: DEPARTMENT HEADS & RIVAL SHADOWS
	_heads_box = VBoxContainer.new()
	_heads_box.add_theme_constant_override("separation", 8)
	content_holder.add_child(_heads_box)


func _build_global_ops_ui() -> void:
	var sec1 := Label.new()
	sec1.text = "FRAME / SPIN INCIDENT REPORT"
	sec1.add_theme_font_size_override("font_size", 12)
	sec1.add_theme_color_override("font_color", Color(0.92, 0.70, 0.34, 1.0))
	_ops_box.add_child(sec1)

	_frame_status_lbl = Label.new()
	_frame_status_lbl.text = "Leak doctored logs to deflect Civil Unrest onto a rival department (-11.5 Unrest | 24 CMP | +6 Susp)"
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
		["council", "BLAME COUNCIL", "Leak doctored logs blaming the Council for shortages.\nEffect: -11.5 Civil Unrest & seeds anti-Council rumors (24 CMP · +6 Susp · -14 Mayor Loyalty)."],
		["engineering", "BLAME ENGINEERING", "Spin active wear & brownouts as Engineering negligence.\nEffect: -11.5 Civil Unrest & spreads Engineering rumors (24 CMP · +6 Susp · -14 Eng Loyalty)."],
		["security", "BLAME SECURITY", "Leak fabricated night-sweep memos blaming Security.\nEffect: -11.5 Civil Unrest & shifts heat to Security (24 CMP · +6 Susp · -14 Sec Loyalty)."],
		["deep_labor", "BLAME DEEP LABOR", "Pin line failures on Down-Deep sabotage rumors.\nEffect: -11.5 Civil Unrest & divides workers (24 CMP · +6 Susp · -14 Deep Labor Loyalty)."],
	]:
		var dept_id: String = pair[0]
		var btn := _make_btn(pair[1], Color(0.26, 0.20, 0.14, 1.0), pair[2])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_FRAME_DEPARTMENT, {"department": dept_id})
		)
		_frame_buttons[dept_id] = btn
		frame_grid.add_child(btn)

	_ops_box.add_child(HSeparator.new())

	var sec2 := Label.new()
	sec2.text = "ALGORITHMIC BIAS (10 CMP · +2.5 SUSP)"
	sec2.add_theme_font_size_override("font_size", 12)
	sec2.add_theme_color_override("font_color", Color(0.28, 0.86, 0.56, 1.0))
	_ops_box.add_child(sec2)

	var bias_specs := [
		["ration", "RATION LEDGER WEIGHT", ["BALANCED", "FAVOR CROWN", "FAVOR DEEP"], [
			"Distribute rations evenly across Crown, Mids, and Deep (0 ongoing Suspicion).",
			"Divert rations upward: pleases Council & Crown, starves Deep (+1.1 Susp/Cycle while skewed).",
			"Divert rations downward: calms Deep Labor & boosts Deep morale, angers Council (+1.1 Susp/Cycle).",
		]],
		["porter", "PORTER DISPATCH PRIORITY", ["BALANCED", "SPARE PARTS", "RATIONS"], [
			"Porters balance cargo hauls across Spare Parts & Rations (0 ongoing Suspicion).",
			"Route Spine Porters onto Parts stops: +45% Parts yield & faster Engineering repairs (+1.1 Susp/Cycle).",
			"Route Spine Porters onto Canteen/Farm stops: boosts Silo Rations delivery (+1.1 Susp/Cycle).",
		]],
		["maintenance", "MAINTENANCE QUEUE WEIGHT", ["BALANCED", "GEN + IT", "WATER + AIR"], [
			"Engineering services whichever visible machine has the highest wear (0 ongoing Suspicion).",
			"Bias repair tickets toward Main Generator & IT Server Core (+1.1 Susp/Cycle).",
			"Bias repair tickets toward Deep Water Pumps & Air Scrubbers (+1.1 Susp/Cycle).",
		]],
	]
	for spec in bias_specs:
		var axis: String = spec[0]
		var lbl := Label.new()
		lbl.text = str(spec[1])
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.86, 1.0))
		_ops_box.add_child(lbl)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_ops_box.add_child(row)
		var btns: Array[Button] = []
		var labels: Array = spec[2]
		var tips: Array = spec[3]
		for m in range(3):
			var mode_i := m
			var b := _make_btn(str(labels[m]), Color(0.14, 0.19, 0.23, 1.0), str(tips[m]))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_SET_ALGO_BIAS, {"axis": axis, "mode": mode_i})
			)
			btns.append(b)
			row.add_child(b)
		_bias_buttons[axis] = btns


func _refresh_inspect(ws: WorldState, selected_room_id: String, selected_dweller_id: int) -> void:
	if selected_dweller_id >= 0 and selected_dweller_id < ws.dwellers.count:
		_refresh_citizen_dossier(ws, selected_dweller_id)
		return
	if not selected_room_id.is_empty() and ws.rooms.has(selected_room_id):
		_refresh_room_dossier(ws, selected_room_id)


func _refresh_citizen_dossier(ws: WorldState, cid: int) -> void:
	var dos := ws.dwellers.get_citizen_dossier(cid, ws.shadow_ops.get_rumor_lookup())
	var role_tag := ""
	if bool(dos["is_it_shadow"]):
		role_tag = " [IT SHADOW]"
	elif bool(dos["is_agitator"]):
		role_tag = " [FLASHPOINT]"
	elif bool(dos["is_informant"]):
		role_tag = " [INFORMANT]"
	elif bool(dos["is_rival_shadow"]):
		role_tag = " [RIVAL SHADOW]"
	elif bool(dos["is_porter"]):
		role_tag = " [PORTER]"

	_ins_title.text = "%s%s" % [str(dos["name"]).to_upper(), role_tag]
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
		+ "[color=#a8b8c2]TRAITS:[/color] TECH %d · DISC %d · AMB %d\n"
		+ "[color=#a8b8c2]HOME:[/color] %s\n"
		+ "[color=#a8b8c2]WORK:[/color] %s\n"
		+ "[color=#a8b8c2]RUMOR:[/color] [i][color=#8fd4c6]\"%s\"[/color][/i]"
	) % [
		transit_txt, badge_txt, _room_name(ws, str(dos["last_badge_room"])), int(dos["last_badge_cycle"]),
		int(round(float(dos["health"]))), int(round(float(dos["morale"]))),
		int(round(float(dos["grievance"]))), int(round(float(dos["trust_in_it"]))),
		int(dos["tech_skill"]), int(dos["discretion"]), int(dos["ambition"]),
		_room_name(ws, str(dos["home_room"])), _room_name(ws, str(dos["work_room"])), str(dos["rumor_text"]),
	]

	var key := "cit_%d_%s_%d_%d" % [cid, str(dos["badge_revoked"]), int(dos["role_flags"]), ws.campaign.unlocked_protocols.size() + (100 if ws.campaign.unlock_all_protocols else 0)]
	if key == _last_inspected_key:
		return
	_last_inspected_key = key
	_clear_actions()

	if bool(dos["is_agitator"]):
		var bd := _make_btn(
			"DISCREDIT FLASHPOINT (18 CMP · +4 SUSP)",
			Color(0.30, 0.20, 0.12, 1.0),
			"Leak fabricated dirt to slash this flashpoint's Momentum by 55% (neutralized at 0%)."
		)
		bd.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": cid, "action": "discredit"}))
		_ins_actions_box.add_child(bd)
		var bc := _make_btn(
			"CO-OPT / PACIFY (20 CMP · -2 RAT · +2.5 SUSP)",
			Color(0.16, 0.28, 0.22, 1.0),
			"Quietly buy off and neutralize this Agitator/Whistleblower with covert ration perks."
		)
		bc.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": cid, "action": "coopt"}))
		_ins_actions_box.add_child(bc)
	elif not bool(dos["is_informant"]) and not bool(dos["is_it_shadow"]):
		var r_hdr := Label.new()
		r_hdr.text = "COVERT RECRUITMENT & SUCCESSION:"
		r_hdr.add_theme_font_size_override("font_size", 10)
		r_hdr.add_theme_color_override("font_color", Color(0.32, 0.86, 0.92, 1.0))
		_ins_actions_box.add_child(r_hdr)

		var rrow := HBoxContainer.new()
		rrow.add_theme_constant_override("separation", 4)
		_ins_actions_box.add_child(rrow)
		var inf_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_INFORMANTS)
		for pair in [
			[ShadowNetwork.RECRUIT_RATION, "RATION (14C)", "Recruit as a Covert Informant via quiet ration perks (14 CMP · -1.5 Rations · +2.5 Susp).\nBoosts trust and lets you order Whispers & Rival Head tailing in NET [N]."],
			[ShadowNetwork.RECRUIT_FAVOR, "FAVOR (18C)", "Recruit as a Covert Informant via a shift/career favor (18 CMP · +3.0 Susp).\nNo ration cost; unlocks Informant orders in NET [N]."],
			[ShadowNetwork.RECRUIT_LEVERAGE, "LEVERAGE (12C)", "Coerce into becoming a Covert Informant using badge logs (12 CMP · +5.5 Susp).\nCheapest Compute cost, higher Suspicion footprint."],
		]:
			var meth: String = pair[0]
			var rb := _make_btn(pair[1] if inf_ok else "%s [LOCK]" % pair[1].split(" ")[0], Color(0.12, 0.25, 0.30, 1.0), pair[2] if inf_ok else "LOCKED: Decrypt Layer 2 'Covert Informant Network' inside VAULT [V].")
			rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rb.disabled = not inf_ok
			rb.pressed.connect(func() -> void:
				command_requested.emit(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": cid, "method": meth})
			)
			rrow.add_child(rb)

		if not bool(dos["is_rival_shadow"]):
			var b_sh := _make_btn(
				"DESIGNATE AS IT SHADOW (14 CMP)",
				Color(0.16, 0.30, 0.22, 1.0),
				"Appoint this citizen as your apprentice IT Shadow (14 CMP).\nMoves them into IT Core to train Readiness & inherit your seat on succession."
			)
			b_sh.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": cid}))
			_ins_actions_box.add_child(b_sh)

	var b_lbl := "OVERRIDE: RESTORE BADGE (12 CMP)" if bool(dos["badge_revoked"]) else "OVERRIDE: REVOKE BADGE (12 CMP · +7.5 SUSP)"
	var b_tip := "Reinstate this citizen's Silo work badge clearance (12 CMP)." if bool(dos["badge_revoked"]) else "Hard-revoke badge access: locks citizen out of work terminals and rapidly suppresses Agitators/Whistleblowers (12 CMP · +7.5 Susp)."
	var btn := _make_btn(b_lbl, Color(0.42, 0.16, 0.18, 1.0), b_tip)
	btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_BADGE, {"dweller_id": cid}))
	_ins_actions_box.add_child(btn)

	var cur_rid := str(dos["current_room"])
	var b_cur_room := _make_btn(
		"INSPECT ROOM: %s" % _room_name(ws, cur_rid).to_upper(),
		Color(0.14, 0.24, 0.28, 1.0),
		"Switch inspector to %s so you can Wiretap, Spoof, Lock Doors, or Cut Breaker on this room." % _room_name(ws, cur_rid)
	)
	b_cur_room.pressed.connect(func() -> void: focus_room_requested.emit(cur_rid))
	_ins_actions_box.add_child(b_cur_room)

	var b_home := _make_btn("LOCATE HOME DECK", Color(0.16, 0.22, 0.26, 1.0), "Fly camera directly to this citizen's residential bay.")
	var h_rid := str(dos["home_room"])
	b_home.pressed.connect(func() -> void: focus_room_requested.emit(h_rid))
	_ins_actions_box.add_child(b_home)


func _refresh_room_dossier(ws: WorldState, rid: String) -> void:
	var r: Dictionary = ws.rooms[rid]
	var occ := ws.dwellers.get_room_occupant_count(rid)
	var staff := ws.dwellers.get_room_staff_count(rid)
	var avg_g := ws.dwellers.get_room_avg_grievance(rid)
	var locked := bool(r.get("door_locked", false))
	var cut := bool(r.get("breaker_cut", false))
	var mask_t := float(r.get("spoof_mask_cycles", 0.0))
	var haz_t := float(r.get("fake_hazard_cycles", 0.0))
	var tap_t := float(r.get("wiretap_cycles", 0.0))
	var crisis := str(r.get("crisis_state", VaultAndCrises.CRISIS_NONE))

	_ins_title.text = str(r["name"]).to_upper()
	_ins_sub.text = "LEVEL %02d · %s · %s" % [int(r["level"]), str(r["tier"]).to_upper(), str(r["department"]).to_upper()]

	var lines := (
		"[color=#a8b8c2]POWER:[/color] [color=#e8a24a]%s[/color]   [color=#a8b8c2]DOORS:[/color] %s\n"
		+ "[color=#a8b8c2]OCCUPANTS:[/color] %d   [color=#a8b8c2]AVG GRIEVANCE:[/color] %d%%\n"
	) % [str(r["power_state"]).to_upper(), "[color=#e85454]SEALED[/color]" if locked else "[color=#45d68a]OPEN[/color]", occ, int(round(avg_g))]
	if ws.habitat.machines.has(rid):
		var m: Dictionary = ws.habitat.machines[rid]
		var wear := float(m["wear"])
		var wcol := "#e85454" if wear >= 70.0 else ("#f0a442" if wear >= 45.0 else "#45d68a")
		lines += "[color=#a8b8c2]MACHINE WEAR:[/color] [color=%s]%d%%[/color]  (EFF: %d%%)\n" % [wcol, int(round(wear)), int(round(float(m["efficiency"]) * 100.0))]
		lines += "[color=#a8b8c2]ACTIVE CREW:[/color] %d / %d\n" % [staff, int(m["staff_needed"])]
	if mask_t > 0.0:
		lines += "[color=#4bc8d6]● TELEMETRY MASK ACTIVE (%.1f cyc)[/color]\n" % mask_t
	if haz_t > 0.0:
		lines += "[color=#f0a442]● FAKE HAZARD ALARM ACTIVE (%.1f cyc)[/color]\n" % haz_t
	if tap_t > 0.0:
		lines += "[color=#45e0e6]● COVERT WIRETAP ACTIVE (%.1f cyc)[/color]\n" % tap_t
	if crisis != VaultAndCrises.CRISIS_NONE:
		lines += "[color=#f04842]⚠ ACTIVE CRISIS: %s[/color]\n" % crisis.to_upper()
	_ins_stats.text = lines

	var key := "room_%s_%s_%s_%s_%d" % [rid, str(locked), str(cut), str(tap_t > 0.0), ws.campaign.unlocked_protocols.size() + (100 if ws.campaign.unlock_all_protocols else 0)]
	if key == _last_inspected_key:
		return
	_last_inspected_key = key
	_clear_actions()

	var tap_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_WIRETAP)
	var b_tap := _make_btn(
		"WIRETAP ACTIVE" if tap_t > 0.0 else ("SURVEILLANCE: WIRETAP ROOM (14 CMP · +2.5 SUSP)" if tap_ok else "WIRETAP ROOM [LOCKED — VAULT L1]"),
		Color(0.11, 0.24, 0.30, 1.0),
		"Tap room CCTV & comms for 3 Cycles to uncover a Blackmail Dossier on this department's Head inside VAULT [V] (Scapegoat Cascade Step 1)." if tap_ok else "LOCKED: Decrypt Layer 1 'Comms Wiretap & Framing' inside VAULT [V]."
	)
	b_tap.disabled = (tap_t > 0.0) or (not tap_ok)
	b_tap.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_WIRETAP_ROOM, {"room_id": rid}))
	_ins_actions_box.add_child(b_tap)

	var spoof_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF)
	var b_mask := _make_btn(
		"SPOOF: MASK FAULT (18 CMP · +5 SUSP)" if spoof_ok else "SPOOF: MASK FAULT [LOCKED — VAULT L1]",
		Color(0.14, 0.27, 0.30, 1.0),
		"Hide machine wear in this room from Council & Engineering for 2.5 Cycles.\nStops critical wear from spiking Unrest, but pauses Engineering repairs here." if spoof_ok else "LOCKED: Decrypt Layer 1 'Telemetry Spoofing' inside VAULT [V]."
	)
	b_mask.disabled = not spoof_ok
	b_mask.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SPOOF_MASK_FAULT, {"room_id": rid}))
	_ins_actions_box.add_child(b_mask)

	var b_haz := _make_btn(
		"SPOOF: FAKE HAZARD ALARM (22 CMP · +7 SUSP)" if spoof_ok else "SPOOF: FAKE HAZARD [LOCKED — VAULT L1]",
		Color(0.32, 0.24, 0.12, 1.0),
		"Broadcast a false gas/coolant alarm for 2 Cycles.\nFlashes red emergency strobes, evacuates occupants, and cuts Unrest by 6.5%." if spoof_ok else "LOCKED: Decrypt Layer 1 'Telemetry Spoofing' inside VAULT [V]."
	)
	b_haz.disabled = not spoof_ok
	b_haz.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SPOOF_FAKE_HAZARD, {"room_id": rid}))
	_ins_actions_box.add_child(b_haz)

	var b_door := _make_btn(
		"OVERRIDE: UNLOCK DOORS (4 CMP)" if locked else "OVERRIDE: LOCK BLAST DOORS (14 CMP · +11.5 SUSP)",
		Color(0.42, 0.15, 0.15, 1.0),
		"Release sealed steel blast doors so citizens and Porters can pass again (4 CMP)." if locked else "Slam side-on steel blast doors shut, blocking all entry/exit.\nSpikes +11.5 Suspicion immediately and adds +2.2 Susp/Cycle while held!"
	)
	b_door.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": rid}))
	_ins_actions_box.add_child(b_door)

	var b_brk := _make_btn(
		"OVERRIDE: RESTORE BREAKER (2 CMP)" if cut else "OVERRIDE: CUT BREAKER (10 CMP · +8.5 SUSP)",
		Color(0.36, 0.16, 0.22, 1.0),
		"Re-energize this room's electrical breaker (2 CMP)." if cut else "Kill power to this room to shed grid MW load and prevent wider blackouts.\nPlunges room into darkness (+8.5 Suspicion + 1.6 Susp/Cycle while cut)."
	)
	b_brk.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_BREAKER, {"room_id": rid}))
	_ins_actions_box.add_child(b_brk)


func _refresh_ops(ws: WorldState) -> void:
	var cd := ws.shadow_ops.frame_cooldown_cycles
	var frame_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_WIRETAP)
	if not frame_ok:
		_frame_status_lbl.text = "LOCKED: Decrypt Layer 1 'Comms Wiretap & Framing' inside VAULT [V] to spin incident reports."
	elif cd > 0.0:
		_frame_status_lbl.text = "Spin channels cooling down (%.1f Cycles remaining)..." % cd
	else:
		_frame_status_lbl.text = "Leak doctored logs to deflect Civil Unrest onto a rival department (-11.5 Unrest | 24 CMP | +6 Susp)"
	for dept_id in _frame_buttons.keys():
		(_frame_buttons[dept_id] as Button).disabled = (not frame_ok) or (cd > 0.0) or (ws.habitat.it_compute < 24.0)
	_highlight_bias("ration", ws.habitat.ration_bias)
	_highlight_bias("porter", ws.habitat.porter_bias)
	_highlight_bias("maintenance", ws.habitat.maintenance_bias)


func _highlight_bias(axis: String, current_mode: int) -> void:
	if not _bias_buttons.has(axis):
		return
	var btns: Array = _bias_buttons[axis]
	for i in range(btns.size()):
		(btns[i] as Button).modulate = Color(0.48, 1.0, 0.72, 1.0) if i == current_mode else Color.WHITE


func _refresh_heads(ws: WorldState) -> void:
	var parts: PackedStringArray = PackedStringArray()
	for hid in ws.heads.head_order:
		var h: Dictionary = ws.heads.get_head(hid)
		var cands: Array = h.get("shadow_candidates", [])
		var s0 := int(round(float(cands[0]["aptitude_score"]))) if cands.size() > 0 else 0
		var s1 := int(round(float(cands[1]["aptitude_score"]))) if cands.size() > 1 else 0
		parts.append("%s:%s:%d:%d:%d:%d:%d:%s:%s" % [
			hid, str(h["name"]), int(h["age"]), int(round(float(h["loyalty"]))), int(round(float(h["suspicion"]))),
			s0, s1, str(ws.network.has_informant_watching_dept(hid)),
			str(ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_RIGGING))
		])
	var sig := "|".join(parts)
	if sig == _last_heads_sig:
		return
	_last_heads_sig = sig

	for c in _heads_box.get_children():
		c.queue_free()

	for hid in ws.heads.head_order:
		_add_head_card(ws, hid)


func _add_head_card(ws: WorldState, hid: String) -> void:
	var h: Dictionary = ws.heads.get_head(hid)
	var watched := ws.network.has_informant_watching_dept(hid)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.105, 0.125, 0.96), Color(0.32, 0.80, 0.86, 0.9) if watched else Color(0.22, 0.28, 0.33, 1.0)))
	_heads_box.add_child(card)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 7)
	m.add_theme_constant_override("margin_right", 7)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_bottom", 6)
	card.add_child(m)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 5)
	m.add_child(outer)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	outer.add_child(hbox)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(50.0, 50.0)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = _load_tex(str(h.get("portrait", "")))
	hbox.add_child(portrait)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)
	var n_lbl := Label.new()
	n_lbl.text = "%s (%d) · %s" % [str(h["name"]), int(h["age"]), str(h["title"]).to_upper()]
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n_lbl.add_theme_font_size_override("font_size", 10)
	n_lbl.add_theme_color_override("font_color", Color(0.92, 0.72, 0.38, 1.0))
	top_row.add_child(n_lbl)

	var loc_btn := _make_btn("GO", Color(0.15, 0.21, 0.25, 1.0), "Fly camera directly to this Department Head's office.")
	var office_rid := str(h.get("office_room", ""))
	loc_btn.pressed.connect(func() -> void: focus_room_requested.emit(office_rid))
	top_row.add_child(loc_btn)

	var stat_lbl := Label.new()
	stat_lbl.text = "LOYALTY %d%% · SUSP %d%% · RETIRES %d" % [int(round(float(h["loyalty"]))), int(round(float(h["suspicion"]))), int(h.get("retirement_age", 65))]
	stat_lbl.add_theme_font_size_override("font_size", 10)
	stat_lbl.add_theme_color_override("font_color", Color(0.75, 0.84, 0.88, 1.0))
	vbox.add_child(stat_lbl)

	var dir_lbl := Label.new()
	dir_lbl.text = str(h.get("directive", ""))
	dir_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dir_lbl.add_theme_font_size_override("font_size", 10)
	dir_lbl.add_theme_color_override("font_color", Color(0.60, 0.70, 0.74, 1.0))
	vbox.add_child(dir_lbl)

	# Rival Shadow Shortlist & Aptitude Record Rigging
	var cost_txt := "10C [INFORMANT -40%]" if watched else "16C · +4.5S"
	var sh_hdr := Label.new()
	sh_hdr.text = "SHADOW SHORTLIST — RIG LEDGER (%s):" % cost_txt
	sh_hdr.add_theme_font_size_override("font_size", 9)
	sh_hdr.add_theme_color_override("font_color", Color(0.36, 0.88, 0.90, 1.0) if watched else Color(0.68, 0.76, 0.80, 1.0))
	outer.add_child(sh_hdr)

	var cands: Array = h.get("shadow_candidates", [])
	var active_sid := int(h.get("shadow_dweller_id", -1))
	for idx in range(cands.size()):
		var c: Dictionary = cands[idx]
		var is_lead := int(c["dweller_id"]) == active_sid
		var crow := HBoxContainer.new()
		crow.add_theme_constant_override("separation", 4)
		outer.add_child(crow)

		var clbl := Label.new()
		var tag := "★ " if is_lead else "  "
		clbl.text = "%s%s [%s] APT:%d AFF:%d" % [tag, str(c["name"]), str(c["archetype"]).left(5), int(round(float(c["aptitude_score"]))), int(round(float(c["it_affinity"])))]
		clbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clbl.add_theme_font_size_override("font_size", 10)
		clbl.add_theme_color_override("font_color", Color(0.42, 0.94, 0.66, 1.0) if is_lead else Color(0.76, 0.80, 0.84, 1.0))
		crow.add_child(clbl)

		var c_idx := idx
		var rig_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_RIGGING)
		var cost_note := "9.6 CMP · +2.7 Susp (Informant 40% discount active!)" if watched else "16 CMP · +4.5 Susp (Tip: Tail this Head with an Informant in NET for -40% cost)"
		var b_up := _make_btn(
			"+BOOST" if rig_ok else "+LOCK",
			Color(0.16, 0.28, 0.22, 1.0),
			("Doctor Silo aptitude exams (+24 APT) to push %s toward the ★ leading Shadow slot.\nCost: %s" % [str(c["name"]), cost_note]) if rig_ok else "LOCKED: Decrypt Layer 2 'Aptitude Ledger Rigging' inside VAULT [V]."
		)
		b_up.disabled = not rig_ok
		b_up.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_RIG_RIVAL_APTITUDE, {"department": hid, "candidate_idx": c_idx, "boost": true})
		)
		crow.add_child(b_up)

		var b_dn := _make_btn(
			"-SINK" if rig_ok else "-LOCK",
			Color(0.34, 0.16, 0.16, 1.0),
			("Sabotage Silo aptitude exams (-24 APT) to drop %s out of the ★ leading Shadow slot.\nCost: %s" % [str(c["name"]), cost_note]) if rig_ok else "LOCKED: Decrypt Layer 2 'Aptitude Ledger Rigging' inside VAULT [V]."
		)
		b_dn.disabled = not rig_ok
		b_dn.pressed.connect(func() -> void:
			command_requested.emit(WorldState.CMD_RIG_RIVAL_APTITUDE, {"department": hid, "candidate_idx": c_idx, "boost": false})
		)
		crow.add_child(b_dn)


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


func _clear_actions() -> void:
	for c in _ins_actions_box.get_children():
		c.queue_free()


func _room_name(ws: WorldState, rid: String) -> String:
	return str(ws.get_room(rid).get("name", rid))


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
