class_name OpsTabView
extends VBoxContainer
## OPS [O] Global Shadow-Ops Tab (Frame/Spin Incident Report & Algorithmic Bias).
## Uses SiloUITheme >= 12px typography, framed cards, semantic BBCode, and active bias overhead badge.

signal command_requested(cmd_type: String, payload: Dictionary)

var _frame_status_rt: RichTextLabel
var _frame_buttons: Dictionary = {}
var _bias_status_rt: RichTextLabel
var _bias_buttons: Dictionary = {}
var _spine_logistics_rt: RichTextLabel
var _power_grid_rt: RichTextLabel
var _tier_buttons: Dictionary = {}
var _overclock_btn: Button


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_build_ui()


func _build_ui() -> void:
	var intro := Label.new()
	intro.text = "Spin incident reports to deflect Civil Unrest onto rivals, and bias Silo allocation algorithms."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_override("font", SiloUITheme.sans_regular())
	intro.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
	intro.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
	add_child(intro)

	# Card 1: Frame / Spin Incident Report
	var frame_card := SiloUITheme.make_card(SiloUITheme.COL_AMBER_HDR, SiloUITheme.COL_BG_CARD)
	add_child(frame_card)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 8)
	frame_card.add_child(fv)
	fv.add_child(SiloUITheme.make_section_header("⚑", "Frame / Spin Incident Report", SiloUITheme.COL_AMBER_HDR))

	_frame_status_rt = SiloUITheme.make_rich(SiloUITheme.FS_BODY)
	fv.add_child(_frame_status_rt)

	var frame_grid := GridContainer.new()
	frame_grid.columns = 2
	frame_grid.add_theme_constant_override("h_separation", 6)
	frame_grid.add_theme_constant_override("v_separation", 6)
	fv.add_child(frame_grid)

	for pair in [
		["council", "BLAME COUNCIL", "Leak doctored logs blaming the Council for shortages.\nEffect: -11.5 Civil Unrest & seeds anti-Council rumors (24 CMP · +6 Susp · -14 Mayor Loyalty)."],
		["engineering", "BLAME ENGINEERING", "Spin active wear & brownouts as Engineering negligence.\nEffect: -11.5 Civil Unrest & spreads Engineering rumors (24 CMP · +6 Susp · -14 Eng Loyalty)."],
		["security", "BLAME SECURITY", "Leak fabricated night-sweep memos blaming Security.\nEffect: -11.5 Civil Unrest & shifts heat to Security (24 CMP · +6 Susp · -14 Sec Loyalty)."],
		["deep_labor", "BLAME DEEP LABOR", "Pin line failures on Down-Deep sabotage rumors.\nEffect: -11.5 Civil Unrest & divides workers (24 CMP · +6 Susp · -14 Deep Labor Loyalty)."],
	]:
		var dept_id: String = pair[0]
		var btn := SiloUITheme.make_btn(pair[1], SiloUITheme.COL_WARN, 32.0, SiloUITheme.FS_BODY, pair[2])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_FRAME_DEPARTMENT, {"department": dept_id}))
		_frame_buttons[dept_id] = btn
		frame_grid.add_child(btn)

	# Card 2: Algorithmic Bias
	var bias_card := SiloUITheme.make_card(SiloUITheme.COL_OK, SiloUITheme.COL_BG_CARD)
	add_child(bias_card)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	bias_card.add_child(bv)
	bv.add_child(SiloUITheme.make_section_header("⚙", "Algorithmic Bias (10 CMP · +2.5 Susp)", SiloUITheme.COL_OK))

	_bias_status_rt = SiloUITheme.make_rich(SiloUITheme.FS_META)
	bv.add_child(_bias_status_rt)

	var bias_specs := [
		["ration", "RATION LEDGER WEIGHT", ["BALANCED", "FAVOR CROWN", "FAVOR DEEP"], [
			"Distribute rations evenly across Crown, Mids, and Deep (0 ongoing Suspicion).",
			"Divert rations upward: pleases Council & Crown, starves Deep (+1.1 Susp/Cycle while skewed).",
			"Divert rations downward: calms Deep Labor & boosts Deep morale, angers Council (+1.1 Susp/Cycle).",
		]],
		["porter", "PORTER DISPATCH PRIORITY", ["BALANCED", "SPARE PARTS", "RATIONS", "REST ROTATE"], [
			"Porters balance cargo hauls across Spare Parts & Rations (0 ongoing Suspicion).",
			"Route Spine Porters onto Parts stops: +45% Parts yield & faster Engineering repairs (+1.1 Susp/Cycle; builds Fatigue).",
			"Route Spine Porters onto Canteen/Farm stops: boosts Silo Rations delivery (+1.1 Susp/Cycle; builds Fatigue).",
			"Stand-down shift rotation on The Spine: recovers Porter Fatigue rapidly (-18%/Cycle) with 0 Suspicion cost.",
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
		lbl.add_theme_font_override("font", SiloUITheme.sans_bold())
		lbl.add_theme_font_size_override("font_size", SiloUITheme.FS_META)
		lbl.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)
		bv.add_child(lbl)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		bv.add_child(row)
		var btns: Array[Button] = []
		var labels: Array = spec[2]
		var tips: Array = spec[3]
		for m in range(labels.size()):
			var mode_i := m
			var b := SiloUITheme.make_btn(str(labels[m]), SiloUITheme.COL_BORDER_STEEL, 30.0, SiloUITheme.FS_META, str(tips[m]))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_SET_ALGO_BIAS, {"axis": axis, "mode": mode_i}))
			btns.append(b)
			row.add_child(b)
		_bias_buttons[axis] = btns
		if axis == "porter":
			_spine_logistics_rt = SiloUITheme.make_rich(SiloUITheme.FS_META)
			bv.add_child(_spine_logistics_rt)

	# Card 3: Sub-Sector Tier Power Breakers & IT Core Overclock
	var pwr_card := SiloUITheme.make_card(SiloUITheme.COL_WARN, SiloUITheme.COL_BG_CARD)
	add_child(pwr_card)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	pwr_card.add_child(pv)
	pv.add_child(SiloUITheme.make_section_header("⚡", "Sub-Sector Breakers & IT Overclock", SiloUITheme.COL_WARN))

	_power_grid_rt = SiloUITheme.make_rich(SiloUITheme.FS_META)
	pv.add_child(_power_grid_rt)

	for tspec in [
		["crown_nonessential", "CROWN NON-ESSENTIAL (L01–L02)", "Shed Crown Cafeteria & Upper Hab bays (4 CMP · +2% Susp; drains Council Loyalty while cut)."],
		["mid_hab", "MID-DECK HOUSING (L03–L05)", "Shed Mid residential bays (4 CMP · +2% Susp; drains Medical Loyalty while cut)."],
		["deep_dorms", "DEEP WORKER DORMS (L07–L08)", "Shed Deep dorms & mess hall (4 CMP · +2% Susp; drains Deep Labor Loyalty while cut)."],
	]:
		var tkey: String = tspec[0]
		var tb := SiloUITheme.make_btn(str(tspec[1]), SiloUITheme.COL_WARN, 30.0, SiloUITheme.FS_META, str(tspec[2]))
		tb.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": tkey}))
		_tier_buttons[tkey] = tb
		pv.add_child(tb)

	_overclock_btn = SiloUITheme.make_btn(
		"ARM IT CORE OVERCLOCK (2 CMP)",
		SiloUITheme.COL_INTEL, 32.0, SiloUITheme.FS_META,
		"Consume >=12 MW surplus grid power for +35% Compute regeneration at +1.8 Susp/Cycle and 1.85x IT Core wear."
	)
	_overclock_btn.pressed.connect(func() -> void: command_requested.emit(WorldState.CMD_TOGGLE_IT_OVERCLOCK, {}))
	pv.add_child(_overclock_btn)


