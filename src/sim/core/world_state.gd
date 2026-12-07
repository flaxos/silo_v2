class_name WorldState
extends RefCounted
## Authoritative root state container for SILO v2 (SceneTree-independent).
## Sprint 1 scope: deterministic RNG, Watch Cycles clock, CommandBus, 10-level rooms,
## flat-array DwellerStore (500-1,200 citizens), 5 Department Heads, 5-resource HabitatSim,
## and the first 4 Shadow-Ops levers.

const POWER_POWERED := "powered"
const POWER_BROWNOUT := "brownout"
const POWER_BLACKOUT := "blackout"
const POWER_EMERGENCY := "emergency"

const POWER_ORDER: Array[String] = [
	POWER_POWERED,
	POWER_BROWNOUT,
	POWER_BLACKOUT,
	POWER_EMERGENCY,
]

# Core Commands
const CMD_SET_ROOM_POWER := "set_room_power"
const CMD_CYCLE_ROOM_POWER := "cycle_room_power"
const CMD_SET_ALL_ROOMS_POWER := "set_all_rooms_power"
const CMD_SET_CLOCK_SPEED := "set_clock_speed"
const CMD_TOGGLE_PAUSE := "toggle_pause"

# Sprint 1 Shadow-Ops Commands
const CMD_SPOOF_MASK_FAULT := "spoof_mask_fault"
const CMD_SPOOF_FAKE_HAZARD := "spoof_fake_hazard"
const CMD_FRAME_DEPARTMENT := "frame_department"
const CMD_SET_ALGO_BIAS := "set_algo_bias"
const CMD_TOGGLE_DOOR_LOCK := "toggle_door_lock"
const CMD_TOGGLE_BREAKER := "toggle_breaker"
const CMD_TOGGLE_BADGE := "toggle_badge"

# Sprint 2 Shadows, Succession, Informants & Agitators Commands
const CMD_DESIGNATE_IT_SHADOW := "designate_it_shadow"
const CMD_SET_SHADOW_TASK := "set_shadow_task"
const CMD_GRANT_VAULT_ACCESS := "grant_vault_access"
const CMD_TRIGGER_SUCCESSION := "trigger_succession"
const CMD_ACK_HANDOVER := "ack_handover"
const CMD_RIG_RIVAL_APTITUDE := "rig_rival_aptitude"
const CMD_RECRUIT_INFORMANT := "recruit_informant"
const CMD_ORDER_INFORMANT := "order_informant"
const CMD_DISMISS_INFORMANT := "dismiss_informant"
const CMD_COUNTER_AGITATOR := "counter_agitator"

# Sprint 3 Smoke & Mirrors Chains, Legacy Vault, Relics & Topside Feed Commands
const CMD_WIRETAP_ROOM := "wiretap_room"
const CMD_VAULT_DOSSIER_ACTION := "vault_dossier_action"
const CMD_RELIC_ACTION := "relic_action"
const CMD_RESOLVE_TOPSIDE := "resolve_topside"

# Sprint 4 Campaign, Protocol Decryption, Endless Handoff & Save/Load Commands
const CMD_DECRYPT_PROTOCOL := "decrypt_protocol"
const CMD_CONTINUE_ENDLESS := "continue_endless"
const CMD_SAVE_SNAPSHOT := "save_snapshot"
const CMD_LOAD_SNAPSHOT := "load_snapshot"

# Sprint 5 Vertical Slice: Mediated Surveillance & Contested Shipment Commands
const CMD_REPAIR_CCTV_RELAY := "repair_cctv_relay"
const CMD_INCIDENT_CHECK_EVIDENCE := "incident_check_evidence"
const CMD_INCIDENT_FILE_REPORT := "incident_file_report"
const CMD_INCIDENT_HOLD := "incident_hold"
const CMD_DISMISS_OPENING_PROMPT := "dismiss_opening_prompt"

# Sprint 5B: Logistics, Tier Breakers, IT Overclock & Counter-Espionage Commands
const CMD_TOGGLE_TIER_BREAKER := "toggle_tier_breaker"
const CMD_TOGGLE_IT_OVERCLOCK := "toggle_it_overclock"
const CMD_COUNTER_AUDIT_PROBE := "counter_audit_probe"
const CMD_CANCEL_WIRETAP := "cancel_wiretap"

# Sprint 6: Generational Memory, Coalitions, Shadow Loyalty & Mole Hunt Commands
const CMD_RESOLVE_COLD_CASE := "resolve_cold_case"
const CMD_RESOLVE_COALITION := "resolve_coalition"
const CMD_MANAGE_SHADOW_LOYALTY := "manage_shadow_loyalty"
const CMD_FULFILL_INFORMANT_FAVOR := "fulfill_informant_favor"
const CMD_AUDIT_INFORMANT := "audit_informant"
const CMD_STING_MOLE := "sting_mole"

# Sprint 7B: Smart Auto-Pause & Named/Rolling/Ironman Save Commands
const CMD_SET_AUTO_PAUSE := "set_auto_pause"
const CMD_SAVE_NAMED_SLOT := "save_named_slot"
const CMD_LOAD_NAMED_SLOT := "load_named_slot"
const CMD_SET_AUTOSAVE := "set_autosave"

# V3-1 & V3-2: Systemic Equipment, Power Breaker, Data Trunk, Knowledge & Role Authority Commands (ADR-032, ADR-034)
const CMD_TOGGLE_EQUIP_BREAKER := "toggle_equip_breaker"
const CMD_SET_EQUIP_ISOLATED := "set_equip_isolated"
const CMD_REPAIR_EQUIP_COMPONENT := "repair_equip_component"
const CMD_INJECT_COMP_WEAR := "inject_comp_wear"
const CMD_SET_TACTICAL_SLOWMO := "set_tactical_slowmo"
const CMD_REPAIR_DATA_RELAY := "repair_data_relay"
const CMD_FILE_IT_DISCLOSURE := "file_it_disclosure"
const CMD_QUERY_INFORMANT := "query_informant"
const CMD_DISPATCH_ENG_INSPECT := "dispatch_eng_inspect"
const CMD_REQUEST_ENG_POWER := "request_eng_power"
const CMD_DISPATCH_HAUL_PART := "dispatch_haul_part"
const CMD_DISPATCH_REPAIR_JOB := "dispatch_repair_job"
const CMD_CANCEL_WORK_JOB := "cancel_work_job"
const CMD_SET_STANDING_POLICY := "set_standing_policy"
# V3-7: Water Valve Isolation & Quartermaster Role #3 (Supply & Logistics) Commands (ADR-045)
const CMD_TOGGLE_FLUID_VALVE := "toggle_fluid_valve"
const CMD_QM_SET_RESERVE_QUOTA := "qm_set_reserve_quota"
const CMD_QM_ASSIGN_SQUAD := "qm_assign_squad"
const CMD_QM_SET_PRIORITY_LANE := "qm_set_priority_lane"
const CMD_QM_CRAFT_ITEM := "qm_craft_item"
const CMD_QM_DISPATCH_RATIONS := "qm_dispatch_rations"

const FIXED_STEP_SECONDS := 0.20 # 5 Hz fixed simulation tick (frame-rate & speed invariant; CrowdRenderer interpolates per frame)
const MAX_FIXED_STEPS_PER_CALL := 256

var rng: SeededRandom
var clock: SimClock
var command_bus: CommandBus
var dwellers: DwellerStore
var heads: DepartmentHeads
var habitat: HabitatSim
var shadow_ops: ShadowOps
var network: ShadowNetwork
var vault: VaultAndCrises
var campaign: CampaignDirector
var it_ops: ITOperations
var counter_esp: CounterEspionage
var dynasty: DynastyPolitics
var telemetry: TelemetryMonitor
var auto_pause: AutoPauseRules

# V3-1 / V3-2 Systemic Blueprint, Network, Epistemic & Role Stores (active when blueprint_mode == true)
var blueprint_mode: bool = false
var dev_lab_enabled: bool = false
var active_role_id: String = "it"
var active_scenario_id: String = ""
var active_blueprint: Dictionary = {}
var catalog: EquipmentCatalog
var resolver: BlueprintResolver
var equipment: EquipmentStore
var power_net: PowerNetworkSim
var fluid_net: FluidNetworkSim
var atmosphere: RoomAtmosphereSim
var data_net: DataNetworkSim
var logistics: LogisticsSim
var quartermaster: QuartermasterState
var causal_log: CausalEventLog
var knowledge: KnowledgeStore
var dept_ai: DeptAIController
var standing_policies: StandingPolicies
var sys_campaign: SystemicCampaign
var survival_report: SurvivalReport
var systemic_inventory: Dictionary = {} # item_id -> int
var last_repair_feedback: Dictionary = {}
var last_signal_traces: Array[Dictionary] = []
var eng_standing: float = 75.0

var silo_name: String = "SILO-09"
var scenario_seed: int = 1337
var difficulty_id: String = "director"
var population_target: int = 800
var ironman_mode: bool = false
var autosave_enabled: bool = false
var _last_autosave_cycle: int = 0
var rooms: Dictionary = {} # room_id -> Dictionary
var room_order: Array[String] = []
var tick_count: int = 0
var live_sim_enabled: bool = false
var sim_accumulator: float = 0.0

# Reusable scratch packed arrays for zero-allocation hot-loop calls into DwellerStore
var _room_locked_buf: PackedByteArray = PackedByteArray()
var _room_hazard_buf: PackedByteArray = PackedByteArray()
var _room_power_buf: PackedByteArray = PackedByteArray()
var _alert_cb: Callable


