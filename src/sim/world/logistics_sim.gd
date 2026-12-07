class_name LogisticsSim
extends RefCounted
## Authoritative V3-3 physical inventory containers, Spine cargo hauls & WorkJobQueue (ADR-032).
## Enforces strict item conservation: source_container -> worker_carry -> target_room -> repair_consumed.
## Zero SceneTree dependencies; safe recovery on badge revocation, locked doors, or cancellation.

const JOB_HAUL_PART := "haul_part"
const JOB_REPAIR_COMPONENT := "repair_component"
const JOB_INSPECT_ROOM := "inspect_room"

const ST_PENDING := "pending"
const ST_FETCHING_PART := "fetching_part"
const ST_HAULING := "hauling"
const ST_WORKING := "working"
const ST_COMPLETED := "completed"
const ST_CANCELLED := "cancelled"

const MAX_JOB_HISTORY := 48
const DOOR_BLOCK_TIMEOUT_S := 12.0
const REPAIR_WORK_DURATION_S := 2.0

var containers: Dictionary = {} # room_id -> {max_slots: int, items: Dictionary, reserved: Dictionary}
var room_order: Array[String] = []
var storage_hub_rooms: Array[String] = [] # Preferred supply/foundry hubs checked before raiding bays
var equip_rooms: Dictionary = {} # room_id -> true (fallback when equipment_ref unset)
var equipment_ref: EquipmentStore = null
var initial_totals: Dictionary = {} # item_id -> int
var produced_items: Dictionary = {} # item_id -> int (Foundry/Workshop crafting, tracked for exact conservation)
var consumed_in_repairs: Dictionary = {} # item_id -> int
var consumed_in_crafting: Dictionary = {} # item_id -> int (Quartermaster crafting inputs, tracked for exact conservation)
var jobs: Array[Dictionary] = []
var next_job_id: int = 1
var completed_hauls: int = 0
var completed_repairs: int = 0
var completed_inspections: int = 0
var interrupted_hauls: int = 0
var last_completed_inspections: Array[Dictionary] = []
var active_job_count: int = 0
var inventory_dirty: bool = true


func configure(blueprint: Dictionary, p_room_order: Array[String]) -> void:
	containers.clear()
	room_order = p_room_order.duplicate()
	storage_hub_rooms.clear()
	equip_rooms.clear()
	equipment_ref = null
	initial_totals.clear()
	produced_items.clear()
	consumed_in_repairs.clear()
	consumed_in_crafting.clear()
	jobs.clear()
	next_job_id = 1
	completed_hauls = 0
	completed_repairs = 0
	completed_inspections = 0
	interrupted_hauls = 0
	last_completed_inspections.clear()
	active_job_count = 0
	inventory_dirty = true

	var wh_hubs: Array[String] = []
	var fnd_hubs: Array[String] = []
	for raw_r in blueprint.get("rooms", []):
		if not (raw_r is Dictionary):
			continue
		var rd := raw_r as Dictionary
		var rid_b := str(rd.get("id", ""))
		var tags: Array = rd.get("tags", [])
		if "supply_warehouse" in tags or rid_b.find("supply") != -1:
			wh_hubs.append(rid_b)
		elif "foundry" in tags:
			fnd_hubs.append(rid_b)
	for h in wh_hubs:
		storage_hub_rooms.append(h)
	for f in fnd_hubs:
		if f not in storage_hub_rooms:
			storage_hub_rooms.append(f)
	for raw_eq in blueprint.get("equipment", []):
		if raw_eq is Dictionary:
			var erid := str((raw_eq as Dictionary).get("room_id", ""))
			if not erid.is_empty():
				equip_rooms[erid] = true

	for rid in room_order:
		containers[rid] = {
			"max_slots": 12,
			"items": {},
			"reserved": {},
		}

	var inv_raw: Variant = blueprint.get("initial_inventories", {})
	if inv_raw is Dictionary:
		for rid in (inv_raw as Dictionary).keys():
			var rec: Variant = (inv_raw as Dictionary)[rid]
			if not (rec is Dictionary):
				continue
			var rd := rec as Dictionary
			if not containers.has(rid):
				containers[rid] = {"max_slots": 24, "items": {}, "reserved": {}}
			containers[rid]["max_slots"] = maxi(int(rd.get("max_slots", 24)), 4)
			var items: Variant = rd.get("items", {})
			if items is Dictionary:
				for item_id in (items as Dictionary).keys():
					var iid := str(item_id)
					var qty := maxi(int((items as Dictionary)[item_id]), 0)
					if qty > 0:
						containers[rid]["items"][iid] = int(containers[rid]["items"].get(iid, 0)) + qty
						initial_totals[iid] = int(initial_totals.get(iid, 0)) + qty