func refresh(ws: WorldState) -> void:
	if ws == null:
		return
	var cd := ws.shadow_ops.frame_cooldown_cycles
	var frame_ok := ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_WIRETAP)
	if not frame_ok:
		_frame_status_rt.text = "%s Decrypt Layer 1 'Comms Wiretap & Framing' inside VAULT [V] to spin incident reports." % SiloUITheme.bb_badge("LOCKED", SiloUITheme.HEX_CRIT)
	elif cd > 0.0:
		_frame_status_rt.text = "%s Spin channels cooling down ([b][color=%s]%.1f Cycles[/color][/b] remaining)." % [
			SiloUITheme.bb_badge("COOLDOWN", SiloUITheme.HEX_WARN), SiloUITheme.HEX_WARN, cd,
		]
	else:
		_frame_status_rt.text = "Leak doctored logs to deflect unrest: [b][color=%s]-11.5 Unrest[/color][/b] · [b][color=%s]24 CMP[/color][/b] · [b][color=%s]+6 Susp[/color][/b]" % [
			SiloUITheme.HEX_OK, SiloUITheme.HEX_INTEL, SiloUITheme.HEX_WARN,
		]

	for dept_id in _frame_buttons.keys():
		(_frame_buttons[dept_id] as Button).disabled = (not frame_ok) or (cd > 0.0) or (ws.habitat.it_compute < 24.0)

	var skewed_n := 0
	for m in [ws.habitat.ration_bias, ws.habitat.porter_bias, ws.habitat.maintenance_bias]:
		if m == HabitatSim.BIAS_A or m == HabitatSim.BIAS_B:
			skewed_n += 1
	if skewed_n == 0:
		_bias_status_rt.text = "%s %s" % [
			SiloUITheme.bb_badge("ALL BALANCED", SiloUITheme.HEX_OK),
			"[color=%s]0.0 Susp/Cycle overhead[/color]" % SiloUITheme.HEX_MUTED,
		]
	else:
		var badge_hex := SiloUITheme.HEX_CRIT if skewed_n >= 2 else SiloUITheme.HEX_WARN
		_bias_status_rt.text = "%s [b][color=%s]+%.1f Susp/Cycle[/color][/b] [color=%s]ongoing overhead[/color]" % [
			SiloUITheme.bb_badge("%d AXIS SKEWED" % skewed_n, badge_hex),
			badge_hex, float(skewed_n) * 1.1, SiloUITheme.HEX_MUTED,
		]

	_highlight_bias("ration", ws.habitat.ration_bias)
	_highlight_bias("porter", ws.habitat.porter_bias)
	_highlight_bias("maintenance", ws.habitat.maintenance_bias)

	var cong := ws.habitat.spine_congestion_pct
	var fat := ws.habitat.porter_fatigue_pct
	var throttled := fat >= float(ws.habitat._cfg_5b.get("spine_logistics", {}).get("high_fatigue_threshold", 65.0))
	var fat_badge := SiloUITheme.bb_badge("THROTTLED -35%" if throttled else ("RECOVERING" if ws.habitat.porter_bias == HabitatSim.BIAS_REST else "NOMINAL"), SiloUITheme.HEX_CRIT if throttled else (SiloUITheme.HEX_INTEL if ws.habitat.porter_bias == HabitatSim.BIAS_REST else SiloUITheme.HEX_OK))
	_spine_logistics_rt.text = "%s  %s  %s" % [
		SiloUITheme.bb_kv("SPINE CONGESTION", "%d%%" % int(round(cong)), SiloUITheme.metric_hex(cong, false)),
		SiloUITheme.bb_kv("PORTER FATIGUE", "%d%%" % int(round(fat)), SiloUITheme.metric_hex(fat, false)),
		fat_badge,
	]

	var min_surplus := float(ws.habitat._cfg_5b.get("it_overclock", {}).get("min_surplus_mw", 6.0))
	var margin := ws.habitat.power_output_mw - ws.habitat.power_demand_mw
	var m_hex := SiloUITheme.HEX_OK if margin >= min_surplus else (SiloUITheme.HEX_WARN if margin >= 0.0 else SiloUITheme.HEX_CRIT)
	var oc_tag := SiloUITheme.bb_badge("OC ACTIVE (+35% Compute)", SiloUITheme.HEX_INTEL) if ws.habitat.overclock_active_now else (
		SiloUITheme.bb_badge("OVERCLOCK ARMED (LOW MW)", SiloUITheme.HEX_WARN) if ws.habitat.it_overclock_enabled else SiloUITheme.bb_badge("OVERCLOCK OFF", SiloUITheme.HEX_MUTED)
	)
	_power_grid_rt.text = "%s · %s\n%s %s" % [
		SiloUITheme.bb_kv("GRID", "%.0f / %.0f MW" % [ws.habitat.power_output_mw, ws.habitat.power_demand_mw], m_hex),
		SiloUITheme.bb_kv("MARGIN", "%+.0f MW" % margin, m_hex),
		SiloUITheme.bb_kv("CORE", "", SiloUITheme.HEX_PROSE),
		oc_tag,
	]

	var tiers_cfg: Dictionary = ws.habitat._cfg_5b.get("tier_breakers", {}).get("tiers", {})
	for tkey in _tier_buttons.keys():
		var tb := _tier_buttons[tkey] as Button
		var spec: Dictionary = tiers_cfg.get(str(tkey), {})
		var lbl_name := str(spec.get("label", tkey))
		var is_cut := bool(ws.habitat.tier_breakers_cut.get(tkey, false))
		tb.text = "[BLACKOUT] RESTORE %s (2 Compute)" % lbl_name if is_cut else "[ENERGIZED] CUT %s (4 Comp · +2%% Susp)" % lbl_name
		var accent := SiloUITheme.COL_CRIT_BORDER if is_cut else SiloUITheme.COL_WARN
		var fill := Color(accent.r * 0.25, accent.g * 0.25, accent.b * 0.25, 0.96) if is_cut else SiloUITheme.COL_BG_INSET
		tb.add_theme_stylebox_override("normal", SiloUITheme.panel_style(fill, accent, 1, 3, 7, 4))
		tb.disabled = ws.habitat.it_compute < (2.0 if is_cut else 4.0)

	_overclock_btn.text = "DISENGAGE IT CORE OVERCLOCK (2 Compute)" if ws.habitat.it_overclock_enabled else "ARM IT CORE OVERCLOCK (2 Compute · >=%d MW)" % int(round(min_surplus))
	_overclock_btn.tooltip_text = "Consume >=%d MW surplus grid power for +35%% Compute regeneration at +1.8 Susp/Cycle and 1.85x IT Core wear." % int(round(min_surplus))
	_overclock_btn.disabled = ws.habitat.it_compute < 2.0


