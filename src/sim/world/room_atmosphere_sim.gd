class_name RoomAtmosphereSim
extends RefCounted
## O(R + D) room-zone air quality & open-doorway ventilation exchange simulation (ADR-032).
## Zero per-tile CFD; locking a room's blast door seals its vents (vent_sealed = door_locked).

const INITIAL_AIR_PCT := 96.0
const BREATH_DRAIN_PER_OCC_S := 0.095
const BASE_AMBIENT_STALENESS_S := 0.14
const SCRUB_INJECT_SCALE := 0.22
const DOOR_EXCHANGE_RATE := 0.20
const SPINE_EXCHANGE_RATE := 0.24

var room_air: Dictionary = {} # room_id -> float (0..100)
var spine_air_pct: float = INITIAL_AIR_PCT
var avg_air_quality_pct: float = INITIAL_AIR_PCT

var _door_pairs: Array[Dictionary] = [] # {room_a, room_b}
var _spine_rooms: Array[String] = []


func configure(resolver: BlueprintResolver, rooms: Dictionary) -> void:
	room_air.clear()
	_door_pairs.clear()
	_spine_rooms.clear()
	spine_air_pct = INITIAL_AIR_PCT

	for rid in resolver.room_order:
		room_air[rid] = INITIAL_AIR_PCT
		if rooms.has(rid):
			rooms[rid]["air_quality_pct"] = INITIAL_AIR_PCT
			rooms[rid]["vent_sealed"] = bool(rooms[rid].get("door_locked", false))

	var seen_pair: Dictionary = {}
	for d in resolver.door_records:
		var ra := str(d.get("room_a", ""))
		var rb := str(d.get("room_b", ""))
		if ra.is_empty():
			continue
		if rb.is_empty():
			if ra not in _spine_rooms:
				_spine_rooms.append(ra)
		else:
			var k := "%s|%s" % [ra, rb] if ra < rb else "%s|%s" % [rb, ra]
			if not seen_pair.has(k):
				seen_pair[k] = true
				_door_pairs.append({"room_a": ra, "room_b": rb})

	avg_air_quality_pct = INITIAL_AIR_PCT


func step(
	sim_dt: float,
	equipment: EquipmentStore,
	rooms: Dictionary,
	room_order: Array[String],
	dwellers: DwellerStore = null
) -> void:
	if sim_dt <= 0.0 or room_order.is_empty():
		return

	# 1. Scrubber air production directly into host rooms
	var scrub_by_room: Dictionary = {}
	for iid in equipment.order:
		var air_out := equipment.get_effective_air_output(iid)
		if air_out > 0.0:
			var rid := str(equipment.instances[iid]["room_id"])
			scrub_by_room[rid] = float(scrub_by_room.get(rid, 0.0)) + air_out

	# 2. Local production vs. occupant breathing drain per room (surplus vents into Spine plenum if unsealed)
	var has_dw := dwellers != null and dwellers.count > 0 and dwellers.room_occupant_counts.size() == room_order.size()
	var plenum_inject := 0.0
	for i in range(room_order.size()):
		var rid := room_order[i]
		var air := float(room_air.get(rid, INITIAL_AIR_PCT))
		var occ := dwellers.room_occupant_counts[i] if has_dw else 6
		var drain := (float(occ) * BREATH_DRAIN_PER_OCC_S + BASE_AMBIENT_STALENESS_S) * sim_dt
		var total_prod := float(scrub_by_room.get(rid, 0.0)) * SCRUB_INJECT_SCALE * sim_dt
		var sealed := rooms.has(rid) and bool(rooms[rid].get("door_locked", false))
		var local_prod := total_prod if sealed else total_prod * 0.55
		if not sealed and total_prod > 0.0:
			plenum_inject += total_prod * 0.45
		var raw_air := air + local_prod - drain
		if raw_air > 100.0 and not sealed:
			plenum_inject += (raw_air - 100.0)
		room_air[rid] = clampf(raw_air, 0.0, 100.0)

	# 3. Unlocked inter-room doorway air equalization (locked door -> vent_sealed = true!)
	for pair in _door_pairs:
		var ra: String = pair["room_a"]
		var rb: String = pair["room_b"]
		if not rooms.has(ra) or not rooms.has(rb):
			continue
		if bool(rooms[ra].get("door_locked", false)) or bool(rooms[rb].get("door_locked", false)):
			continue
		var air_a := float(room_air.get(ra, INITIAL_AIR_PCT))
		var air_b := float(room_air.get(rb, INITIAL_AIR_PCT))
		var xfer := (air_a - air_b) * clampf(DOOR_EXCHANGE_RATE * sim_dt, 0.0, 0.45)
		room_air[ra] = clampf(air_a - xfer, 0.0, 100.0)
		room_air[rb] = clampf(air_b + xfer, 0.0, 100.0)

	# 4. Unlocked Spine landing ventilation exchange (connects Scrubber Bay -> Spine -> Hab Deck!)
	var open_spine_rooms: Array[String] = []
	var sum_open := 0.0
	for rid in _spine_rooms:
		if not rooms.has(rid):
			continue
		if bool(rooms[rid].get("door_locked", false)):
			continue
		open_spine_rooms.append(rid)
		sum_open += float(room_air.get(rid, INITIAL_AIR_PCT))

	if not open_spine_rooms.is_empty():
		var mean_open := sum_open / float(open_spine_rooms.size())
		var per_room_duct := plenum_inject / float(open_spine_rooms.size())
		spine_air_pct = clampf(lerpf(spine_air_pct, mean_open, clampf(SPINE_EXCHANGE_RATE * sim_dt * 1.4, 0.0, 0.5)) + per_room_duct, 0.0, 100.0)
		var rate := clampf(SPINE_EXCHANGE_RATE * sim_dt, 0.0, 0.40)
		for rid in open_spine_rooms:
			var a := float(room_air.get(rid, INITIAL_AIR_PCT))
			room_air[rid] = clampf(a + (spine_air_pct - a) * rate + per_room_duct * 0.65, 0.0, 100.0)

	# 5. Sync back into authoritative room dictionaries & summary average
	var sum_all := 0.0
	for rid in room_order:
		var a := float(room_air.get(rid, INITIAL_AIR_PCT))
		sum_all += a
		if rooms.has(rid):
			rooms[rid]["air_quality_pct"] = a
			rooms[rid]["vent_sealed"] = bool(rooms[rid].get("door_locked", false))
	avg_air_quality_pct = sum_all / float(maxi(room_order.size(), 1))


func get_room_air(room_id: String) -> float:
	return float(room_air.get(room_id, INITIAL_AIR_PCT))


func to_dict() -> Dictionary:
	return {
		"room_air": room_air.duplicate(true),
		"spine_air_pct": spine_air_pct,
		"avg_air_quality_pct": avg_air_quality_pct,
	}


func from_dict(data: Dictionary) -> void:
	var ra: Variant = data.get("room_air", {})
	if ra is Dictionary:
		room_air = (ra as Dictionary).duplicate(true)
	spine_air_pct = float(data.get("spine_air_pct", INITIAL_AIR_PCT))
	avg_air_quality_pct = float(data.get("avg_air_quality_pct", INITIAL_AIR_PCT))
