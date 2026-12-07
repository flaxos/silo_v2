class_name QuartermasterState
extends RefCounted
## Authoritative Role #3 (Quartermaster // Supply & Logistics) state & crafting engine (V3-7 / Phase P6A).
## Zero SceneTree dependencies; deterministic; 100% strict item conservation across warehouse quotas,
## Spine Porter route squads, Workshop part crafting, and emergency ration distribution!

const LANE_BALANCED := "balanced"
const LANE_PARTS_EXPRESS := "parts_express"
const LANE_RATIONS_RELIEF := "rations_relief"
const LANE_MEDICAL_URGENT := "medical_urgent"

const SQUAD_UPPER := "upper_supply"
const SQUAD_DEEP := "deep_express"
const SQUAD_RAPID := "rapid_reserve"

const MAX_CRAFT_QUEUE := 6

const CRAFT_RECIPES := {
	"part_seal": {
		"name": "Impeller & Pressure Seal",
		"input_item": "scrap_stock",
		"input_qty": 1,
		"output_qty": 1,
		"duration_s": 8.0,
	},
	"part_relay": {
		"name": "Contactor & Data Relay",
		"input_item": "scrap_stock",
		"input_qty": 1,
		"output_qty": 1,
		"duration_s": 7.0,
	},
	"part_coil": {
		"name": "Heavy Copper Winding",
		"input_item": "scrap_stock",
		"input_qty": 2,
		"output_qty": 1,
		"duration_s": 11.0,
	},
	"kit_medical": {
		"name": "Medical Trauma Kit",
		"input_item": "crate_rations",
		"input_qty": 1,
		"output_qty": 1,
		"duration_s": 8.0,
	},
}

var reserve_quotas: Dictionary = {
	"part_seal": 2,
	"part_relay": 2,
	"part_coil": 1,
	"crate_rations": 4,
	"kit_medical": 2,
	"scrap_stock": 2,
}
var squad_allocations: Dictionary = {
	SQUAD_UPPER: 2,
	SQUAD_DEEP: 2,
	SQUAD_RAPID: 1,
}
var priority_lane: String = LANE_BALANCED
var craft_queue: Array[Dictionary] = [] # {id, output_item, output_qty, workshop_room_id, lathe_eq_id, elapsed_s, duration_s, paused_no_power}
var next_craft_id: int = 1
var completed_crafts: int = 0
var ration_deliveries: int = 0
var qm_standing: float = 76.0
var _ration_jobs: Dictionary = {} # job_id -> dst_room_id
var _famine_warned: bool = false
var _cached_def_eq_ids: Dictionary = {} # def_id -> cached eq_id or "" (O(1) hot-path lookup)
var _cached_eq_count: int = -1


func reset() -> void:
	reserve_quotas = {
		"part_seal": 2,
		"part_relay": 2,
		"part_coil": 1,
		"crate_rations": 4,
		"kit_medical": 2,
		"scrap_stock": 2,
	}
	squad_allocations = {
		SQUAD_UPPER: 2,
		SQUAD_DEEP: 2,
		SQUAD_RAPID: 1,
	}
	priority_lane = LANE_BALANCED
	craft_queue.clear()
	next_craft_id = 1
	completed_crafts = 0
	ration_deliveries = 0
	qm_standing = 76.0
	_ration_jobs.clear()
	_famine_warned = false
	_cached_def_eq_ids.clear()
	_cached_eq_count = -1


func set_reserve_quota(item_id: String, target_qty: int) -> bool:
	if not reserve_quotas.has(item_id):
		return false
	reserve_quotas[item_id] = clampi(target_qty, 0, 12)
	return true


func set_priority_lane(lane_id: String) -> bool:
	if lane_id not in [LANE_BALANCED, LANE_PARTS_EXPRESS, LANE_RATIONS_RELIEF, LANE_MEDICAL_URGENT]:
		return false
	priority_lane = lane_id
	return true


func assign_squad_delta(squad_id: String, delta: int) -> bool:
	if not squad_allocations.has(squad_id):
		return false
	var cur := int(squad_allocations[squad_id])
	var nxt := clampi(cur + delta, 0, 6)
	if nxt == cur:
		return false
	squad_allocations[squad_id] = nxt
	return true


func has_active_ration_job() -> bool:
	return not _ration_jobs.is_empty()