func _init(seed_value: int = 1337) -> void:
	scenario_seed = seed_value
	rng = SeededRandom.new(seed_value)
	clock = SimClock.new()
	command_bus = CommandBus.new()
	dwellers = DwellerStore.new()
	heads = DepartmentHeads.new()
	habitat = HabitatSim.new()
	shadow_ops = ShadowOps.new()
	network = ShadowNetwork.new()
	vault = VaultAndCrises.new()
	campaign = CampaignDirector.new()
	it_ops = ITOperations.new()
	counter_esp = CounterEspionage.new()
	dynasty = DynastyPolitics.new()
	telemetry = TelemetryMonitor.new()
	auto_pause = AutoPauseRules.new()
	resolver = BlueprintResolver.new()
	equipment = EquipmentStore.new()
	power_net = PowerNetworkSim.new()
	fluid_net = FluidNetworkSim.new()
	atmosphere = RoomAtmosphereSim.new()
	data_net = DataNetworkSim.new()
	logistics = LogisticsSim.new()
	quartermaster = QuartermasterState.new()
	causal_log = CausalEventLog.new()
	knowledge = KnowledgeStore.new()
	dept_ai = DeptAIController.new()
	standing_policies = StandingPolicies.new()
	sys_campaign = SystemicCampaign.new()
	survival_report = SurvivalReport.new()
	_alert_cb = Callable(self, "_push_sim_alert")
	_register_default_handlers()


func _push_sim_alert(sev: String, title: String, detail: String, rid: String) -> void:
	shadow_ops.push_alert(clock.format_label(), sev, title, detail, rid)


func _register_default_handlers() -> void:
	command_bus.register_handler(CMD_SET_ROOM_POWER, _handle_set_room_power)
	command_bus.register_handler(CMD_CYCLE_ROOM_POWER, _handle_cycle_room_power)
	command_bus.register_handler(CMD_SET_ALL_ROOMS_POWER, _handle_set_all_rooms_power)
	command_bus.register_handler(CMD_SET_CLOCK_SPEED, _handle_set_clock_speed)
	command_bus.register_handler(CMD_TOGGLE_PAUSE, _handle_toggle_pause)
	command_bus.register_handler(CMD_SPOOF_MASK_FAULT, _handle_spoof_mask_fault)
	command_bus.register_handler(CMD_SPOOF_FAKE_HAZARD, _handle_spoof_fake_hazard)
	command_bus.register_handler(CMD_FRAME_DEPARTMENT, _handle_frame_department)
	command_bus.register_handler(CMD_SET_ALGO_BIAS, _handle_set_algo_bias)
	command_bus.register_handler(CMD_TOGGLE_DOOR_LOCK, _handle_toggle_door_lock)
	command_bus.register_handler(CMD_TOGGLE_BREAKER, _handle_toggle_breaker)
	command_bus.register_handler(CMD_TOGGLE_BADGE, _handle_toggle_badge)
	command_bus.register_handler(CMD_DESIGNATE_IT_SHADOW, _handle_designate_it_shadow)
	command_bus.register_handler(CMD_SET_SHADOW_TASK, _handle_set_shadow_task)
	command_bus.register_handler(CMD_GRANT_VAULT_ACCESS, _handle_grant_vault_access)
	command_bus.register_handler(CMD_TRIGGER_SUCCESSION, _handle_trigger_succession)
	command_bus.register_handler(CMD_ACK_HANDOVER, _handle_ack_handover)
	command_bus.register_handler(CMD_RIG_RIVAL_APTITUDE, _handle_rig_rival_aptitude)
	command_bus.register_handler(CMD_RECRUIT_INFORMANT, _handle_recruit_informant)
	command_bus.register_handler(CMD_ORDER_INFORMANT, _handle_order_informant)
	command_bus.register_handler(CMD_DISMISS_INFORMANT, _handle_dismiss_informant)
	command_bus.register_handler(CMD_COUNTER_AGITATOR, _handle_counter_agitator)
	command_bus.register_handler(CMD_WIRETAP_ROOM, _handle_wiretap_room)
	command_bus.register_handler(CMD_VAULT_DOSSIER_ACTION, _handle_vault_dossier_action)
	command_bus.register_handler(CMD_RELIC_ACTION, _handle_relic_action)
	command_bus.register_handler(CMD_RESOLVE_TOPSIDE, _handle_resolve_topside)
	command_bus.register_handler(CMD_DECRYPT_PROTOCOL, _handle_decrypt_protocol)
	command_bus.register_handler(CMD_CONTINUE_ENDLESS, _handle_continue_endless)
	command_bus.register_handler(CMD_SAVE_SNAPSHOT, _handle_save_snapshot)
	command_bus.register_handler(CMD_LOAD_SNAPSHOT, _handle_load_snapshot)
	command_bus.register_handler(CMD_REPAIR_CCTV_RELAY, _handle_repair_cctv_relay)
	command_bus.register_handler(CMD_INCIDENT_CHECK_EVIDENCE, _handle_incident_check_evidence)
	command_bus.register_handler(CMD_INCIDENT_FILE_REPORT, _handle_incident_file_report)
	command_bus.register_handler(CMD_INCIDENT_HOLD, _handle_incident_hold)
	command_bus.register_handler(CMD_DISMISS_OPENING_PROMPT, _handle_dismiss_opening_prompt)
	command_bus.register_handler(CMD_TOGGLE_TIER_BREAKER, _handle_toggle_tier_breaker)
	command_bus.register_handler(CMD_TOGGLE_IT_OVERCLOCK, _handle_toggle_it_overclock)
	command_bus.register_handler(CMD_COUNTER_AUDIT_PROBE, _handle_counter_audit_probe)
	command_bus.register_handler(CMD_CANCEL_WIRETAP, _handle_cancel_wiretap)
	command_bus.register_handler(CMD_RESOLVE_COLD_CASE, _handle_resolve_cold_case)
	command_bus.register_handler(CMD_RESOLVE_COALITION, _handle_resolve_coalition)
	command_bus.register_handler(CMD_MANAGE_SHADOW_LOYALTY, _handle_manage_shadow_loyalty)
	command_bus.register_handler(CMD_FULFILL_INFORMANT_FAVOR, _handle_fulfill_informant_favor)
	command_bus.register_handler(CMD_AUDIT_INFORMANT, _handle_audit_informant)
	command_bus.register_handler(CMD_STING_MOLE, _handle_sting_mole)
	command_bus.register_handler(CMD_SET_AUTO_PAUSE, _handle_set_auto_pause)
	command_bus.register_handler(CMD_SAVE_NAMED_SLOT, _handle_save_named_slot)
	command_bus.register_handler(CMD_LOAD_NAMED_SLOT, _handle_load_named_slot)
	command_bus.register_handler(CMD_SET_AUTOSAVE, _handle_set_autosave)
	command_bus.register_handler(CMD_TOGGLE_EQUIP_BREAKER, _handle_toggle_equip_breaker)
	command_bus.register_handler(CMD_SET_EQUIP_ISOLATED, _handle_set_equip_isolated)
	command_bus.register_handler(CMD_REPAIR_EQUIP_COMPONENT, _handle_repair_equip_component)
	command_bus.register_handler(CMD_INJECT_COMP_WEAR, _handle_inject_comp_wear)
	command_bus.register_handler(CMD_SET_TACTICAL_SLOWMO, _handle_set_tactical_slowmo)
	command_bus.register_handler(CMD_REPAIR_DATA_RELAY, _handle_repair_data_relay)
	command_bus.register_handler(CMD_FILE_IT_DISCLOSURE, _handle_file_it_disclosure)
	command_bus.register_handler(CMD_QUERY_INFORMANT, _handle_query_informant)
	command_bus.register_handler(CMD_DISPATCH_ENG_INSPECT, _handle_dispatch_eng_inspect)
	command_bus.register_handler(CMD_REQUEST_ENG_POWER, _handle_request_eng_power)
	command_bus.register_handler(CMD_DISPATCH_HAUL_PART, _handle_dispatch_haul_part)
	command_bus.register_handler(CMD_DISPATCH_REPAIR_JOB, _handle_dispatch_repair_job)
	command_bus.register_handler(CMD_CANCEL_WORK_JOB, _handle_cancel_work_job)
	command_bus.register_handler(CMD_SET_STANDING_POLICY, _handle_set_standing_policy)
	command_bus.register_handler(CMD_TOGGLE_FLUID_VALVE, _handle_toggle_fluid_valve)
	command_bus.register_handler(CMD_QM_SET_RESERVE_QUOTA, _handle_qm_set_reserve_quota)
	command_bus.register_handler(CMD_QM_ASSIGN_SQUAD, _handle_qm_assign_squad)
	command_bus.register_handler(CMD_QM_SET_PRIORITY_LANE, _handle_qm_set_priority_lane)
	command_bus.register_handler(CMD_QM_CRAFT_ITEM, _handle_qm_craft_item)
	command_bus.register_handler(CMD_QM_DISPATCH_RATIONS, _handle_qm_dispatch_rations)

	# V3-2..V3-7 Strict Role Authority Permission Specs (ADR-034, ADR-045 — active when blueprint_mode == true)
	command_bus.register_permission(CMD_TOGGLE_EQUIP_BREAKER, ["engineering", "architect", "dev_lab"])
	command_bus.register_permission(CMD_TOGGLE_FLUID_VALVE, ["engineering", "architect", "dev_lab"])
	command_bus.register_permission(CMD_SET_EQUIP_ISOLATED, ["engineering", "architect", "dev_lab"])
	command_bus.register_permission(CMD_REPAIR_EQUIP_COMPONENT, ["engineering", "architect", "dev_lab"])
	command_bus.register_permission(CMD_DISPATCH_ENG_INSPECT, ["engineering", "dev_lab"])
	command_bus.register_permission(CMD_DISPATCH_HAUL_PART, ["engineering", "quartermaster", "architect", "dev_lab"])
	command_bus.register_permission(CMD_DISPATCH_REPAIR_JOB, ["engineering", "architect", "dev_lab"])
	command_bus.register_permission(CMD_CANCEL_WORK_JOB, ["engineering", "quartermaster", "dev_lab"])
	command_bus.register_permission(CMD_SET_STANDING_POLICY, ["engineering", "dev_lab"])
	command_bus.register_permission(CMD_QM_SET_RESERVE_QUOTA, ["quartermaster", "dev_lab", "ai_dept"])
	command_bus.register_permission(CMD_QM_ASSIGN_SQUAD, ["quartermaster", "dev_lab", "ai_dept"])
	command_bus.register_permission(CMD_QM_SET_PRIORITY_LANE, ["quartermaster", "dev_lab", "ai_dept"])
	command_bus.register_permission(CMD_QM_CRAFT_ITEM, ["quartermaster", "dev_lab", "ai_dept"])
	command_bus.register_permission(CMD_QM_DISPATCH_RATIONS, ["quartermaster", "dev_lab", "ai_dept"])
	command_bus.register_permission(CMD_REPAIR_DATA_RELAY, ["it", "dev_lab"])
	command_bus.register_permission(CMD_FILE_IT_DISCLOSURE, ["it", "dev_lab"])
	command_bus.register_permission(CMD_QUERY_INFORMANT, ["it", "dev_lab"])
	command_bus.register_permission(CMD_REQUEST_ENG_POWER, ["it", "dev_lab"])
	command_bus.register_permission(CMD_TOGGLE_BADGE, ["it", "dev_lab"])
	command_bus.register_permission(CMD_WIRETAP_ROOM, ["it", "dev_lab"])
	command_bus.register_permission(CMD_SPOOF_MASK_FAULT, ["it", "dev_lab"])
	command_bus.register_permission(CMD_SPOOF_FAKE_HAZARD, ["it", "dev_lab"])
	command_bus.register_permission(CMD_INJECT_COMP_WEAR, ["dev_lab", "scenario_init"])
	command_bus.register_permission(CMD_SET_TACTICAL_SLOWMO, ["it", "engineering", "quartermaster", "observer", "architect", "dev_lab"])
	command_bus.register_permission(CMD_TOGGLE_PAUSE, ["it", "engineering", "quartermaster", "observer", "architect", "dev_lab"])
	command_bus.register_permission(CMD_SET_CLOCK_SPEED, ["it", "engineering", "quartermaster", "observer", "architect", "dev_lab"])
	command_bus.register_permission(CMD_TOGGLE_DOOR_LOCK, ["it", "engineering", "architect", "dev_lab"])
	command_bus.register_permission(CMD_SAVE_SNAPSHOT, ["it", "engineering", "quartermaster", "observer", "architect", "dev_lab"])
	command_bus.register_permission(CMD_LOAD_SNAPSHOT, ["it", "engineering", "quartermaster", "observer", "architect", "dev_lab"])
	command_bus.register_permission(CMD_CONTINUE_ENDLESS, ["it", "engineering", "quartermaster", "observer", "architect", "dev_lab"])


