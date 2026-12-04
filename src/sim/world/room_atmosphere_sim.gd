class_name RoomAtmosphereSim
extends RefCounted
## O(R + D) room-zone air quality, thermal (temp_c) & O2/CO2 exchange simulation (ADR-032, ADR-045).
## Zero per-tile CFD; locking a room's blast door hermetically seals vents (vent_sealed = door_locked)
## isolating air quality, waste heat, O2, and CO2 inside that bay!

const INITIAL_AIR_PCT := 96.0
const INITIAL_TEMP_C := 21.0
const AMBIENT_BEDROCK_TEMP_C := 19.5
const INITIAL_O2_PCT := 20.9
const INITIAL_CO2_PPM := 420.0

const HEAT_WARN_C := 34.0
const HEAT_CRIT_C := 42.0
const O2_WARN_PCT := 18.0
const CO2_WARN_PPM := 1500.0

const BREATH_DRAIN_PER_OCC_S := 0.095
const BASE_AMBIENT_STALENESS_S := 0.14
const SCRUB_INJECT_SCALE := 0.22
const DOOR_EXCHANGE_RATE := 0.55
const SPINE_EXCHANGE_RATE := 0.42

const TEMP_HEAT_SCALE := 0.042
const TEMP_COOL_SCALE := 0.048
const TEMP_BEDROCK_PULL := 0.022
const TEMP_DOOR_EXCHANGE := 0.34
const TEMP_SPINE_EXCHANGE := 0.24

const O2_DRAIN_PER_OCC_S := 0.0022
const CO2_EMIT_PER_OCC_S := 2.4
const SCRUB_O2_RESTORE := 0.009
const SCRUB_CO2_STRIP := 9.5

var room_air: Dictionary = {} # room_id -> float (0..100)
var room_temp_c: Dictionary = {} # room_id -> float (deg C)
var room_o2_pct: Dictionary = {} # room_id -> float (0..25 %)
var room_co2_ppm: Dictionary = {} # room_id -> float (300..8000 ppm)

var spine_air_pct: float = INITIAL_AIR_PCT
var spine_temp_c: float = INITIAL_TEMP_C
var spine_o2_pct: float = INITIAL_O2_PCT
var spine_co2_ppm: float = INITIAL_CO2_PPM

var avg_air_quality_pct: float = INITIAL_AIR_PCT
var avg_temp_c: float = INITIAL_TEMP_C
var max_temp_c: float = INITIAL_TEMP_C
var hottest_room_id: String = ""
var avg_o2_pct: float = INITIAL_O2_PCT
var max_co2_ppm: float = INITIAL_CO2_PPM

var _door_pairs: Array[Dictionary] = [] # {room_a, room_b}
var _door_idx_a: PackedInt32Array = PackedInt32Array()
var _door_idx_b: PackedInt32Array = PackedInt32Array()
var _air_buf: PackedFloat32Array = PackedFloat32Array()
var _temp_buf: PackedFloat32Array = PackedFloat32Array()
var _o2_buf: PackedFloat32Array = PackedFloat32Array()
var _co2_buf: PackedFloat32Array = PackedFloat32Array()
var _sealed_buf: PackedByteArray = PackedByteArray()
var _scrub_buf: PackedFloat32Array = PackedFloat32Array()
var _heat_buf: PackedFloat32Array = PackedFloat32Array()
var _cool_buf: PackedFloat32Array = PackedFloat32Array()
var _level_buf: PackedInt32Array = PackedInt32Array()
var _rid_to_idx: Dictionary = {}
var _spine_rooms: Array[String] = []