func get_equipment_status_by_def(ws: WorldState, def_id: String, needs_potable_water: bool = false) -> Dictionary:
	if ws == null or not ws.blueprint_mode:
		return {}
	if _cached_eq_count != ws.equipment.order.size():
		_cached_def_eq_ids.clear()
		_cached_eq_count = ws.equipment.order.size()
	var target_iid := ""
	if _cached_def_eq_ids.has(def_id):
		var cached := str(_cached_def_eq_ids[def_id])
		if cached.is_empty():
			return {}
		if ws.equipment.instances.has(cached) and str((ws.equipment.instances[cached] as Dictionary).get("def_id", "")) == def_id:
			target_iid = cached
	if target_iid.is_empty():
		for iid in ws.equipment.order:
			var inst_s: Dictionary = ws.equipment.instances[iid]
			if str(inst_s.get("def_id", "")) == def_id:
				target_iid = iid
				break
		_cached_def_eq_ids[def_id] = target_iid
	if target_iid.is_empty():
		return {}
	var inst: Dictionary = ws.equipment.instances[target_iid]
	var rid := str(inst.get("room_id", ""))
	var iso := bool(inst.get("isolated", false))
	var powered := (not iso) and (
		str(inst.get("power_role", "none")) == "none" or float(inst.get("powered_ratio", 0.0)) >= 0.45
	)
	var wp := ws.fluid_net.get_room_pressure(rid) if (needs_potable_water and ws.fluid_net != null) else 100.0
	var wq := ws.fluid_net.get_room_purity(rid) if (needs_potable_water and ws.fluid_net != null) else 100.0
	var watered := (not needs_potable_water) or (wp >= 35.0 and wq >= 65.0)
	var op_ok := str(inst.get("operational_state", "")) != EquipmentStore.STATE_FAULTED
	var active := powered and watered and op_ok
	var reason := "online"
	if iso:
		reason = "locked out"
	elif not op_ok:
		reason = "faulted"
	elif not powered:
		reason = "no power"
	elif not watered:
		reason = "no water" if wp < 35.0 else "unfiltered water"
	return {
		"found": true,
		"eq_id": target_iid,
		"room_id": rid,
		"name": str(inst.get("name", def_id)),
		"powered": powered,
		"watered": watered,
		"water_pressure": wp,
		"water_purity": wq,
		"active": active,
		"reason": reason,
	}


func get_haul_speed_multiplier(item_id: String, ws = null) -> float:
	## Applies physical Spine Porter Squad, Priority Lane & powered Cargo Dispatch Desk speed bonus!
	var rapid_bonus := 1.0 + float(int(squad_allocations.get(SQUAD_RAPID, 1))) * 0.08
	var cargo_bonus := 0.0
	if ws != null and ws is WorldState and (ws as WorldState).blueprint_mode:
		var desk := get_equipment_status_by_def(ws as WorldState, "eq_def_cargo_dispatch", false)
		if bool(desk.get("active", false)):
			cargo_bonus = 0.10
	var is_part := item_id in ["part_seal", "part_relay", "part_coil"]
	var is_ration := item_id == "crate_rations"
	var is_med := item_id == "kit_medical"
	if priority_lane == LANE_PARTS_EXPRESS and is_part:
		return clampf(rapid_bonus + cargo_bonus + 0.28 + float(int(squad_allocations.get(SQUAD_DEEP, 2))) * 0.05, 1.0, 1.95)
	if priority_lane == LANE_RATIONS_RELIEF and is_ration:
		return clampf(rapid_bonus + cargo_bonus + 0.28 + float(int(squad_allocations.get(SQUAD_UPPER, 2))) * 0.05, 1.0, 1.95)
	if priority_lane == LANE_MEDICAL_URGENT and is_med:
		return clampf(rapid_bonus + cargo_bonus + 0.30, 1.0, 1.95)
	return clampf(rapid_bonus + cargo_bonus, 1.0, 1.60)


