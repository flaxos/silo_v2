class_name TutorialDirector
extends RefCounted
## SceneTree-free Interactive Teaching Tutorial Engine for SILO v2 (V3-10, ADR-048).
## Guides brand-new players step-by-step through all 3 core pillars by DOING them live on the cutaway:
##   Act I  (Steps 1-9):  Chief Engineer on Sub-Sector 06 — Cutaway, Lenses, Zero-Lift Spine Porter,
##                        Diagnostic Workbench, Safe Lockout, Seal Swap, Re-Energize/Breaker & Auto-Crew.
##   Act II (Steps 10-11): Head of IT on Sub-Sector 06 — Same crisis from IT's eyes: Blind Spots,
##                        Data Relay/Informant restoration & Truth-vs-Deception Disclosure choices.
##   Act III (Steps 12-14): Quartermaster on Hydro-Thermal Depot 07 — Water Lens, Priority Spine Lanes,
##                        Scrap Lathe Fabrication & Graduation into SILO-09 Campaign.

const PREFS_PATH := "user://silo_tutorial_prefs.json"

const SCENARIO_ACT1 := "res://data/scenarios/slice_subsector_06_fault.json"
const SCENARIO_ACT2 := "res://data/scenarios/slice_subsector_06_fault.json"
const SCENARIO_ACT3 := "res://data/scenarios/hydro_thermal_07.json"