func get_room_item_count(room_id: String, item_id: String) -> int:
	if not containers.has(room_id):
		return 0
	return int((containers[room_id]["items"] as Dictionary).get(item_id, 0))


func get_room_reserved_count(room_id: String, item_id: String) -> int:
	if not containers.has(room_id):
		return 0
	return int((containers[room_id]["reserved"] as Dictionary).get(item_id, 0))


func get_room_available(room_id: String, item_id: String) -> int:
	return maxi(0, get_room_item_count(room_id, item_id) - get_room_reserved_count(room_id, item_id))


func get_room_total_stored(room_id: String) -> int:
	if not containers.has(room_id):
		return 0
	var tot := 0
	var items: Dictionary = containers[room_id]["items"]
	for k in items.keys():
		tot += int(items[k])
	return tot


func get_silo_available(item_id: String) -> int:
	var tot := 0
	for rid in room_order:
		tot += get_room_available(rid, item_id)
	return tot


func get_silo_stored(item_id: String) -> int:
	var tot := 0
	for rid in room_order:
		tot += get_room_item_count(rid, item_id)
	return tot


func get_carried_count(item_id: String, dwellers: DwellerStore) -> int:
	if dwellers == null or dwellers.count <= 0:
		return 0
	var code := DwellerStore.item_id_to_code(item_id)
	if code <= 0:
		return 0
	var tot := 0
	for i in range(dwellers.count):
		if dwellers.carrying_item_code[i] == code:
			tot += int(dwellers.carrying_qty[i])
	return tot


func get_total_item_count(item_id: String, dwellers: DwellerStore) -> int:
	return get_silo_stored(item_id) + get_carried_count(item_id, dwellers)


func produce_item(room_id: String, item_id: String, qty: int = 1) -> bool:
	## Adds newly manufactured items from Foundry into a warehouse container while keeping exact conservation!
	if qty <= 0 or not containers.has(room_id) or item_id.is_empty():
		return false
	var c: Dictionary = containers[room_id]
	var cur_total := 0
	for k in (c["items"] as Dictionary).keys():
		cur_total += int((c["items"] as Dictionary)[k])
	if cur_total + qty > int(c.get("max_slots", 24)):
		return false
	c["items"][item_id] = int((c["items"] as Dictionary).get(item_id, 0)) + qty
	produced_items[item_id] = int(produced_items.get(item_id, 0)) + qty
	inventory_dirty = true
	return true


func consume_items_for_crafting(item_id: String, qty: int = 1, prefer_room_id: String = "") -> bool:
	## Strictly consumes qty of item_id from prefer_room_id / available warehouse containers for Workshop crafting!
	if qty <= 0 or item_id.is_empty() or get_silo_available(item_id) < qty:
		return false
	var remaining := qty
	var order_rids: Array[String] = []
	if not prefer_room_id.is_empty() and containers.has(prefer_room_id):
		order_rids.append(prefer_room_id)
	for rid in room_order:
		if rid not in order_rids:
			order_rids.append(rid)
	for rid in order_rids:
		if remaining <= 0:
			break
		var avail := get_room_available(rid, item_id)
		if avail <= 0:
			continue
		var take := mini(avail, remaining)
		var items: Dictionary = containers[rid]["items"]
		items[item_id] = maxi(0, int(items.get(item_id, 0)) - take)
		remaining -= take
	consumed_in_crafting[item_id] = int(consumed_in_crafting.get(item_id, 0)) + qty
	inventory_dirty = true
	return true


func verify_conservation(dwellers: DwellerStore) -> Dictionary:
	## Verifies total_current + consumed_in_repairs + consumed_in_crafting == initial_totals + produced_items for every tracked item!
	var mismatches: Array[String] = []
	var all_keys: Dictionary = {}
	for k in initial_totals.keys():
		all_keys[str(k)] = true
	for k in produced_items.keys():
		all_keys[str(k)] = true
	for item_id in all_keys.keys():
		var init_q := int(initial_totals.get(item_id, 0))
		var prod_q := int(produced_items.get(item_id, 0))
		var live_q := get_total_item_count(str(item_id), dwellers)
		var used_q := int(consumed_in_repairs.get(item_id, 0)) + int(consumed_in_crafting.get(item_id, 0))
		if live_q + used_q != init_q + prod_q:
			mismatches.append("%s: live(%d)+used(%d)!=init(%d)+prod(%d)" % [str(item_id), live_q, used_q, init_q, prod_q])
	return {"ok": mismatches.is_empty(), "mismatches": mismatches}


