class_name SystemicCampaign
extends RefCounted
## V3-4 Systemic 30-Cycle Campaign & Plain-English Guided Objective Coordinator (ADR-042).
## Binds Ticket #01 to real physical hardware (eq_pump_l06, eq_relay_l06, physical warehouse stock),
## tracks Act I-III progression & Win/Loss states for both Chief Engineer and Head of IT,
## and drives Foundry spare-parts manufacturing with strict LogisticsSim conservation.

const OUTCOME_ACTIVE := "active"
const OUTCOME_VICTORY := "victory"
const OUTCOME_COLLAPSE := "collapse"
const OUTCOME_PURGED := "purged"
const OUTCOME_DISMISSED := "dismissed"

var enabled: bool = false
var target_cycles: int = 30
var endless_continued: bool = false
var outcome: String = OUTCOME_ACTIVE
var outcome_reason: String = ""
var ticket_01: Dictionary = {}
var ticket_01_resolved: bool = false
var last_resupply_cycle: int = 0
var low_air_collapse_s: float = 0.0
var foundry_parts_crafted: int = 0


func configure(scenario_cfg: Dictionary, ws: WorldState) -> void:
	target_cycles = int(scenario_cfg.get("campaign_cycles", 0))
	enabled = target_cycles > 0
	endless_continued = false
	outcome = OUTCOME_ACTIVE
	outcome_reason = ""
	ticket_01 = (scenario_cfg.get("ticket_01", {}) as Dictionary).duplicate(true)
	ticket_01_resolved = false
	last_resupply_cycle = ws.clock.total_cycles if ws != null else 0
	low_air_collapse_s = 0.0
	foundry_parts_crafted = 0


func reset() -> void:
	enabled = false
	target_cycles = 30
	endless_continued = false
	outcome = OUTCOME_ACTIVE
	outcome_reason = ""
	ticket_01.clear()
	ticket_01_resolved = false
	last_resupply_cycle = 0
	low_air_collapse_s = 0.0
	foundry_parts_crafted = 0


func get_act_number(ws: WorldState) -> int:
	if ws == null:
		return 1
	var c := ws.clock.total_cycles + 1
	if c <= 10:
		return 1
	if c <= 20:
		return 2
	return 3


func get_act_label(ws: WorldState) -> String:
	match get_act_number(ws):
		1:
			return "ACT I · CONTAINMENT"
		2:
			return "ACT II · GRID STRAIN"
		_:
			return "ACT III · ENDURANCE"


func continue_endless() -> bool:
	if outcome != OUTCOME_VICTORY:
		return false
	endless_continued = true
	outcome = OUTCOME_ACTIVE
	outcome_reason = ""
	return true


func enable_endless_soak() -> void:
	## Allows multi-decade (600-cycle / 50-year) systemic continuity past Act III Cycle 30.
	endless_continued = true
	if outcome == OUTCOME_VICTORY:
		outcome = OUTCOME_ACTIVE
		outcome_reason = ""