func configure(resolver: BlueprintResolver, rooms: Dictionary) -> void:
	room_air.clear()
	room_temp_c.clear()
	room_o2_pct.clear()
	room_co2_ppm.clear()
	_door_pairs.clear()
	_spine_rooms.clear()
	_rid_to_idx.clear()
	spine_air_pct = INITIAL_AIR_PCT
	spine_temp_c = INITIAL_TEMP_C
	spine_o2_pct = INITIAL_O2_PCT
	spine_co2_ppm = INITIAL_CO2_PPM

	var n := resolver.room_order.size()
	_air_buf.resize(n)
	_air_buf.fill(INITIAL_AIR_PCT)
	_temp_buf.resize(n)
	_o2_buf.resize(n)
	_o2_buf.fill(INITIAL_O2_PCT)
	_co2_buf.resize(n)
	_co2_buf.fill(INITIAL_CO2_PPM)
	_sealed_buf.resize(n)
	_sealed_buf.fill(0)
	_scrub_buf.resize(n)
	_scrub_buf.fill(0.0)
	_heat_buf.resize(n)
	_heat_buf.fill(0.0)
	_cool_buf.resize(n)
	_cool_buf.fill(0.0)
	_level_buf.resize(n)

	for i in range(n):
		var rid := resolver.room_order[i]
		_rid_to_idx[rid] = i
		var lvl := int(rooms.get(rid, {}).get("level", 1))
		_level_buf[i] = lvl
		var init_t := AMBIENT_BEDROCK_TEMP_C + float(lvl) * 0.40
		_temp_buf[i] = init_t
		room_air[rid] = INITIAL_AIR_PCT
		room_temp_c[rid] = init_t
		room_o2_pct[rid] = INITIAL_O2_PCT
		room_co2_ppm[rid] = INITIAL_CO2_PPM
		if rooms.has(rid):
			rooms[rid]["air_quality_pct"] = INITIAL_AIR_PCT
			rooms[rid]["temp_c"] = init_t
			rooms[rid]["o2_pct"] = INITIAL_O2_PCT
			rooms[rid]["co2_ppm"] = INITIAL_CO2_PPM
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
	avg_temp_c = INITIAL_TEMP_C
	max_temp_c = INITIAL_TEMP_C
	hottest_room_id = resolver.room_order[0] if n > 0 else ""
	avg_o2_pct = INITIAL_O2_PCT
	max_co2_ppm = INITIAL_CO2_PPM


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
	if sim_dt > 0.50:
		var sub_steps := int(ceil(sim_dt / 0.50))
		var sub_dt := sim_dt / float(sub_steps)
		for _s in range(sub_steps):
			_step_single(sub_dt, equipment, rooms, room_order, dwellers)
		return
	_step_single(sim_dt, equipment, rooms, room_order, dwellers)