func load_configs(
	sim_cfg: Dictionary,
	layout_cfg: Dictionary,
	balance_cfg: Dictionary = {},
	dept_cfg: Dictionary = {},
	chains_cfg: Dictionary = {},
	campaign_cfg: Dictionary = {},
	mode: String = CampaignDirector.MODE_CAMPAIGN,
	unlock_all: bool = true,
	incidents_cfg: Dictionary = {},
	p_difficulty: String = "director",
	p_population: int = 0,
	p_ironman: bool = false
) -> void:
	tick_count = 0
	sim_accumulator = 0.0
	blueprint_mode = false
	dev_lab_enabled = false
	active_role_id = KnowledgeStore.ROLE_IT
	active_scenario_id = ""
	command_bus.enforce_authority = false
	command_bus.default_role_id = active_role_id
	command_bus.default_authority = "role"
	scenario_seed = rng.get_initial_seed()
	difficulty_id = p_difficulty if p_difficulty in ["archivist", "director", "puppetmaster"] else "director"
	population_target = p_population if p_population > 0 else int(balance_cfg.get("population", {}).get("default_count", 800))
	ironman_mode = p_ironman
	_last_autosave_cycle = 0
	auto_pause.configure(false)
	if sim_cfg.has("clock"):
		clock.configure(sim_cfg["clock"])

	silo_name = str(layout_cfg.get("silo_name", silo_name))
	resolver.bind(layout_cfg)
	standing_policies.reset()
	sys_campaign.reset()
	rooms.clear()
	room_order.clear()

	if layout_cfg.has("rooms"):
		for r in layout_cfg.get("rooms", []):
			var room_id := str(r.get("id", ""))
			if room_id.is_empty():
				continue
			var initial_power := str(r.get("initial_power", POWER_POWERED))
			if initial_power not in POWER_ORDER:
				initial_power = POWER_POWERED
			var rtags: Array = (resolver.rooms_by_id.get(room_id, {}).get("tags", []) as Array).duplicate(true)
			var locked_init := ("locked_init" in rtags) or ("legacy_vault" in rtags) or ("sealed_vault" in rtags)
			rooms[room_id] = {
				"id": room_id,
				"name": str(r.get("name", room_id)),
				"level": int(r.get("level", 1)),
				"wing": str(r.get("wing", "left")),
				"slot": int(r.get("slot", 0)),
				"col_span": int(r.get("col_span", 1)),
				"row_span": int(r.get("row_span", 1)),
				"tier": str(r.get("tier", "mid_deck")),
				"department": str(r.get("department", "neutral")),
				"tags": rtags,
				"power_state": initial_power,
				"door_locked": locked_init,
				"breaker_cut": (initial_power == POWER_BLACKOUT),
				"spoof_mask_cycles": 0.0,
				"fake_hazard_cycles": 0.0,
				"wiretap_cycles": 0.0,
				"crisis_state": VaultAndCrises.CRISIS_NONE,
				"cctv_online": true,
				"repair_hold_cycles": 0.0,
			}
			room_order.append(room_id)

	var n_rooms := room_order.size()
	_room_locked_buf.resize(n_rooms)
	_room_hazard_buf.resize(n_rooms)
	_room_power_buf.resize(n_rooms)

	# Activate full live simulation when balance & department configs are supplied
	live_sim_enabled = not balance_cfg.is_empty()
	if live_sim_enabled:
		heads.load_from_config(dept_cfg, balance_cfg)
		habitat.configure(balance_cfg, rooms)
		shadow_ops.configure(balance_cfg)
		network.configure(balance_cfg)
		vault.configure(balance_cfg, chains_cfg)
		dynasty.configure(balance_cfg)
		campaign.configure(campaign_cfg, mode, unlock_all, difficulty_id)
		dwellers.generate(rng, room_order, rooms, balance_cfg, p_population)
		heads.initialize_rival_shadows(dwellers, rng)
		it_ops.configure(incidents_cfg, self)
		counter_esp.configure(incidents_cfg)
		var mode_note := "First Watch 30-Cycle Campaign: decrypt Vault protocols in VAULT [V] & groom an IT Shadow." if (mode == CampaignDirector.MODE_CAMPAIGN and not campaign.unlock_all_protocols) else "Multi-Generational Endless / Sandbox Mode: all Legacy Vault protocols unlocked."
		shadow_ops.push_alert(
			clock.format_label(),
			"info",
			"WATCH HANDOVER COMPLETE (%s)" % ("CAMPAIGN" if mode == CampaignDirector.MODE_CAMPAIGN else "ENDLESS"),
			"%d citizens tracked (%d Porters). %s" % [dwellers.count, dwellers.porter_count, mode_note],
			resolve_room_tag("it_core")
		)
		telemetry.configure(self)