const STEPS: Array[Dictionary] = [
	# === ACT I: CHIEF ENGINEER — THE LIVING CUTAWAY & ZERO-LIFT SPINE ===
	{
		"id": "tut_welcome_camera",
		"act": 1,
		"act_title": "ACT I · CHIEF ENGINEER",
		"scenario": SCENARIO_ACT1,
		"role": KnowledgeStore.ROLE_ENG,
		"seed": 6001,
		"title": "Welcome to Sub-Sector 06 — Read the Live Cutaway",
		"body": "You are Chief Engineer. Problems announce themselves right on the cutaway: glowing crimson badges, sparking machines, and dimming lights. Every wire and pipe you see is simulated live.",
		"move": "Drag or scroll to inspect the Silo, or click FOCUS to zoom straight to the failing Air Scrubber on Level 3 (or click NEXT).",
		"spotlight": "cutaway_fault_pin",
		"focus_room": "r_scrubber_bay",
		"allow_manual_next": true,
		"next_label": "NEXT STEP",
	},
	{
		"id": "tut_power_lens",
		"act": 1,
		"act_title": "ACT I · CHIEF ENGINEER",
		"scenario": SCENARIO_ACT1,
		"role": KnowledgeStore.ROLE_ENG,
		"seed": 6001,
		"title": "Inspect Live Systems With Cutaway Lenses",
		"body": "A worn machine draws excess power and can trip its upstream switchboard breaker, darkening whole decks and dropping room air quality.",
		"move": "Click F3 AIR (or F2 POWER) on the bottom Lens Bar to view live oxygen haze and power flow.",
		"spotlight": "lens_air",
		"focus_room": "r_scrubber_bay",
		"allow_manual_next": false,
		"next_label": "",
	},
	{
		"id": "tut_send_porter",
		"act": 1,
		"act_title": "ACT I · CHIEF ENGINEER",
		"scenario": SCENARIO_ACT1,
		"role": KnowledgeStore.ROLE_ENG,
		"seed": 6001,
		"title": "Zero Lifts: Dispatch a Spine Porter With a Spare Part",
		"body": "Canonical Silos have ZERO lifts. Spare parts are stored physically in Supply Bays and must be carried by a Porter down the Double-Helix Spine stairs to the broken machine.",
		"move": "Click SEND PORTER: HAUL IMPELLER SEAL in the OPS panel on the right.",
		"spotlight": "ops_panel",
		"focus_room": "r_scrubber_bay",
		"allow_manual_next": false,
		"next_label": "",
	},
	{
		"id": "tut_wait_delivery",
		"act": 1,
		"act_title": "ACT I · CHIEF ENGINEER",
		"scenario": SCENARIO_ACT1,
		"role": KnowledgeStore.ROLE_ENG,
		"seed": 6001,
		"title": "Watch Your Porter Carry the Seal Down the Spine",
		"body": "Follow the amber PORTER pin descending the central stairs from L02 Supply Bay to L03 Air Scrubber Bay. Time speed controls sit in the top-right bar.",
		"move": "Wait for the Impeller Seal to arrive on site — click 2x or 4x in the top bar to speed up the climb!",
		"spotlight": "speed_controls",
		"focus_room": "",
		"allow_manual_next": false,
		"next_label": "",
	},
	{
		"id": "tut_open_workbench",
		"act": 1,
		"act_title": "ACT I · CHIEF ENGINEER",
		"scenario": SCENARIO_ACT1,
		"role": KnowledgeStore.ROLE_ENG,
		"seed": 6001,
		"title": "Open the Diagnostic Equipment Workbench",
		"body": "The Impeller Seal is on site! Opening a machine's Workbench drops time to 0.25x Focus Mode so you can diagnose physical symptoms calmly.",
		"move": "Click the glowing ! FAULT pin on the cutaway, or click OPEN AIR SCRUBBER WORKBENCH on the right.",
		"spotlight": "ops_panel",
		"focus_room": "r_scrubber_bay",
		"allow_manual_next": false,
		"next_label": "",
	},
	{
		"id": "tut_safe_lockout",
		"act": 1,
		"act_title": "ACT I · CHIEF ENGINEER",
		"scenario": SCENARIO_ACT1,
		"role": KnowledgeStore.ROLE_ENG,
		"seed": 6001,
		"title": "Engage Safe Lockout Before Touching Live Machinery",
		"body": "Working on an energized machine risks a 25% electrical arc fault. Engaging Safe Lockout isolates line power so you can swap parts cleanly.",
		"move": "Click ENGAGE SAFE LOCKOUT inside the Workbench.",
		"spotlight": "workbench_lockout",
		"focus_room": "",
		"allow_manual_next": false,
		"next_label": "",
	},
	{
		"id": "tut_swap_seal",
		"act": 1,
		"act_title": "ACT I · CHIEF ENGINEER",
		"scenario": SCENARIO_ACT1,
		"role": KnowledgeStore.ROLE_ENG,
		"seed": 6001,
		"title": "Swap the Failing Impeller Seal",
		"body": "Notice the gauges and clue callouts point to the seized Impeller Seal. Because your Porter delivered 1x Seal to this room, the swap bay is unlocked.",
		"move": "Click SWAP on the Impeller Seal component inside the Workbench.",
		"spotlight": "workbench_components",
		"focus_room": "",
		"allow_manual_next": false,
		"next_label": "",
	},
	{
		"id": "tut_reenergize_and_reset",
		"act": 1,
		"act_title": "ACT I · CHIEF ENGINEER",
		"scenario": SCENARIO_ACT1,
		"role": KnowledgeStore.ROLE_ENG,
		"seed": 6001,
		"title": "Re-Energize the Machine & Reset Any Tripped Breaker",
		"body": "Nice repair! Safe Lockout keeps the machine switched OFF until you clear it — and if the overload tripped the upstream Life-Support Breaker, reset it to restore lights and air.",
		"move": "Click CLEAR LOCKOUT / RE-ENERGIZE (and click any red TRIPPED breaker to reset it to green ON).",
		"spotlight": "workbench_lockout_or_ops",
		"focus_room": "r_scrubber_bay",
		"allow_manual_next": false,
		"next_label": "",
	},
	{
		"id": "tut_standing_policies",
		"act": 1,
		"act_title": "ACT I · CHIEF ENGINEER",
		"scenario": SCENARIO_ACT1,
		"role": KnowledgeStore.ROLE_ENG,
		"seed": 6001,
		"title": "Delegate Routine Upkeep With Auto-Crew Policies",
		"body": "In the 31-room SILO-09 campaign, you don't need to micromanage every seal. Standing Policies tell your Engineering crews to auto-haul spares, repair wear, and reset cleared breakers.",
		"move": "Click the SYSTEMS tab on the right and toggle any Auto-Crew policy ON (or click CONTINUE TO ACT II).",
		"spotlight": "systems_tab",
		"focus_room": "",
		"allow_manual_next": true,
		"next_label": "CONTINUE TO ACT II (HEAD OF IT)",
	},
	# === ACT II: HEAD OF IT — BLIND SPOTS & INFORMATION LEVERAGE ===
	{
		"id": "tut_it_blindspot",
		"act": 2,
		"act_title": "ACT II · HEAD OF IT",
		"scenario": SCENARIO_ACT2,
		"role": KnowledgeStore.ROLE_IT,
		"seed": 6001,
		"title": "Same Crisis, Different Eyes: Lift the IT Blind Spot",
		"body": "Welcome to Head of IT! You run cables, cameras, and official reports — you CANNOT flip breakers or fix pumps. L03 glows crimson because a dead Data Relay blinds your sensors.",
		"move": "In the OPS panel, spend Compute to RESTORE SPINE DATA RELAY (8 CMP) or ASK INFORMANT IN BAY (6 CMP).",
		"spotlight": "ops_panel",
		"focus_room": "r_scrubber_bay",
		"allow_manual_next": false,
		"next_label": "",
	},
	{
		"id": "tut_it_disclosure",
		"act": 2,
		"act_title": "ACT II · HEAD OF IT",
		"scenario": SCENARIO_ACT2,
		"role": KnowledgeStore.ROLE_IT,
		"seed": 6001,
		"title": "Truth vs. Leverage: File Your Official IT Disclosure",
		"body": "Blind spot lifted! Now AI Chief Engineer awaits your official report. Transmitting the verified fault gets it fixed fast (+Trust). Altering or Suppressing hides fallout short-term, but risks a Suspicion spike if crews inspect in person!",
		"move": "Choose TRANSMIT VERIFIED FAULT, ALTER REPORT, or SUPPRESS TELEMETRY on the gold Disclosure card.",
		"spotlight": "ops_panel",
		"focus_room": "r_scrubber_bay",
		"allow_manual_next": false,
		"next_label": "",
	},
	# === ACT III: QUARTERMASTER — WATER, HEAT & SPINE SUPPLY ===
	{
		"id": "tut_qm_supply",
		"act": 3,
		"act_title": "ACT III · QUARTERMASTER",
		"scenario": SCENARIO_ACT3,
		"role": KnowledgeStore.ROLE_QM,
		"seed": 7070,
		"title": "Command Spine Porter Squads & Priority Lanes",
		"body": "Meet Quartermaster on Hydro-Thermal Depot 07! Notice the blue Water Lens showing live pipe pressure and crimson leaks. You control stair lane speed, Porter squads, and urgent bay requisitions.",
		"move": "Click PARTS EXPRESS in OPS to accelerate spare-part climbs, or dispatch a Relay/Seal haul to a requesting bay.",
		"spotlight": "ops_panel",
		"focus_room": "ht_pump_room",
		"allow_manual_next": false,
		"next_label": "",
	},
	{
		"id": "tut_qm_craft",
		"act": 3,
		"act_title": "ACT III · QUARTERMASTER",
		"scenario": SCENARIO_ACT3,
		"role": KnowledgeStore.ROLE_QM,
		"seed": 7070,
		"title": "Fabricate Conserved Spare Parts From Scrap Stock",
		"body": "Nothing in SILO spawns from thin air — every seal, relay, coil, and scrap bundle is strictly conserved. Use a powered Workshop Fabrication Lathe to keep spare stocks healthy.",
		"move": "Open the SYSTEMS tab on the right and click SEAL (1 SCRAP) or RELAY (1 SCRAP) to queue fabrication.",
		"spotlight": "systems_tab",
		"focus_room": "",
		"allow_manual_next": false,
		"next_label": "",
	},
	{
		"id": "tut_complete",
		"act": 3,
		"act_title": "TUTORIAL COMPLETE",
		"scenario": SCENARIO_ACT3,
		"role": KnowledgeStore.ROLE_QM,
		"seed": 7070,
		"title": "First Shift Complete — You're Ready for SILO-09!",
		"body": "You've mastered the living cutaway, lenses, Zero-Lift Spine hauls, Safe Lockout Workbench repairs, Standing Policies, IT Blind Spots & Disclosure, and Quartermaster Supply & Fabrication.",
		"move": "Launch the full 31-room SILO-09 Campaign, explore all Scenarios & Roles, or keep experimenting right here!",
		"spotlight": "",
		"focus_room": "",
		"allow_manual_next": false,
		"is_graduation": true,
		"next_label": "",
	},
]

