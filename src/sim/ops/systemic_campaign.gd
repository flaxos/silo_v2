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
var low_water_collapse_s: float = 0.0
var it_neglect_s: float = 0.0
var last_it_action_sim_t: float = 0.0
var _sandbox_air_warned: bool = false
var foundry_parts_crafted: int = 0
var foundry_idle_reason: String = ""
var triggered_waves: Dictionary = {}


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
	low_water_collapse_s = 0.0
	it_neglect_s = 0.0
	last_it_action_sim_t = ws.clock.sim_elapsed_seconds if ws != null else 0.0
	_sandbox_air_warned = false
	foundry_parts_crafted = 0
	foundry_idle_reason = ""
	triggered_waves.clear()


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
	low_water_collapse_s = 0.0
	it_neglect_s = 0.0
	last_it_action_sim_t = 0.0
	_sandbox_air_warned = false
	foundry_parts_crafted = 0
	foundry_idle_reason = ""
	triggered_waves.clear()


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


func get_wear_multiplier(ws: WorldState) -> float:
	if not enabled or ws == null:
		return 1.0
	if endless_continued:
		return 1.20
	var cyc := ws.clock.total_cycles + 1
	if cyc >= 26:
		return 1.55
	if cyc >= 21:
		return 1.32
	if cyc in [16, 17]:
		return 1.42
	if cyc >= 11:
		return 1.20
	return 1.0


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

	# 2. Per-cycle Scrap-Backed Foundry Manufacturing & Reclamation (strict LogisticsSim conservation!)
	var cur_cycle := ws.clock.total_cycles
	if cur_cycle > last_resupply_cycle:
		var cycles_passed := cur_cycle - last_resupply_cycle
		last_resupply_cycle = cur_cycle
		if ws.power_net.tripped_breakers.is_empty():
			ws.equipment.decay_quiet_breaker_streaks()
		_step_foundry_manufacturing(ws, cycles_passed, cur_cycle)

	if not enabled or outcome != OUTCOME_ACTIVE:
		if enabled == false and ws.blueprint_mode:
			if ws.atmosphere.avg_air_quality_pct < 20.0:
				low_air_collapse_s += sim_dt
				if low_air_collapse_s >= 28.0 and not _sandbox_air_warned:
					_sandbox_air_warned = true
					ws.shadow_ops.push_alert(
						ws.clock.format_label(),
						"crit",
						"LIFE-SUPPORT COLLAPSE WARNING (SANDBOX)",
						"Avg Silo air dropped below 20%% for 28s — repair Scrubber / Pump relays now!",
						""
					)
			else:
				low_air_collapse_s = maxf(0.0, low_air_collapse_s - sim_dt * 0.5)
				if ws.atmosphere.avg_air_quality_pct >= 45.0:
					_sandbox_air_warned = false
		return

	if not endless_continued:
		_step_pressure_waves(ws, cur_cycle + 1)

	# 3. Crisis, departmental standing neglect & Win/Loss evaluation across the 30-cycle campaign
	if ws.active_role_id == KnowledgeStore.ROLE_ENG:
		var has_unaddressed := (not ws.power_net.tripped_breakers.is_empty()) or (ws.atmosphere.avg_air_quality_pct < 70.0) or (
			ws.fluid_net.has_water_network and (ws.fluid_net.active_leak_count > 0 or ws.fluid_net.avg_water_pressure_pct < 50.0)
		)
		if has_unaddressed:
			var pen := 0.28 if ws.atmosphere.avg_air_quality_pct < 65.0 else (0.04 if endless_continued else 0.14)
			ws.eng_standing = maxf(0.0, ws.eng_standing - pen * sim_dt)
	elif ws.active_role_id == KnowledgeStore.ROLE_QM and ws.quartermaster != null:
		if (not ws.quartermaster.get_open_requisitions(ws).is_empty()) and (ws.atmosphere.avg_air_quality_pct < 72.0 or ws.habitat.rations_pct < 35.0):
			ws.quartermaster.qm_standing = maxf(0.0, ws.quartermaster.qm_standing - 0.20 * sim_dt)
	elif ws.active_role_id == KnowledgeStore.ROLE_IT and not endless_continued:
		var off_relays := ws.data_net.get_offline_relays(ws.equipment).size()
		var unfiled_crit := false
		for fid in ws.get_prioritized_fault_targets(3):
			if ws.equipment.get_worst_component_health(fid) < 55.0 and not ws.knowledge.has_filed_report_for(fid):
				unfiled_crit = true
				break
		var idle_dur := maxf(0.0, ws.clock.sim_elapsed_seconds - last_it_action_sim_t)
		if (off_relays > 0 or unfiled_crit) and idle_dur >= 18.0:
			it_neglect_s += sim_dt
			if it_neglect_s >= 24.0:
				ws.knowledge.eng_trust_in_it = maxf(0.0, ws.knowledge.eng_trust_in_it - 0.55 * sim_dt)
				ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + 0.35 * sim_dt, 0.0, 100.0)
		else:
			it_neglect_s = maxf(0.0, it_neglect_s - sim_dt * 1.5)
			if off_relays == 0 and not unfiled_crit and ws.habitat.it_suspicion > 0.0:
				ws.habitat.it_suspicion = maxf(0.0, ws.habitat.it_suspicion - 0.025 * sim_dt)

	if ws.atmosphere.avg_air_quality_pct < 20.0:
		low_air_collapse_s += sim_dt
	else:
		low_air_collapse_s = maxf(0.0, low_air_collapse_s - sim_dt * 0.5)

	if ws.fluid_net.has_water_network and ws.fluid_net.avg_water_pressure_pct < 5.0 and (ticket_01_resolved or ws.clock.total_cycles >= 3):
		low_water_collapse_s += sim_dt
	else:
		low_water_collapse_s = maxf(0.0, low_water_collapse_s - sim_dt * 0.5)

	if low_air_collapse_s >= 28.0:
		outcome = OUTCOME_COLLAPSE
		outcome_reason = "Silo-wide air quality collapsed below survivable limits."
	elif not endless_continued and ws.fluid_net.has_water_network and low_water_collapse_s >= 180.0:
		outcome = OUTCOME_COLLAPSE
		outcome_reason = "Silo-wide water pressure collapsed below survivable distribution levels."
	elif ws.active_role_id == KnowledgeStore.ROLE_IT and ws.habitat.it_suspicion >= 92.0:
		outcome = OUTCOME_PURGED
		outcome_reason = "Security & Council suspicion reached 92% — IT Core leadership purged."
	elif ws.active_role_id == KnowledgeStore.ROLE_IT and ws.knowledge.eng_trust_in_it <= 12.0:
		outcome = OUTCOME_DISMISSED
		outcome_reason = "Engineering & Council revoked IT credentials after chronic misreporting or telemetry neglect."
	elif ws.active_role_id == KnowledgeStore.ROLE_ENG and ws.eng_standing <= 5.0:
		outcome = OUTCOME_DISMISSED
		outcome_reason = "Engineering standing collapsed — Chief Engineer dismissed from duty."
	elif ws.active_role_id == KnowledgeStore.ROLE_QM and ws.quartermaster != null and ws.quartermaster.qm_standing <= 5.0:
		outcome = OUTCOME_DISMISSED
		outcome_reason = "Quartermaster standing collapsed — supply reserves and ration logistics failed."
	elif not endless_continued and ws.clock.total_cycles >= target_cycles:
		outcome = OUTCOME_VICTORY
		outcome_reason = "Completed %d Watch Cycles on %s with live infrastructure intact!" % [target_cycles, ws.silo_name]


