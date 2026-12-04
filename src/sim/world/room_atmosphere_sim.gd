class_name RoomAtmosphereSim
extends RefCounted
## O(R + D) room-zone air quality & open-doorway ventilation exchange simulation (ADR-032).
## Zero per-tile CFD; locking a room's blast door seals its vents (vent_sealed = door_locked).

const INITIAL_AIR_PCT := 96.0
const BREATH_DRAIN_PER_OCC_S := 0.095
const BASE_AMBIENT_STALENESS_S := 0.14
const SCRUB_INJECT_SCALE := 0.22
const DOOR_EXCHANGE_RATE := 0.55
const SPINE_EXCHANGE_RATE := 0.42

var room_air: Dictionary = {} # room_id -> float (0..100)
var spine_air_pct: float = INITIAL_AIR_PCT
var avg_air_quality_pct: float = INITIAL_AIR_PCT

var _door_pairs: Array[Dictionary] = [] # {room_a, room_b}
var _door_idx_a: PackedInt32Array = PackedInt32Array()
var _door_idx_b: PackedInt32Array = PackedInt32Array()
var _air_buf: PackedFloat32Array = PackedFloat32Array()
var _sealed_buf: PackedByteArray = PackedByteArray()
var _scrub_buf: PackedFloat32Array = PackedFloat32Array()
var _rid_to_idx: Dictionary = {}
var _spine_rooms: Array[String] = []


func configure(resolver: BlueprintResolver, rooms: Dictionary) -> void:
	room_air.clear()
	_door_pairs.clear()
	_spine_rooms.clear()
	_rid_to_idx.clear()
	spine_air_pct = INITIAL_AIR_PCT

	var n := resolver.room_order.size()
	_air_buf.resize(n)
	_air_buf.fill(INITIAL_AIR_PCT)
	_sealed_buf.resize(n)
	_sealed_buf.fill(0)
	_scrub_buf.resize(n)
	_scrub_buf.fill(0.0)

	for i in range(n):
		var rid := resolver.room_order[i]
		_rid_to_idx[rid] = i
		room_air[rid] = INITIAL_AIR_PCT
		if rooms.has(rid):
			rooms[rid]["air_quality_pct"] = INITIAL_AIR_PCT
			var locked := bool(rooms[rid].get("door_locked", false))
			rooms[rid]["vent_sealed"] = locked
			_sealed_buf[i] = 1 if locked else 0

	var seen_pair: Dictionary = {}
	var da: Array[int] = []
	var db: Array[int] = []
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
				if _rid_to_idx.has(ra) and _rid_to_idx.has(rb):
					da.append(int(_rid_to_idx[ra]))
					db.append(int(_rid_to_idx[rb]))
	_door_idx_a = PackedInt32Array(da)
	_door_idx_b = PackedInt32Array(db)

	avg_air_quality_pct = INITIAL_AIR_PCT


func step(
	sim_dt: float,
	equipment: EquipmentStore,
	rooms: Dictionary,
	room_order: Array[String],
	dwellers: DwellerStore = null
) -> void:
	var n := room_order.size()
	if sim_dt <= 0.0 or n == 0:
		return
	if _air_buf.size() != n:
		_air_buf.resize(n)
		_sealed_buf.resize(n)
		_scrub_buf.resize(n)

	# 1. Scrubber air production directly into packed room buffer
	_scrub_buf.fill(0.0)
	for iid in equipment.order:
		var air_out := equipment.get_effective_air_output(iid)
		if air_out > 0.0:
			var r_i := int(_rid_to_idx.get(str(equipment.instances[iid]["room_id"]), -1))
			if r_i >= 0 and r_i < n:
				_scrub_buf[r_i] += air_out

	# 2. Local production vs. occupant breathing drain per room (surplus vents into Spine plenum if unsealed)
	var has_dw := dwellers != null and dwellers.count > 0 and dwellers.room_occupant_counts.size() == n
	var occ_counts: PackedInt32Array = dwellers.room_occupant_counts if has_dw else PackedInt32Array()
	var plenum_inject := 0.0
	var scrub_k := SCRUB_INJECT_SCALE * sim_dt
	var open_count := 0
	var sum_open := 0.0
	for i in range(n):
		var rid := room_order[i]
		var r: Dictionary = rooms[rid]
		var sealed := bool(r.get("door_locked", false))
		_sealed_buf[i] = 1 if sealed else 0
		var air := _air_buf[i]
		var occ := occ_counts[i] if has_dw else 6
		var drain := (float(occ) * BREATH_DRAIN_PER_OCC_S + BASE_AMBIENT_STALENESS_S) * sim_dt
		var total_prod := _scrub_buf[i] * scrub_k
		var local_prod := total_prod if sealed else total_prod * 0.55
		if not sealed and total_prod > 0.0:
			plenum_inject += total_prod * 0.45
		var raw_air := air + local_prod - drain
		if raw_air > 100.0 and not sealed:
			plenum_inject += (raw_air - 100.0)
		var clamped := clampf(raw_air, 0.0, 100.0)
		_air_buf[i] = clamped
		if not sealed:
			open_count += 1
			sum_open += clamped

	# 3. Unlocked inter-room doorway air equalization (packed integer indices!)
	var door_k := clampf(DOOR_EXCHANGE_RATE * sim_dt, 0.0, 0.45)
	for p in range(_door_idx_a.size()):
		var ia := _door_idx_a[p]
		var ib := _door_idx_b[p]
		if _sealed_buf[ia] != 0 or _sealed_buf[ib] != 0:
			continue
		var air_a := _air_buf[ia]
		var air_b := _air_buf[ib]
		var xfer := (air_a - air_b) * door_k
		_air_buf[ia] = clampf(air_a - xfer, 0.0, 100.0)
		_air_buf[ib] = clampf(air_b + xfer, 0.0, 100.0)

	# 4. Unlocked Spine & Ventilation Plenum exchange (locked doors stay 100% hermetically sealed!)
	if open_count > 0:
		var mean_open := sum_open / float(open_count)
		var per_room_duct := plenum_inject / float(open_count)
		spine_air_pct = clampf(lerpf(spine_air_pct, mean_open, clampf(SPINE_EXCHANGE_RATE * sim_dt * 1.4, 0.0, 0.5)) + per_room_duct, 0.0, 100.0)
		var rate := clampf(SPINE_EXCHANGE_RATE * sim_dt, 0.0, 0.40)
		var duct_add := per_room_duct * 0.90
		for i in range(n):
			if _sealed_buf[i] != 0:
				continue
			var a := _air_buf[i]
			_air_buf[i] = clampf(a + (spine_air_pct - a) * rate + duct_add, 0.0, 100.0)

	# 5. Sync back into authoritative room dictionaries & summary average
	var sum_all := 0.0
	for i in range(n):
		var rid := room_order[i]
		var a := _air_buf[i]
		sum_all += a
		room_air[rid] = a
		var r2: Dictionary = rooms[rid]
		r2["air_quality_pct"] = a
		r2["vent_sealed"] = (_sealed_buf[i] != 0)
	avg_air_quality_pct = sum_all / float(n)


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
		for rid in _rid_to_idx.keys():
			var idx := int(_rid_to_idx[rid])
			if idx >= 0 and idx < _air_buf.size():
				_air_buf[idx] = float(room_air.get(rid, INITIAL_AIR_PCT))
	spine_air_pct = float(data.get("spine_air_pct", INITIAL_AIR_PCT))
	avg_air_quality_pct = float(data.get("avg_air_quality_pct", INITIAL_AIR_PCT))
