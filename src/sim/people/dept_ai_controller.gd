class_name DeptAIController
extends RefCounted
## Belief-driven autonomous Department AI controller (V3-3 upgrade: ADR-032, ADR-034).
## Strictly reads ONLY its own role's KnowledgeStore view and dispatches REAL physical
## LogisticsSim Spine cargo hauls, technician repairs, and room walkthrough inspections!
## Supports single-counterpart mode (player is IT or Engineering) AND dual-AI Observer mode!

const CADENCE_S := 1.0
const MAX_AI_MEMORY := 64

var ai_role_id: String = "engineering"
var dual_observer_mode: bool = false
var status_text: String = "Standing by"
var eng_status_text: String = "Monitoring switchboard & life support"
var it_status_text: String = "Monitoring IT data trunks"
var qm_status_text: String = "Managing Spine Porters & spare-parts stock"
var _accum_s: float = 0.0
var _blind_wait_s: float = 0.0
var _it_relay_delay_s: float = 0.0
var _acted_report_ids: Dictionary = {}
var _queued_divert_inspections: Dictionary = {} # report_id -> room_id
var _suppressed_rooms: Dictionary = {} # room_id -> float (sim_elapsed_s until suppressed)
var inspections_completed: Array[String] = []
var repairs_completed: Array[String] = []
var it_advisory_sent: bool = false
var _it_advised_eq: Dictionary = {}


func configure(player_role_id: String) -> void:
	dual_observer_mode = (player_role_id == KnowledgeStore.ROLE_OBSERVER)
	if dual_observer_mode:
		ai_role_id = "observer_all"
	elif player_role_id == KnowledgeStore.ROLE_QM:
		ai_role_id = "it_and_eng"
	elif player_role_id == KnowledgeStore.ROLE_IT:
		ai_role_id = KnowledgeStore.ROLE_ENG
	else:
		ai_role_id = KnowledgeStore.ROLE_IT
	eng_status_text = "Monitoring switchboard & life support"
	it_status_text = "Monitoring IT data trunks"
	qm_status_text = "Managing Spine Porters & spare-parts stock"
	status_text = eng_status_text if ai_role_id == KnowledgeStore.ROLE_ENG else (it_status_text if ai_role_id == KnowledgeStore.ROLE_IT else "Autonomous IT & Engineering AI running")
	_accum_s = 0.0
	_blind_wait_s = 0.0
	_it_relay_delay_s = 0.0
	_acted_report_ids.clear()
	_queued_divert_inspections.clear()
	_suppressed_rooms.clear()
	inspections_completed.clear()
	repairs_completed.clear()
	it_advisory_sent = false
	_it_advised_eq.clear()


func step(ws: WorldState, sim_dt: float) -> void:
	if ws == null or not ws.blueprint_mode or sim_dt <= 0.0:
		return
	if ws.active_role_id in [KnowledgeStore.ROLE_DEV_LAB, KnowledgeStore.ROLE_ARCHITECT]:
		return

	# Sync physical LogisticsSim inspection & repair completions into AI memory!
	_sync_logistics_completions(ws)

	_accum_s += sim_dt
	if _accum_s < CADENCE_S - 0.0001:
		return
	_accum_s = maxf(0.0, _accum_s - CADENCE_S)

	if dual_observer_mode:
		_decide_it(ws)
		_decide_engineering(ws)
		_decide_quartermaster(ws)
		status_text = "IT: %s | Eng: %s | QM: %s" % [it_status_text, eng_status_text, qm_status_text]
	elif ai_role_id == "it_and_eng":
		_decide_it(ws)
		_decide_engineering(ws)
		status_text = "IT: %s | Eng: %s" % [it_status_text, eng_status_text]
	elif ai_role_id == KnowledgeStore.ROLE_ENG:
		_decide_engineering(ws)
		_decide_quartermaster(ws)
		status_text = eng_status_text
	else:
		_decide_it(ws)
		_decide_quartermaster(ws)
		status_text = it_status_text

	# Keep long-run AI memory strictly bounded across 600-cycle (50-year) soaks after new entries
	while _acted_report_ids.size() > MAX_AI_MEMORY:
		_acted_report_ids.erase(_acted_report_ids.keys()[0])
	while _queued_divert_inspections.size() > MAX_AI_MEMORY:
		_queued_divert_inspections.erase(_queued_divert_inspections.keys()[0])