func record_it_action(sim_t: float) -> void:
	last_it_action_sim_t = maxf(last_it_action_sim_t, sim_t)
	it_neglect_s = maxf(0.0, it_neglect_s - 6.0)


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
		var bottler_qm := ws.quartermaster.get_equipment_status_by_def(ws, "eq_def_ration_station", true)
		if ws.habitat.rations_pct < 55.0 and ws.logistics.get_silo_available("crate_rations") >= 1:
			return {
				"headline": "LOW RATIONS (%d%%) — DISPATCH RELIEF CRATE" % int(round(ws.habitat.rations_pct)),
				"next_step": "Click DISPATCH RATION RELIEF in the right panel (or set Rations Relief lane) before hunger erodes Quartermaster standing.",
				"focus_room_id": ws.get_primary_warehouse_room(),
				"focus_eq_id": "",
				"severity": "crit" if ws.habitat.rations_pct < 38.0 else "warn",
			}
		if bool(bottler_qm.get("found", false)) and not bool(bottler_qm.get("active", false)):
			var breason := str(bottler_qm.get("reason", "offline"))
			return {
				"headline": "RATION BOTTLING STALLED: %s" % breason.to_upper(),
				"next_step": "Potable bottling halted (%s). Dispatch Ration Relief crates while Engineering restores L06 Water, L05 Filtration, or power." % breason,
				"focus_room_id": str(bottler_qm.get("room_id", ws.get_primary_warehouse_room())),
				"focus_eq_id": str(bottler_qm.get("eq_id", "")),
				"severity": "warn",
			}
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
		var lathe_qm := ws.quartermaster.get_equipment_status_by_def(ws, "eq_def_parts_lathe", false)
		if bool(lathe_qm.get("found", false)) and not bool(lathe_qm.get("active", false)):
			return {
				"headline": "PARTS LATHE OFFLINE (%s)" % str(lathe_qm.get("reason", "offline")).to_upper(),
				"next_step": "Deep Engineering Lathe cannot fabricate spare parts until power and repairs finish.",
				"focus_room_id": str(lathe_qm.get("room_id", ws.get_primary_warehouse_room())),
				"focus_eq_id": str(lathe_qm.get("eq_id", "")),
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
			var trace := ws.data_net.get_signal_trace(fault_eq, ws.equipment)
			var fhop := str(trace.get("failed_at_eq_id", ""))
			var freason := str(trace.get("reason", ""))
			var target_hop := fhop if (not fhop.is_empty() and ws.equipment.instances.has(fhop)) else ""
			if target_hop.is_empty() and freason != "no_route" and freason != "unpowered":
				target_hop = relay_eq if not ws.data_net.is_equipment_online(relay_eq) else ""
			if freason == "unpowered" and not target_hop.is_empty():
				var ui_inst := ws.equipment.get_instance(target_hop)
				return {
					"headline": "STEP 1: %s UNPOWERED (%s)" % [str(ui_inst.get("name", "Data Relay")).to_upper(), fault_rname.to_upper()],
					"next_step": "Electrical power to %s is off. Click ASK INFORMANT IN BAY or REQUEST ENG POWER in the right panel." % str(ui_inst.get("name", "Data Relay")),
					"focus_room_id": str(ui_inst.get("room_id", fault_room)),
					"focus_eq_id": target_hop,
					"severity": "crit",
				}
			if not target_hop.is_empty():
				var r_inst := ws.equipment.get_instance(target_hop)
				var r_name := str(r_inst.get("name", "Data Relay"))
				var r_room := str(r_inst.get("room_id", fault_room))
				return {
					"headline": "STEP 1: BLIND SPOT AT %s" % fault_rname.to_upper(),
					"next_step": "Cameras & sensors are cut off. Click RESTORE %s (8 Compute) or ASK INFORMANT in the right panel to see what broke." % r_name.to_upper(),
					"focus_room_id": r_room,
					"focus_eq_id": target_hop,
					"severity": "crit",
				}
			return {
				"headline": "STEP 1: UNWIRED BLIND SPOT AT %s" % fault_rname.to_upper(),
				"next_step": "No data cable reaches %s. Click ASK INFORMANT IN BAY (6 Compute) or WIRETAP BAY in the right panel." % fault_rname,
				"focus_room_id": fault_room,
				"focus_eq_id": fault_eq,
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


func _step_foundry_manufacturing(ws: WorldState, cycles_passed: int, cur_cycle: int) -> void:
	var wh := ws.get_primary_warehouse_room()
	var foundry := ws.resolve_room_tag("foundry")
	var foundry_ok := true
	if not foundry.is_empty():
		var pwr := ws.get_room_power_state(foundry)
		var locked := bool(ws.rooms.get(foundry, {}).get("door_locked", false))
		foundry_ok = pwr == WorldState.POWER_POWERED and not locked
		if not foundry_ok:
			foundry_idle_reason = "Foundry halted — bay unpowered or sealed"
			return
	if wh.is_empty():
		foundry_idle_reason = "No warehouse storage linked"
		return
	foundry_idle_reason = ""
	var wh_max := int((ws.logistics.containers.get(wh, {}) as Dictionary).get("max_slots", 24))
	var coil_cap := maxi(4, int(wh_max / 8))
	var seal_cap := maxi(7, int(wh_max / 4))
	var relay_cap := maxi(7, int(wh_max / 4))
	var scrap_cap := maxi(6, int(wh_max / 4))
	var prod_bay := wh
	if not foundry.is_empty() and ws.logistics.containers.has(foundry):
		var f_max := int((ws.logistics.containers[foundry] as Dictionary).get("max_slots", 12))
		if ws.logistics.get_room_total_stored(foundry) < f_max - 2:
			prod_bay = foundry

	for _c in range(cycles_passed):
		# 1. Reclaim 1 raw scrap ore per powered Foundry cycle (plus salvaged scrap from swapped machinery feeds forge capacity!)
		if ws.logistics.get_silo_stored("scrap_stock") < scrap_cap:
			var rec_bay := _pick_bay_with_space(ws, prod_bay, wh)
			if not rec_bay.is_empty():
				ws.logistics.produce_item(rec_bay, "scrap_stock", 1)

		# 2. Forge up to 2 spare parts per cycle ONLY when consuming Reclaimed Scrap (salvage closes the loop!)
		for _forge_slot in range(2):
			var scrap_avail := ws.logistics.get_silo_available("scrap_stock")
			if scrap_avail < 1:
				if _forge_slot == 0:
					foundry_idle_reason = "Foundry awaiting Reclaimed Scrap"
				break

			var seal_n := ws.logistics.get_silo_stored("part_seal")
			var relay_n := ws.logistics.get_silo_stored("part_relay")
			var coil_n := ws.logistics.get_silo_stored("part_coil")
			var chosen := ""
			var cost := 1
			for aj in ws.logistics.get_active_jobs():
				if str(aj.get("blocked_reason", "")) in ["no_stock", "awaiting_part_delivery"]:
					var need_p := str(aj.get("item_id", ""))
					if need_p in ["part_seal", "part_relay", "part_coil"]:
						var need_cost := 2 if (need_p == "part_coil" and coil_n >= 2) else 1
						if scrap_avail >= need_cost and ws.logistics.get_silo_available(need_p) == 0:
							chosen = need_p
							cost = need_cost
							break
			if chosen.is_empty():
				if coil_n < coil_cap and (coil_n < 2 or (_forge_slot == 0 and (cur_cycle % 2) == 0)) and scrap_avail >= (1 if coil_n < 2 else 2):
					chosen = "part_coil"
					cost = 1 if coil_n < 2 else 2
				elif relay_n < relay_cap and (relay_n <= seal_n + 1 or seal_n >= seal_cap):
					chosen = "part_relay"
				elif seal_n < seal_cap:
					chosen = "part_seal"
				elif relay_n < relay_cap:
					chosen = "part_relay"
				elif coil_n < coil_cap and scrap_avail >= 2:
					chosen = "part_coil"
					cost = 2

			if chosen.is_empty():
				break
			if ws.logistics.consume_items_for_crafting("scrap_stock", cost, foundry if not foundry.is_empty() else wh):
				var drop_bay := _pick_bay_with_space(ws, prod_bay, wh)
				if not drop_bay.is_empty() and ws.logistics.produce_item(drop_bay, chosen, 1):
					foundry_parts_crafted += 1
					foundry_idle_reason = ""
				else:
					foundry_idle_reason = "Foundry & Warehouse bays full — haul parts out"
					break
	ws.systemic_inventory = ws.logistics.get_inventory_summary()


func _pick_bay_with_space(ws: WorldState, primary: String, secondary: String) -> String:
	for cand in [primary, secondary]:
		if cand.is_empty() or not ws.logistics.containers.has(cand):
			continue
		var c := ws.logistics.containers[cand] as Dictionary
		if ws.logistics.get_room_total_stored(cand) < int(c.get("max_slots", 12)):
			return cand
	return ""


func _step_pressure_waves(ws: WorldState, cycle_num: int) -> void:
	if ws.clock.seconds_per_cycle < 8.0:
		return
	var wave_id := ""
	if cycle_num == 6 and not triggered_waves.has("c06"):
		wave_id = "c06"
	elif cycle_num == 12 and not triggered_waves.has("c12"):
		wave_id = "c12"
	elif cycle_num == 16 and not triggered_waves.has("c16"):
		wave_id = "c16"
	elif cycle_num == 22 and not triggered_waves.has("c22"):
		wave_id = "c22"
	elif cycle_num == 26 and not triggered_waves.has("c26"):
		wave_id = "c26"
	if wave_id.is_empty():
		return

	triggered_waves[wave_id] = true
	var t01_id := str(ticket_01.get("target_eq_id", ""))
	var changed := false
	match wave_id:
		"c06":
			var sc := _find_wave_equipment(ws, "air_scrub", "", [t01_id])
			var rl := _find_wave_equipment(ws, "data_relay", "", [t01_id])
			if not sc.is_empty():
				changed = _stress_component(ws, sc, "impeller_seal", 14.0) or changed
			if not rl.is_empty():
				changed = _stress_component(ws, rl, "signal_repeater", 14.0) or changed
			_emit_wave_event(ws, "warn", "SEAL FAILURE & RELAY BLACKOUT", "Sustained air draw blew an upper scrubber seal and snapped a Spine data repeater.")
		"c12":
			var gen := _find_wave_equipment(ws, "generator", "", [])
			var sc_load := _find_wave_equipment(ws, "air_scrub", "", [])
			var brk := _find_upstream_breaker(ws, sc_load) if not sc_load.is_empty() else ""
			if brk.is_empty():
				brk = _find_wave_equipment(ws, "breaker", "", [])
			if not gen.is_empty():
				changed = _stress_component(ws, gen, "motor_winding", 34.0) or changed
			if not sc_load.is_empty():
				changed = _stress_component(ws, sc_load, "impeller_seal", 12.0) or changed
			if not brk.is_empty():
				changed = _stress_component(ws, brk, "power_contactor", 26.0) or changed
				var binst := ws.equipment.get_instance(brk)
				if not binst.is_empty():
					ws.equipment.instances[brk]["auto_reset_streak"] = maxi(int(binst.get("auto_reset_streak", 0)), 1)
			_emit_wave_event(ws, "crit", "ACT II WAVE: TURBINE HARMONIC SURGE", "Main turbine winding, switchboard contactor, and downstream scrubber overloaded under peak load.")
		"c16":
			var sc1 := _find_wave_equipment(ws, "air_scrub", "", [])
			var sc2 := _find_wave_equipment(ws, "air_scrub", "", [sc1])
			var wf := _find_wave_equipment(ws, "water_filter", "", [sc1, sc2])
			if sc2.is_empty():
				sc2 = _find_wave_equipment(ws, "water_pump", "", [sc1])
			if not sc1.is_empty():
				changed = _stress_component(ws, sc1, "impeller_seal", 12.0) or changed
			if not sc2.is_empty():
				changed = _stress_component(ws, sc2, "impeller_seal", 14.0) or changed
			if not wf.is_empty():
				changed = _stress_component(ws, wf, "impeller_seal", 28.0) or changed
			_emit_wave_event(ws, "crit", "ACT II WAVE: DUCT DUST FOULING", "Heavy dust clogged two life-support bays and fouled filtration seals — triage Lockout vs Hot-Swap now.")
		"c22":
			var pmp := _find_wave_equipment(ws, "water_pump", "", [])
			if pmp.is_empty():
				pmp = _find_wave_equipment(ws, "air_scrub", "", [])
			var rl2 := _find_wave_equipment(ws, "data_relay", "", [])
			var chl := _find_wave_equipment(ws, "coolant_chiller", "", [])
			var lth := _find_wave_equipment(ws, "parts_lathe", "", [])
			if not pmp.is_empty():
				changed = _stress_component(ws, pmp, "impeller_seal", 12.0) or changed
			if not rl2.is_empty():
				changed = _stress_component(ws, rl2, "signal_repeater", 14.0) or changed
			if not chl.is_empty():
				changed = _stress_component(ws, chl, "impeller_seal", 28.0) or changed
			if not lth.is_empty():
				changed = _stress_component(ws, lth, "motor_winding", 32.0) or changed
			_emit_wave_event(ws, "warn", "ACT III WAVE: DEEP TRUNK AGING PEAK", "Deep reservoir seal blowout, chiller fouling, lathe strain, and trunk link loss threaten Silo-wide circulation.")
		"c26":
			var g2 := _find_wave_equipment(ws, "generator", "", [])
			var sc3 := _find_wave_equipment(ws, "air_scrub", "", [])
			var brk2 := _find_upstream_breaker(ws, sc3) if not sc3.is_empty() else ""
			if brk2.is_empty():
				brk2 = _find_wave_equipment(ws, "breaker", "", [])
			if not g2.is_empty():
				changed = _stress_component(ws, g2, "impeller_seal", 34.0) or changed
			if not brk2.is_empty():
				changed = _stress_component(ws, brk2, "power_contactor", 24.0) or changed
				if ws.equipment.instances.has(brk2):
					ws.equipment.instances[brk2]["auto_reset_streak"] = maxi(int(ws.equipment.instances[brk2].get("auto_reset_streak", 0)), 1)
			if not sc3.is_empty():
				changed = _stress_component(ws, sc3, "air_sensor", 12.0) or changed
			_emit_wave_event(ws, "crit", "ACT III CLIMAX: PEAK LOAD OVERSTRESS", "Simultaneous generator, switchboard, and scrubber failures push crews to the limit.")

	if changed:
		ws.power_net.solve(0.0, ws.equipment, ws.rooms, ws.room_order)
		ws.fluid_net.solve(0.0, ws.equipment, ws.rooms, ws.room_order)
		ws.data_net.solve(ws.equipment, ws.rooms, ws.room_order)
		ws.knowledge.update_from_world(ws, ws.clock.sim_elapsed_seconds)
		ws._sync_systemic_rollups()


func _find_wave_equipment(ws: WorldState, kind: String, _tag_hint: String, exclude_ids: Array) -> String:
	for iid in ws.equipment.order:
		if iid in exclude_ids:
			continue
		var inst: Dictionary = ws.equipment.instances[iid]
		if kind == "air_scrub" and float(inst.get("air_scrub_output", 0.0)) > 0.0:
			return iid
		if kind == "generator" and str(inst.get("power_role", "")) == "generator":
			return iid
		if kind == "breaker" and str(inst.get("power_role", "")) == "breaker":
			return iid
		if kind == "water_pump" and str(inst.get("water_role", "")) == "pump":
			return iid
		if kind == "water_filter" and str(inst.get("def_id", "")) == "eq_def_water_filter":
			return iid
		if kind == "coolant_chiller" and str(inst.get("def_id", "")) == "eq_def_coolant_chiller":
			return iid
		if kind == "parts_lathe" and str(inst.get("def_id", "")) == "eq_def_parts_lathe":
			return iid
		if kind == "data_relay" and str(inst.get("data_role", "")) in ["bus", "leaf"]:
			return iid
	return ""


func _find_upstream_breaker(ws: WorldState, target_eq_id: String) -> String:
	for edge in ws.power_net.edges:
		if str(edge["to_eq"]) == target_eq_id:
			var up := str(edge["from_eq"])
			if str(ws.equipment.get_instance(up).get("power_role", "")) == "breaker":
				return up
	return ""


func _stress_component(ws: WorldState, eq_id: String, preferred_comp: String, target_h: float) -> bool:
	var inst := ws.equipment.get_instance(eq_id)
	if inst.is_empty():
		return false
	var comps: Dictionary = inst.get("components", {})
	var cid := preferred_comp if comps.has(preferred_comp) else (str(inst["component_order"][0]) if not (inst["component_order"] as Array).is_empty() else "")
	if cid.is_empty():
		return false
	var cur_h := float((comps[cid] as Dictionary).get("health", 100.0))
	if cur_h <= target_h:
		return false
	return ws.equipment.inject_component_health(eq_id, cid, target_h)


func _emit_wave_event(ws: WorldState, severity: String, title: String, desc: String) -> void:
	ws.causal_log.emit_event(
		ws.clock.sim_elapsed_seconds,
		ws.clock.format_label(),
		"campaign_pressure_wave",
		severity,
		ws.get_primary_warehouse_room(),
		"",
		title,
		desc
	)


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
		"low_water_collapse_s": low_water_collapse_s,
		"it_neglect_s": it_neglect_s,
		"last_it_action_sim_t": last_it_action_sim_t,
		"sandbox_air_warned": _sandbox_air_warned,
		"foundry_parts_crafted": foundry_parts_crafted,
		"foundry_idle_reason": foundry_idle_reason,
		"triggered_waves": triggered_waves.duplicate(true),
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
	low_water_collapse_s = float(data.get("low_water_collapse_s", 0.0))
	it_neglect_s = float(data.get("it_neglect_s", 0.0))
	last_it_action_sim_t = float(data.get("last_it_action_sim_t", 0.0))
	_sandbox_air_warned = bool(data.get("sandbox_air_warned", false))
	foundry_parts_crafted = int(data.get("foundry_parts_crafted", 0))
	foundry_idle_reason = str(data.get("foundry_idle_reason", ""))
	triggered_waves = (data.get("triggered_waves", {}) as Dictionary).duplicate(true)
