class_name OnboardingHints
extends RefCounted
## V3-8 Skippable Cutaway-First Contextual Onboarding Engine (ADR-028, ADR-046, ONBOARDING_LESSONS.md).
## SceneTree-free, plain-English, role-grounded contextual hints triggered strictly by real live
## cutaway state — never walls of text, never blocking modals, 100% skippable and toggleable.

const DEFAULT_PREFS_PATH := "user://silo_onboarding_prefs.json"

const HINT_CATALOG: Array[Dictionary] = [
	# --- CHIEF ENGINEER ---
	{
		"id": "eng_breaker_trip",
		"role": "engineering",
		"tag": "OVERLOAD TRIP",
		"title": "A Switchboard Breaker Tripped",
		"body": "Damaged machinery draws extra power and trips its upstream breaker. Fix or lock out the failing machine first, then click the red TRIPPED breaker button on the right to restore lights and air.",
		"action_label": "POWER LENS [F2]",
		"action_id": "lens_power",
	},
	{
		"id": "eng_lockout_unlock",
		"role": "engineering",
		"tag": "SAFE LOCKOUT",
		"title": "Re-Energize Your Repaired Machine",
		"body": "Safe Lockout prevented electrical arcs during repair, leaving the machine switched OFF. Click the amber RE-ENERGIZE button on the right to bring it back online.",
		"action_label": "",
		"action_id": "",
	},
	{
		"id": "eng_water_valve",
		"role": "engineering",
		"tag": "WATER LEAK",
		"title": "Water Pressure Leak Detected",
		"body": "Use the Water Lens [F4] to trace leaking pipes in crimson. Shutting a Water Valve isolates the branch while the Reserve Cistern buffers downstream pressure.",
		"action_label": "WATER LENS [F4]",
		"action_id": "lens_water",
	},
	{
		"id": "eng_porter_haul",
		"role": "engineering",
		"tag": "SPINE LOGISTICS",
		"title": "Spare Parts Travel Physically Up the Stairs",
		"body": "Click SEND PORTER on the right to dispatch a worker with the needed part down the Double-Helix Spine, or enable Auto-Haul under Standing Policies once you master the routine.",
		"action_label": "",
		"action_id": "",
	},
	{
		"id": "eng_cutaway_lenses",
		"role": "engineering",
		"tag": "CUTAWAY BASICS",
		"title": "Read the Silo Straight From the Cutaway",
		"body": "Click any sparking machine to open its Workbench, or switch bottom Lenses (Power, Air, Water, Heat) to spot overloaded lines, low oxygen, and hot bays at a glance.",
		"action_label": "HEAT LENS [F6]",
		"action_id": "lens_heat",
	},
	# --- HEAD OF IT ---
	{
		"id": "it_blind_spot",
		"role": "it",
		"tag": "BLIND SPOT",
		"title": "Crimson Bays Are Cut Off From IT Sensors",
		"body": "A dead Data Relay hides live cameras and gauges downstream. Restore the relay in the right panel (uses Compute) or query a Human Informant for eyes on the floor.",
		"action_label": "DATA LENS [F5]",
		"action_id": "lens_data",
	},
	{
		"id": "it_disclosure_tradeoff",
		"role": "it",
		"tag": "DISCLOSURE CHOICE",
		"title": "Decide What Engineering Learns",
		"body": "A Verified Report speeds up repairs. Altering or Suppressing hides fallout short-term, but if Engineering crews inspect the bay in person they will expose the discrepancy and raise Suspicion.",
		"action_label": "",
		"action_id": "",
	},
	{
		"id": "it_signal_trace",
		"role": "it",
		"tag": "SIGNAL TRACE",
		"title": "Trace Any Cable or Camera Link",
		"body": "Tap any room or machine on the cutaway and press TRACE SIGNAL PULSE on the right to watch telemetry packets travel along the Spine data risers.",
		"action_label": "DATA LENS [F5]",
		"action_id": "lens_data",
	},
	# --- QUARTERMASTER ---
	{
		"id": "qm_lathe_craft",
		"role": "quartermaster",
		"tag": "FABRICATION LATHE",
		"title": "Fabricate Spare Parts From Scrap Stock",
		"body": "When seals, relays, or coils run low, click a craft button under Workshop Part Fabrication. Every item is strictly conserved and needs a powered Fabrication Lathe.",
		"action_label": "",
		"action_id": "",
	},
	{
		"id": "qm_priority_lane",
		"role": "quartermaster",
		"tag": "PORTER SQUADS",
		"title": "Boost Urgent Spine Deliveries",
		"body": "Switch Spine Lane Priority to Parts Express and boost Deep Mechanical Express to speed up spare-part climbs, or dispatch Ration Relief crates to calm rising unrest.",
		"action_label": "WATER LENS [F4]",
		"action_id": "lens_water",
	},
	{
		"id": "qm_ration_relief",
		"role": "quartermaster",
		"tag": "RATION RELIEF",
		"title": "Keep Decks Fed & Calm",
		"body": "Dispatching Ration Relief sends a physical Porter with Ration Crates to lower unrest and restore rations across the Silo while Engineering handles repairs.",
		"action_label": "",
		"action_id": "",
	},
	# --- OBSERVER ---
	{
		"id": "obs_autonomous_watch",
		"role": "observer",
		"tag": "OBSERVER WATCH",
		"title": "Watch All Three Departments Cooperate",
		"body": "IT, Engineering, and Quartermaster AI are running the Silo autonomously using only their own signals and physical Porters. Click any role at the top to take command.",
		"action_label": "",
		"action_id": "",
	},
	# --- SILO ARCHITECT & SURVIVAL LAB ---
	{
		"id": "arch_build_wire",
		"role": "architect",
		"tag": "SILO ARCHITECT",
		"title": "Design, Wire & Validate Your Own Silo",
		"body": "Add Empty Concrete Bays, drop in generators, scrubbers, pumps, or lathes, and drag wires with WIRE PWR, WIRE DATA, and WIRE H2O until the Launch Checklist shows 0 errors.",
		"action_label": "",
		"action_id": "",
	},
	{
		"id": "arch_survival_lab",
		"role": "observer_lab",
		"tag": "SURVIVAL LAB",
		"title": "Stress-Test at 10x–20x, Then Step Inside",
		"body": "Run autonomous departments fast to spot power, air, water, or thermal bottlenecks on the Survival Report Card, then click ENTER AS ENGINEER, HEAD OF IT, or QUARTERMASTER to play your creation.",
		"action_label": "",
		"action_id": "",
	},
]