func _sync_logistics_completions(ws: WorldState) -> void:
	if ws.logistics == null:
		return
	# Record newly completed physical walkthroughs
	while not ws.logistics.last_completed_inspections.is_empty():
		var res: Dictionary = ws.logistics.last_completed_inspections.pop_front()
		var rid := str(res.get("room_id", ""))
		if not rid.is_empty() and rid not in inspections_completed:
			inspections_completed.append(rid)
		var faulted: Array = res.get("faulted_eq_ids", [])
		if not faulted.is_empty():
			for f_raw in faulted:
				var feq := str(f_raw)
				var comp := _find_bad_component(ws, feq)
				if not comp.is_empty():
					var rr := ws.logistics.enqueue_repair_job(ws, feq, comp, "lockout")
					if bool(rr.get("ok", false)):
						eng_status_text = "Walkthrough confirmed fault on %s -> Porter hauling spare part" % str(ws.equipment.instances[feq]["name"])
						break
		else:
			eng_status_text = "Walkthrough of %s found equipment nominal" % str(ws.rooms.get(rid, {}).get("name", rid))
			# If a breaker is STILL tripped after inspecting diverted room, escalate quickly to real life-support check!
			if not ws.power_net.tripped_breakers.is_empty():
				_blind_wait_s = maxf(_blind_wait_s, 11.0)

	# Record newly completed physical repairs
	for job in ws.logistics.jobs:
		if str(job["kind"]) == LogisticsSim.JOB_REPAIR_COMPONENT and str(job["state"]) == LogisticsSim.ST_COMPLETED:
			var teq := str(job.get("eq_id", ""))
			if not teq.is_empty() and teq not in repairs_completed:
				repairs_completed.append(teq)