func load_blueprint(
	blueprint_raw: Dictionary,
	p_catalog: EquipmentCatalog = null,
	sim_cfg: Dictionary = {},
	balance_cfg: Dictionary = {},
	p_population: int = 48,
	p_dev_lab: bool = false,
	p_role_id: String = "engineering"
) -> Dictionary:
	## Loads a v1.0.0 systemic blueprint into authoritative EquipmentStore, PowerNetworkSim,
	## RoomAtmosphereSim, DataNetworkSim, KnowledgeStore, CausalEventLog, and flat-array DwellerStore.
	tick_count = 0
	sim_accumulator = 0.0
	blueprint_mode = true
	dev_lab_enabled = p_dev_lab
	active_role_id = p_role_id if not p_role_id.is_empty() else KnowledgeStore.ROLE_ENG
	command_bus.enforce_authority = true
	command_bus.default_role_id = active_role_id
	command_bus.default_authority = "dev_lab" if dev_lab_enabled else "role"
	scenario_seed = rng.get_initial_seed()
	catalog = p_catalog if p_catalog != null else EquipmentCatalog.load_from_file()
	active_blueprint = BlueprintSchema.normalize_blueprint(blueprint_raw)
	resolver.bind(active_blueprint)

	var clock_cfg: Dictionary = sim_cfg.get("clock", {"seconds_per_cycle": 120.0, "default_speed": 1.0})
	clock.configure(clock_cfg)
	silo_name = str(active_blueprint.get("silo_name", "SUB-SECTOR"))
	population_target = maxi(p_population, 0)

	rooms.clear()
	room_order.clear()
	for rid in resolver.room_order:
		var r: Dictionary = resolver.rooms_by_id[rid]
		rooms[rid] = {
			"id": rid,
			"name": str(r.get("name", rid)),
			"level": int(r.get("level", 1)),
			"wing": str(r.get("wing", "left")),
			"slot": int(r.get("slot", 0)),
			"col_span": int(r.get("col_span", 1)),
			"row_span": int(r.get("row_span", 1)),
			"tier": str(r.get("tier", "deep_mechanical")),
			"department": str(r.get("department", "engineering")),
			"tags": (r.get("tags", []) as Array).duplicate(true),
			"power_state": POWER_POWERED,
			"power_ratio": 1.0,
			"air_quality_pct": RoomAtmosphereSim.INITIAL_AIR_PCT,
			"vent_sealed": false,
			"door_locked": false,
			"breaker_cut": false,
			"spoof_mask_cycles": 0.0,
			"fake_hazard_cycles": 0.0,
			"wiretap_cycles": 0.0,
			"crisis_state": VaultAndCrises.CRISIS_NONE,
			"cctv_online": true,
			"data_online": true,
			"repair_hold_cycles": 0.0,
		}
		room_order.append(rid)

	var n_rooms := room_order.size()
	_room_locked_buf.resize(n_rooms)
	_room_hazard_buf.resize(n_rooms)
	_room_power_buf.resize(n_rooms)

	live_sim_enabled = true
	shadow_ops.configure(balance_cfg)
	habitat.configure(balance_cfg, rooms)
	habitat.it_compute = 36.0
	habitat.it_suspicion = 18.0
	eng_standing = 75.0
	last_repair_feedback.clear()
	last_signal_traces.clear()
	equipment.configure(active_blueprint, catalog)
	power_net.configure(active_blueprint)
	fluid_net.configure(active_blueprint, room_order, rooms)
	atmosphere.configure(resolver, rooms)
	data_net.configure(active_blueprint)
	logistics.configure(active_blueprint, room_order)
	quartermaster.reset()
	systemic_inventory = logistics.get_inventory_summary()
	causal_log.reset()
	knowledge.reset()
	dept_ai.configure(active_role_id)
	standing_policies.reset()
	sys_campaign.reset()
	survival_report.reset()
	if population_target > 0:
		dwellers.generate(rng, room_order, rooms, balance_cfg, population_target)
	else:
		dwellers.count = 0

	# Initial authoritative network solves & knowledge projection so frame 0 is exact!
	power_net.solve(0.0, equipment, rooms, room_order)
	fluid_net.solve(0.0, equipment, rooms, room_order)
	data_net.solve(equipment, rooms, room_order)
	SystemicOps.track_causal_events(self)
	knowledge.update_from_world(self, 0.0)
	_sync_systemic_rollups()
	return {
		"ok": true,
		"blueprint_id": str(active_blueprint.get("blueprint_id", "")),
		"role_id": active_role_id,
		"rooms": room_order.size(),
		"equipment": equipment.order.size(),
		"power_edges": power_net.edges.size(),
		"data_edges": data_net.edges.size(),
		"water_edges": fluid_net.edges.size(),
	}


func load_scenario(
	scenario_path: String,
	role_override: String = "",
	seed_override: int = -1,
	sim_cfg: Dictionary = {},
	balance_cfg: Dictionary = {}
) -> Dictionary:
	## Loads a systemic scenario JSON (e.g. slice_subsector_06_fault.json) with deterministic seed,
	## chosen playable role ("it" or "engineering"), and scenario_init overrides.
	if not FileAccess.file_exists(scenario_path):
		return {"ok": false, "error": "scenario_not_found"}
	var f := FileAccess.open(scenario_path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "scenario_open_failed"}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {"ok": false, "error": "scenario_parse_failed"}
	var sc := parsed as Dictionary
	var bp_path := str(sc.get("blueprint_path", ""))
	if bp_path.is_empty() or not FileAccess.file_exists(bp_path):
		return {"ok": false, "error": "blueprint_not_found"}
	var bf := FileAccess.open(bp_path, FileAccess.READ)
	if bf == null:
		return {"ok": false, "error": "blueprint_open_failed"}
	var bp_parsed: Variant = JSON.parse_string(bf.get_as_text())
	bf.close()
	if not (bp_parsed is Dictionary):
		return {"ok": false, "error": "blueprint_parse_failed"}

	var use_seed := seed_override if seed_override > 0 else int(sc.get("default_seed", 6001))
	rng = SeededRandom.new(use_seed)
	scenario_seed = use_seed
	active_scenario_id = str(sc.get("scenario_id", ""))
	var role := role_override if not role_override.is_empty() else str(sc.get("default_role", "engineering"))
	var pop := int(sc.get("population", 48))

	var res := load_blueprint(bp_parsed as Dictionary, null, sim_cfg, balance_cfg, pop, false, role)
	if not bool(res.get("ok", false)):
		return res

	sys_campaign.configure(sc, self)

	# Apply scenario_init overrides through CommandBus with explicit scenario_init authority!
	for ov_raw in sc.get("initial_overrides", []):
		if not (ov_raw is Dictionary):
			continue
		var ov := ov_raw as Dictionary
		var cmd := str(ov.get("cmd", ""))
		var auth := str(ov.get("authority", "scenario_init"))
		var pl: Dictionary = (ov.get("payload", {}) as Dictionary).duplicate(true)
		pl["authority"] = auth
		if not cmd.is_empty():
			command_bus.enqueue(cmd, pl, {"role_id": "dev_lab", "authority": auth})
	command_bus.process_all()
	power_net.solve(0.0, equipment, rooms, room_order)
	fluid_net.solve(0.0, equipment, rooms, room_order)
	data_net.solve(equipment, rooms, room_order)
	causal_log.reset()
	knowledge.reset()
	SystemicOps.track_causal_events(self)
	knowledge.update_from_world(self, 0.0)
	_sync_systemic_rollups()
	res["scenario_id"] = active_scenario_id
	res["seed"] = use_seed
	return res


func get_role_view(role_id: String, entity_id: String) -> Dictionary:
	## Epistemic RoleViewProjection boundary (ADR-034).
	return knowledge.get_role_view(self, role_id, entity_id)


func enter_role_from_observer(target_role: String, checkpoint_path: String = "") -> Dictionary:
	## Transitions cleanly from Observer Survival Lab into a committed departmental seat (ADR-038, ADR-044).
	## Auto-saves a SaveManager v2 Observer checkpoint BEFORE switching authority so the player can fork the other role later,
	## preserves 100% of elapsed world state, and enforces strict role CommandBus & KnowledgeStore isolation!
	if not blueprint_mode:
		return {"ok": false, "error": "not_in_blueprint_mode"}
	if target_role not in [KnowledgeStore.ROLE_ENG, KnowledgeStore.ROLE_IT, KnowledgeStore.ROLE_QM]:
		return {"ok": false, "error": "invalid_target_role"}

	var cp_path := checkpoint_path
	if cp_path.is_empty():
		var bp_id := str(active_blueprint.get("blueprint_id", "custom_silo")).to_lower().replace(" ", "_")
		cp_path = "user://saves/lab_fork_%s_s%d_c%02d.json" % [bp_id, scenario_seed, clock.total_cycles + 1]
	var saved_ok := SaveManager.save_to_file(self, cp_path)

	active_role_id = target_role
	dev_lab_enabled = false
	command_bus.enforce_authority = true
	command_bus.default_role_id = target_role
	command_bus.default_authority = "role"
	dept_ai.configure(target_role)
	if clock.speed_multiplier > 4.0:
		clock.set_speed(1.0)
	clock.set_paused(false)
	knowledge.update_from_world(self, 0.0)
	return {
		"ok": true,
		"role_id": target_role,
		"checkpoint_saved": saved_ok,
		"checkpoint_path": cp_path if saved_ok else "",
		"state_signature": compute_state_signature(),
	}


func resolve_room_tag(tag: String, fallback: String = "") -> String:
	var found := resolver.get_first_room_with_tag(tag, "")
	if not found.is_empty():
		return found
	if not fallback.is_empty():
		return fallback
	return room_order[0] if not room_order.is_empty() else ""


func resolve_rooms_with_tag(tag: String) -> Array[String]:
	return resolver.get_rooms_with_tag(tag)


func get_primary_fault_target() -> String:
	## Dynamically identifies the focal physical machine (Ticket #01 target or worst worn life-support machine).
	if not blueprint_mode:
		return ""
	var t01_eq := str(sys_campaign.ticket_01.get("target_eq_id", ""))
	if not t01_eq.is_empty() and equipment.instances.has(t01_eq) and equipment.get_worst_component_health(t01_eq) < 60.0:
		return t01_eq
	var worst_eq := ""
	var worst_h := 101.0
	for iid in equipment.order:
		var inst: Dictionary = equipment.instances[iid]
		if str(inst.get("owner_dept", "engineering")) != "engineering":
			continue
		var h := equipment.get_worst_component_health(iid)
		if h < worst_h:
			worst_h = h
			worst_eq = iid
	if worst_h < 65.0 and not worst_eq.is_empty():
		return worst_eq
	if not t01_eq.is_empty() and equipment.instances.has(t01_eq):
		return t01_eq
	for iid in equipment.order:
		if str(equipment.instances[iid].get("category", "")) == "life_support":
			return iid
	return equipment.order[0] if not equipment.order.is_empty() else ""