func get_inventory_summary() -> Dictionary:
	var pool: Dictionary = {}
	for item_id in DwellerStore.ITEM_CODE_TO_ID:
		if item_id.is_empty():
			continue
		pool[item_id] = get_silo_stored(item_id)
	return pool


func find_source_room(item_id: String, exclude_room: String = "") -> String:
	# 1. Always draw from dedicated Warehouse / Foundry supply hubs FIRST (never raid bays!)
	for hid in storage_hub_rooms:
		if hid != exclude_room and containers.has(hid) and get_room_available(hid, item_id) >= 1:
			return hid
	# 2. Prefer rooms with surplus (> 1) before picking up dropped/single transit items
	for rid in room_order:
		if rid == exclude_room or rid in storage_hub_rooms:
			continue
		if get_room_available(rid, item_id) >= 2:
			return rid
	# 3. Fallback: recover dropped/idle items from any bay that has NO worn machine (<65%) awaiting that exact part!
	for rid in room_order:
		if rid == exclude_room or rid in storage_hub_rooms:
			continue
		if get_room_available(rid, item_id) >= 1 and not _room_needs_part(rid, item_id):
			return rid
	return ""


func _room_needs_part(room_id: String, item_id: String) -> bool:
	if equipment_ref == null:
		return equip_rooms.has(room_id)
	for iid in equipment_ref.order:
		var inst: Dictionary = equipment_ref.instances[iid]
		if str(inst.get("room_id", "")) != room_id:
			continue
		var comps: Dictionary = inst["components"]
		for cid in inst["component_order"]:
			var c: Dictionary = comps[cid]
			if str(c.get("repair_item", "")) == item_id and float(c.get("health", 100.0)) < 65.0:
				return true
	return false


func salvage_scrap_to_room(room_id: String, fallback_warehouse: String = "") -> String:
	## Salvages 1x scrap_stock from a replaced machine part into room_id (or warehouse if bay slots full).
	for cand in [room_id, fallback_warehouse]:
		if cand.is_empty() or not containers.has(cand):
			continue
		var c := containers[cand] as Dictionary
		if get_room_total_stored(cand) < int(c.get("max_slots", 12)):
			if produce_item(cand, "scrap_stock", 1):
				return cand
	return ""


func consume_item_for_repair(room_id: String, item_id: String, require_local: bool = false) -> bool:
	## Strictly consumes 1x item_id from room_id (or nearest available container if !require_local)
	## and records it in consumed_in_repairs for 100% discrete conservation!
	var src := ""
	if get_room_available(room_id, item_id) >= 1:
		src = room_id
	elif not require_local:
		src = find_source_room(item_id)
	if src.is_empty():
		return false
	var items: Dictionary = containers[src]["items"]
	items[item_id] = maxi(0, int(items.get(item_id, 0)) - 1)
	consumed_in_repairs[item_id] = int(consumed_in_repairs.get(item_id, 0)) + 1
	inventory_dirty = true
	return true


func enqueue_haul_job(
	item_id: String,
	dst_room_id: String,
	src_room_id: String = "",
	dedup_key: String = ""
) -> Dictionary:
	if item_id.is_empty() or not containers.has(dst_room_id):
		return {"ok": false, "error": "invalid_haul_target"}
	var dkey := dedup_key if not dedup_key.is_empty() else "haul:%s:%s" % [item_id, dst_room_id]
	var existing := _find_active_by_dedup(dkey)
	if not existing.is_empty():
		return {"ok": true, "dedup": true, "job_id": int(existing["id"])}

	var src := src_room_id if (not src_room_id.is_empty() and get_room_available(src_room_id, item_id) >= 1) else find_source_room(item_id, dst_room_id)
	if src.is_empty():
		return {"ok": false, "error": "no_available_stock"}

	var jid := next_job_id
	next_job_id += 1
	var job := {
		"id": jid,
		"kind": JOB_HAUL_PART,
		"state": ST_PENDING,
		"dedup_key": dkey,
		"item_id": item_id,
		"src_room_id": src,
		"dst_room_id": dst_room_id,
		"eq_id": "",
		"comp_id": "",
		"mode": "lockout",
		"worker_id": -1,
		"reserved_in_src": false,
		"work_elapsed_s": 0.0,
		"work_duration_s": 0.0,
		"blocked_s": 0.0,
		"retry_cooldown_s": 0.0,
		"blocked_reason": "",
	}
	jobs.append(job)
	active_job_count += 1
	_trim_history()
	return {"ok": true, "dedup": false, "job_id": jid}