var active: bool = false
var completed: bool = false
var step_index: int = 0
var _step_start_hauls: int = 0
var _step_start_crafts: int = 0
var _step_start_lens: String = ""
var _step_entered_elapsed: float = 0.0
var _celebration_flash: String = ""


func load_prefs(path: String = PREFS_PATH) -> void:
	if not FileAccess.file_exists(path):
		completed = false
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		completed = bool((parsed as Dictionary).get("completed", false))


func save_prefs(path: String = PREFS_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"completed": completed}, "\t"))
	f.close()
	return true


func start_tutorial(start_act: int = 1) -> Dictionary:
	active = true
	_celebration_flash = ""
	step_index = _first_step_index_for_act(start_act)
	return get_current_step()


func stop_tutorial() -> void:
	active = false
	_celebration_flash = ""


func get_current_step() -> Dictionary:
	if not active or step_index < 0 or step_index >= STEPS.size():
		return {}
	return STEPS[step_index]


func get_step_count() -> int:
	return STEPS.size()


func get_progress_ratio() -> float:
	if STEPS.size() <= 1:
		return 1.0
	return clampf(float(step_index) / float(STEPS.size() - 1), 0.0, 1.0)


func on_step_entered(ws: WorldState, active_lens: String) -> void:
	_step_start_lens = active_lens
	_step_start_hauls = ws.logistics.completed_hauls if ws != null else 0
	_step_start_crafts = ws.quartermaster.completed_crafts if ws != null else 0
	_step_entered_elapsed = ws.clock.sim_elapsed_seconds if ws != null else 0.0


