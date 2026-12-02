class_name DeptAIController
extends RefCounted
## Baseline belief-driven autonomous controller for the non-player Department on Sub-Sector 06 (ADR-034).
## Strictly reads ONLY its own role's KnowledgeStore view and dispatches authority-checked CommandBus actions.

const CADENCE_S := 1.0

var ai_role_id: String = "engineering"
var status_text: String = "Standing by"
var current_task: String = "idle" # "idle" | "inspect_room" | "repair_eq" | "repair_relay"
var target_room_id: String = ""
var target_eq_id: String = ""
var task_timer_s: float = 0.0
var _accum_s: float = 0.0
var _blind_wait_s: float = 0.0
var _acted_report_ids: Dictionary = {}
var inspections_completed: Array[String] = []
var repairs_completed: Array[String] = []
var it_advisory_sent: bool = false


func configure(player_role_id: String) -> void:
	ai_role_id = "engineering" if player_role_id == KnowledgeStore.ROLE_IT else "it"
	status_text = "Monitoring switchboard & life support" if ai_role_id == "engineering" else "Monitoring IT data trunks"
	current_task = "idle"
	target_room_id = ""
	target_eq_id = ""
	task_timer_s = 0.0
	_accum_s = 0.0
	_blind_wait_s = 0.0
	_acted_report_ids.clear()
	inspections_completed.clear()
	repairs_completed.clear()
	it_advisory_sent = false


func step(ws: WorldState, sim_dt: float) -> void:
	if ws == null or not ws.blueprint_mode or sim_dt <= 0.0:
		return
	if ws.active_role_id in [KnowledgeStore.ROLE_OBSERVER, KnowledgeStore.ROLE_DEV_LAB, KnowledgeStore.ROLE_ARCHITECT]:
		return

	if task_timer_s > 0.0:
		task_timer_s = maxf(0.0, task_timer_s - sim_dt)
		if task_timer_s <= 0.001:
			_complete_current_task(ws)

	_accum_s += sim_dt
	if _accum_s < CADENCE_S:
		return
	_accum_s -= CADENCE_S

	if current_task != "idle":
		return
	if ai_role_id == KnowledgeStore.ROLE_ENG:
		_decide_engineering(ws)
	else:
		_decide_it(ws)