func enqueue_repair_job(
	ws: WorldState,
	eq_id: String,
	comp_id: String,
	mode: String = "lockout"
) -> Dictionary:
	if ws == null or not ws.equipment.instances.has(eq_id):
		return {"ok": false, "error": "invalid_equipment"}
	var inst: Dictionary = ws.equipment.instances[eq_id]
	var comps: Dictionary = inst["components"]
	if not comps.has(comp_id):
		return {"ok": false, "error": "invalid_component"}
	var rid := str(inst["room_id"])
	var part_id := str(comps[comp_id].get("repair_item", "part_relay"))
	var dkey := "repair:%s:%s" % [eq_id, comp_id]
	var existing := _find_active_by_dedup(dkey)
	if not existing.is_empty():
		return {"ok": true, "dedup": true, "job_id": int(existing["id"])}

	# If part is not physically on site yet, queue a linked Porter Spine haul first!
	if get_room_available(rid, part_id) < 1:
		var haul_res := enqueue_haul_job(part_id, rid, "", "haul:%s:%s" % [part_id, rid])
		if not bool(haul_res.get("ok", false)):
			return {"ok": false, "error": "no_part_in_silo"}

	var fatigue := ws.standing_policies.crew_overtime_fatigue if ws.standing_policies != null else 0.0
	var dur_s := ws.equipment.compute_swap_duration_s(eq_id, comp_id, mode, fatigue)
	var jid := next_job_id
	next_job_id += 1
	var job := {
		"id": jid,
		"kind": JOB_REPAIR_COMPONENT,
		"state": ST_PENDING,
		"dedup_key": dkey,
		"item_id": part_id,
		"src_room_id": "",
		"dst_room_id": rid,
		"eq_id": eq_id,
		"comp_id": comp_id,
		"mode": mode,
		"worker_id": -1,
		"reserved_in_src": false,
		"work_elapsed_s": 0.0,
		"work_duration_s": dur_s,
		"blocked_s": 0.0,
		"retry_cooldown_s": 0.0,
		"blocked_reason": "",
	}
	jobs.append(job)
	active_job_count += 1
	_trim_history()
	return {"ok": true, "dedup": false, "job_id": jid}


func enqueue_inspect_job(room_id: String, dedup_key: String = "") -> Dictionary:
	if not containers.has(room_id):
		return {"ok": false, "error": "invalid_room"}
	var dkey := dedup_key if not dedup_key.is_empty() else "inspect:%s" % room_id
	var existing := _find_active_by_dedup(dkey)
	if not existing.is_empty():
		return {"ok": true, "dedup": true, "job_id": int(existing["id"])}

	var jid := next_job_id
	next_job_id += 1
	var job := {
		"id": jid,
		"kind": JOB_INSPECT_ROOM,
		"state": ST_PENDING,
		"dedup_key": dkey,
		"item_id": "",
		"src_room_id": "",
		"dst_room_id": room_id,
		"eq_id": "",
		"comp_id": "",
		"mode": "",
		"worker_id": -1,
		"reserved_in_src": false,
		"work_elapsed_s": 0.0,
		"work_duration_s": 1.2,
		"blocked_s": 0.0,
		"retry_cooldown_s": 0.0,
		"blocked_reason": "",
	}
	jobs.append(job)
	active_job_count += 1
	_trim_history()
	return {"ok": true, "dedup": false, "job_id": jid}


func cancel_job(job_id: int, dwellers: DwellerStore, reason: String = "cancelled") -> bool:
	for job in jobs:
		if int(job["id"]) == job_id and str(job["state"]) not in [ST_COMPLETED, ST_CANCELLED]:
			_release_worker_and_cargo(job, dwellers, true)
			job["state"] = ST_CANCELLED
			job["blocked_reason"] = reason
			_recount_active_jobs()
			return true
	return false


func get_active_jobs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for job in jobs:
		if str(job["state"]) not in [ST_COMPLETED, ST_CANCELLED]:
			out.append(job)
	return out