func get_prioritized_fault_targets(max_count: int = 4) -> Array[String]:
	## Returns active faulted/degraded/isolated equipment ranked by severity (for multi-fault OPS/cutaway alerts).
	var out: Array[String] = []
	if not blueprint_mode:
		return out
	var candidates: Array[Dictionary] = []
	var t01_eq := str(sys_campaign.ticket_01.get("target_eq_id", ""))
	for iid in equipment.order:
		var inst: Dictionary = equipment.instances[iid]
		var st := str(inst.get("operational_state", ""))
		var h := equipment.get_worst_component_health(iid)
		var iso := bool(inst.get("isolated", false))
		var tripped := bool(inst.get("breaker_tripped", false))
		var is_t01 := (iid == t01_eq and not sys_campaign.ticket_01_resolved)
		if is_t01 or tripped or iso or st in [EquipmentStore.STATE_FAULTED, EquipmentStore.STATE_DEGRADED] or h < 65.0:
			var sev_rank := 0
			if tripped or st == EquipmentStore.STATE_FAULTED or h < EquipmentStore.FAILED_HEALTH_THRESHOLD:
				sev_rank = 0
			elif iso:
				sev_rank = 1
			elif st == EquipmentStore.STATE_DEGRADED or h < EquipmentStore.DEGRADED_HEALTH_THRESHOLD:
				sev_rank = 2
			else:
				sev_rank = 3
			var score := float(sev_rank) * 200.0 + h - (50.0 if is_t01 else 0.0)
			candidates.append({"eq_id": iid, "score": score})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) < float(b["score"])
	)
	for c in candidates:
		out.append(str(c["eq_id"]))
		if out.size() >= max_count:
			break
	return out


func find_active_comp_fault_causal_id(eq_id: String) -> String:
	## Resolves the active comp_failed causal ID dynamically across ALL component types (not just :impeller_seal).
	if eq_id.is_empty() or not equipment.instances.has(eq_id):
		return ""
	var inst: Dictionary = equipment.instances[eq_id]
	for cid in inst.get("component_order", []):
		var evt := causal_log.get_active_id("comp_failed:%s:%s" % [eq_id, str(cid)])
		if not evt.is_empty():
			return evt
	return ""


func get_primary_relay_target() -> String:
	if not blueprint_mode:
		return ""
	var off_relays := data_net.get_offline_relays(equipment)
	if not off_relays.is_empty():
		return off_relays[0]
	var t01_rel := str(sys_campaign.ticket_01.get("relay_eq_id", ""))
	if not t01_rel.is_empty() and equipment.instances.has(t01_rel):
		return t01_rel
	for iid in equipment.order:
		if str(equipment.instances[iid].get("data_role", "none")) == "bus":
			return iid
	return ""


func get_primary_divert_target() -> String:
	if not blueprint_mode:
		return ""
	var t01_div := str(sys_campaign.ticket_01.get("divert_eq_id", ""))
	if not t01_div.is_empty() and equipment.instances.has(t01_div):
		return t01_div
	for iid in equipment.order:
		if str(equipment.instances[iid].get("power_role", "none")) == "generator":
			return iid
	return ""


func get_primary_warehouse_room() -> String:
	var t01_wh := str(sys_campaign.ticket_01.get("warehouse_room_id", ""))
	if not t01_wh.is_empty() and rooms.has(t01_wh):
		return t01_wh
	return resolve_room_tag("supply_warehouse", resolve_room_tag("porter_hub"))


func enqueue_command(command_type: String, payload: Dictionary = {}, meta: Dictionary = {}) -> void:
	var use_meta := meta.duplicate(true)
	if blueprint_mode:
		if not use_meta.has("role_id"):
			use_meta["role_id"] = active_role_id
			if not use_meta.has("authority"):
				use_meta["authority"] = "dev_lab" if dev_lab_enabled else "role"
		elif not use_meta.has("authority"):
			use_meta["authority"] = "role"
	command_bus.enqueue(command_type, payload, use_meta)


func step(real_delta_seconds: float) -> Dictionary:
	## Executes queued commands and advances Watch Cycle clock + live simulation by real_delta_seconds.
	var cmd_results := _drain_commands()
	var prev_elapsed := clock.sim_elapsed_seconds
	var cycles_completed := clock.advance(real_delta_seconds)
	var sim_dt := clock.sim_elapsed_seconds - prev_elapsed
	_advance_live_sim(sim_dt)
	return {
		"commands": cmd_results,
		"cycles_completed": cycles_completed,
	}


func step_fixed(real_delta_seconds: float) -> Dictionary:
	## Fixed-timestep simulation driver: executes exact FIXED_STEP_SECONDS simulated increments
	## so identical seeds produce identical RNG & state across 30/60/120 FPS and 0.25x/1x/2x/4x speeds.
	var cmd_results := _drain_commands()
	var cycles_completed := 0
	var steps_run := 0
	var eff_speed := clock.get_effective_speed()

	if not clock.paused and real_delta_seconds > 0.0 and eff_speed > 0.0:
		sim_accumulator += real_delta_seconds * eff_speed
		while not clock.paused and sim_accumulator >= FIXED_STEP_SECONDS - 0.000001 and steps_run < MAX_FIXED_STEPS_PER_CALL:
			sim_accumulator = maxf(0.0, sim_accumulator - FIXED_STEP_SECONDS)
			var prev_elapsed := clock.sim_elapsed_seconds
			cycles_completed += clock.advance_sim_seconds(FIXED_STEP_SECONDS)
			var sim_dt := clock.sim_elapsed_seconds - prev_elapsed
			_advance_live_sim(sim_dt)
			steps_run += 1
	elif live_sim_enabled and not cmd_results.is_empty():
		campaign.step(self)

	return {
		"commands": cmd_results,
		"cycles_completed": cycles_completed,
		"fixed_steps": steps_run,
	}


func _drain_commands() -> Array[Dictionary]:
	var cmd_results := command_bus.process_all()
	if live_sim_enabled:
		for res in cmd_results:
			if not bool(res.get("ok", true)):
				if str(res.get("error", "")) == "unauthorized_role":
					# Strict ADR-034: unauthorized command produces ZERO state delta (do not even mutate shadow_ops alerts!)
					continue
				var ctype := str(res.get("type", "action")).to_upper()
				shadow_ops.push_alert(
					clock.format_label(),
					"warn",
					"ACTION BLOCKED: %s" % ctype,
					"Insufficient IT Compute (%d CMP available), locked protocol, active cooldown, or target unavailable." % int(round(habitat.it_compute)),
					resolve_room_tag("it_core")
				)
	return cmd_results