func find_crafting_station(ws: WorldState) -> Dictionary:
	## Locates a powered Fabrication Lathe first, falling back to any Engineering Diagnostic Bench or Foundry bay.
	if ws == null or not ws.blueprint_mode:
		return {}
	var best_fallback: Dictionary = {}
	for iid in ws.equipment.order:
		var inst: Dictionary = ws.equipment.instances[iid]
		var def_id := str(inst.get("def_id", ""))
		var powered := (not bool(inst.get("isolated", false))) and (
			str(inst.get("power_role", "none")) == "none" or float(inst.get("powered_ratio", 0.0)) >= 0.45
		)
		if def_id == "eq_def_parts_lathe":
			if powered:
				return {"eq_id": iid, "room_id": str(inst["room_id"]), "powered": true, "name": str(inst["name"])}
			if best_fallback.is_empty():
				best_fallback = {"eq_id": iid, "room_id": str(inst["room_id"]), "powered": false, "name": str(inst["name"])}
		elif def_id == "eq_def_maint_workbench":
			if powered and best_fallback.is_empty():
				best_fallback = {"eq_id": iid, "room_id": str(inst["room_id"]), "powered": true, "name": str(inst["name"])}
	if not best_fallback.is_empty():
		return best_fallback
	# Fallback to workshop or warehouse room if no lathe/workbench is installed yet
	var ws_rid := ws.resolve_room_tag("engineering_shop", ws.get_primary_warehouse_room())
	if not ws_rid.is_empty() and ws.rooms.has(ws_rid):
		var pstate := str(ws.rooms[ws_rid].get("power_state", WorldState.POWER_POWERED))
		return {"eq_id": "", "room_id": ws_rid, "powered": pstate != WorldState.POWER_BLACKOUT, "name": str(ws.rooms[ws_rid]["name"])}
	return {}


func enqueue_craft(ws: WorldState, output_item: String) -> Dictionary:
	## Consumes exact scrap_stock / crate_rations into logistics.consumed_in_crafting and queues physical crafting!
	if ws == null or not ws.blueprint_mode or not CRAFT_RECIPES.has(output_item):
		return {"ok": false, "error": "invalid_recipe"}
	if craft_queue.size() >= MAX_CRAFT_QUEUE:
		return {"ok": false, "error": "craft_queue_full"}

	var station := find_crafting_station(ws)
	if station.is_empty() or not bool(station.get("powered", false)):
		return {"ok": false, "error": "workshop_unpowered"}

	var rec: Dictionary = CRAFT_RECIPES[output_item]
	var in_item := str(rec["input_item"])
	var in_qty := int(rec["input_qty"])
	var ws_rid := str(station["room_id"])
	if not ws.logistics.consume_items_for_crafting(in_item, in_qty, ws_rid):
		return {"ok": false, "error": "insufficient_material"}

	var cid := next_craft_id
	next_craft_id += 1
	var job := {
		"id": cid,
		"output_item": output_item,
		"output_qty": int(rec["output_qty"]),
		"input_item": in_item,
		"input_qty": in_qty,
		"workshop_room_id": ws_rid,
		"lathe_eq_id": str(station.get("eq_id", "")),
		"elapsed_s": 0.0,
		"duration_s": float(rec["duration_s"]),
		"paused_no_power": false,
	}
	craft_queue.append(job)
	ws.systemic_inventory = ws.logistics.get_inventory_summary()
	ws.causal_log.emit_event(
		ws.clock.sim_elapsed_seconds,
		ws.clock.format_label(),
		"qm_craft_started",
		"info",
		ws_rid,
		str(station.get("eq_id", "")),
		"WORKSHOP CRAFTING: %s" % str(rec["name"]).to_upper(),
		"Consumed %dx %s in %s (ETA %.0fs)." % [in_qty, DwellerStore.item_display_name(in_item), str(station["name"]), float(rec["duration_s"])]
	)
	return {"ok": true, "craft_id": cid, "room_id": ws_rid}


func dispatch_ration_relief(ws: WorldState, dst_room_id: String = "", item_id: String = "crate_rations") -> Dictionary:
	if ws == null or not ws.blueprint_mode:
		return {"ok": false, "error": "not_in_blueprint_mode"}
	var target_rid := dst_room_id
	if target_rid.is_empty() or not ws.rooms.has(target_rid):
		target_rid = ws.resolve_room_tag("canteen", ws.resolve_room_tag("housing", ws.room_order[0]))
	var wh_rid := ws.get_primary_warehouse_room()
	var res := ws.logistics.enqueue_haul_job(item_id, target_rid, wh_rid, "qm_relief:%s:%s" % [item_id, target_rid])
	if bool(res.get("ok", false)) and not bool(res.get("dedup", false)):
		_ration_jobs[int(res["job_id"])] = {"room_id": target_rid, "item_id": item_id}
		ws.systemic_inventory = ws.logistics.get_inventory_summary()
	return res