func get_job_by_id(job_id: int) -> Dictionary:
	for job in jobs:
		if int(job["id"]) == job_id:
			return job
	return {}


func step(ws: WorldState, sim_dt: float) -> void:
	if ws == null or not ws.blueprint_mode or sim_dt <= 0.0:
		return
	if equipment_ref != ws.equipment:
		equipment_ref = ws.equipment
	if active_job_count <= 0:
		return
	var d := ws.dwellers
	if d.count <= 0:
		return

	var still_active := 0
	for job in jobs:
		var st := str(job["state"])
		if st == ST_COMPLETED or st == ST_CANCELLED:
			continue
		if float(job["retry_cooldown_s"]) > 0.0:
			job["retry_cooldown_s"] = maxf(0.0, float(job["retry_cooldown_s"]) - sim_dt)
			still_active += 1
			continue

		var kind := str(job["kind"])
		if kind == JOB_HAUL_PART:
			_step_haul_job(ws, job, sim_dt)
		elif kind == JOB_REPAIR_COMPONENT:
			_step_repair_job(ws, job, sim_dt)
		elif kind == JOB_INSPECT_ROOM:
			_step_inspect_job(ws, job, sim_dt)
		var post_st := str(job["state"])
		if post_st != ST_COMPLETED and post_st != ST_CANCELLED:
			still_active += 1
	active_job_count = still_active


func _step_haul_job(ws: WorldState, job: Dictionary, sim_dt: float) -> void:
	var d := ws.dwellers
	var item_id := str(job["item_id"])
	var src_rid := str(job["src_room_id"])
	var dst_rid := str(job["dst_room_id"])
	var st := str(job["state"])

	if st == ST_PENDING:
		# Re-check available source room (in case an interrupted haul dropped cargo closer!)
		if src_rid.is_empty() or get_room_available(src_rid, item_id) < 1:
			src_rid = find_source_room(item_id, dst_rid)
			job["src_room_id"] = src_rid
		if src_rid.is_empty():
			job["blocked_reason"] = "no_stock"
			return
		var wid := _pick_idle_worker(d, true, false, src_rid)
		if wid < 0:
			job["blocked_reason"] = "no_porter"
			return
		_reserve_in_room(src_rid, item_id, 1)
		job["reserved_in_src"] = true
		job["worker_id"] = wid
		job["state"] = ST_FETCHING_PART
		job["blocked_s"] = 0.0
		job["blocked_reason"] = ""
		d.active_job_id[wid] = int(job["id"])
		d.set_worker_destination(wid, src_rid)
		return

	var wid := int(job["worker_id"])
	if _check_worker_interrupted(ws, job, wid, sim_dt):
		return

	if st == ST_FETCHING_PART:
		d.set_worker_destination(wid, src_rid)
		if d.get_worker_room_id(wid) == src_rid and d.current_room_idx[wid] == d.target_room_idx[wid]:
			# Physical pickup: decrement room container + reservation, load onto Porter's backpack!
			var items: Dictionary = containers[src_rid]["items"]
			if int(items.get(item_id, 0)) < 1:
				_release_worker_and_cargo(job, d, false)
				job["state"] = ST_PENDING
				return
			items[item_id] = int(items[item_id]) - 1
			inventory_dirty = true
			if bool(job["reserved_in_src"]):
				_reserve_in_room(src_rid, item_id, -1)
				job["reserved_in_src"] = false
			d.carrying_item_code[wid] = DwellerStore.item_id_to_code(item_id)
			d.carrying_qty[wid] = 1
			job["state"] = ST_HAULING
			job["blocked_s"] = 0.0
			d.set_worker_destination(wid, dst_rid)
			ws.causal_log.emit_event(
				ws.clock.sim_elapsed_seconds, ws.clock.format_label(),
				"cargo_pickup", "info", src_rid, "",
				"PORTER HAULING %s" % DwellerStore.item_display_name(item_id).to_upper(),
				"%s picked up %s from %s -> climbing Spine to %s." % [
					d.names[wid], DwellerStore.item_display_name(item_id),
					str(ws.rooms[src_rid]["name"]), str(ws.rooms[dst_rid]["name"]),
				]
			)
	elif st == ST_HAULING:
		d.set_worker_destination(wid, dst_rid)
		if ws.quartermaster != null and d.current_room_idx[wid] != d.target_room_idx[wid]:
			var spd_m := ws.quartermaster.get_haul_speed_multiplier(item_id, ws)
			if spd_m > 1.02 and d.travel_progress[wid] < 0.98:
				d.travel_progress[wid] = minf(0.99, d.travel_progress[wid] + (spd_m - 1.0) * 0.04 * sim_dt)
		if d.get_worker_room_id(wid) == dst_rid and d.current_room_idx[wid] == d.target_room_idx[wid]:
			# Physical dropoff into destination room container!
			var qty := int(d.carrying_qty[wid])
			var code := int(d.carrying_item_code[wid])
			var drop_item := DwellerStore.item_code_to_id(code)
			if qty > 0 and not drop_item.is_empty():
				var dst_items: Dictionary = containers[dst_rid]["items"]
				dst_items[drop_item] = int(dst_items.get(drop_item, 0)) + qty
				inventory_dirty = true
			d.carrying_item_code[wid] = 0
			d.carrying_qty[wid] = 0
			d.active_job_id[wid] = -1
			d._shift_settled = false
			job["worker_id"] = -1
			job["state"] = ST_COMPLETED
			completed_hauls += 1
			ws.causal_log.emit_event(
				ws.clock.sim_elapsed_seconds, ws.clock.format_label(),
				"cargo_delivered", "info", dst_rid, "",
				"DELIVERED: %s" % DwellerStore.item_display_name(item_id).to_upper(),
				"%s delivered %s to %s." % [
					d.names[wid], DwellerStore.item_display_name(item_id),
					str(ws.rooms[dst_rid]["name"]),
				]
			)