func consume_celebration() -> String:
	var msg := _celebration_flash
	_celebration_flash = ""
	return msg


func advance_step(reason_msg: String = "") -> Dictionary:
	## Advances to the next step; returns {advanced, step, needs_scene_reload, completed_now}.
	if not active:
		return {"advanced": false, "step": {}, "needs_scene_reload": false, "completed_now": false}
	var prev := get_current_step()
	if step_index >= STEPS.size() - 1:
		completed = true
		save_prefs()
		return {"advanced": false, "step": prev, "needs_scene_reload": false, "completed_now": true}

	step_index += 1
	var nxt := get_current_step()
	_celebration_flash = reason_msg if not reason_msg.is_empty() else "STEP COMPLETE!"
	var needs_reload := (
		str(prev.get("scenario", "")) != str(nxt.get("scenario", ""))
		or str(prev.get("role", "")) != str(nxt.get("role", ""))
	)
	var completed_now := bool(nxt.get("is_graduation", false))
	if completed_now:
		completed = true
		save_prefs()
	return {
		"advanced": true,
		"step": nxt,
		"needs_scene_reload": needs_reload,
		"completed_now": completed_now,
	}


func jump_to_act(act_num: int) -> Dictionary:
	var prev := get_current_step()
	step_index = _first_step_index_for_act(act_num)
	var nxt := get_current_step()
	var needs_reload := (
		str(prev.get("scenario", "")) != str(nxt.get("scenario", ""))
		or str(prev.get("role", "")) != str(nxt.get("role", ""))
	)
	return {
		"advanced": true,
		"step": nxt,
		"needs_scene_reload": needs_reload,
		"completed_now": false,
	}