func step(ws: WorldState, sim_dt: float) -> void:
	if ws == null or not ws.blueprint_mode or sim_dt <= 0.0:
		return

	# 1. Advance active workshop crafting job (1 active fabrication slot at a time!)
	if not craft_queue.is_empty():
		var head: Dictionary = craft_queue[0]
		var lathe_id := str(head.get("lathe_eq_id", ""))
		var ws_rid := str(head.get("workshop_room_id", ""))
		var powered := true
		if not lathe_id.is_empty() and ws.equipment.instances.has(lathe_id):
			var li: Dictionary = ws.equipment.instances[lathe_id]
			powered = (not bool(li.get("isolated", false))) and (
				str(li.get("power_role", "none")) == "none" or float(li.get("powered_ratio", 0.0)) >= 0.45
			)
		elif ws.rooms.has(ws_rid):
			powered = str(ws.rooms[ws_rid].get("power_state", WorldState.POWER_POWERED)) != WorldState.POWER_BLACKOUT

		head["paused_no_power"] = not powered
		if powered:
			head["elapsed_s"] = float(head["elapsed_s"]) + sim_dt
			if float(head["elapsed_s"]) >= float(head["duration_s"]):
				var done: Dictionary = craft_queue.pop_front()
				var out_item := str(done["output_item"])
				var out_qty := int(done.get("output_qty", 1))
				var drop_rid := ws_rid if ws.logistics.containers.has(ws_rid) else ws.get_primary_warehouse_room()
				if not ws.logistics.produce_item(drop_rid, out_item, out_qty):
					ws.logistics.produce_item(ws.get_primary_warehouse_room(), out_item, out_qty)
				completed_crafts += 1
				qm_standing = clampf(qm_standing + 3.0, 0.0, 100.0)
				ws.systemic_inventory = ws.logistics.get_inventory_summary()
				ws.causal_log.emit_event(
					ws.clock.sim_elapsed_seconds,
					ws.clock.format_label(),
					"qm_craft_complete",
					"info",
					drop_rid,
					lathe_id,
					"CRAFTED: %s" % DwellerStore.item_display_name(out_item).to_upper(),
					"Workshop fabricated %dx %s into %s." % [out_qty, DwellerStore.item_display_name(out_item), str(ws.rooms.get(drop_rid, {}).get("name", drop_rid))]
				)

	# 2. Check for completed Quartermaster ration/medical relief hauls -> boost morale & rations!
	if not _ration_jobs.is_empty():
		var finished_ids: Array[int] = []
		for jid_raw in _ration_jobs.keys():
			var jid := int(jid_raw)
			var j := ws.logistics.get_job_by_id(jid)
			if j.is_empty():
				finished_ids.append(jid)
				continue
			var st := str(j.get("state", ""))
			if st == LogisticsSim.ST_COMPLETED:
				finished_ids.append(jid)
				var info: Dictionary = _ration_jobs[jid_raw]
				ration_deliveries += 1
				ws.habitat.rations_pct = clampf(ws.habitat.rations_pct + 8.0, 0.0, 100.0)
				ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - 5.0, 0.0, 100.0)
				qm_standing = clampf(qm_standing + 4.0, 0.0, 100.0)
				ws.causal_log.emit_event(
					ws.clock.sim_elapsed_seconds,
					ws.clock.format_label(),
					"qm_relief_delivered",
					"info",
					str(info.get("room_id", "")),
					"",
					"RATION RELIEF DELIVERED",
					"Porter brigade delivered %s to %s (+8%% rations, -5%% unrest)." % [
						DwellerStore.item_display_name(str(info.get("item_id", "crate_rations"))),
						str(ws.rooms.get(str(info.get("room_id", "")), {}).get("name", "Deck")),
					]
				)
			elif st == LogisticsSim.ST_CANCELLED:
				finished_ids.append(jid)
		for fid in finished_ids:
			_ration_jobs.erase(fid)

	# 3. Active-campaign potable ration bottling vs Silo consumption & famine oversight (cycle-normalized!)
	if ws.sys_campaign != null and ws.sys_campaign.enabled and not ws.sys_campaign.endless_continued and ws.clock.seconds_per_cycle >= 8.0:
		var cycle_dt := sim_dt / maxf(ws.clock.seconds_per_cycle, 1.0)
		var bottler := get_equipment_status_by_def(ws, "eq_def_ration_station", true)
		var bottling_offset := 4.6 if bool(bottler.get("active", false)) else 0.0
		ws.habitat.rations_pct = clampf(ws.habitat.rations_pct + (bottling_offset - 7.2) * cycle_dt, 0.0, 100.0)
		if ws.habitat.rations_pct < 35.0:
			if ws.active_role_id == KnowledgeStore.ROLE_QM:
				qm_standing = maxf(0.0, qm_standing - 16.0 * cycle_dt)
			if ws.dwellers != null and ws.dwellers.count > 0:
				ws.dwellers.apply_grievance_shift(1.0 * cycle_dt)
			if not _famine_warned:
				_famine_warned = true
				var br_id := str(bottler.get("room_id", ws.resolve_room_tag("canteen", ws.get_primary_warehouse_room())))
				var be_id := str(bottler.get("eq_id", ""))
				ws.causal_log.emit_event(
					ws.clock.sim_elapsed_seconds,
					ws.clock.format_label(),
					"qm_ration_shortage",
					"crit",
					br_id,
					be_id,
					"RATION RESERVE CRITICAL (<35%)",
					"Potable bottling (%s) cannot cover demand — dispatch Ration Crates urgently." % str(bottler.get("reason", "offline"))
				)
		elif ws.habitat.rations_pct >= 52.0:
			_famine_warned = false