func step(ws: WorldState, sim_dt: float) -> void:
	if ws == null or not ws.blueprint_mode or sim_dt <= 0.0:
		return

	# 1. Check Ticket #01 physical hardware resolution (real pump seal fixed, lockout cleared & energized!)
	if not ticket_01.is_empty() and not ticket_01_resolved:
		var teq := str(ticket_01.get("target_eq_id", ""))
		if ws.equipment.instances.has(teq):
			var tinst: Dictionary = ws.equipment.instances[teq]
			var energized_ok := (not bool(tinst.get("isolated", false))) and (str(tinst.get("power_role", "none")) == "none" or float(tinst.get("powered_ratio", 0.0)) >= 0.45)
			if ws.equipment.get_worst_component_health(teq) >= 85.0 and energized_ok:
				ticket_01_resolved = true
				ws.eng_standing = clampf(ws.eng_standing + 6.0, 0.0, 100.0)
				ws.causal_log.emit_event(
					ws.clock.sim_elapsed_seconds,
					ws.clock.format_label(),
					"ticket_01_resolved",
					"info",
					str(tinst["room_id"]),
					teq,
					"TICKET #01 RESOLVED: %s OPERATIONAL" % str(tinst["name"]),
					"Spare-part replacement, lockout clearance, and breaker power restored live operation."
				)

	# 2. Per-cycle Foundry physical spare-part manufacturing (strict conservation via produce_item!)
	var cur_cycle := ws.clock.total_cycles
	if cur_cycle > last_resupply_cycle:
		var cycles_passed := cur_cycle - last_resupply_cycle
		last_resupply_cycle = cur_cycle
		var wh := ws.get_primary_warehouse_room()
		var foundry := ws.resolve_room_tag("foundry")
		var foundry_powered := foundry.is_empty() or ws.get_room_power_state(foundry) == WorldState.POWER_POWERED
		if not wh.is_empty() and foundry_powered:
			var wh_max := int((ws.logistics.containers.get(wh, {}) as Dictionary).get("max_slots", 24))
			var coil_cap := maxi(3, int(wh_max / 8))
			var seal_cap := maxi(5, int(wh_max / 4))
			var relay_cap := maxi(5, int(wh_max / 4))
			var scrap_cap := maxi(3, int(wh_max / 8))
			for _c in range(cycles_passed):
				# Proportional scarcity-first Foundry manufacturing so small or large warehouses never deadlock coils!
				var seal_n := ws.logistics.get_silo_stored("part_seal")
				var relay_n := ws.logistics.get_silo_stored("part_relay")
				var coil_n := ws.logistics.get_silo_stored("part_coil")
				if coil_n < coil_cap and ((cur_cycle % 2) == 0 or coil_n < 2):
					if ws.logistics.produce_item(wh, "part_coil", 1):
						foundry_parts_crafted += 1
						coil_n += 1
				var wh_free := wh_max - ws.logistics.get_room_total_stored(wh)
				var reserve_ok := wh_free >= 2 or coil_n >= 2
				if reserve_ok and seal_n < seal_cap and ws.logistics.produce_item(wh, "part_seal", 1):
					foundry_parts_crafted += 1
				wh_free = wh_max - ws.logistics.get_room_total_stored(wh)
				reserve_ok = wh_free >= 2 or coil_n >= 2
				if reserve_ok and relay_n < relay_cap and ws.logistics.produce_item(wh, "part_relay", 1):
					foundry_parts_crafted += 1
				if (cur_cycle % 2) == 1 and ws.logistics.get_silo_stored("scrap_stock") < scrap_cap and (wh_max - ws.logistics.get_room_total_stored(wh)) >= 2:
					ws.logistics.produce_item(wh, "scrap_stock", 1)
			ws.systemic_inventory = ws.logistics.get_inventory_summary()

	if not enabled or outcome != OUTCOME_ACTIVE:
		return

	# 3. Crisis, departmental standing neglect & Win/Loss evaluation across the 30-cycle campaign
	if ws.active_role_id == KnowledgeStore.ROLE_ENG:
		var has_unaddressed := (not ws.power_net.tripped_breakers.is_empty()) or (ws.atmosphere.avg_air_quality_pct < 70.0) or (
			ws.fluid_net.has_water_network and (ws.fluid_net.active_leak_count > 0 or ws.fluid_net.avg_water_pressure_pct < 50.0)
		)
		if has_unaddressed:
			var pen := 0.35 if ws.atmosphere.avg_air_quality_pct < 55.0 else 0.18
			ws.eng_standing = maxf(0.0, ws.eng_standing - pen * sim_dt)
	elif ws.active_role_id == KnowledgeStore.ROLE_QM and ws.quartermaster != null:
		if (not ws.quartermaster.get_open_requisitions(ws).is_empty()) and (ws.atmosphere.avg_air_quality_pct < 72.0 or ws.habitat.rations_pct < 35.0):
			ws.quartermaster.qm_standing = maxf(0.0, ws.quartermaster.qm_standing - 0.20 * sim_dt)

	if ws.atmosphere.avg_air_quality_pct < 20.0:
		low_air_collapse_s += sim_dt
	else:
		low_air_collapse_s = maxf(0.0, low_air_collapse_s - sim_dt * 0.5)

	if low_air_collapse_s >= 28.0:
		outcome = OUTCOME_COLLAPSE
		outcome_reason = "Silo-wide air quality collapsed below survivable limits."
	elif ws.active_role_id == KnowledgeStore.ROLE_IT and ws.habitat.it_suspicion >= 98.0:
		outcome = OUTCOME_PURGED
		outcome_reason = "Security & Council suspicion reached 98% — IT Core leadership purged."
	elif ws.active_role_id == KnowledgeStore.ROLE_ENG and ws.eng_standing <= 5.0:
		outcome = OUTCOME_DISMISSED
		outcome_reason = "Engineering standing collapsed — Chief Engineer dismissed from duty."
	elif ws.active_role_id == KnowledgeStore.ROLE_QM and ws.quartermaster != null and ws.quartermaster.qm_standing <= 5.0:
		outcome = OUTCOME_DISMISSED
		outcome_reason = "Quartermaster standing collapsed — supply reserves and ration logistics failed."
	elif not endless_continued and ws.clock.total_cycles >= target_cycles:
		outcome = OUTCOME_VICTORY
		outcome_reason = "Completed %d Watch Cycles on %s with live infrastructure intact!" % [target_cycles, ws.silo_name]


