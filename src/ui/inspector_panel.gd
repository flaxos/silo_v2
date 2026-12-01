class_name InspectorPanel
extends PanelContainer
## Right-side diegetic tactical Inspector & Shadow-Ops Console (560px wide shell).
## 7 tabs: INSP (I) | OPS (O) | VAULT (V) | SHAD (U) | NET (N) | HEADS (H) | DESK (T)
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
const TAB_DESK := 6

var _active_tab: int = TAB_INSPECT
var _tab_buttons: Array[Button] = []

var _inspect_tab: InspectTabView
var _ops_tab: OpsTabView
var _vault_tab: VaultTabView
var _shadow_tab: ShadowTabView
var _network_tab: NetworkTabView
var _heads_tab: HeadsTabView
var _desk_tab: DeskTabView

# Compatibility forwarding property for automated live-scene UAT assertions
var _ins_stats: RichTextLabel:
	get:
		return _inspect_tab._ins_stats if _inspect_tab != null else null


func _ready() -> void:
	custom_minimum_size = Vector2(560.0, 0.0)
	theme = SiloUITheme.build_theme()
	add_theme_stylebox_override("panel", SiloUITheme.panel_style(SiloUITheme.COL_BG_DARK, SiloUITheme.COL_BORDER_STEEL, 1, 3))
	_build_layout()
	set_tab(TAB_INSPECT)


func set_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 6)
	_inspect_tab.visible = (_active_tab == TAB_INSPECT)
	_ops_tab.visible = (_active_tab == TAB_OPS)
	_vault_tab.visible = (_active_tab == TAB_VAULT)
	_shadow_tab.visible = (_active_tab == TAB_SHADOW)
	_network_tab.visible = (_active_tab == TAB_NETWORK)
	_heads_tab.visible = (_active_tab == TAB_HEADS)
	_desk_tab.visible = (_active_tab == TAB_DESK)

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

	# 7-tab selector strip (540px inner width -> 7 tabs >= 12px)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	root.add_child(tabs)
	var tab_specs := [
		["INSP", "Inspect selected citizen or room [Hotkey: I].\nCheck CCTV/Informant visibility, wiretap rooms, or run Spoofs & Overrides."],
		["OPS", "Global Shadow-Ops [Hotkey: O].\nFrame rival departments to deflect Unrest and bias Ration, Porter, and Maintenance queues."],
		["VAULT", "Legacy Vault, Relics & Crises [Hotkey: V].\nCoerce/Leak/Bury Blackmail Dossiers, Plant/Barter Contraband Relics, resolve Topside Feed anomalies, and survive Security Raids."],
		["SHAD", "IT Shadow & Succession [Hotkey: U].\nBrowse all 800+ citizens, train your IT Shadow, grant Legacy Vault access, and hand over leadership."],
		["NET", "Informants & Flashpoints [Hotkey: N].\nCommand recruited Informants and counter Emergent Agitators & Whistleblowers."],
		["HEADS", "Department Heads & Rival Shadows [Hotkey: H].\nTrack loyalty/suspicion and rig Aptitude Ledgers to flip rival department heirs."],
		["DESK", "IT Operations Ticket Desk [Hotkey: T].\nVerify evidence channels and file or alter reports on contested department requests."],
	]
	for idx in range(tab_specs.size()):
		var b := SiloUITheme.make_btn(str(tab_specs[idx][0]), SiloUITheme.COL_BORDER_STEEL, 30.0, SiloUITheme.FS_META, str(tab_specs[idx][1]))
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