func _highlight_bias(axis: String, current_mode: int) -> void:
	if not _bias_buttons.has(axis):
		return
	var btns: Array = _bias_buttons[axis]
	for i in range(btns.size()):
		var b := btns[i] as Button
		var active := (i == current_mode)
		if active:
			var accent := SiloUITheme.COL_OK if i == 0 else (SiloUITheme.COL_INTEL if i == HabitatSim.BIAS_REST else SiloUITheme.COL_WARN)
			var fill := Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.24, 0.98)
			b.add_theme_stylebox_override("normal", SiloUITheme.panel_style(fill, accent, 1, 3, 7, 4))
			b.add_theme_stylebox_override("hover", SiloUITheme.panel_style(fill.lightened(0.12), accent, 1, 3, 7, 4))
			b.add_theme_color_override("font_color", Color.WHITE)
		else:
			b.add_theme_stylebox_override("normal", SiloUITheme.panel_style(SiloUITheme.COL_BG_INSET, SiloUITheme.COL_BORDER_STEEL, 1, 3, 7, 4))
			b.add_theme_stylebox_override("hover", SiloUITheme.panel_style(SiloUITheme.COL_BG_CARD, SiloUITheme.COL_AMBER_HDR, 1, 3, 7, 4))
			b.add_theme_color_override("font_color", SiloUITheme.COL_MUTED)