func get_guided_objective(ws: WorldState) -> Dictionary:
	## Produces a crystal-clear, plain-English 'WHAT IS HAPPENING / NEXT STEP' guide
	## tailored strictly to the player's role and current real physical state (ZERO raw IDs!).
	if ws == null or not ws.blueprint_mode:
		return {"headline": "", "next_step": "", "focus_room_id": "", "focus_eq_id": "", "severity": "info"}

	if outcome == OUTCOME_VICTORY:
		return {
			"headline": "CAMPAIGN COMPLETE — %d WATCH CYCLES SURVIVED!" % target_cycles,
			"next_step": "You stabilized %s across all three Acts. Continue into Endless Mode or switch roles to replay the same crisis." % ws.silo_name,
			"focus_room_id": "",
			"focus_eq_id": "",
			"severity": "ok",
		}
	if outcome != OUTCOME_ACTIVE:
		return {
			"headline": "WATCH FAILED — %s" % outcome.to_upper(),
			"next_step": outcome_reason + " Open MENU [ESC] or use the Watch Summary actions to Replay or Switch Role.",
			"focus_room_id": "",
			"focus_eq_id": "",
			"severity": "crit",
		}

	var role := ws.active_role_id
	var fault_eq := ws.get_primary_fault_target()
	var fault_inst := ws.equipment.get_instance(fault_eq)
	var fault_name := str(fault_inst.get("name", "Life-Support Machine"))
	var fault_room := str(fault_inst.get("room_id", ""))
	var fault_rname := str(ws.rooms.get(fault_room, {}).get("name", "Equipment Bay"))

	if role == KnowledgeStore.ROLE_OBSERVER:
		return {
			"headline": "AUTONOMOUS OBSERVER — WATCH ALL DEPARTMENTS CO-OPERATE",
			"next_step": "IT: %s  |  Eng: %s  |  QM: %s" % [ws.dept_ai.it_status_text, ws.dept_ai.eng_status_text, ws.dept_ai.qm_status_text],
			"focus_room_id": fault_room,
			"focus_eq_id": fault_eq,
			"severity": "intel",
		}

	if role == KnowledgeStore.ROLE_QM:
		var reqs := ws.quartermaster.get_open_requisitions(ws)
		if not reqs.is_empty():
			var r0: Dictionary = reqs[0]
			var r_kind := str(r0.get("kind", ""))
			if r_kind == "repair_part":
				return {
					"headline": "REQUISITION: SEND %s TO %s" % [str(r0["item_name"]).to_upper(), str(r0["room_name"]).to_upper()],
					"next_step": "Engineering AI needs %s on site. Set Parts Express lane and click DISPATCH HAUL (or craft more from Scrap Stock) in the right panel." % str(r0["item_name"]),
					"focus_room_id": str(r0["room_id"]),
					"focus_eq_id": "",
					"severity": "warn",
				}
			return {
				"headline": "LOW WAREHOUSE RESERVE: %s" % str(r0["item_name"]).to_upper(),
				"next_step": "Click CRAFT %s in the Workshop card to turn Reclaimed Scrap into spare parts." % str(r0["item_name"]).to_upper(),
				"focus_room_id": str(r0["room_id"]),
				"focus_eq_id": "",
				"severity": "warn",
			}
		return {
			"headline": "SUPPLY LINES STEADY — MANAGE SQUADS & WORKSHOP",
			"next_step": "Balance Porter Spine squads, craft spare parts from Reclaimed Scrap, or dispatch Ration Relief crates to lower civil unrest.",
			"focus_room_id": ws.get_primary_warehouse_room(),
			"focus_eq_id": "",
			"severity": "ok",
		}

	if role == KnowledgeStore.ROLE_IT:
		var relay_eq := ws.get_primary_relay_target()
		var fault_view := ws.get_role_view(KnowledgeStore.ROLE_IT, fault_eq) if not fault_eq.is_empty() else {}
		var sig := str(fault_view.get("signal_status", KnowledgeStore.SIG_NO_SIGNAL))
		var known := sig in [KnowledgeStore.SIG_LIVE, KnowledgeStore.SIG_INFORMANT]
		if not fault_eq.is_empty() and not known:
			var r_inst := ws.equipment.get_instance(relay_eq)
			var r_name := str(r_inst.get("name", "Data Relay"))
			var r_room := str(r_inst.get("room_id", fault_room))
			return {
				"headline": "STEP 1: BLIND SPOT AT %s" % fault_rname.to_upper(),
				"next_step": "Cameras & sensors are cut off. Click RESTORE %s (8 Compute) or ASK INFORMANT in the right panel to see what broke." % r_name.to_upper(),
				"focus_room_id": r_room,
				"focus_eq_id": relay_eq,
				"severity": "crit",
			}
		if not fault_eq.is_empty() and known and not ws.knowledge.has_filed_report_for(fault_eq) and ws.equipment.get_worst_component_health(fault_eq) < 55.0:
			return {
				"headline": "STEP 2: DECIDE WHAT TO TELL ENGINEERING",
				"next_step": "Telemetry shows %s is failing. In the gold card on the right, send a Verified Report (fast fix), Alter Report (divert Engineering), or Suppress." % fault_name,
				"focus_room_id": fault_room,
				"focus_eq_id": fault_eq,
				"severity": "warn",
			}
		if not ws.data_net.get_offline_relays(ws.equipment).is_empty():
			var off_r := ws.data_net.get_offline_relays(ws.equipment)[0]
			var oi := ws.equipment.get_instance(off_r)
			return {
				"headline": "DATA RELAY OFFLINE: %s" % str(oi.get("name", "Data Relay")).to_upper(),
				"next_step": "Click the offline relay on the cutaway or restore it in the right panel to regain surveillance.",
				"focus_room_id": str(oi.get("room_id", "")),
				"focus_eq_id": off_r,
				"severity": "warn",
			}
		var cyc_info := "Cycle %d/%d (%s)" % [ws.clock.total_cycles + 1, target_cycles, get_act_label(ws)] if enabled else "All data trunks online"
		return {
			"headline": "IT TELEMETRY ONLINE — %s" % cyc_info,
			"next_step": "Watch Chief Engineer AI react on the cutaway. Keep Suspicion below 85% and tap any room or machine to trace signals.",
			"focus_room_id": fault_room,
			"focus_eq_id": fault_eq,
			"severity": "ok",
		}

	# --- CHIEF ENGINEER GUIDED STEPS ---
	var worst_h := ws.equipment.get_worst_component_health(fault_eq) if not fault_eq.is_empty() else 100.0
	var bad_part := _find_needed_part(ws, fault_eq)
	var part_name := DwellerStore.item_display_name(bad_part) if not bad_part.is_empty() else "Spare Part"

	if not fault_eq.is_empty() and worst_h < 55.0:
		var has_local := (not bad_part.is_empty()) and ws.logistics.get_room_available(fault_room, bad_part) >= 1
		var hauling_now := false
		for aj in ws.logistics.get_active_jobs():
			if str(aj["kind"]) == LogisticsSim.JOB_HAUL_PART and str(aj["dst_room_id"]) == fault_room:
				hauling_now = true
				break
		if not has_local and not hauling_now:
			return {
				"headline": "STEP 1: %s FAILING IN %s" % [fault_name.to_upper(), fault_rname.to_upper()],
				"next_step": "Click SEND PORTER in the right panel (or enable Auto-Haul Policy) to carry 1x %s down the Spine stairs." % part_name,
				"focus_room_id": fault_room,
				"focus_eq_id": fault_eq,
				"severity": "crit",
			}
		if not has_local and hauling_now:
			return {
				"headline": "STEP 2: PORTER CLIMBING SPINE WITH %s" % part_name.to_upper(),
				"next_step": "Watch the glowing amber cargo tag travel down the stairs to %s (use 2x/4x speed if you like!)." % fault_rname,
				"focus_room_id": fault_room,
				"focus_eq_id": fault_eq,
				"severity": "intel",
			}
		return {
			"headline": "STEP 3: %s DELIVERED — REPAIR %s" % [part_name.to_upper(), fault_name.to_upper()],
			"next_step": "Click OPEN WORKBENCH on the right (or tap the machine), flip Safe Lockout ON, and swap the damaged part.",
			"focus_room_id": fault_room,
			"focus_eq_id": fault_eq,
			"severity": "warn",
		}

	if not ws.power_net.tripped_breakers.is_empty():
		var bid := ws.power_net.tripped_breakers[0]
		var binst := ws.equipment.get_instance(bid)
		return {
			"headline": "STEP 4: RESET TRIPPED %s" % str(binst.get("name", "Breaker")).to_upper(),
			"next_step": "The fault is cleared! Click the red TRIPPED breaker button in the right panel to bring lights and power back online.",
			"focus_room_id": str(binst.get("room_id", "")),
			"focus_eq_id": bid,
			"severity": "warn",
		}

	# Check if any repaired Engineering machine is still Locked Out (isolated == true -> OFF / 0% power!)
	for iid in ws.equipment.order:
		var inst_l: Dictionary = ws.equipment.instances[iid]
		if str(inst_l.get("owner_dept", "engineering")) != "engineering":
			continue
		if bool(inst_l.get("isolated", false)) and ws.equipment.get_worst_component_health(iid) >= 55.0:
			var lname := str(inst_l.get("name", "Machine"))
			return {
				"headline": "STEP 5: RE-ENERGIZE %s (CLEAR LOCKOUT)" % lname.to_upper(),
				"next_step": "The part is fixed, but %s is still Locked Out (OFF · 0%% power). Click RE-ENERGIZE in the right panel or click the Lockout button in the Workbench." % lname,
				"focus_room_id": str(inst_l.get("room_id", "")),
				"focus_eq_id": iid,
				"severity": "warn",
			}

	var cyc_txt := "Cycle %d/%d (%s)" % [ws.clock.total_cycles + 1, target_cycles, get_act_label(ws)] if enabled else "Grid & Air Stable"
	return {
		"headline": "ALL SYSTEMS STABLE — %s" % cyc_txt,
		"next_step": "Toggle Standing Policies on the right to automate routine wear, or speed up time (2x/4x) to advance the campaign.",
		"focus_room_id": fault_room,
		"focus_eq_id": fault_eq,
		"severity": "ok",
	}