func _advance_live_sim(sim_dt: float) -> void:
	if blueprint_mode and live_sim_enabled and sim_dt > 0.0:
		var wear_m := sys_campaign.get_wear_multiplier(self) if sys_campaign != null else 1.0
		equipment.step(sim_dt, clock.seconds_per_cycle, wear_m, rooms)
		var completed_swaps := equipment.step_active_swaps(sim_dt)
		for sw in completed_swaps:
			var sw_eq := str(sw.get("eq_id", ""))
			SystemicOps.complete_repair_component(
				self,
				sw_eq,
				str(sw.get("comp_id", "")),
				str(sw.get("mode", "lockout")),
				bool(sw.get("consume_part", true))
			)
			if bool(sw.get("auto_unisolate", false)):
				equipment.set_isolated(sw_eq, false)
				power_net.solve(0.0, equipment, rooms, room_order)
				fluid_net.solve(0.0, equipment, rooms, room_order)
				data_net.solve(equipment, rooms, room_order)
				knowledge.update_from_world(self, clock.sim_elapsed_seconds)
				_sync_systemic_rollups()
		power_net.solve(sim_dt, equipment, rooms, room_order)
		for trip in power_net.last_trip_events:
			var bid := str(trip.get("eq_id", ""))
			var parent_fault := ""
			for deq in power_net.get_downstream_equipment(bid):
				parent_fault = find_active_comp_fault_causal_id(deq)
				if not parent_fault.is_empty():
					break
			if parent_fault.is_empty():
				var primary_eq := get_primary_fault_target()
				parent_fault = find_active_comp_fault_causal_id(primary_eq)
			var bname := str(equipment.get_instance(bid).get("name", bid))
			causal_log.emit_event(
				clock.sim_elapsed_seconds,
				clock.format_label(),
				"breaker_tripped",
				"crit",
				str(trip.get("room_id", "")),
				bid,
				"BREAKER TRIPPED: %s" % bname.to_upper(),
				"Overload %.1f / %.1f MW shed downstream branch." % [float(trip.get("load_mw", 0.0)), float(trip.get("trip_rating_mw", 0.0))],
				parent_fault,
				"breaker_tripped:%s" % bid
			)
			shadow_ops.push_alert(
				clock.format_label(),
				"crit",
				"BREAKER TRIPPED: %s" % bname.to_upper(),
				"Overload %.1f / %.1f MW tripped downstream branch." % [float(trip.get("load_mw", 0.0)), float(trip.get("trip_rating_mw", 0.0))],
				str(trip.get("room_id", ""))
			)
		fluid_net.solve(sim_dt, equipment, rooms, room_order)
		atmosphere.step(sim_dt, equipment, rooms, room_order, dwellers)
		data_net.solve(equipment, rooms, room_order)
		logistics.step(self, sim_dt)
		quartermaster.step(self, sim_dt)
		if logistics.inventory_dirty:
			systemic_inventory = logistics.get_inventory_summary()
			logistics.inventory_dirty = false
		# Gentle IT Compute regen while any IT root mainframe is powered & online
		var any_root_online := false
		for root_id in data_net.root_ids:
			if data_net.is_equipment_online(root_id):
				any_root_online = true
				break
		if any_root_online:
			habitat.it_compute = minf(50.0, habitat.it_compute + sim_dt * 0.35)
		var net_changed := power_net.did_recompute or fluid_net.did_recompute or data_net.did_recompute or not power_net.last_trip_events.is_empty()
		if net_changed or (tick_count % 5) == 0:
			SystemicOps.track_causal_events(self)
		var cycle_dt_bp := sim_dt / maxf(clock.seconds_per_cycle, 1.0)
		shadow_ops.step_timers(cycle_dt_bp)
		for rid_bp in room_order:
			var r_bp: Dictionary = rooms[rid_bp]
			if float(r_bp.get("spoof_mask_cycles", 0.0)) > 0.0:
				r_bp["spoof_mask_cycles"] = maxf(0.0, float(r_bp["spoof_mask_cycles"]) - cycle_dt_bp)
			if float(r_bp.get("fake_hazard_cycles", 0.0)) > 0.0:
				r_bp["fake_hazard_cycles"] = maxf(0.0, float(r_bp["fake_hazard_cycles"]) - cycle_dt_bp)
		vault._step_wiretaps(self, cycle_dt_bp)
		if dwellers.count > 0:
			if net_changed or tick_count == 0 or (tick_count % 5) == 0:
				_fill_room_buffers()
			var overtime_rate := standing_policies.get_overtime_grievance_rate() if standing_policies != null else 0.0
			dwellers.step_simulation(
				cycle_dt_bp,
				clock.phase,
				clock.total_cycles,
				rng,
				_room_locked_buf,
				_room_hazard_buf,
				_room_power_buf,
				atmosphere.avg_air_quality_pct,
				habitat.rations_pct,
				0,
				0,
				habitat.it_suspicion,
				0,
				logistics.active_job_count > 0,
				overtime_rate
			)
		if net_changed or (tick_count % 5) == 0:
			for rid_cs in room_order:
				var r_cs: Dictionary = rooms[rid_cs]
				if str(r_cs.get("zone", "")) == "spine" or "spine_landing" in (r_cs.get("tags", []) as Array):
					continue
				if float(r_cs.get("spoof_mask_cycles", 0.0)) <= 0.0 and float(r_cs.get("fake_hazard_cycles", 0.0)) <= 0.0:
					var avg_gr := dwellers.get_room_avg_grievance(rid_cs)
					if avg_gr >= 72.0:
						r_cs["crisis_state"] = VaultAndCrises.CRISIS_STRIKE
					elif str(r_cs.get("crisis_state", "")) == VaultAndCrises.CRISIS_STRIKE and avg_gr < 58.0:
						r_cs["crisis_state"] = VaultAndCrises.CRISIS_NONE
			knowledge.update_from_world(self, clock.sim_elapsed_seconds)
		standing_policies.step(self, sim_dt)
		dept_ai.step(self, sim_dt)
		sys_campaign.step(self, sim_dt)
		survival_report.sample(self, sim_dt)
		_sync_systemic_rollups()
		tick_count += 1
		return

	if live_sim_enabled and sim_dt > 0.0 and habitat.outcome == HabitatSim.OUTCOME_ACTIVE:
		var cycle_dt := sim_dt / maxf(clock.seconds_per_cycle, 1.0)
		shadow_ops.step_timers(cycle_dt)
		_fill_room_buffers()
		var porter_stats := dwellers.step_simulation(
			cycle_dt,
			clock.phase,
			clock.total_cycles,
			rng,
			_room_locked_buf,
			_room_hazard_buf,
			_room_power_buf,
			habitat.water_air_pct,
			habitat.rations_pct,
			habitat.ration_bias,
			habitat.porter_bias,
			habitat.it_suspicion,
			shadow_ops.active_frame_rumor,
			false
		)
		habitat.step(
			cycle_dt,
			rooms,
			room_order,
			dwellers,
			heads,
			porter_stats,
			_alert_cb,
			campaign.get_wear_multiplier(self),
			campaign.get_unrest_multiplier(self),
			dynasty.get_compute_regen_mult(self),
			dynasty.get_it_core_wear_mult(self),
			campaign.get_suspicion_multiplier(self)
		)
		if habitat.outcome == HabitatSim.OUTCOME_ACTIVE:
			network.step(self, cycle_dt)
		if habitat.outcome == HabitatSim.OUTCOME_ACTIVE:
			vault.step(self, cycle_dt)
		if habitat.outcome == HabitatSim.OUTCOME_ACTIVE:
			it_ops.step(self, cycle_dt)
		if habitat.outcome == HabitatSim.OUTCOME_ACTIVE:
			counter_esp.step(self, cycle_dt)
		if habitat.outcome == HabitatSim.OUTCOME_ACTIVE:
			dynasty.step(self, cycle_dt)
		telemetry.step(self, cycle_dt)
		auto_pause.evaluate(self)
		if autosave_enabled and clock.total_cycles > _last_autosave_cycle:
			_last_autosave_cycle = clock.total_cycles
			SaveManager.rotate_autosave(self)

	if live_sim_enabled:
		campaign.step(self)

	tick_count += 1


func get_room(room_id: String) -> Dictionary:
	return rooms.get(room_id, {})


func get_room_power_state(room_id: String) -> String:
	if not rooms.has(room_id):
		return POWER_POWERED
	return str(rooms[room_id].get("power_state", POWER_POWERED))


func is_room_door_locked(room_id: String) -> bool:
	if not rooms.has(room_id):
		return false
	return bool(rooms[room_id].get("door_locked", false))


func count_rooms_by_power() -> Dictionary:
	var counts := {
		POWER_POWERED: 0,
		POWER_BROWNOUT: 0,
		POWER_BLACKOUT: 0,
		POWER_EMERGENCY: 0,
	}
	for room_id in room_order:
		var state := get_room_power_state(room_id)
		counts[state] = int(counts.get(state, 0)) + 1
	return counts


func compute_state_signature() -> String:
	## Compact deterministic checksum string for replay verification tests.
	var acc := "y%d.c%02d|%d|%.4f|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%d" % [
		clock.year,
		clock.cycle_in_year,
		clock.total_cycles,
		snappedf(clock.phase, 0.000001),
		habitat.power_output_mw,
		habitat.water_air_pct,
		habitat.rations_pct,
		habitat.spare_parts,
		habitat.civil_unrest,
		habitat.it_suspicion,
		dwellers.count,
	]
	if dwellers.count > 0:
		var sample_sum := 0.0
		for i in range(0, dwellers.count, 17):
			sample_sum += dwellers.grievance[i] + float(dwellers.current_room_idx[i]) * 0.1 + dwellers.travel_progress[i]
		acc += "|%.4f" % sample_sum
	acc += "|g%d|r%.2f|i%d|a%d|d%d|rel%d|aud%.1f|act%d|pr%d|it%s|sr%d" % [
		int(heads.player_director.get("generation", 1)),
		float(network.it_shadow.get("readiness", 0.0)),
		network.informants.size(),
		network.agitators.size(),
		vault.dossiers.size(),
		vault.relics.size(),
		vault.audit_progress,
		campaign.current_act,
		campaign.unlocked_protocols.size(),
		str(it_ops.active_incident.get("state", "none")),
		it_ops.signed_reports.size(),
	]
	acc += "|pf%.0f|tb%d|oc%d|prb%s|dif%s|pop%d|cc%s|co%s|mol%d|tm%d.%d" % [
		habitat.porter_fatigue_pct,
		habitat.tier_breakers_cut.size(),
		1 if habitat.it_overclock_enabled else 0,
		"none" if counter_esp.active_probe.is_empty() else str(int(counter_esp.active_probe.get("id", 0))),
		difficulty_id,
		dwellers.count,
		"none" if dynasty.active_cold_case.is_empty() else str(int(dynasty.active_cold_case.get("id", 0))),
		"none" if dynasty.active_coalition.is_empty() else str(dynasty.active_coalition.get("id", "")),
		dynasty.moles_stung,
		(telemetry.history.get("power", []) as Array).size(),
		telemetry.event_log.size(),
	]
	if blueprint_mode:
		var lock_n := 0
		var mask_n := 0
		var haz_n := 0
		for rid_s in room_order:
			var r_s: Dictionary = rooms[rid_s]
			if bool(r_s.get("door_locked", false)):
				lock_n += 1
			if float(r_s.get("spoof_mask_cycles", 0.0)) > 0.0:
				mask_n += 1
			if float(r_s.get("fake_hazard_cycles", 0.0)) > 0.0:
				haz_n += 1
		acc += "|bp:%.2f/%.2f/%.2f|air%.2f|t%.1f|w%.1f|tr%d|dn%d|ev%d|rp%d|ds%d|ps%d|lg:%d.%d.%d.%d|qm:%s.%d.%d.%d.%d|thr:%d.%d.%d.%d|ng%.1f|tr%.1f" % [
			power_net.total_supply_mw,
			power_net.total_demand_mw,
			power_net.total_allocated_mw,
			atmosphere.avg_air_quality_pct,
			atmosphere.avg_temp_c,
			fluid_net.avg_water_pressure_pct,
			power_net.tripped_breakers.size(),
			data_net.get_online_edge_count(),
			causal_log.events.size(),
			knowledge.signed_reports.size(),
			knowledge.discrepancies_detected,
			logistics.get_total_item_count("part_seal", dwellers),
			logistics.completed_hauls,
			logistics.completed_repairs,
			logistics.completed_inspections,
			logistics.get_active_jobs().size(),
			quartermaster.priority_lane,
			quartermaster.completed_crafts,
			quartermaster.craft_queue.size(),
			quartermaster.ration_deliveries,
			1 if quartermaster._famine_warned else 0,
			lock_n,
			vault.wiretaps.size(),
			mask_n,
			haz_n,
			sys_campaign.it_neglect_s,
			knowledge.eng_trust_in_it,
		]
	return acc