func _decide_engineering(ws: WorldState) -> void:
	var meta := {"role_id": KnowledgeStore.ROLE_ENG, "authority": "ai_dept"}

	# 1. React immediately to any new IT ReportRecord in Engineering's KnowledgeStore!
	var rep := ws.knowledge.get_latest_report_for(KnowledgeStore.ROLE_ENG)
	if not rep.is_empty():
		var rep_id := str(rep.get("report_id", ""))
		if not _acted_report_ids.has(rep_id):
			_acted_report_ids[rep_id] = true
			var choice := str(rep.get("choice", ""))
			var teq := str(rep.get("target_eq_id", ""))
			if choice == KnowledgeStore.CHOICE_VERIFIED and ws.equipment.instances.has(teq):
				var trid := str(ws.equipment.instances[teq]["room_id"])
				current_task = "repair_eq"
				target_eq_id = teq
				target_room_id = trid
				task_timer_s = 5.0
				status_text = "Acting on IT Verified Report %s -> repairing %s" % [rep_id, teq]
				return
			elif choice == KnowledgeStore.CHOICE_ALTER:
				var div_eq := str(rep.get("divert_eq_id", "eq_gen_01"))
				if ws.equipment.instances.has(div_eq):
					var drid := str(ws.equipment.instances[div_eq]["room_id"])
					current_task = "inspect_room"
					target_eq_id = div_eq
					target_room_id = drid
					task_timer_s = 6.0
					status_text = "Acting on IT Report %s -> inspecting %s in %s" % [rep_id, div_eq, drid]
					return
			elif choice == KnowledgeStore.CHOICE_SUPPRESS:
				status_text = "Holding repair per IT advisory (%s) — monitoring air drop" % rep_id
				_blind_wait_s = maxf(_blind_wait_s, 4.0)
				return

	# 2. Check Engineering's own beliefs for any ALREADY visually confirmed faulted Engineering machine!
	# (Never steal IT-owned data relays like eq_relay_l03!)
	for iid in ws.equipment.order:
		if str(ws.equipment.instances[iid].get("owner_dept", "engineering")) != "engineering":
			continue
		var view := ws.get_role_view(KnowledgeStore.ROLE_ENG, iid)
		if str(view.get("channel", "")) == KnowledgeStore.CH_VISUAL:
			var h := float(view.get("worst_health_est", 100.0))
			if h >= 0.0 and h < 25.0:
				current_task = "repair_eq"
				target_eq_id = iid
				target_room_id = str(view.get("room_id", ""))
				task_timer_s = 5.0
				status_text = "Confirmed local fault on %s -> executing lockout repair" % iid
				return

	# 3. Check if a breaker is tripped or Hab air is dropping without an active IT Verified guide
	var has_tripped := not ws.power_net.tripped_breakers.is_empty()
	var low_air := ws.atmosphere.avg_air_quality_pct < 86.0
	if has_tripped or low_air:
		_blind_wait_s += CADENCE_S
		if _blind_wait_s >= 14.0:
			# Manual crew walkthrough down to life-support scrubber bay!
			var check_rid := ws.resolver.get_first_room_with_tag("air_scrubber")
			if not check_rid.is_empty():
				_blind_wait_s = 0.0
				current_task = "inspect_room"
				target_room_id = check_rid
				target_eq_id = ""
				task_timer_s = 5.0
				status_text = "Dispatching manual crew walkthrough to %s (no verified IT fault)" % check_rid
				return
		else:
			status_text = "Breaker/air alert active — awaiting IT telemetry verification (%.0fs)" % maxf(0.0, 14.0 - _blind_wait_s)
			return

	# 4. If all known faults repaired and a breaker is still tripped, reset it!
	for bid in ws.power_net.tripped_breakers:
		ws.command_bus.enqueue(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": bid}, meta)
		status_text = "Resetting cleared breaker %s" % bid
		return

	status_text = "Switchboard & life support nominal"


func _decide_it(ws: WorldState) -> void:
	var meta := {"role_id": KnowledgeStore.ROLE_IT, "authority": "ai_dept"}

	# 1. If a powered Data Relay is offline, AI Head of IT repairs it after a short diagnostic beat
	var off_relays := ws.data_net.get_offline_relays(ws.equipment)
	if not off_relays.is_empty():
		var rid_eq := off_relays[0]
		var inst: Dictionary = ws.equipment.instances[rid_eq]
		if float(inst.get("powered_ratio", 0.0)) >= 0.45 and ws.habitat.it_compute >= 8.0:
			current_task = "repair_relay"
			target_eq_id = rid_eq
			target_room_id = str(inst["room_id"])
			task_timer_s = 4.0
			status_text = "IT Core tracing dead link at %s -> dispatching remote reset" % rid_eq
			return
		else:
			status_text = "IT Relay %s unpowered — requesting Engineering breaker power" % rid_eq
			return

	# 2. Once telemetry is live, if IT sees a faulted machine and hasn't sent an advisory yet, send one!
	if not it_advisory_sent:
		for iid in ws.equipment.order:
			var view := ws.get_role_view(KnowledgeStore.ROLE_IT, iid)
			if str(view.get("signal_status", "")) == KnowledgeStore.SIG_LIVE:
				var h := float(view.get("worst_health_est", 100.0))
				if h >= 0.0 and h < 30.0:
					it_advisory_sent = true
					ws.command_bus.enqueue(WorldState.CMD_FILE_IT_DISCLOSURE, {
						"eq_id": iid,
						"choice": KnowledgeStore.CHOICE_VERIFIED,
					}, meta)
					status_text = "IT Core transmitted telemetry advisory on %s" % iid
					return

	status_text = "IT Core trunks online (%d/%d links)" % [ws.data_net.get_online_edge_count(), ws.data_net.edges.size()]


func _complete_current_task(ws: WorldState) -> void:
	var task := current_task
	var teq := target_eq_id
	var trid := target_room_id
	current_task = "idle"
	target_eq_id = ""
	target_room_id = ""

	if task == "inspect_room" and not trid.is_empty():
		var res := ws.knowledge.record_visual_inspection(ai_role_id, trid, ws)
		inspections_completed.append(trid)
		var faulted: Array = res.get("faulted_eq_ids", [])
		if not faulted.is_empty():
			var feq := str(faulted[0])
			current_task = "repair_eq"
			target_eq_id = feq
			target_room_id = trid
			task_timer_s = 5.0
			status_text = "Walkthrough found %s faulted! Starting repair" % feq
		else:
			status_text = "Walkthrough of %s found equipment nominal" % trid
			# If breaker is STILL tripped after checking diverted room, escalate quickly!
			if not ws.power_net.tripped_breakers.is_empty():
				_blind_wait_s = 11.0

	elif task == "repair_eq" and not teq.is_empty():
		var meta := {"role_id": KnowledgeStore.ROLE_ENG, "authority": "ai_dept"}
		var inst := ws.equipment.get_instance(teq)
		var bad_comp := ""
		if not inst.is_empty():
			var comps: Dictionary = inst["components"]
			for cid in inst["component_order"]:
				if str(comps[cid]["fault_state"]) != EquipmentStore.COMP_NOMINAL:
					bad_comp = str(cid)
					break
		if not bad_comp.is_empty():
			ws.command_bus.enqueue(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": teq, "isolated": true}, meta)
			ws.command_bus.enqueue(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": teq, "comp_id": bad_comp, "mode": "lockout"}, meta)
			ws.command_bus.enqueue(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": teq, "isolated": false}, meta)
			repairs_completed.append(teq)
			status_text = "Repaired %s (%s); clearing tripped breakers" % [teq, bad_comp]
		for bid in ws.power_net.tripped_breakers:
			ws.command_bus.enqueue(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": bid}, meta)

	elif task == "repair_relay" and not teq.is_empty():
		var it_meta := {"role_id": KnowledgeStore.ROLE_IT, "authority": "ai_dept"}
		ws.command_bus.enqueue(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": teq}, it_meta)
		repairs_completed.append(teq)
		status_text = "Restored data trunk relay %s" % teq