func _step_single(
	sim_dt: float,
	equipment: EquipmentStore,
	rooms: Dictionary,
	room_order: Array[String],
	dwellers: DwellerStore = null
) -> void:
	var n := room_order.size()
	if _air_buf.size() != n:
		_air_buf.resize(n)
		_temp_buf.resize(n)
		_o2_buf.resize(n)
		_co2_buf.resize(n)
		_sealed_buf.resize(n)
		_scrub_buf.resize(n)
		_heat_buf.resize(n)
		_cool_buf.resize(n)
		_level_buf.resize(n)

	# 1. Accumulate scrubber air, waste heat & active cooling into packed room buffers (O(E_eq))
	_scrub_buf.fill(0.0)
	_heat_buf.fill(0.0)
	_cool_buf.fill(0.0)
	for iid in equipment.order:
		var inst: Dictionary = equipment.instances[iid]
		var r_i := int(_rid_to_idx.get(str(inst["room_id"]), -1))
		if r_i < 0 or r_i >= n:
			continue
		var air_out := equipment.get_effective_air_output(iid)
		if air_out > 0.0:
			_scrub_buf[r_i] += air_out
		var heat_kw := equipment.get_effective_heat_output_kw(iid)
		if heat_kw > 0.0:
			_heat_buf[r_i] += heat_kw
		var cool_kw := equipment.get_effective_cooling_kw(iid)
		if cool_kw > 0.0:
			_cool_buf[r_i] += cool_kw

	# 2. Local Air, Thermal (temp_c), O2 & CO2 dynamics per room (O(R))
	var has_dw := dwellers != null and dwellers.count > 0 and dwellers.room_occupant_counts.size() == n
	var occ_counts: PackedInt32Array = dwellers.room_occupant_counts if has_dw else PackedInt32Array()
	var plenum_inject := 0.0
	var plenum_cool := 0.0
	var plenum_o2 := 0.0
	var plenum_co2_scrub := 0.0
	var scrub_k := SCRUB_INJECT_SCALE * sim_dt
	var open_count := 0
	var sum_open_air := 0.0
	var sum_open_temp := 0.0
	var sum_open_o2 := 0.0
	var sum_open_co2 := 0.0

	for i in range(n):
		var rid := room_order[i]
		var r: Dictionary = rooms[rid]
		var sealed := bool(r.get("door_locked", false))
		_sealed_buf[i] = 1 if sealed else 0
		var occ := occ_counts[i] if has_dw else 6
		var occ_f := float(occ)

		# Air quality (exact V3-1..V3-6 behavior preserved for <=10 occ/room; smooth ventilation scaling for 140-1200 pop!)
		var air := _air_buf[i]
		var eff_occ_drain := (occ_f * BREATH_DRAIN_PER_OCC_S) if occ_f <= 10.0 else (10.0 * BREATH_DRAIN_PER_OCC_S + (occ_f - 10.0) * 0.025)
		var drain := (eff_occ_drain + BASE_AMBIENT_STALENESS_S) * sim_dt
		var total_prod := _scrub_buf[i] * scrub_k
		var local_prod := total_prod if sealed else total_prod * 0.55
		if not sealed and total_prod > 0.0:
			plenum_inject += total_prod * 0.45
		var raw_air := air + local_prod - drain
		if raw_air > 100.0 and not sealed:
			plenum_inject += (raw_air - 100.0)
		var clamped_air := clampf(raw_air, 0.0, 100.0)
		_air_buf[i] = clamped_air

		# Room-zone Temperature (deg C) — zero per-tile CFD!
		var temp := _temp_buf[i]
		var bedrock_t := AMBIENT_BEDROCK_TEMP_C + float(_level_buf[i]) * 0.40
		var body_heat := occ_f * 0.008
		var equip_heat := _heat_buf[i] * TEMP_HEAT_SCALE
		var total_cool := _cool_buf[i] * TEMP_COOL_SCALE * sim_dt
		var local_cool := total_cool if sealed else total_cool * 0.65
		if not sealed and total_cool > 0.0:
			plenum_cool += total_cool * 0.35
		var bedrock_pull := (bedrock_t - temp) * TEMP_BEDROCK_PULL * sim_dt
		var next_temp := clampf(temp + (equip_heat + body_heat) * sim_dt - local_cool + bedrock_pull, 8.0, 72.0)
		_temp_buf[i] = next_temp

		# Room-zone O2 (%) & CO2 (ppm)
		var o2 := _o2_buf[i]
		var co2 := _co2_buf[i]
		var o2_prod := _scrub_buf[i] * SCRUB_O2_RESTORE * sim_dt
		var co2_strip := _scrub_buf[i] * SCRUB_CO2_STRIP * sim_dt
		var local_o2 := o2_prod if sealed else o2_prod * 0.55
		var local_co2_s := co2_strip if sealed else co2_strip * 0.55
		if not sealed and _scrub_buf[i] > 0.0:
			plenum_o2 += o2_prod * 0.45
			plenum_co2_scrub += co2_strip * 0.45
		var next_o2 := clampf(o2 + local_o2 - occ_f * O2_DRAIN_PER_OCC_S * sim_dt, 10.0, 21.5)
		var next_co2 := clampf(co2 + occ_f * CO2_EMIT_PER_OCC_S * sim_dt - local_co2_s, 380.0, 6500.0)
		_o2_buf[i] = next_o2
		_co2_buf[i] = next_co2

		if not sealed:
			open_count += 1
			sum_open_air += clamped_air
			sum_open_temp += next_temp
			sum_open_o2 += next_o2
			sum_open_co2 += next_co2

	# 3. Unlocked inter-room doorway exchange for Air, Heat, O2 & CO2 (O(D))
	var door_k := clampf(DOOR_EXCHANGE_RATE * sim_dt, 0.0, 0.45)
	var t_door_k := clampf(TEMP_DOOR_EXCHANGE * sim_dt, 0.0, 0.35)
	for p in range(_door_idx_a.size()):
		var ia := _door_idx_a[p]
		var ib := _door_idx_b[p]
		if _sealed_buf[ia] != 0 or _sealed_buf[ib] != 0:
			continue
		var xfer_a := (_air_buf[ia] - _air_buf[ib]) * door_k
		_air_buf[ia] = clampf(_air_buf[ia] - xfer_a, 0.0, 100.0)
		_air_buf[ib] = clampf(_air_buf[ib] + xfer_a, 0.0, 100.0)

		var xfer_t := (_temp_buf[ia] - _temp_buf[ib]) * t_door_k
		_temp_buf[ia] = clampf(_temp_buf[ia] - xfer_t, 8.0, 72.0)
		_temp_buf[ib] = clampf(_temp_buf[ib] + xfer_t, 8.0, 72.0)

		var xfer_o := (_o2_buf[ia] - _o2_buf[ib]) * door_k
		_o2_buf[ia] = clampf(_o2_buf[ia] - xfer_o, 10.0, 21.5)
		_o2_buf[ib] = clampf(_o2_buf[ib] + xfer_o, 10.0, 21.5)

		var xfer_c := (_co2_buf[ia] - _co2_buf[ib]) * door_k
		_co2_buf[ia] = clampf(_co2_buf[ia] - xfer_c, 380.0, 6500.0)
		_co2_buf[ib] = clampf(_co2_buf[ib] + xfer_c, 380.0, 6500.0)

	# 4. Unlocked Spine & Ventilation Plenum exchange (locked doors stay 100% hermetically sealed!)
	if open_count > 0:
		var inv_open := 1.0 / float(open_count)
		var mean_open_air := sum_open_air * inv_open
		var mean_open_temp := sum_open_temp * inv_open
		var mean_open_o2 := sum_open_o2 * inv_open
		var mean_open_co2 := sum_open_co2 * inv_open

		var per_room_duct := plenum_inject * inv_open
		var per_room_cool := plenum_cool * inv_open
		var per_room_o2 := plenum_o2 * inv_open
		var per_room_co2_s := plenum_co2_scrub * inv_open

		spine_air_pct = clampf(lerpf(spine_air_pct, mean_open_air, clampf(SPINE_EXCHANGE_RATE * sim_dt * 1.4, 0.0, 0.5)) + per_room_duct, 0.0, 100.0)
		spine_temp_c = clampf(lerpf(spine_temp_c, mean_open_temp, clampf(TEMP_SPINE_EXCHANGE * sim_dt * 1.3, 0.0, 0.4)) - per_room_cool * 0.5, 10.0, 65.0)
		spine_o2_pct = clampf(lerpf(spine_o2_pct, mean_open_o2, clampf(SPINE_EXCHANGE_RATE * sim_dt * 1.2, 0.0, 0.45)) + per_room_o2, 10.0, 21.5)
		spine_co2_ppm = clampf(lerpf(spine_co2_ppm, mean_open_co2, clampf(SPINE_EXCHANGE_RATE * sim_dt * 1.2, 0.0, 0.45)) - per_room_co2_s, 380.0, 6500.0)

		var rate := clampf(SPINE_EXCHANGE_RATE * sim_dt, 0.0, 0.40)
		var t_rate := clampf(TEMP_SPINE_EXCHANGE * sim_dt, 0.0, 0.30)
		var duct_add := per_room_duct * 0.90
		var cool_sub := per_room_cool * 0.85
		var o2_add := per_room_o2 * 0.90
		var co2_sub := per_room_co2_s * 0.90
		for i in range(n):
			if _sealed_buf[i] != 0:
				continue
			_air_buf[i] = clampf(_air_buf[i] + (spine_air_pct - _air_buf[i]) * rate + duct_add, 0.0, 100.0)
			_temp_buf[i] = clampf(_temp_buf[i] + (spine_temp_c - _temp_buf[i]) * t_rate - cool_sub, 8.0, 72.0)
			_o2_buf[i] = clampf(_o2_buf[i] + (spine_o2_pct - _o2_buf[i]) * rate + o2_add, 10.0, 21.5)
			_co2_buf[i] = clampf(_co2_buf[i] + (spine_co2_ppm - _co2_buf[i]) * rate - co2_sub, 380.0, 6500.0)

	# 5. Sync back into authoritative room dictionaries & summary rollups
	var sum_air := 0.0
	var sum_temp := 0.0
	var sum_o2 := 0.0
	max_temp_c = -100.0
	max_co2_ppm = 0.0
	hottest_room_id = room_order[0]
	for i in range(n):
		var rid := room_order[i]
		var a := _air_buf[i]
		var t := _temp_buf[i]
		var o := _o2_buf[i]
		var c := _co2_buf[i]
		sum_air += a
		sum_temp += t
		sum_o2 += o
		if t > max_temp_c:
			max_temp_c = t
			hottest_room_id = rid
		if c > max_co2_ppm:
			max_co2_ppm = c
		room_air[rid] = a
		room_temp_c[rid] = t
		room_o2_pct[rid] = o
		room_co2_ppm[rid] = c
		var r2: Dictionary = rooms[rid]
		r2["air_quality_pct"] = a
		r2["temp_c"] = t
		r2["o2_pct"] = o
		r2["co2_ppm"] = c
		r2["vent_sealed"] = (_sealed_buf[i] != 0)
	var fn := float(n)
	avg_air_quality_pct = sum_air / fn
	avg_temp_c = sum_temp / fn
	avg_o2_pct = sum_o2 / fn


