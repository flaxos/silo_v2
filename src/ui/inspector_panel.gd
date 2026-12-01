class_name InspectorPanel
extends PanelContainer
## Right-side diegetic tactical Inspector & Shadow-Ops Console (560px wide shell).
## 7 tabs: INSP (I) | OPS (O) | VAULT (V) | SHAD (U) | NET (N) | HEADS (H) | DESK (T)
## Strictly read-only presentation: emits command signals for SiloStage -> WorldState.enqueue_command().

signal command_requested(cmd_type: String, payload: Dictionary)
signal focus_room_requested(room_id: String)
signal focus_dweller_requested(dweller_id: int)
signal close_requested()

const TAB_INSPECT := 0
const TAB_OPS := 1
const TAB_VAULT := 2
const TAB_SHADOW := 3
const TAB_NETWORK := 4
const TAB_HEADS := 5
const TAB_DESK := 6
const TAB_MONITOR := 7

var _active_tab: int = TAB_INSPECT
var _tab_buttons: Array[Button] = []
var _base_tips: Array[String] = []
var _tab_grid: GridContainer
var _close_btn: Button
var progressive_disclosure: bool = true

var _inspect_tab: InspectTabView
var _ops_tab: OpsTabView
var _vault_tab: VaultTabView
var _shadow_tab: ShadowTabView
var _network_tab: NetworkTabView
var _heads_tab: HeadsTabView
var _desk_tab: DeskTabView
var _monitor_tab: MonitorTabView

# Compatibility forwarding property for automated live-scene UAT assertions
var _ins_stats: RichTextLabel:
	get:
		return _inspect_tab._ins_stats if _inspect_tab != null else null


func _ready() -> void:
	custom_minimum_size = Vector2(560.0, 0.0)
	theme = SiloUITheme.build_theme()
	var sb := SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_RIVET_STEEL, 1, 3, 0, 0, 4)
	sb.border_width_left = 3
	add_theme_stylebox_override("panel", sb)
	_build_layout()
	set_tab(TAB_INSPECT)


func set_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 7)
	_inspect_tab.visible = (_active_tab == TAB_INSPECT)
	_ops_tab.visible = (_active_tab == TAB_OPS)
	_vault_tab.visible = (_active_tab == TAB_VAULT)
	_shadow_tab.visible = (_active_tab == TAB_SHADOW)
	_network_tab.visible = (_active_tab == TAB_NETWORK)
	_heads_tab.visible = (_active_tab == TAB_HEADS)
	_desk_tab.visible = (_active_tab == TAB_DESK)
	_monitor_tab.visible = (_active_tab == TAB_MONITOR)

	for i in range(_tab_buttons.size()):
		var b := _tab_buttons[i]
		if i == _active_tab:
			var active_sb := SiloUITheme.panel_style(Color(0.08, 0.22, 0.17, 0.98), SiloUITheme.COL_OK, 1, 3, 5, 4)
			active_sb.border_width_bottom = 2
			b.add_theme_stylebox_override("normal", active_sb)
			b.add_theme_stylebox_override("hover", active_sb)
			b.add_theme_color_override("font_color", Color.WHITE)
		else:
			var idle_sb := SiloUITheme.panel_style(SiloUITheme.COL_BG_INSET, SiloUITheme.COL_BORDER_STEEL, 1, 3, 5, 4)
			var hov_sb := SiloUITheme.panel_style(SiloUITheme.COL_BG_CARD, SiloUITheme.COL_AMBER_HDR, 1, 3, 5, 4)
			b.add_theme_stylebox_override("normal", idle_sb)
			b.add_theme_stylebox_override("hover", hov_sb)
			b.add_theme_color_override("font_color", SiloUITheme.COL_PROSE)


func open_monitor_channel(channel: String) -> void:
	set_tab(TAB_MONITOR)
	if _monitor_tab != null:
		_monitor_tab.set_channel(channel)


func apply_touch_layout(enabled: bool) -> void:
	if _tab_grid != null:
		_tab_grid.columns = 4 if enabled else 8
	for b in _tab_buttons:
		b.custom_minimum_size.y = 48.0 if enabled else 30.0
	if _close_btn != null:
		_close_btn.visible = enabled
		_close_btn.custom_minimum_size = Vector2(96.0 if enabled else 72.0, 48.0 if enabled else 28.0)


func set_progressive_disclosure(enabled: bool) -> void:
	progressive_disclosure = enabled