func _sync_systemic_rollups() -> void:
	## Single-source-of-truth read-only rollups into HabitatSim summary fields (ADR-032, ADR-045).
	habitat.power_output_mw = power_net.total_supply_mw
	habitat.power_demand_mw = power_net.total_demand_mw
	if fluid_net.has_water_network:
		habitat.water_air_pct = clampf(atmosphere.avg_air_quality_pct * 0.65 + fluid_net.avg_water_pressure_pct * 0.35, 0.0, 100.0)
	else:
		habitat.water_air_pct = atmosphere.avg_air_quality_pct
	var power_ratio := clampf(power_net.total_supply_mw / maxf(power_net.total_demand_mw, 0.01), 0.0, 1.0)
	habitat.habitat_integrity = clampf(power_ratio * 50.0 + habitat.water_air_pct * 0.50, 0.0, 100.0)


func _fill_room_buffers() -> void:
	for i in range(room_order.size()):
		var r: Dictionary = rooms[room_order[i]]
		_room_locked_buf[i] = 1 if bool(r.get("door_locked", false)) else 0
		_room_hazard_buf[i] = 1 if float(r.get("fake_hazard_cycles", 0.0)) > 0.0 else 0
		var st := str(r.get("power_state", POWER_POWERED))
		var code := 0
		if st == POWER_BROWNOUT:
			code = 1
		elif st == POWER_BLACKOUT:
			code = 2
		elif st == POWER_EMERGENCY:
			code = 3
		_room_power_buf[i] = code


func _handle_set_room_power(payload: Dictionary) -> bool:
	var room_id := str(payload.get("room_id", ""))
	var state := str(payload.get("power_state", ""))
	if not rooms.has(room_id) or state not in POWER_ORDER:
		return false
	rooms[room_id]["power_state"] = state
	return true


func _handle_cycle_room_power(payload: Dictionary) -> bool:
	var room_id := str(payload.get("room_id", ""))
	if not rooms.has(room_id):
		return false
	var current := get_room_power_state(room_id)
	var idx := POWER_ORDER.find(current)
	var next_idx := (idx + 1) % POWER_ORDER.size()
	rooms[room_id]["power_state"] = POWER_ORDER[next_idx]
	return true


func _handle_set_all_rooms_power(payload: Dictionary) -> bool:
	var state := str(payload.get("power_state", ""))
	if state not in POWER_ORDER:
		return false
	for room_id in room_order:
		rooms[room_id]["power_state"] = state
	return true


func _handle_set_clock_speed(payload: Dictionary) -> bool:
	var speed := float(payload.get("speed", 1.0))
	clock.set_speed(speed)
	return true


func _handle_toggle_pause(_payload: Dictionary) -> bool:
	clock.toggle_pause()
	return true


func _handle_spoof_mask_fault(p: Dictionary) -> bool:
	return shadow_ops.execute_spoof_mask_fault(self, str(p.get("room_id", "")))


func _handle_spoof_fake_hazard(p: Dictionary) -> bool:
	return shadow_ops.execute_spoof_fake_hazard(self, str(p.get("room_id", "")))


func _handle_frame_department(p: Dictionary) -> bool:
	return shadow_ops.execute_frame_department(self, str(p.get("department", "")))


func _handle_set_algo_bias(p: Dictionary) -> bool:
	return shadow_ops.execute_set_bias(self, str(p.get("axis", "")), int(p.get("mode", 0)))


func _handle_toggle_door_lock(p: Dictionary) -> bool:
	var rid := str(p.get("room_id", ""))
	if blueprint_mode and rooms.has(rid):
		var locked := not bool(rooms[rid].get("door_locked", false))
		rooms[rid]["door_locked"] = locked
		rooms[rid]["vent_sealed"] = locked
		return true
	return shadow_ops.execute_toggle_door_lock(self, rid)


func _handle_toggle_breaker(p: Dictionary) -> bool:
	return shadow_ops.execute_toggle_breaker(self, str(p.get("room_id", "")))


func _handle_toggle_badge(p: Dictionary) -> bool:
	return shadow_ops.execute_toggle_badge(self, int(p.get("dweller_id", -1)))


func _handle_designate_it_shadow(p: Dictionary) -> bool:
	return network.designate_it_shadow(self, int(p.get("dweller_id", -1)))


func _handle_set_shadow_task(p: Dictionary) -> bool:
	return network.set_shadow_task(self, str(p.get("task", ShadowNetwork.TASK_IDLE)))


func _handle_grant_vault_access(_p: Dictionary) -> bool:
	return network.grant_vault_access(self)


func _handle_trigger_succession(p: Dictionary) -> bool:
	return network.execute_player_succession(self, str(p.get("reason", "voluntary")))


func _handle_ack_handover(_p: Dictionary) -> bool:
	network.acknowledge_handover()
	return true


func _handle_rig_rival_aptitude(p: Dictionary) -> bool:
	return network.execute_rig_rival_aptitude(
		self,
		str(p.get("department", "")),
		int(p.get("candidate_idx", 0)),
		bool(p.get("boost", true))
	)


func _handle_recruit_informant(p: Dictionary) -> bool:
	return network.recruit_informant(self, int(p.get("dweller_id", -1)), str(p.get("method", ShadowNetwork.RECRUIT_RATION)))


func _handle_order_informant(p: Dictionary) -> bool:
	return network.order_informant(
		self,
		int(p.get("dweller_id", -1)),
		str(p.get("order", ShadowNetwork.ORDER_WATCH)),
		str(p.get("target_dept", ""))
	)


func _handle_dismiss_informant(p: Dictionary) -> bool:
	return network.dismiss_informant(self, int(p.get("dweller_id", -1)))


func _handle_counter_agitator(p: Dictionary) -> bool:
	return network.counter_agitator(self, int(p.get("dweller_id", -1)), str(p.get("action", "discredit")))


func _handle_wiretap_room(p: Dictionary) -> bool:
	return vault.execute_wiretap_room(self, str(p.get("room_id", "")))


func _handle_vault_dossier_action(p: Dictionary) -> bool:
	return vault.execute_dossier_action(self, int(p.get("dossier_id", -1)), str(p.get("action", "")))


func _handle_relic_action(p: Dictionary) -> bool:
	return vault.execute_relic_action(self, int(p.get("relic_id", -1)), str(p.get("action", "")), str(p.get("target_dept", "security")))


func _handle_resolve_topside(p: Dictionary) -> bool:
	return vault.execute_topside_choice(self, str(p.get("choice", "")))


func _handle_decrypt_protocol(p: Dictionary) -> bool:
	return campaign.decrypt_protocol(self, str(p.get("protocol_id", "")))


func _handle_continue_endless(_p: Dictionary) -> bool:
	if blueprint_mode:
		return sys_campaign.continue_endless()
	return campaign.continue_into_endless(self)


func _handle_save_snapshot(p: Dictionary) -> bool:
	var path := SaveManager.IRONMAN_SAVE_PATH if ironman_mode else str(p.get("path", SaveManager.DEFAULT_SAVE_PATH))
	var ok := SaveManager.save_to_file(self, path)
	if ok:
		shadow_ops.push_alert(clock.format_label(), "info", "WATCH SNAPSHOT SAVED", "Saved full Silo state to %s." % path.get_file(), resolve_room_tag("legacy_vault", resolve_room_tag("it_core")))
	return ok


func _handle_load_snapshot(p: Dictionary) -> bool:
	var path := str(p.get("path", SaveManager.IRONMAN_SAVE_PATH if ironman_mode else SaveManager.DEFAULT_SAVE_PATH))
	var ok := SaveManager.load_from_file(self, path)
	if ok:
		_last_autosave_cycle = clock.total_cycles
		shadow_ops.push_alert(clock.format_label(), "info", "WATCH SNAPSHOT LOADED", "Restored full Silo state from %s (%s)." % [path.get_file(), clock.format_label()], resolve_room_tag("legacy_vault", resolve_room_tag("it_core")))
	else:
		shadow_ops.push_alert(clock.format_label(), "warn", "SNAPSHOT REJECTED", "Damaged or invalid save (%s) — live Silo state untouched." % SaveManager.last_error, resolve_room_tag("legacy_vault", resolve_room_tag("it_core")))
	return ok


func _handle_repair_cctv_relay(p: Dictionary) -> bool:
	return it_ops.repair_cctv_relay(self, str(p.get("room_id", "")))


func _handle_incident_check_evidence(p: Dictionary) -> bool:
	return it_ops.check_evidence(self, str(p.get("channel", "")))


func _handle_incident_file_report(p: Dictionary) -> bool:
	return it_ops.file_report(self, str(p.get("choice", "")))


func _handle_incident_hold(p: Dictionary) -> bool:
	return it_ops.hold_report(self, bool(p.get("extend", false)))


func _handle_dismiss_opening_prompt(_p: Dictionary) -> bool:
	return it_ops.dismiss_opening_prompt()


func _handle_toggle_tier_breaker(p: Dictionary) -> bool:
	var alert_cb := func(sev: String, title: String, detail: String, rid: String) -> void:
		shadow_ops.push_alert(clock.format_label(), sev, title, detail, rid)
	return habitat.toggle_tier_breaker(str(p.get("tier_key", "")), rooms, alert_cb)