func _decide_engineering(ws: WorldState) -> void:
	var meta := {"role_id": KnowledgeStore.ROLE_ENG, "authority": "ai_dept"}

	# 0. Report live active physical haul/repair/inspection job cleanly in status text
	for job in ws.logistics.get_active_jobs():
		var kind := str(job["kind"])
		var wid := int(job.get("worker_id", -1))
		var wname := ws.dwellers.names[wid] if wid >= 0 and wid < ws.dwellers.count else "Crew"
		if kind == LogisticsSim.JOB_HAUL_PART:
			var iname := DwellerStore.item_display_name(str(job["item_id"]))
			eng_status_text = "Porter %s hauling %s down Spine -> %s" % [wname, iname, str(ws.rooms.get(str(job["dst_room_id"]), {}).get("name", ""))]
		elif kind == LogisticsSim.JOB_REPAIR_COMPONENT:
			var eq_n := str(ws.equipment.get_instance(str(job["eq_id"])).get("name", "Equipment"))
			eng_status_text = "%s servicing %s (%s)" % [wname, eq_n, str(job["state"]).replace("_", " ")]
		elif kind == LogisticsSim.JOB_INSPECT_ROOM:
			var r_n := str(ws.rooms.get(str(job["dst_room_id"]), {}).get("name", "Bay"))
			eng_status_text = "Technician %s walking to inspect %s" % [wname, r_n]

	# 1. React immediately to any new IT ReportRecord in Engineering's KnowledgeStore!
	var rep := ws.knowledge.get_latest_report_for(KnowledgeStore.ROLE_ENG)
	if not rep.is_empty():
		var rep_id := str(rep.get("report_id", ""))
		if not _acted_report_ids.has(rep_id):
			_acted_report_ids[rep_id] = true
			var choice := str(rep.get("choice", ""))
			var teq := str(rep.get("target_eq_id", ""))
			if choice == KnowledgeStore.CHOICE_VERIFIED and ws.equipment.instances.has(teq):
				var comp := _find_bad_component(ws, teq)
				if not comp.is_empty():
					ws.logistics.enqueue_repair_job(ws, teq, comp, "lockout")
					eng_status_text = "Acting on IT Verified Report %s -> dispatching Porter & Tech to %s" % [rep_id, str(ws.equipment.instances[teq]["name"])]
				return
			elif choice == KnowledgeStore.CHOICE_ALTER:
				var div_eq := str(rep.get("divert_eq_id", ws.get_primary_divert_target()))
				if ws.equipment.instances.has(div_eq):
					var drid := str(ws.equipment.instances[div_eq]["room_id"])
					_queued_divert_inspections[rep_id] = drid
					_blind_wait_s = 0.0
					ws.logistics.enqueue_inspect_job(drid, "inspect:divert:%s" % rep_id)
					eng_status_text = "Acting on IT Report %s -> dispatching crew to inspect %s" % [rep_id, str(ws.rooms[drid]["name"])]
					return
			elif choice == KnowledgeStore.CHOICE_SUPPRESS:
				eng_status_text = "Holding repair per IT advisory (%s) — monitoring air drop" % rep_id
				suppress_room_until(str(rep.get("room_id", "")), ws.clock.sim_elapsed_seconds + 12.0)
				_blind_wait_s = 0.0
				return

	# Wait if Engineering already has a non-stalled physical job underway!
	for aj in ws.logistics.get_active_jobs():
		if str(aj.get("blocked_reason", "")) not in ["no_stock", "awaiting_part_delivery"]:
			return

	# 2. Check Engineering's own beliefs for visually confirmed degraded/faulted hardware (power & life-support FIRST!)
	var vis_cands: Array[Dictionary] = []
	for iid in ws.equipment.order:
		var inst_v: Dictionary = ws.equipment.instances[iid]
		if str(inst_v.get("owner_dept", "engineering")) != "engineering":
			continue
		var view := ws.get_role_view(KnowledgeStore.ROLE_ENG, iid)
		if str(view.get("channel", "")) == KnowledgeStore.CH_VISUAL:
			var h := float(view.get("worst_health_est", 100.0))
			if h >= 0.0 and h < 58.0:
				var is_gen_brk := str(inst_v.get("power_role", "")) in ["generator", "breaker"]
				var is_crit := is_gen_brk or float(inst_v.get("air_scrub_output", 0.0)) > 0.0 or str(inst_v.get("water_role", "")) == "pump"
				var prio := h - (35.0 if is_gen_brk else (25.0 if is_crit else 0.0))
				vis_cands.append({"eq_id": iid, "prio": prio, "critical": is_crit})
	vis_cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["prio"]) < float(b["prio"])
	)
	for vc in vis_cands:
		var iid := str(vc["eq_id"])
		var bad_c := _find_bad_component(ws, iid)
		if not bad_c.is_empty():
			var c_info := (ws.equipment.instances[iid]["components"] as Dictionary).get(bad_c, {}) as Dictionary
			var pid := str(c_info.get("repair_item", "part_relay"))
			if not bool(vc["critical"]) and ws.logistics.get_silo_available(pid) <= 1:
				continue
			var rres := ws.logistics.enqueue_repair_job(ws, iid, bad_c, "lockout")
			if bool(rres.get("ok", false)) and not bool(rres.get("dedup", false)):
				eng_status_text = "Confirmed local fault on %s -> dispatching Spine haul & repair" % str(ws.equipment.instances[iid]["name"])
				return

	# 3. Check if a breaker is tripped, air is dropping, or water is leaking without an active verified guide
	var has_tripped := not ws.power_net.tripped_breakers.is_empty()
	var low_air := ws.atmosphere.avg_air_quality_pct < 86.0
	var has_water_fault := ws.fluid_net.has_water_network and (ws.fluid_net.active_leak_count > 0 or ws.fluid_net.avg_water_pressure_pct < 78.0 or ws.fluid_net.avg_water_purity_pct < 75.0)
	if has_tripped or low_air or has_water_fault:
		var now_t := ws.clock.sim_elapsed_seconds
		var check_rid := _pick_uninspected_diagnostic_room(ws, has_tripped, now_t)
		if not check_rid.is_empty():
			_blind_wait_s += CADENCE_S
			var wait_target := 1.0 if ws.sys_campaign.ticket_01_resolved else 13.0
			if ws.active_role_id == KnowledgeStore.ROLE_IT:
				if ws.sys_campaign.endless_continued and ws.knowledge.eng_trust_in_it >= 60.0:
					wait_target = 1.0
				else:
					wait_target = 18.0 if ws.knowledge.eng_trust_in_it >= 40.0 else 10.0
			if _blind_wait_s >= wait_target:
				_blind_wait_s = 0.0
				ws.logistics.enqueue_inspect_job(check_rid, "inspect:walkthrough:%s" % check_rid)
				eng_status_text = "Dispatching physical crew walkthrough to %s" % str(ws.rooms[check_rid]["name"])
				return
			eng_status_text = "Breaker/air alert active — awaiting IT telemetry verification (%.0fs)" % maxf(0.0, wait_target - _blind_wait_s)
			return

	# 4. If all known faults repaired (or all downstream bays inspected clean) and a breaker is tripped or open, close it!
	for bid in ws.power_net.tripped_breakers:
		ws.command_bus.enqueue(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": bid, "force_close": true}, meta)
		eng_status_text = "Resetting cleared %s" % str(ws.equipment.instances[bid]["name"])
		return
	for iid_b in ws.equipment.order:
		var inst_b: Dictionary = ws.equipment.instances[iid_b]
		if str(inst_b.get("power_role", "none")) == "breaker" and not bool(inst_b.get("breaker_closed", true)) and not bool(inst_b.get("isolated", false)):
			ws.command_bus.enqueue(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": iid_b, "force_close": true}, meta)
			eng_status_text = "Closing open %s" % str(inst_b["name"])
			return

	# 4b. Re-energize any healthy Engineering machine left isolated with no active repair job
	for iid_iso in ws.equipment.order:
		var inst_iso: Dictionary = ws.equipment.instances[iid_iso]
		if str(inst_iso.get("owner_dept", "engineering")) == "engineering" and bool(inst_iso.get("isolated", false)) and ws.equipment.get_worst_component_health(iid_iso) >= 75.0:
			ws.command_bus.enqueue(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": iid_iso, "isolated": false}, meta)
			eng_status_text = "Re-energizing serviced %s" % str(inst_iso["name"])
			return

	eng_status_text = "Switchboard & life support nominal"


func _pick_uninspected_diagnostic_room(ws: WorldState, has_tripped: bool, now_t: float) -> String:
	## Pure epistemic-clean wiring trace: Engineering knows which local switchboard breaker tripped
	## and walks uninspected rooms downstream of it FIRST (never wandering to healthy branches!).
	var urgent: Array[String] = []
	if not ws.sys_campaign.ticket_01_resolved:
		var t01_eq := str(ws.sys_campaign.ticket_01.get("target_eq_id", ""))
		if not t01_eq.is_empty() and ws.equipment.instances.has(t01_eq):
			var t01_rid := str(ws.equipment.instances[t01_eq]["room_id"])
			if not t01_rid.is_empty():
				urgent.append(t01_rid)

	if has_tripped:
		for bid in ws.power_net.tripped_breakers:
			for deq in ws.power_net.get_downstream_equipment(bid):
				if ws.equipment.instances.has(deq):
					var inst: Dictionary = ws.equipment.instances[deq]
					if str(inst.get("owner_dept", "engineering")) == "engineering":
						var drid := str(inst["room_id"])
						if not drid.is_empty() and drid not in urgent:
							urgent.append(drid)
	if not urgent.is_empty():
		var pick_u := _oldest_stale_room_unsuppressed(ws, urgent, now_t, 25.0)
		if not pick_u.is_empty():
			return pick_u

	var secondary: Array[String] = []
	for cat in ["life_support", "power_gen", "water_infra", "thermal", "power_control"]:
		for iid in ws.equipment.order:
			var inst: Dictionary = ws.equipment.instances[iid]
			if str(inst.get("category", "")) == cat:
				var lrid := str(inst["room_id"])
				if not lrid.is_empty() and lrid not in secondary:
					secondary.append(lrid)
		var pick_s := _oldest_stale_room_unsuppressed(ws, secondary, now_t, 45.0)
		if not pick_s.is_empty():
			return pick_s
		secondary.clear()
	return ""


func suppress_room_until(room_id: String, until_s: float) -> void:
	if not room_id.is_empty():
		_suppressed_rooms[room_id] = maxf(float(_suppressed_rooms.get(room_id, 0.0)), until_s)


func _oldest_stale_room_unsuppressed(ws: WorldState, rooms_list: Array[String], now_t: float, cooldown_s: float) -> String:
	var best_rid := ""
	var oldest_t := 1e18
	var emergency_bypass := ws.atmosphere.avg_air_quality_pct < 55.0
	for rid in rooms_list:
		if not emergency_bypass and now_t < float(_suppressed_rooms.get(rid, -1.0)):
			continue
		var last_insp := float(ws.knowledge.eng_inspected_rooms.get(rid, -999.0))
		if (now_t - last_insp) >= cooldown_s and last_insp < oldest_t:
			oldest_t = last_insp
			best_rid = rid
	return best_rid


static func _oldest_stale_room(ws: WorldState, rooms_list: Array[String], now_t: float, cooldown_s: float) -> String:
	var best_rid := ""
	var oldest_t := 1e18
	for rid in rooms_list:
		var last_insp := float(ws.knowledge.eng_inspected_rooms.get(rid, -999.0))
		if (now_t - last_insp) >= cooldown_s and last_insp < oldest_t:
			oldest_t = last_insp
			best_rid = rid
	return best_rid


func _decide_it(ws: WorldState) -> void:
	var meta := {"role_id": KnowledgeStore.ROLE_IT, "authority": "ai_dept"}

	# 1. If a powered Data Relay is offline, AI Head of IT repairs it after a brief diagnostic beat
	var off_relays := ws.data_net.get_offline_relays(ws.equipment)
	if not off_relays.is_empty():
		var rid_eq := off_relays[0]
		var inst: Dictionary = ws.equipment.instances[rid_eq]
		if float(inst.get("powered_ratio", 0.0)) >= 0.45 and ws.habitat.it_compute >= SystemicOps.RELAY_REPAIR_COMPUTE_COST:
			_it_relay_delay_s += CADENCE_S
			if _it_relay_delay_s >= 3.0:
				_it_relay_delay_s = 0.0
				ws.command_bus.enqueue(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": rid_eq}, meta)
				if rid_eq not in repairs_completed:
					repairs_completed.append(rid_eq)
				it_status_text = "Restored %s link" % str(inst["name"])
				return
			it_status_text = "Tracing dead data link at %s -> preparing remote reset" % str(inst["name"])
			return
		it_status_text = "%s unpowered — requesting Engineering breaker power" % str(inst["name"])
		return

	# 1b. Preventive IT Core Mainframe & relay upkeep across multi-decade watches
	if ws.habitat.it_compute >= SystemicOps.RELAY_REPAIR_COMPUTE_COST:
		for iid in ws.equipment.order:
			var inst_it: Dictionary = ws.equipment.instances[iid]
			if str(inst_it.get("data_role", "none")) in ["root", "bus", "leaf"] and float(inst_it.get("powered_ratio", 0.0)) >= 0.45:
				if ws.equipment.get_worst_component_health(iid) < 48.0:
					ws.command_bus.enqueue(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": iid}, meta)
					it_status_text = "Serviced worn %s link" % str(inst_it["name"])
					return

	# 2. Prune cleared advisories once hardware recovers, then advise on ANY newly faulted/degraded live equipment!
	var cleared_adv: Array[String] = []
	for aeq in _it_advised_eq.keys():
		if not ws.equipment.instances.has(aeq) or ws.equipment.get_worst_component_health(aeq) >= 70.0:
			cleared_adv.append(str(aeq))
	for ca in cleared_adv:
		_it_advised_eq.erase(ca)

	for iid in ws.equipment.order:
		if _it_advised_eq.has(iid) or ws.knowledge.has_filed_report_for(iid):
			continue
		var view := ws.get_role_view(KnowledgeStore.ROLE_IT, iid)
		if str(view.get("signal_status", "")) == KnowledgeStore.SIG_LIVE:
			var h := float(view.get("worst_health_est", 100.0))
			if h >= 0.0 and h < 45.0:
				_it_advised_eq[iid] = true
				it_advisory_sent = true
				ws.command_bus.enqueue(WorldState.CMD_FILE_IT_DISCLOSURE, {
					"eq_id": iid,
					"choice": KnowledgeStore.CHOICE_VERIFIED,
				}, meta)
				it_status_text = "Transmitted verified fault advisory on %s" % str(ws.equipment.instances[iid]["name"])
				return

	it_status_text = "Data trunks online (%d/%d links)" % [ws.data_net.get_online_edge_count(), ws.data_net.edges.size()]


func _decide_quartermaster(ws: WorldState) -> void:
	if ws.quartermaster == null:
		return
	var meta := {"role_id": KnowledgeStore.ROLE_QM, "authority": "ai_dept"}
	if not ws.quartermaster.craft_queue.is_empty():
		var cur_c: Dictionary = ws.quartermaster.craft_queue[0]
		qm_status_text = "Fabricating %s (%.0f%%)" % [
			DwellerStore.item_display_name(str(cur_c["output_item"])),
			clampf(float(cur_c["elapsed_s"]) / maxf(float(cur_c["duration_s"]), 1.0) * 100.0, 0.0, 100.0),
		]
		return
	# Auto-dispatch Ration Relief when active campaign rations dip below 62%
	if ws.sys_campaign != null and ws.sys_campaign.enabled and ws.habitat.rations_pct < 62.0 and not ws.quartermaster.has_active_ration_job() and ws.logistics.get_silo_available("crate_rations") >= 1:
		ws.command_bus.enqueue(WorldState.CMD_QM_DISPATCH_RATIONS, {"item_id": "crate_rations"}, meta)
		qm_status_text = "Dispatching Ration Relief crates toward Crown Canteen"
		return
	# Auto-replenish critically depleted coils/seals/relays from scrap_stock when a powered lathe/workshop exists!
	var scrap_avail := ws.logistics.get_silo_available("scrap_stock")
	if scrap_avail >= 1:
		var st := ws.quartermaster.find_crafting_station(ws)
		if not st.is_empty() and bool(st.get("powered", false)):
			if scrap_avail >= 2 and ws.logistics.get_silo_stored("part_coil") < 1:
				ws.command_bus.enqueue(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": "part_coil"}, meta)
				qm_status_text = "Crafting emergency Motor Coil from Scrap Stock"
				return
			for item_id in ["part_seal", "part_relay"]:
				if ws.logistics.get_silo_stored(item_id) < 1:
					ws.command_bus.enqueue(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": item_id}, meta)
					qm_status_text = "Crafting emergency %s from Scrap Stock" % DwellerStore.item_display_name(item_id)
					return
	qm_status_text = "Warehouse stocked (%d Seals, %d Relays, %d Scrap)" % [
		ws.logistics.get_silo_stored("part_seal"),
		ws.logistics.get_silo_stored("part_relay"),
		ws.logistics.get_silo_stored("scrap_stock"),
	]


static func _find_bad_component(ws: WorldState, eq_id: String) -> String:
	var inst := ws.equipment.get_instance(eq_id)
	if inst.is_empty():
		return ""
	var comps: Dictionary = inst["components"]
	for cid in inst["component_order"]:
		if str(comps[cid]["fault_state"]) != EquipmentStore.COMP_NOMINAL:
			return str(cid)
	return ""


func to_dict() -> Dictionary:
	return {
		"ai_role_id": ai_role_id,
		"dual_observer_mode": dual_observer_mode,
		"status_text": status_text,
		"eng_status_text": eng_status_text,
		"it_status_text": it_status_text,
		"accum_s": _accum_s,
		"blind_wait_s": _blind_wait_s,
		"it_relay_delay_s": _it_relay_delay_s,
		"acted_report_ids": _acted_report_ids.duplicate(true),
		"queued_divert_inspections": _queued_divert_inspections.duplicate(true),
		"suppressed_rooms": _suppressed_rooms.duplicate(true),
		"inspections_completed": inspections_completed.duplicate(),
		"repairs_completed": repairs_completed.duplicate(),
		"it_advisory_sent": it_advisory_sent,
		"it_advised_eq": _it_advised_eq.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	ai_role_id = str(data.get("ai_role_id", "engineering"))
	dual_observer_mode = bool(data.get("dual_observer_mode", false))
	status_text = str(data.get("status_text", "Standing by"))
	eng_status_text = str(data.get("eng_status_text", "Monitoring switchboard & life support"))
	it_status_text = str(data.get("it_status_text", "Monitoring IT data trunks"))
	_accum_s = float(data.get("accum_s", 0.0))
	_blind_wait_s = float(data.get("blind_wait_s", 0.0))
	_it_relay_delay_s = float(data.get("it_relay_delay_s", 0.0))
	_acted_report_ids = (data.get("acted_report_ids", {}) as Dictionary).duplicate(true)
	_queued_divert_inspections = (data.get("queued_divert_inspections", {}) as Dictionary).duplicate(true)
	_suppressed_rooms = (data.get("suppressed_rooms", {}) as Dictionary).duplicate(true)
	inspections_completed.clear()
	for r in data.get("inspections_completed", []):
		inspections_completed.append(str(r))
	repairs_completed.clear()
	for e in data.get("repairs_completed", []):
		repairs_completed.append(str(e))
	it_advisory_sent = bool(data.get("it_advisory_sent", false))
	_it_advised_eq = (data.get("it_advised_eq", {}) as Dictionary).duplicate(true)