static func _find_needed_part(ws: WorldState, eq_id: String) -> String:
	var inst := ws.equipment.get_instance(eq_id)
	if inst.is_empty():
		return ""
	var comps: Dictionary = inst["components"]
	var worst_h := 101.0
	var part := ""
	for cid in inst["component_order"]:
		var c: Dictionary = comps[cid]
		var h := float(c["health"])
		if h < worst_h:
			worst_h = h
			part = str(c.get("repair_item", "part_seal"))
	return part


func to_dict() -> Dictionary:
	return {
		"enabled": enabled,
		"target_cycles": target_cycles,
		"endless_continued": endless_continued,
		"outcome": outcome,
		"outcome_reason": outcome_reason,
		"ticket_01": ticket_01.duplicate(true),
		"ticket_01_resolved": ticket_01_resolved,
		"last_resupply_cycle": last_resupply_cycle,
		"low_air_collapse_s": low_air_collapse_s,
		"foundry_parts_crafted": foundry_parts_crafted,
	}


func from_dict(data: Dictionary) -> void:
	enabled = bool(data.get("enabled", false))
	target_cycles = int(data.get("target_cycles", 30))
	endless_continued = bool(data.get("endless_continued", false))
	outcome = str(data.get("outcome", OUTCOME_ACTIVE))
	outcome_reason = str(data.get("outcome_reason", ""))
	ticket_01 = (data.get("ticket_01", {}) as Dictionary).duplicate(true)
	ticket_01_resolved = bool(data.get("ticket_01_resolved", false))
	last_resupply_cycle = int(data.get("last_resupply_cycle", 0))
	low_air_collapse_s = float(data.get("low_air_collapse_s", 0.0))
	foundry_parts_crafted = int(data.get("foundry_parts_crafted", 0))