func _step_repair_job(ws: WorldState, job: Dictionary, sim_dt: float) -> void:
	var d := ws.dwellers
	var item_id := str(job["item_id"])
	var dst_rid := str(job["dst_room_id"])
	var eq_id := str(job["eq_id"])
	var comp_id := str(job["comp_id"])
	var st := str(job["state"])

	if st == ST_PENDING:
		# Strictly wait until the required spare part is physically delivered to dst_rid!
		if get_room_available(dst_rid, item_id) < 1:
			enqueue_haul_job(item_id, dst_rid, "", "haul:%s:%s" % [item_id, dst_rid])
			job["blocked_reason"] = "awaiting_part_delivery"
			return
		var wid := _pick_idle_worker(d, false, true, dst_rid)
		if wid < 0:
			job["blocked_reason"] = "no_technician"
			return
		_reserve_in_room(dst_rid, item_id, 1)
		job["reserved_in_src"] = true
		job["worker_id"] = wid
		job["state"] = ST_WORKING
		job["work_elapsed_s"] = 0.0
		job["blocked_s"] = 0.0
		job["blocked_reason"] = ""
		d.active_job_id[wid] = int(job["id"])
		d.set_worker_destination(wid, dst_rid)
		return

	var wid := int(job["worker_id"])
	if _check_worker_interrupted(ws, job, wid, sim_dt):
		return

	d.set_worker_destination(wid, dst_rid)
	if d.get_worker_room_id(wid) == dst_rid and d.current_room_idx[wid] == d.target_room_idx[wid]:
		job["work_elapsed_s"] = float(job["work_elapsed_s"]) + sim_dt
		if float(job["work_elapsed_s"]) >= float(job["work_duration_s"]):
			if bool(job["reserved_in_src"]):
				_reserve_in_room(dst_rid, item_id, -1)
				job["reserved_in_src"] = false
			d.active_job_id[wid] = -1
			d._shift_settled = false
			job["worker_id"] = -1
			job["state"] = ST_COMPLETED
			completed_repairs += 1
			var meta := {"role_id": KnowledgeStore.ROLE_ENG, "authority": "ai_dept"}
			ws.command_bus.enqueue(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": eq_id, "isolated": true}, meta)
			ws.command_bus.enqueue(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
				"eq_id": eq_id,
				"comp_id": comp_id,
				"mode": str(job.get("mode", "lockout")),
				"require_local_part": true,
			}, meta)
			ws.command_bus.enqueue(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": eq_id, "isolated": false}, meta)
			for bid in ws.power_net.tripped_breakers:
				ws.command_bus.enqueue(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": bid}, meta)


func _step_inspect_job(ws: WorldState, job: Dictionary, sim_dt: float) -> void:
	var d := ws.dwellers
	var dst_rid := str(job["dst_room_id"])
	var st := str(job["state"])

	if st == ST_PENDING:
		var wid := _pick_idle_worker(d, false, true, dst_rid)
		if wid < 0:
			job["blocked_reason"] = "no_technician"
			return
		job["worker_id"] = wid
		job["state"] = ST_WORKING
		job["work_elapsed_s"] = 0.0
		job["blocked_s"] = 0.0
		job["blocked_reason"] = ""
		d.active_job_id[wid] = int(job["id"])
		d.set_worker_destination(wid, dst_rid)
		return

	var wid := int(job["worker_id"])
	if _check_worker_interrupted(ws, job, wid, sim_dt):
		return

	d.set_worker_destination(wid, dst_rid)
	if d.get_worker_room_id(wid) == dst_rid and d.current_room_idx[wid] == d.target_room_idx[wid]:
		job["work_elapsed_s"] = float(job["work_elapsed_s"]) + sim_dt
		if float(job["work_elapsed_s"]) >= float(job["work_duration_s"]):
			d.active_job_id[wid] = -1
			d._shift_settled = false
			job["worker_id"] = -1
			job["state"] = ST_COMPLETED
			completed_inspections += 1
			var res := ws.knowledge.record_visual_inspection(KnowledgeStore.ROLE_ENG, dst_rid, ws)
			last_completed_inspections.append(res)


func _check_worker_interrupted(ws: WorldState, job: Dictionary, wid: int, sim_dt: float) -> bool:
	var d := ws.dwellers
	if wid < 0 or wid >= d.count:
		_release_worker_and_cargo(job, d, false)
		job["state"] = ST_PENDING
		return true

	# 1. Badge revoked / worker arrested mid-haul!
	if (d.badge_flags[wid] & DwellerStore.BADGE_REVOKED) != 0:
		var drop_rid := d.get_worker_room_id(wid)
		_release_worker_and_cargo(job, d, true)
		if str(job["kind"]) == JOB_HAUL_PART and not drop_rid.is_empty():
			job["src_room_id"] = drop_rid
		job["state"] = ST_PENDING
		job["retry_cooldown_s"] = 2.0
		job["blocked_reason"] = "worker_revoked"
		interrupted_hauls += 1
		ws.causal_log.emit_event(
			ws.clock.sim_elapsed_seconds, ws.clock.format_label(),
			"haul_interrupted", "warn", drop_rid, "",
			"HAUL INTERRUPTED: BADGE REVOKED",
			"%s halted mid-task in %s; cargo safely dropped on site." % [d.names[wid], str(ws.rooms.get(drop_rid, {}).get("name", drop_rid))]
		)
		return true

	# 2. Locked blast door blocking entry/exit beyond timeout!
	var cur_rid := d.get_worker_room_id(wid)
	var tgt_idx := d.target_room_idx[wid]
	var tgt_rid := d.room_ids[tgt_idx] if tgt_idx >= 0 and tgt_idx < d.room_ids.size() else ""
	var is_blocked := (d.current_room_idx[wid] != tgt_idx) and (ws.is_room_door_locked(cur_rid) or ws.is_room_door_locked(tgt_rid))
	if is_blocked:
		job["blocked_s"] = float(job["blocked_s"]) + sim_dt
		job["blocked_reason"] = "door_locked"
		if float(job["blocked_s"]) >= DOOR_BLOCK_TIMEOUT_S:
			_release_worker_and_cargo(job, d, true)
			if str(job["kind"]) == JOB_HAUL_PART and not cur_rid.is_empty():
				job["src_room_id"] = cur_rid
			job["state"] = ST_PENDING
			job["retry_cooldown_s"] = 3.0
			interrupted_hauls += 1
			ws.causal_log.emit_event(
				ws.clock.sim_elapsed_seconds, ws.clock.format_label(),
				"haul_interrupted", "warn", cur_rid, "",
				"HAUL BLOCKED BY LOCKED DOOR",
				"%s blocked >12s at sealed door; cargo safely dropped in %s." % [d.names[wid], str(ws.rooms.get(cur_rid, {}).get("name", cur_rid))]
			)
			return true
	else:
		job["blocked_s"] = 0.0
	return false


func _release_worker_and_cargo(job: Dictionary, d: DwellerStore, drop_carried: bool) -> void:
	var item_id := str(job.get("item_id", ""))
	if bool(job.get("reserved_in_src", false)) and not item_id.is_empty():
		var res_rid := str(job["src_room_id"]) if str(job["kind"]) == JOB_HAUL_PART else str(job["dst_room_id"])
		_reserve_in_room(res_rid, item_id, -1)
		job["reserved_in_src"] = false

	var wid := int(job.get("worker_id", -1))
	if wid >= 0 and wid < d.count:
		if drop_carried and d.carrying_qty[wid] > 0:
			var drop_rid := d.get_worker_room_id(wid)
			var carry_item := DwellerStore.item_code_to_id(int(d.carrying_item_code[wid]))
			if not carry_item.is_empty() and containers.has(drop_rid):
				var dit: Dictionary = containers[drop_rid]["items"]
				dit[carry_item] = int(dit.get(carry_item, 0)) + int(d.carrying_qty[wid])
				inventory_dirty = true
			d.carrying_item_code[wid] = 0
			d.carrying_qty[wid] = 0
		if d.active_job_id[wid] == int(job["id"]):
			d.active_job_id[wid] = -1
			d._shift_settled = false
	job["worker_id"] = -1


func _pick_idle_worker(d: DwellerStore, prefer_porter: bool, prefer_eng: bool, target_room_id: String) -> int:
	var tgt_idx := int(d.room_id_to_idx.get(target_room_id, 0))
	var best := -1
	var best_score := -9999
	for i in range(d.count):
		if d.active_job_id[i] >= 0 or (d.badge_flags[i] & DwellerStore.BADGE_REVOKED) != 0:
			continue
		var score := 0
		if prefer_porter and d.is_porter[i] == 1:
			score += 100
		if prefer_eng and d.department[i] == DwellerStore.DEPT_ENGINEERING:
			score += 100
		if d.current_room_idx[i] == tgt_idx:
			score += 20
		if score > best_score:
			best_score = score
			best = i
	return best


func _reserve_in_room(room_id: String, item_id: String, delta: int) -> void:
	if not containers.has(room_id):
		return
	var rmap: Dictionary = containers[room_id]["reserved"]
	rmap[item_id] = maxi(0, int(rmap.get(item_id, 0)) + delta)


func _find_active_by_dedup(dkey: String) -> Dictionary:
	for job in jobs:
		if str(job.get("dedup_key", "")) == dkey and str(job["state"]) not in [ST_COMPLETED, ST_CANCELLED]:
			return job
	return {}


func _trim_history() -> void:
	while jobs.size() > MAX_JOB_HISTORY:
		var removed := false
		for i in range(jobs.size()):
			if str(jobs[i]["state"]) in [ST_COMPLETED, ST_CANCELLED]:
				jobs.remove_at(i)
				removed = true
				break
		if not removed:
			break


func to_dict() -> Dictionary:
	return {
		"room_order": room_order.duplicate(),
		"containers": containers.duplicate(true),
		"initial_totals": initial_totals.duplicate(true),
		"produced_items": produced_items.duplicate(true),
		"consumed_in_repairs": consumed_in_repairs.duplicate(true),
		"consumed_in_crafting": consumed_in_crafting.duplicate(true),
		"jobs": jobs.duplicate(true),
		"next_job_id": next_job_id,
		"completed_hauls": completed_hauls,
		"completed_repairs": completed_repairs,
		"completed_inspections": completed_inspections,
		"interrupted_hauls": interrupted_hauls,
	}


func from_dict(data: Dictionary) -> void:
	room_order.clear()
	for r in data.get("room_order", []):
		room_order.append(str(r))
	containers = (data.get("containers", {}) as Dictionary).duplicate(true)
	initial_totals = (data.get("initial_totals", {}) as Dictionary).duplicate(true)
	produced_items = (data.get("produced_items", {}) as Dictionary).duplicate(true)
	consumed_in_repairs = (data.get("consumed_in_repairs", {}) as Dictionary).duplicate(true)
	consumed_in_crafting = (data.get("consumed_in_crafting", {}) as Dictionary).duplicate(true)
	jobs.clear()
	for j in data.get("jobs", []):
		if j is Dictionary:
			jobs.append((j as Dictionary).duplicate(true))
	next_job_id = int(data.get("next_job_id", 1))
	completed_hauls = int(data.get("completed_hauls", 0))
	completed_repairs = int(data.get("completed_repairs", 0))
	completed_inspections = int(data.get("completed_inspections", 0))
	interrupted_hauls = int(data.get("interrupted_hauls", 0))
	last_completed_inspections.clear()
	_recount_active_jobs()
	inventory_dirty = true


func _recount_active_jobs() -> void:
	var n := 0
	for job in jobs:
		var st := str(job["state"])
		if st != ST_COMPLETED and st != ST_CANCELLED:
			n += 1
	active_job_count = n