var enabled: bool = true
var dismissed_ids: Dictionary = {} # hint_id -> true
var _by_id: Dictionary = {}


func _init() -> void:
	for h in HINT_CATALOG:
		_by_id[str(h["id"])] = h


static func get_all_hints() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for h in HINT_CATALOG:
		out.append(h.duplicate(true))
	return out


func is_dismissed(hint_id: String) -> bool:
	return bool(dismissed_ids.get(hint_id, false))


func dismiss(hint_id: String) -> void:
	if not hint_id.is_empty():
		dismissed_ids[hint_id] = true


func skip_all() -> void:
	enabled = false


func set_enabled(val: bool) -> void:
	enabled = val


func reset_progress() -> void:
	enabled = true
	dismissed_ids.clear()


func evaluate_live(ws: WorldState) -> Dictionary:
	## Selects the highest-priority undismissed contextual hint matching real live world state.
	if not enabled or ws == null or not ws.blueprint_mode:
		return {}
	var role := ws.active_role_id
	if role == KnowledgeStore.ROLE_ENG:
		if not ws.power_net.tripped_breakers.is_empty() and not is_dismissed("eng_breaker_trip"):
			return _by_id["eng_breaker_trip"]
		for iid in ws.equipment.order:
			var inst: Dictionary = ws.equipment.instances[iid]
			if str(inst.get("owner_dept", "engineering")) == "engineering" and bool(inst.get("isolated", false)) and ws.equipment.get_worst_component_health(iid) >= 55.0:
				if not is_dismissed("eng_lockout_unlock"):
					return _by_id["eng_lockout_unlock"]
		if not ws.fluid_net.edges.is_empty() and ws.fluid_net.active_leak_count > 0 and not is_dismissed("eng_water_valve"):
			return _by_id["eng_water_valve"]
		var fault_eq := ws.get_primary_fault_target()
		if not fault_eq.is_empty() and ws.equipment.get_worst_component_health(fault_eq) < 55.0 and not is_dismissed("eng_porter_haul"):
			return _by_id["eng_porter_haul"]
		if not is_dismissed("eng_cutaway_lenses"):
			return _by_id["eng_cutaway_lenses"]
		return {}

	if role == KnowledgeStore.ROLE_IT:
		var off_relays := ws.data_net.get_offline_relays(ws.equipment)
		if not off_relays.is_empty() and not is_dismissed("it_blind_spot"):
			return _by_id["it_blind_spot"]
		var peq := ws.get_primary_fault_target()
		if not peq.is_empty() and not ws.knowledge.has_filed_report_for(peq):
			var pv := ws.get_role_view(KnowledgeStore.ROLE_IT, peq)
			if str(pv.get("signal_status", "")) in [KnowledgeStore.SIG_LIVE, KnowledgeStore.SIG_INFORMANT] and not is_dismissed("it_disclosure_tradeoff"):
				return _by_id["it_disclosure_tradeoff"]
		if not is_dismissed("it_signal_trace"):
			return _by_id["it_signal_trace"]
		return {}

	if role == KnowledgeStore.ROLE_QM:
		if not is_dismissed("qm_priority_lane"):
			return _by_id["qm_priority_lane"]
		if not is_dismissed("qm_lathe_craft"):
			return _by_id["qm_lathe_craft"]
		if not is_dismissed("qm_ration_relief"):
			return _by_id["qm_ration_relief"]
		return {}

	if role == KnowledgeStore.ROLE_OBSERVER:
		if not is_dismissed("obs_autonomous_watch"):
			return _by_id["obs_autonomous_watch"]
	return {}


func evaluate_architect(observer_lab_active: bool) -> Dictionary:
	if not enabled:
		return {}
	if observer_lab_active:
		return _by_id["arch_survival_lab"] if not is_dismissed("arch_survival_lab") else {}
	return _by_id["arch_build_wire"] if not is_dismissed("arch_build_wire") else {}


func to_dict() -> Dictionary:
	return {
		"enabled": enabled,
		"dismissed_ids": dismissed_ids.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	enabled = bool(data.get("enabled", true))
	dismissed_ids.clear()
	var dm: Variant = data.get("dismissed_ids", {})
	if dm is Dictionary:
		for k in (dm as Dictionary).keys():
			if bool((dm as Dictionary)[k]):
				dismissed_ids[str(k)] = true


func save_prefs(path: String = DEFAULT_PREFS_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "  "))
	f.close()
	return true


func load_prefs(path: String = DEFAULT_PREFS_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		from_dict(parsed as Dictionary)
		return true
	return false