func get_room_air(room_id: String) -> float:
	return float(room_air.get(room_id, INITIAL_AIR_PCT))


func get_room_temp(room_id: String) -> float:
	return float(room_temp_c.get(room_id, INITIAL_TEMP_C))


func get_room_o2(room_id: String) -> float:
	return float(room_o2_pct.get(room_id, INITIAL_O2_PCT))


func get_room_co2(room_id: String) -> float:
	return float(room_co2_ppm.get(room_id, INITIAL_CO2_PPM))


func to_dict() -> Dictionary:
	return {
		"room_air": room_air.duplicate(true),
		"room_temp_c": room_temp_c.duplicate(true),
		"room_o2_pct": room_o2_pct.duplicate(true),
		"room_co2_ppm": room_co2_ppm.duplicate(true),
		"spine_air_pct": spine_air_pct,
		"spine_temp_c": spine_temp_c,
		"spine_o2_pct": spine_o2_pct,
		"spine_co2_ppm": spine_co2_ppm,
		"avg_air_quality_pct": avg_air_quality_pct,
		"avg_temp_c": avg_temp_c,
		"max_temp_c": max_temp_c,
		"hottest_room_id": hottest_room_id,
		"avg_o2_pct": avg_o2_pct,
		"max_co2_ppm": max_co2_ppm,
	}