func evaluate_live(ws: WorldState, ui_ctx: Dictionary) -> Dictionary:
	## Evaluates live WorldState + UI state; returns advance_step() result when the current step's goal is achieved!
	if not active or ws == null or not ws.blueprint_mode:
		return {"advanced": false, "step": get_current_step(), "needs_scene_reload": false, "completed_now": false}

	var cur := get_current_step()
	if cur.is_empty() or bool(cur.get("is_graduation", false)):
		return {"advanced": false, "step": cur, "needs_scene_reload": false, "completed_now": false}

	var sid := str(cur["id"])
	var active_lens := str(ui_ctx.get("active_lens", ""))
	var workbench_open := bool(ui_ctx.get("workbench_open", false))
	var camera_interacted := bool(ui_ctx.get("camera_interacted", false))

	match sid:
		"tut_welcome_camera":
			if camera_interacted or workbench_open or (not ws.logistics.get_active_jobs().is_empty()):
				return advance_step("GREAT — YOU'RE READING THE CUTAWAY!")

		"tut_power_lens":
			var switched := (active_lens in ["air", "power", "water", "data", "heat"]) and (active_lens != _step_start_lens)
			if switched or active_lens == "air" or workbench_open:
				return advance_step("LENS ACTIVE — LIVE NETWORKS VISIBLE!")

		"tut_send_porter":
			var has_job := not ws.logistics.get_active_jobs().is_empty()
			var has_on_site := ws.logistics.get_room_item_count("r_scrubber_bay", "part_seal") > 0
			var already_fixed := ws.equipment.get_worst_component_health("eq_scrubber_01") >= 60.0
			if has_job or has_on_site or already_fixed:
				return advance_step("PORTER DISPATCHED DOWN THE SPINE!")

		"tut_wait_delivery":
			var on_site := ws.logistics.get_room_item_count("r_scrubber_bay", "part_seal") > 0
			var fixed := ws.equipment.get_worst_component_health("eq_scrubber_01") >= 60.0
			if on_site or fixed or ws.logistics.completed_hauls > _step_start_hauls:
				return advance_step("IMPELLER SEAL DELIVERED ON SITE!")

		"tut_open_workbench":
			var fixed := ws.equipment.get_worst_component_health("eq_scrubber_01") >= 60.0
			if workbench_open or fixed:
				return advance_step("WORKBENCH OPEN — 0.25x FOCUS ACTIVE!")

		"tut_safe_lockout":
			var inst := ws.equipment.get_instance("eq_scrubber_01")
			var iso := bool(inst.get("isolated", false))
			var fixed := ws.equipment.get_worst_component_health("eq_scrubber_01") >= 60.0
			if iso or fixed:
				return advance_step("SAFE LOCKOUT ENGAGED — ZERO ARC RISK!")

		"tut_swap_seal":
			if ws.equipment.get_worst_component_health("eq_scrubber_01") >= 60.0:
				return advance_step("IMPELLER SEAL SWAPPED!")

		"tut_reenergize_and_reset":
			var inst := ws.equipment.get_instance("eq_scrubber_01")
			var unlocked := not bool(inst.get("isolated", false))
			var breakers_ok := ws.power_net.tripped_breakers.is_empty()
			var fixed := ws.equipment.get_worst_component_health("eq_scrubber_01") >= 60.0
			if fixed and unlocked and breakers_ok:
				return advance_step("SCRUBBER ONLINE & LIFE-SUPPORT RESTORED!")

		"tut_standing_policies":
			if ws.standing_policies.get_enabled_count() >= 1:
				return advance_step("AUTO-CREW POLICY ENABLED — MOVING TO ACT II!")

		"tut_it_blindspot":
			var tv := ws.get_role_view(KnowledgeStore.ROLE_IT, "eq_scrubber_01")
			var sig := str(tv.get("signal_status", KnowledgeStore.SIG_NO_SIGNAL))
			if sig in [KnowledgeStore.SIG_LIVE, KnowledgeStore.SIG_INFORMANT]:
				return advance_step("BLIND SPOT LIFTED — REAL FAULT REVEALED!")

		"tut_it_disclosure":
			if not ws.knowledge.signed_reports.is_empty():
				return advance_step("IT DISCLOSURE FILED — MOVING TO ACT III!")

		"tut_qm_supply":
			var express := ws.quartermaster.priority_lane == QuartermasterState.LANE_PARTS_EXPRESS
			var dispatched := (not ws.logistics.get_active_jobs().is_empty()) or (ws.logistics.completed_hauls > _step_start_hauls)
			if express or dispatched:
				return advance_step("SPINE SUPPLY LANE ENGAGED!")

		"tut_qm_craft":
			if (not ws.quartermaster.craft_queue.is_empty()) or (ws.quartermaster.completed_crafts > _step_start_crafts):
				return advance_step("FABRICATION QUEUED — FIRST SHIFT MASTERED!")

	return {"advanced": false, "step": cur, "needs_scene_reload": false, "completed_now": false}


static func _first_step_index_for_act(act_num: int) -> int:
	var clamped := clampi(act_num, 1, 3)
	for i in range(STEPS.size()):
		if int(STEPS[i].get("act", 1)) == clamped:
			return i
	return 0