func refresh(ws: WorldState, selected_room_id: String, selected_dweller_id: int) -> void:
	_update_tab_badges(ws)
	match _active_tab:
		TAB_INSPECT:
			_inspect_tab.refresh(ws, selected_room_id, selected_dweller_id)
		TAB_OPS:
			_ops_tab.refresh(ws)
		TAB_VAULT:
			_vault_tab.refresh(ws)
		TAB_SHADOW:
			_shadow_tab.refresh(ws)
		TAB_NETWORK:
			_network_tab.refresh(ws)
		TAB_HEADS:
			_heads_tab.refresh(ws)
		TAB_DESK:
			_desk_tab.refresh(ws)
		TAB_MONITOR:
			_monitor_tab.refresh(ws)


func _update_tab_badges(ws: WorldState) -> void:
	if _tab_buttons.size() < 7:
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
	elif float(ws.network.it_shadow.get("betrayal_risk", 0.0)) >= 40.0:
		_tab_buttons[TAB_SHADOW].text = "SHAD!"
	elif ws.network.can_voluntary_succession():
		_tab_buttons[TAB_SHADOW].text = "SHAD✓"
	else:
		_tab_buttons[TAB_SHADOW].text = "SHADOW"

	var ag_n := ws.network.agitators.size()
	var net_urgent := false
	for k in ws.network.informants.keys():
		var inf: Dictionary = ws.network.informants[k]
		if bool(inf.get("owed_favor", false)) or bool(inf.get("mole_exposed", false)):
			net_urgent = true
			break
	if ag_n > 0:
		_tab_buttons[TAB_NETWORK].text = "NET(%d!)" % ag_n
	elif net_urgent:
		_tab_buttons[TAB_NETWORK].text = "NET!"
	else:
		_tab_buttons[TAB_NETWORK].text = "NET"

	_tab_buttons[TAB_HEADS].text = "HEADS!" if not ws.dynasty.active_coalition.is_empty() else "HEADS"

	var inc_st := str(ws.it_ops.active_incident.get("state", ITOperations.STATE_NONE))
	var desk_urgent: bool = (inc_st == ITOperations.STATE_ACTIVE or inc_st == ITOperations.STATE_AWAITING_FALLOUT) or (not ws.counter_esp.active_probe.is_empty()) or (not ws.dynasty.active_cold_case.is_empty()) or (ws.it_ops.get_total_neglect_fronts() >= int(ws.it_ops._cfg.get("neglect_front_threshold", 2)))
	if desk_urgent:
		_tab_buttons[TAB_DESK].text = "DESK!"
	else:
		_tab_buttons[TAB_DESK].text = "DESK"

	for idx in range(_tab_buttons.size()):
		var b := _tab_buttons[idx]
		var intro := (not progressive_disclosure) or ws.campaign.is_tab_introduced(ws, idx)
		var urgent_btn := b.text.ends_with("!") or b.text.ends_with("✓")
		b.modulate.a = 1.0 if (intro or urgent_btn or idx == _active_tab) else 0.52
		if idx < _base_tips.size():
			b.tooltip_text = _base_tips[idx] if intro else ("STAGED FOR CYCLE %d (click anytime to preview)\n" % ws.campaign.get_tab_unlock_cycle(idx) + _base_tips[idx])