func from_dict(data: Dictionary) -> void:
	var ra: Variant = data.get("room_air", {})
	if ra is Dictionary:
		room_air = (ra as Dictionary).duplicate(true)
	var rt: Variant = data.get("room_temp_c", {})
	if rt is Dictionary and not (rt as Dictionary).is_empty():
		room_temp_c = (rt as Dictionary).duplicate(true)
	var ro: Variant = data.get("room_o2_pct", {})
	if ro is Dictionary and not (ro as Dictionary).is_empty():
		room_o2_pct = (ro as Dictionary).duplicate(true)
	var rc: Variant = data.get("room_co2_ppm", {})
	if rc is Dictionary and not (rc as Dictionary).is_empty():
		room_co2_ppm = (rc as Dictionary).duplicate(true)

	for rid in _rid_to_idx.keys():
		var idx := int(_rid_to_idx[rid])
		if idx >= 0 and idx < _air_buf.size():
			_air_buf[idx] = float(room_air.get(rid, INITIAL_AIR_PCT))
			_temp_buf[idx] = float(room_temp_c.get(rid, INITIAL_TEMP_C))
			_o2_buf[idx] = float(room_o2_pct.get(rid, INITIAL_O2_PCT))
			_co2_buf[idx] = float(room_co2_ppm.get(rid, INITIAL_CO2_PPM))
	spine_air_pct = float(data.get("spine_air_pct", INITIAL_AIR_PCT))
	spine_temp_c = float(data.get("spine_temp_c", INITIAL_TEMP_C))
	spine_o2_pct = float(data.get("spine_o2_pct", INITIAL_O2_PCT))
	spine_co2_ppm = float(data.get("spine_co2_ppm", INITIAL_CO2_PPM))
	avg_air_quality_pct = float(data.get("avg_air_quality_pct", INITIAL_AIR_PCT))
	avg_temp_c = float(data.get("avg_temp_c", INITIAL_TEMP_C))
	max_temp_c = float(data.get("max_temp_c", INITIAL_TEMP_C))
	hottest_room_id = str(data.get("hottest_room_id", hottest_room_id))
	avg_o2_pct = float(data.get("avg_o2_pct", INITIAL_O2_PCT))
	max_co2_ppm = float(data.get("max_co2_ppm", INITIAL_CO2_PPM))