func _handle_toggle_it_overclock(_p: Dictionary) -> bool:
	var alert_cb := func(sev: String, title: String, detail: String, rid: String) -> void:
		shadow_ops.push_alert(clock.format_label(), sev, title, detail, rid)
	return habitat.toggle_it_overclock(alert_cb)


func _handle_counter_audit_probe(p: Dictionary) -> bool:
	return counter_esp.resolve_probe(self, str(p.get("action", "")))


func _handle_cancel_wiretap(p: Dictionary) -> bool:
	return counter_esp.cancel_wiretap(self, str(p.get("room_id", "")))


func _handle_resolve_cold_case(p: Dictionary) -> bool:
	return dynasty.resolve_cold_case(self, str(p.get("action", "")))


func _handle_resolve_coalition(p: Dictionary) -> bool:
	return dynasty.resolve_coalition(self, str(p.get("action", "")))


func _handle_manage_shadow_loyalty(p: Dictionary) -> bool:
	return dynasty.manage_shadow_loyalty(self, str(p.get("action", "")))


func _handle_fulfill_informant_favor(p: Dictionary) -> bool:
	return dynasty.fulfill_informant_favor(self, int(p.get("dweller_id", -1)))


func _handle_audit_informant(p: Dictionary) -> bool:
	return dynasty.audit_informant(self, int(p.get("dweller_id", -1)))


func _handle_sting_mole(p: Dictionary) -> bool:
	return dynasty.sting_mole(self, int(p.get("dweller_id", -1)))


func _handle_set_auto_pause(p: Dictionary) -> bool:
	var en := bool(p.get("enabled", not auto_pause.enabled))
	var r: Variant = p.get("rules", {})
	auto_pause.set_config(en, r if r is Dictionary else {})
	return true


func _handle_save_named_slot(p: Dictionary) -> bool:
	var slot_name := str(p.get("name", "watch_slot"))
	var path := SaveManager.IRONMAN_SAVE_PATH if ironman_mode else SaveManager.slot_path_for_name(slot_name)
	var ok := SaveManager.save_to_file(self, path)
	if ok:
		shadow_ops.push_alert(clock.format_label(), "info", "SLOT SAVED: %s" % path.get_file(), "Snapshot written atomically (%s)." % clock.format_label(), resolve_room_tag("legacy_vault", resolve_room_tag("it_core")))
	return ok


func _handle_load_named_slot(p: Dictionary) -> bool:
	var path := str(p.get("path", ""))
	if path.is_empty():
		path = SaveManager.slot_path_for_name(str(p.get("name", "slot_1")))
	var ok := SaveManager.load_from_file(self, path)
	if ok:
		_last_autosave_cycle = clock.total_cycles
		shadow_ops.push_alert(clock.format_label(), "info", "SLOT LOADED: %s" % path.get_file(), "Restored Silo watch at %s." % clock.format_label(), resolve_room_tag("legacy_vault", resolve_room_tag("it_core")))
	return ok


func _handle_set_autosave(p: Dictionary) -> bool:
	autosave_enabled = bool(p.get("enabled", autosave_enabled))
	return true


func _handle_toggle_equip_breaker(p: Dictionary) -> bool:
	if not blueprint_mode:
		return false
	var eq_id := str(p.get("eq_id", ""))
	var is_auto := bool(p.get("auto_policy_reset", false))
	var ok := false
	if is_auto:
		var ar := equipment.apply_auto_reset_breaker(eq_id)
		ok = bool(ar.get("ok", false))
		if bool(ar.get("locked_out", false)):
			var binst := equipment.get_instance(eq_id)
			var bname := str(binst.get("name", "Switchboard Breaker"))
			causal_log.emit_event(
				clock.sim_elapsed_seconds, clock.format_label(),
				"breaker_lockout", "crit", str(binst.get("room_id", "")), eq_id,
				"CONTACTOR THERMAL LOCKOUT: %s" % bname.to_upper(),
				"Repeated Auto-Reset surges tripped thermal lockout (36s cooldown). Manual breaker reset clears immediately.",
				"", "breaker_lockout:%s" % eq_id
			)
			shadow_ops.push_alert(
				clock.format_label(), "crit",
				"BREAKER THERMAL LOCKOUT",
				"%s locked out after repeated Auto-Resets — flip manually to re-energize now." % bname,
				str(binst.get("room_id", ""))
			)
	else:
		ok = equipment.toggle_breaker(eq_id, bool(p.get("force_close", false)))
		if ok:
			equipment.record_manual_breaker_reset(eq_id)
			causal_log.resolve_dedup("breaker_lockout:%s" % eq_id)
	if ok:
		if not bool(equipment.instances[eq_id]["breaker_tripped"]):
			causal_log.resolve_dedup("breaker_tripped:%s" % eq_id)
		power_net.solve(0.0, equipment, rooms, room_order)
		fluid_net.solve(0.0, equipment, rooms, room_order)
		data_net.solve(equipment, rooms, room_order)
		knowledge.update_from_world(self, clock.sim_elapsed_seconds)
		_sync_systemic_rollups()
	return ok


func _handle_set_equip_isolated(p: Dictionary) -> bool:
	if not blueprint_mode:
		return false
	var ok := equipment.set_isolated(str(p.get("eq_id", "")), bool(p.get("isolated", false)))
	if ok:
		power_net.solve(0.0, equipment, rooms, room_order)
		fluid_net.solve(0.0, equipment, rooms, room_order)
		data_net.solve(equipment, rooms, room_order)
		knowledge.update_from_world(self, clock.sim_elapsed_seconds)
		_sync_systemic_rollups()
	return ok


func _handle_repair_equip_component(p: Dictionary) -> bool:
	return SystemicOps.handle_repair_component(self, p)


func _handle_inject_comp_wear(p: Dictionary) -> bool:
	if not blueprint_mode:
		return false
	if not dev_lab_enabled and str(p.get("authority", "")) != "scenario_init":
		return false
	var ok := equipment.inject_component_health(str(p.get("eq_id", "")), str(p.get("comp_id", "")), float(p.get("health", 0.0)))
	if ok:
		power_net.solve(0.0, equipment, rooms, room_order)
		fluid_net.solve(0.0, equipment, rooms, room_order)
		data_net.solve(equipment, rooms, room_order)
		knowledge.update_from_world(self, clock.sim_elapsed_seconds)
		_sync_systemic_rollups()
	return ok


func _handle_set_tactical_slowmo(p: Dictionary) -> bool:
	clock.set_tactical_slowmo(bool(p.get("enabled", false)))
	return true


func _handle_repair_data_relay(p: Dictionary) -> bool:
	return SystemicOps.handle_repair_data_relay(self, p)


func _handle_file_it_disclosure(p: Dictionary) -> bool:
	return SystemicOps.handle_file_it_disclosure(self, p)


func _handle_query_informant(p: Dictionary) -> bool:
	return SystemicOps.handle_query_informant(self, p)


func _handle_dispatch_eng_inspect(p: Dictionary) -> bool:
	return SystemicOps.handle_dispatch_eng_inspect(self, p)


func _handle_request_eng_power(p: Dictionary) -> bool:
	return SystemicOps.handle_request_eng_power(self, p)


func _handle_dispatch_haul_part(p: Dictionary) -> bool:
	return SystemicOps.handle_dispatch_haul_part(self, p)


func _handle_dispatch_repair_job(p: Dictionary) -> bool:
	return SystemicOps.handle_dispatch_repair_job(self, p)


func _handle_cancel_work_job(p: Dictionary) -> bool:
	return SystemicOps.handle_cancel_work_job(self, p)


func _handle_set_standing_policy(p: Dictionary) -> bool:
	if not blueprint_mode:
		return false
	var pid := str(p.get("policy_id", ""))
	var en := bool(p.get("enabled", not standing_policies.get_policy(pid)))
	return standing_policies.set_policy(pid, en)


func _handle_toggle_fluid_valve(p: Dictionary) -> bool:
	if not blueprint_mode:
		return false
	var eq_id := str(p.get("eq_id", ""))
	var ok := equipment.toggle_fluid_valve(eq_id)
	if ok:
		fluid_net.solve(0.0, equipment, rooms, room_order)
		knowledge.update_from_world(self, clock.sim_elapsed_seconds)
		_sync_systemic_rollups()
	return ok


func _handle_qm_set_reserve_quota(p: Dictionary) -> bool:
	if not blueprint_mode:
		return false
	var q_raw: Variant = p.get("qty", p.get("quota", 2))
	return quartermaster.set_reserve_quota(str(p.get("item_id", "")), int(q_raw))


func _handle_qm_assign_squad(p: Dictionary) -> bool:
	if not blueprint_mode:
		return false
	return quartermaster.assign_squad_delta(str(p.get("squad_id", "")), int(p.get("delta", 0)))


func _handle_qm_set_priority_lane(p: Dictionary) -> bool:
	if not blueprint_mode:
		return false
	return quartermaster.set_priority_lane(str(p.get("lane_id", QuartermasterState.LANE_BALANCED)))


func _handle_qm_craft_item(p: Dictionary) -> bool:
	if not blueprint_mode:
		return false
	var res := quartermaster.enqueue_craft(self, str(p.get("output_item", "")))
	return bool(res.get("ok", false))


func _handle_qm_dispatch_rations(p: Dictionary) -> bool:
	if not blueprint_mode:
		return false
	var res := quartermaster.dispatch_ration_relief(self, str(p.get("room_id", "")), str(p.get("item_id", "crate_rations")))
	return bool(res.get("ok", false))


func dispose() -> void:
	command_bus.clear_handlers()