func _build_layout() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)

	var drawer_bar := HBoxContainer.new()
	drawer_bar.add_theme_constant_override("separation", 6)
	root.add_child(drawer_bar)
	var d_hdr := Label.new()
	d_hdr.text = "IT WORKSTATION // CONSOLE"
	d_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_hdr.add_theme_font_override("font", SiloUITheme.sans_bold())
	d_hdr.add_theme_font_size_override("font_size", SiloUITheme.FS_H2)
	d_hdr.add_theme_color_override("font_color", SiloUITheme.COL_AMBER_HDR)
	drawer_bar.add_child(d_hdr)
	_close_btn = SiloUITheme.make_btn("CLOSE", SiloUITheme.COL_CRIT_BORDER, 28.0, SiloUITheme.FS_META, "Close workstation console drawer.")
	_close_btn.visible = SiloUITheme.touch_mode
	_close_btn.pressed.connect(func() -> void: close_requested.emit())
	drawer_bar.add_child(_close_btn)

	# 8-tab responsive grid (1 row of 8 on Desktop; 2 rows of 4 at >=48px on Touch)
	_tab_grid = GridContainer.new()
	_tab_grid.columns = 4 if SiloUITheme.touch_mode else 8
	_tab_grid.add_theme_constant_override("h_separation", 3)
	_tab_grid.add_theme_constant_override("v_separation", 4)
	root.add_child(_tab_grid)
	var tab_specs := [
		["INSP", "Inspect selected citizen or room [Hotkey: I].\nCheck CCTV/Informant visibility, wiretap rooms, or run Spoofs & Overrides.", ""],
		["OPS", "Global Shadow-Ops [Hotkey: O].\nFrame rival departments to deflect Unrest and bias Ration, Porter, and Maintenance queues.", ""],
		["VAULT", "Legacy Vault, Relics & Crises [Hotkey: V].\nManage Blackmail Dossiers, Contraband Relics, Topside Anomalies, and Security Raids.", "vault"],
		["SHAD", "IT Shadow & Succession [Hotkey: U].\nDesignate an IT Shadow, train specializations, and hand over leadership.", "shadow"],
		["NET", "Informants & Flashpoints [Hotkey: N].\nCommand Covert Informants, resolve owed favors, expose Moles, and counter Agitators.", "informant"],
		["HEADS", "Department Heads & Coalitions [Hotkey: H].\nTrack loyalty/suspicion, resolve rival coalitions, and rig Aptitude Ledgers.", ""],
		["DESK", "IT Operations Ticket Desk [Hotkey: T].\nVerify evidence channels and file or alter reports on contested department requests.", ""],
		["MON", "IT Systems Monitor [Hotkey: M].\nInspect live resource curves, production/drain drivers, root causes, and system logs.", "monitor"],
	]
	for idx in range(tab_specs.size()):
		var b := SiloUITheme.make_btn(str(tab_specs[idx][0]), SiloUITheme.COL_BORDER_STEEL, 30.0, SiloUITheme.FS_META, str(tab_specs[idx][1]), str(tab_specs[idx][2]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tab_i := idx
		b.pressed.connect(func() -> void: set_tab(tab_i))
		_tab_buttons.append(b)
		_base_tips.append(str(tab_specs[idx][1]))
		_tab_grid.add_child(b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var content_holder := VBoxContainer.new()
	content_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_holder.add_theme_constant_override("separation", 8)
	scroll.add_child(content_holder)

	_inspect_tab = InspectTabView.new()
	_inspect_tab.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	_inspect_tab.focus_room_requested.connect(func(rid: String) -> void: focus_room_requested.emit(rid))
	_inspect_tab.open_desk_requested.connect(func() -> void: set_tab(TAB_DESK))
	content_holder.add_child(_inspect_tab)

	_ops_tab = OpsTabView.new()
	_ops_tab.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	content_holder.add_child(_ops_tab)

	_vault_tab = VaultTabView.new()
	_vault_tab.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	_vault_tab.focus_room_requested.connect(func(rid: String) -> void: focus_room_requested.emit(rid))
	content_holder.add_child(_vault_tab)

	_shadow_tab = ShadowTabView.new()
	_shadow_tab.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	_shadow_tab.focus_dweller_requested.connect(func(did: int) -> void: focus_dweller_requested.emit(did))
	content_holder.add_child(_shadow_tab)

	_network_tab = NetworkTabView.new()
	_network_tab.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	_network_tab.focus_dweller_requested.connect(func(did: int) -> void: focus_dweller_requested.emit(did))
	content_holder.add_child(_network_tab)

	_heads_tab = HeadsTabView.new()
	_heads_tab.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	_heads_tab.focus_room_requested.connect(func(rid: String) -> void: focus_room_requested.emit(rid))
	content_holder.add_child(_heads_tab)

	_desk_tab = DeskTabView.new()
	_desk_tab.command_requested.connect(func(c: String, p: Dictionary) -> void: command_requested.emit(c, p))
	_desk_tab.focus_room_requested.connect(func(rid: String) -> void: focus_room_requested.emit(rid))
	_desk_tab.open_vault_requested.connect(func() -> void: set_tab(TAB_VAULT))
	content_holder.add_child(_desk_tab)

	_monitor_tab = MonitorTabView.new()
	_monitor_tab.focus_room_requested.connect(func(rid: String) -> void: focus_room_requested.emit(rid))
	content_holder.add_child(_monitor_tab)