func get_open_requisitions(ws: WorldState) -> Array[Dictionary]:
	## Builds a live plain-English list of urgent supply requests across the Silo (no hidden IT secrets!).
	var reqs: Array[Dictionary] = []
	if ws == null or not ws.blueprint_mode:
		return reqs
	var seen_rooms: Dictionary = {}
	for iid in ws.equipment.order:
		var inst: Dictionary = ws.equipment.instances[iid]
		if str(inst.get("operational_state", "")) in [EquipmentStore.STATE_FAULTED, EquipmentStore.STATE_DEGRADED]:
			var rid := str(inst["room_id"])
			var part := SystemicCampaign._find_needed_part(ws, iid)
			if part.is_empty():
				continue
			if ws.logistics.get_room_item_count(rid, part) < 1 and not seen_rooms.has(rid + ":" + part):
				seen_rooms[rid + ":" + part] = true
				reqs.append({
					"kind": "repair_part",
					"room_id": rid,
					"room_name": str(ws.rooms.get(rid, {}).get("name", rid)),
					"item_id": part,
					"item_name": DwellerStore.item_display_name(part),
					"reason": "%s awaiting %s" % [str(inst["name"]), DwellerStore.item_display_name(part)],
					"in_stock": ws.logistics.get_silo_available(part),
				})
	# Low-quota warehouse alerts
	for item_id in ["part_seal", "part_relay", "part_coil"]:
		var quota := int(reserve_quotas.get(item_id, 1))
		var stored := ws.logistics.get_silo_stored(item_id)
		if stored < quota:
			reqs.append({
				"kind": "craft_shortfall",
				"room_id": ws.get_primary_warehouse_room(),
				"room_name": str(ws.rooms.get(ws.get_primary_warehouse_room(), {}).get("name", "Warehouse")),
				"item_id": item_id,
				"item_name": DwellerStore.item_display_name(item_id),
				"reason": "Reserve below quota (%d / %d) — craft from Reclaimed Scrap" % [stored, quota],
				"in_stock": stored,
			})
	return reqs


func to_dict() -> Dictionary:
	return {
		"reserve_quotas": reserve_quotas.duplicate(true),
		"squad_allocations": squad_allocations.duplicate(true),
		"priority_lane": priority_lane,
		"craft_queue": craft_queue.duplicate(true),
		"next_craft_id": next_craft_id,
		"completed_crafts": completed_crafts,
		"ration_deliveries": ration_deliveries,
		"qm_standing": qm_standing,
		"ration_jobs": _ration_jobs.duplicate(true),
		"famine_warned": _famine_warned,
	}


func from_dict(data: Dictionary) -> void:
	reset()
	var rq: Variant = data.get("reserve_quotas", {})
	if rq is Dictionary:
		for k in (rq as Dictionary).keys():
			reserve_quotas[str(k)] = int((rq as Dictionary)[k])
	var sq: Variant = data.get("squad_allocations", {})
	if sq is Dictionary:
		for k in (sq as Dictionary).keys():
			squad_allocations[str(k)] = int((sq as Dictionary)[k])
	priority_lane = str(data.get("priority_lane", LANE_BALANCED))
	for cj in data.get("craft_queue", []):
		if cj is Dictionary:
			craft_queue.append((cj as Dictionary).duplicate(true))
	next_craft_id = maxi(1, int(data.get("next_craft_id", 1)))
	completed_crafts = int(data.get("completed_crafts", 0))
	ration_deliveries = int(data.get("ration_deliveries", 0))
	qm_standing = float(data.get("qm_standing", 76.0))
	var rj: Variant = data.get("ration_jobs", {})
	if rj is Dictionary:
		for rk in (rj as Dictionary).keys():
			var rv: Variant = (rj as Dictionary)[rk]
			_ration_jobs[int(str(rk))] = (rv as Dictionary).duplicate(true) if rv is Dictionary else rv
	_famine_warned = bool(data.get("famine_warned", false))
