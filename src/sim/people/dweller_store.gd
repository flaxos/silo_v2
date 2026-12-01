class_name DwellerStore
extends RefCounted
## Flat Structure-of-Arrays persistent population store (ADR-002).
## Simulates 500-1,200 persistent dwellers & Porter Brigades in < 1 ms per tick.
## Zero SceneTree dependencies; zero genetics/romance bloat.

const STRATUM_CROWN := 0
const STRATUM_MIDS := 1
const STRATUM_DEEP := 2

const DEPT_COUNCIL := 0
const DEPT_SECURITY := 1
const DEPT_MEDICAL := 2
const DEPT_IT := 3
const DEPT_ENGINEERING := 4
const DEPT_DEEP_LABOR := 5

const BADGE_REVOKED := 1
const BADGE_WATCH := 2

const ROLE_NONE := 0
const ROLE_INFORMANT := 1
const ROLE_IT_SHADOW := 2
const ROLE_RIVAL_SHADOW := 4
const ROLE_AGITATOR := 8

const FIRST_NAMES: Array[String] = [
	"Mara", "Kael", "Sera", "Jorin", "Tessa", "Dax", "Lina", "Orin", "Nora", "Vek",
	"Hana", "Bram", "Yara", "Caleb", "Mina", "Soren", "Rhea", "Tovin", "Elara", "Milo",
	"Freya", "Gideon", "Anya", "Ronan", "Iris", "Lucian", "Kira", "Dorian", "Nadia", "Corin",
	"Sable", "Arden", "Vesper", "Talia", "Oren", "Juno", "Kellan", "Petra", "Cassian", "Edda"
]
const LAST_NAMES: Array[String] = [
	"Vance", "Korr", "Hale", "Voss", "Mercer", "Thorne", "Solis", "Draper", "Kestrel", "Barrow",
	"Vane", "Rowe", "Kovacs", "Brenner", "Sato", "Harrow", "Stroud", "Galloway", "Okafor", "Lind",
	"Cinder", "Pryce", "Marrow", "Tanner", "Valk", "Quill", "Hollis", "Cross", "Bates", "Sloan",
	"Farrow", "Larkin", "Ward", "Keller", "Madden", "Sterling", "Reyes", "Kahn", "Orlov", "Frost"
]

const DEPT_NAMES: Array[String] = [
	"council", "security", "medical", "it", "engineering", "deep_labor"
]
const STRATUM_NAMES: Array[String] = ["CROWN", "MIDS", "DEEP"]

var count: int = 0
var room_ids: PackedStringArray = PackedStringArray()
var room_levels: PackedInt32Array = PackedInt32Array()
var room_id_to_idx: Dictionary = {}

# Flat SoA fields (16 lightweight fields per dweller)
var names: PackedStringArray = PackedStringArray()
var ages: PackedInt32Array = PackedInt32Array()
var stratum: PackedInt32Array = PackedInt32Array()
var department: PackedInt32Array = PackedInt32Array()
var is_porter: PackedByteArray = PackedByteArray()
var shift_group: PackedByteArray = PackedByteArray()

var home_room_idx: PackedInt32Array = PackedInt32Array()
var canteen_room_idx: PackedInt32Array = PackedInt32Array()
var work_room_idx: PackedInt32Array = PackedInt32Array()
var current_room_idx: PackedInt32Array = PackedInt32Array()
var target_room_idx: PackedInt32Array = PackedInt32Array()
var travel_progress: PackedFloat32Array = PackedFloat32Array()
var room_slot_x: PackedFloat32Array = PackedFloat32Array()

var health: PackedFloat32Array = PackedFloat32Array()
var morale: PackedFloat32Array = PackedFloat32Array()
var grievance: PackedFloat32Array = PackedFloat32Array()
var trust_in_it: PackedFloat32Array = PackedFloat32Array()
var rumor_id: PackedInt32Array = PackedInt32Array()
var badge_flags: PackedInt32Array = PackedInt32Array()
var last_badge_room_idx: PackedInt32Array = PackedInt32Array()
var last_badge_cycle: PackedInt32Array = PackedInt32Array()

# Sprint 2 compact aptitude & covert-role columns (1 byte each -> zero tick bloat)
var tech_skill: PackedByteArray = PackedByteArray()
var discretion: PackedByteArray = PackedByteArray()
var ambition: PackedByteArray = PackedByteArray()
var role_flags: PackedByteArray = PackedByteArray()

# Per-room aggregated counts updated each tick (no per-frame dictionary churn)
var room_occupant_counts: PackedInt32Array = PackedInt32Array()
var room_staff_counts: PackedInt32Array = PackedInt32Array()
var room_grievance_sum: PackedFloat32Array = PackedFloat32Array()

# Porter route pools & speed parameters
var _porter_stops_parts: PackedInt32Array = PackedInt32Array()
var _porter_stops_rations: PackedInt32Array = PackedInt32Array()
var _porter_stops_all: PackedInt32Array = PackedInt32Array()
var _base_commute_speed: float = 0.16
var _porter_commute_speed: float = 0.24
var _porter_deliveries_parts: int = 0
var _porter_deliveries_rations: int = 0

# Cached global averages updated each tick
var avg_health: float = 90.0
var avg_morale: float = 74.0
var avg_grievance: float = 16.0
var avg_trust_in_it: float = 72.0
var stratum_grievance: PackedFloat32Array = PackedFloat32Array([10.0, 15.0, 22.0])
var porter_count: int = 0


func generate(
	rng: SeededRandom,
	p_room_order: Array[String],
	rooms_dict: Dictionary,
	balance_cfg: Dictionary,
	population_override: int = 0
) -> void:
	var pop_cfg: Dictionary = balance_cfg.get("population", {})
	count = population_override if population_override > 0 else int(pop_cfg.get("default_count", 800))
	var crown_ratio := float(pop_cfg.get("crown_ratio", 0.18))
	var mids_ratio := float(pop_cfg.get("mids_ratio", 0.46))
	var porter_ratio := float(pop_cfg.get("porter_ratio", 0.11))
	_base_commute_speed = float(pop_cfg.get("base_commute_speed_cycles", 0.16))
	_porter_commute_speed = float(pop_cfg.get("porter_commute_speed_cycles", 0.24))

	room_ids = PackedStringArray(p_room_order)
	room_levels.resize(room_ids.size())
	room_id_to_idx.clear()
	for i in range(room_ids.size()):
		room_ids[i] = p_room_order[i]
		room_id_to_idx[room_ids[i]] = i
		room_levels[i] = int(rooms_dict.get(room_ids[i], {}).get("level", 1))

	var num_rooms := room_ids.size()
	room_occupant_counts.resize(num_rooms)
	room_staff_counts.resize(num_rooms)
	room_grievance_sum.resize(num_rooms)

	_allocate_arrays(count)
	_build_porter_pools()

	var crown_homes := _idxs(["l01_upper_hab_a", "l02_upper_hab_b"])
	var mids_homes := _idxs(["l03_mid_hab_a", "l04_mid_hab_b", "l05_mid_hab_c"])
	var deep_homes := _idxs(["l07_deep_dorms_a", "l08_deep_dorms_b"])

	var crown_canteen := _idx_or("l01_crown_cafeteria", 0)
	var mids_canteen := _idx_or("l03_mid_canteen", crown_canteen)
	var deep_canteen := _idx_or("l07_deep_mess_hall", mids_canteen)

	var crown_works := _idxs(["l01_council_gallery", "l01_topside_airlock", "l02_medical_hospital", "l02_security_hq", "l02_holding_jail", "l03_it_core"])
	var mids_works := _idxs(["l03_it_core", "l04_school_apprentices", "l04_porter_hub", "l04_supply_warehouse", "l05_agro_farm_atrium", "l05_water_filtration"])
	var deep_works := _idxs(["l06_water_reservoir_tanks", "l08_air_scrubbers", "l08_engineering_shop", "l08_foundry_reclamation", "l09_turbine_control", "l09_main_generator_cavern", "l09_hv_substation", "l10_deep_sump_cooling"])
	var porter_hub := _idx_or("l04_porter_hub", 0)

	porter_count = 0
	var crown_cutoff := int(round(float(count) * crown_ratio))
	var mids_cutoff := crown_cutoff + int(round(float(count) * mids_ratio))

	for i in range(count):
		var fn: String = FIRST_NAMES[rng.range_int(0, FIRST_NAMES.size() - 1)]
		var ln: String = LAST_NAMES[rng.range_int(0, LAST_NAMES.size() - 1)]
		names[i] = "%s %s" % [fn, ln]
		ages[i] = rng.range_int(18, 66)
		shift_group[i] = i % 3
		room_slot_x[i] = rng.range_float(-0.37, 0.37)

		var st := STRATUM_DEEP
		if i < crown_cutoff:
			st = STRATUM_CROWN
		elif i < mids_cutoff:
			st = STRATUM_MIDS
		stratum[i] = st

		var porter_flag := 0
		if st != STRATUM_CROWN and rng.chance(porter_ratio * 1.25):
			porter_flag = 1
			porter_count += 1
		is_porter[i] = porter_flag

		var h_idx := 0
		var c_idx := crown_canteen
		var w_idx := 0
		match st:
			STRATUM_CROWN:
				h_idx = crown_homes[rng.range_int(0, crown_homes.size() - 1)]
				c_idx = crown_canteen
				w_idx = crown_works[rng.range_int(0, crown_works.size() - 1)]
			STRATUM_MIDS:
				h_idx = mids_homes[rng.range_int(0, mids_homes.size() - 1)]
				c_idx = mids_canteen
				w_idx = porter_hub if porter_flag == 1 else mids_works[rng.range_int(0, mids_works.size() - 1)]
			_:
				h_idx = deep_homes[rng.range_int(0, deep_homes.size() - 1)]
				c_idx = deep_canteen
				w_idx = porter_hub if porter_flag == 1 else deep_works[rng.range_int(0, deep_works.size() - 1)]

		home_room_idx[i] = h_idx
		canteen_room_idx[i] = c_idx
		work_room_idx[i] = w_idx

		# Department matches workplace room cleanly
		var work_id: String = room_ids[w_idx]
		var dept_str: String = str(rooms_dict.get(work_id, {}).get("department", "deep_labor"))
		department[i] = _dept_from_str(dept_str)

		# Distribute initial locations naturally so the Silo is bustling on frame 1!
		var roll := rng.next_float()
		if porter_flag == 1 and _porter_stops_all.size() >= 2:
			current_room_idx[i] = _porter_stops_all[rng.range_int(0, _porter_stops_all.size() - 1)]
			target_room_idx[i] = _porter_stops_all[rng.range_int(0, _porter_stops_all.size() - 1)]
			travel_progress[i] = rng.next_float()
		elif roll < 0.55:
			current_room_idx[i] = w_idx
			target_room_idx[i] = w_idx
			travel_progress[i] = 1.0
		elif roll < 0.78:
			current_room_idx[i] = h_idx
			target_room_idx[i] = w_idx if roll < 0.68 else h_idx
			travel_progress[i] = rng.next_float() if target_room_idx[i] != h_idx else 1.0
		else:
			current_room_idx[i] = c_idx
			target_room_idx[i] = c_idx
			travel_progress[i] = 1.0

		# Baseline realistic stratified wellbeing
		health[i] = clampf(rng.range_float(84.0, 98.0) - float(st) * 3.0, 40.0, 100.0)
		morale[i] = clampf(rng.range_float(68.0, 86.0) - float(st) * 7.0, 20.0, 100.0)
		grievance[i] = clampf(rng.range_float(6.0, 18.0) + float(st) * 6.5, 0.0, 100.0)
		trust_in_it[i] = clampf(rng.range_float(62.0, 82.0) - float(st) * 4.0, 20.0, 100.0)
		rumor_id[i] = 1 if (st == STRATUM_DEEP and rng.chance(0.18)) else 0
		badge_flags[i] = 0
		last_badge_room_idx[i] = current_room_idx[i]
		last_badge_cycle[i] = 0

		# Deterministic aptitude traits aligned subtly with department & role
		var dept_i := department[i]
		var tech_base := 58 if dept_i == DEPT_IT else (50 if dept_i == DEPT_ENGINEERING else 34)
		var disc_base := 52 if (dept_i == DEPT_IT or porter_flag == 1 or dept_i == DEPT_MEDICAL) else 40
		var amb_base := 52 if (st == STRATUM_CROWN or dept_i == DEPT_SECURITY) else 42
		tech_skill[i] = clampi(tech_base + rng.range_int(-22, 38), 15, 98)
		discretion[i] = clampi(disc_base + rng.range_int(-24, 42), 15, 98)
		ambition[i] = clampi(amb_base + rng.range_int(-26, 44), 15, 98)
		role_flags[i] = ROLE_NONE

	_recompute_aggregates()


func step_simulation(
	cycle_dt: float,
	clock_phase: float,
	total_cycles: int,
	rng: SeededRandom,
	room_locked: PackedByteArray,
	room_hazard: PackedByteArray,
	room_power_state: PackedByteArray, # 0=powered, 1=brownout, 2=blackout, 3=emergency
	water_air_pct: float,
	rations_pct: float,
	ration_bias: int, # 0=balanced, 1=favor_crown, 2=favor_deep
	porter_bias: int, # 0=balanced, 1=parts, 2=rations
	global_it_suspicion: float,
	active_frame_rumor: int
) -> Dictionary:
	## Hot-loop flat-array update for all 800-1,200 dwellers. Target < 1 ms per tick!
	_porter_deliveries_parts = 0
	_porter_deliveries_rations = 0

	var num_rooms := room_ids.size()
	room_occupant_counts.fill(0)
	room_staff_counts.fill(0)
	room_grievance_sum.fill(0.0)

	var sum_health := 0.0
	var sum_morale := 0.0
	var sum_grievance := 0.0
	var sum_trust := 0.0
	var spine_commuters := 0
	var arr_rlevels := room_levels
	var st_griev := PackedFloat32Array([0.0, 0.0, 0.0])
	var st_counts := PackedInt32Array([0, 0, 0])

	var base_step := cycle_dt / maxf(_base_commute_speed, 0.02)
	var porter_step := cycle_dt / maxf(_porter_commute_speed, 0.02)
	var water_shortage := maxf(0.0, (70.0 - water_air_pct) / 70.0)
	var ration_shortage := maxf(0.0, (72.0 - rations_pct) / 72.0)
	var high_susp := global_it_suspicion > 55.0
	var water_rumor_active := water_shortage > 0.25
	var m_lerp := clampf(cycle_dt * 2.5, 0.0, 1.0)
	var t_lerp := clampf(cycle_dt * 1.4, 0.0, 1.0)
	var base_t_target := 84.0 - global_it_suspicion * 0.72
	var base_g_water := water_shortage * 20.0
	var base_h_water := 3.5 - water_shortage * 16.0
	var has_frame_rumor := active_frame_rumor > 0
	var frame_prob := cycle_dt * 0.45
	var susp_prob := cycle_dt * 0.12
	var water_prob := cycle_dt * 0.16

	# Hoist packed arrays into local refs to avoid repeated property lookups in the 1,000-dweller hot loop
	var arr_cur := current_room_idx
	var arr_tgt := target_room_idx
	var arr_prog := travel_progress
	var arr_porter := is_porter
	var arr_strat := stratum
	var arr_flags := badge_flags
	var arr_home := home_room_idx
	var arr_cant := canteen_room_idx
	var arr_work := work_room_idx
	var arr_shift := shift_group
	var arr_health := health
	var arr_morale := morale
	var arr_griev := grievance
	var arr_trust := trust_in_it
	var arr_rumor := rumor_id
	var arr_occ := room_occupant_counts
	var arr_staff := room_staff_counts
	var arr_gsum := room_grievance_sum

	for i in range(count):
		var cur := arr_cur[i]
		var tgt := arr_tgt[i]
		var prog := arr_prog[i]
		var porter := arr_porter[i] == 1
		var st := arr_strat[i]
		var revoked := (arr_flags[i] & BADGE_REVOKED) != 0

		# 1. Movement & Commute Progression
		if cur != tgt:
			if arr_rlevels.size() == num_rooms and arr_rlevels[cur] != arr_rlevels[tgt]:
				spine_commuters += 1
			if room_locked[tgt] == 1 or (prog < 0.08 and room_locked[cur] == 1):
				arr_griev[i] = minf(100.0, arr_griev[i] + cycle_dt * 18.0)
			else:
				prog += (porter_step if porter else base_step)
				if prog >= 1.0:
					cur = tgt
					arr_cur[i] = cur
					prog = 1.0
					last_badge_room_idx[i] = cur
					last_badge_cycle[i] = total_cycles
					if porter:
						if _is_parts_stop(cur):
							_porter_deliveries_parts += 1
						elif _is_ration_stop(cur):
							_porter_deliveries_rations += 1
				arr_prog[i] = prog
		else:
			var desired := cur
			if room_hazard[cur] == 1 and room_locked[cur] == 0:
				desired = arr_home[i] if cur != arr_home[i] else arr_cant[i]
			elif porter and porter_bias == 3:
				desired = arr_home[i]
			elif porter and not revoked:
				desired = _pick_next_porter_stop(cur, porter_bias, rng)
			else:
				var shifted_phase := clock_phase + float(arr_shift[i]) * 0.3333
				if shifted_phase >= 1.0:
					shifted_phase -= 1.0
				if shifted_phase < 0.48:
					desired = arr_work[i]
				elif shifted_phase < 0.68:
					desired = arr_cant[i]
				else:
					desired = arr_home[i]
				if revoked and desired == arr_work[i]:
					desired = arr_home[i]

			if desired != cur and room_locked[cur] == 0 and room_locked[desired] == 0:
				arr_tgt[i] = desired
				arr_prog[i] = 0.0

		# 2. Local Room & Stratum Conditions -> Health / Morale / Grievance (3-4 Link Truth!)
		var pwr_state := room_power_state[cur]
		var h_val := arr_health[i]
		var m_val := arr_morale[i]
		var g_val := arr_griev[i]
		var t_val := arr_trust[i]

		var local_stress := 0.0
		if pwr_state == 1:
			local_stress = 7.5
		elif pwr_state == 2:
			local_stress = 22.0
		elif pwr_state == 3:
			local_stress = 12.0
		if room_locked[cur] == 1:
			local_stress += 18.0

		var local_ration_pain := ration_shortage
		if ration_bias == 1:
			if st == STRATUM_CROWN:
				local_ration_pain *= 0.35
				m_val += cycle_dt * 3.0
			elif st == STRATUM_DEEP:
				local_ration_pain += 0.28
		elif ration_bias == 2:
			if st == STRATUM_DEEP:
				local_ration_pain *= 0.35
				m_val += cycle_dt * 3.0
			elif st == STRATUM_CROWN:
				local_ration_pain += 0.25

		h_val = clampf(h_val + (base_h_water - local_ration_pain * 7.0) * cycle_dt, 10.0, 100.0)

		var g_delta := (local_stress + base_g_water + local_ration_pain * 18.0) * cycle_dt
		if revoked:
			g_delta += 14.0 * cycle_dt
		elif local_stress < 1.0 and water_shortage < 0.08 and local_ration_pain < 0.08:
			g_delta -= 5.5 * cycle_dt
		g_val = clampf(g_val + g_delta, 0.0, 100.0)

		var m_target := clampf(h_val * 0.48 + (100.0 - g_val) * 0.52, 5.0, 100.0)
		m_val += (m_target - m_val) * m_lerp

		var t_target := clampf(base_t_target - (35.0 if revoked else 0.0), 5.0, 95.0)
		t_val += (t_target - t_val) * t_lerp

		if has_frame_rumor and arr_rumor[i] != active_frame_rumor and rng.next_float() < frame_prob:
			arr_rumor[i] = active_frame_rumor
		elif room_hazard[cur] == 1:
			arr_rumor[i] = 7
		elif high_susp and rng.next_float() < susp_prob:
			arr_rumor[i] = 6
		elif water_rumor_active and rng.next_float() < water_prob:
			arr_rumor[i] = 1

		arr_health[i] = h_val
		arr_morale[i] = m_val
		arr_griev[i] = g_val
		arr_trust[i] = t_val

		arr_occ[cur] += 1
		arr_gsum[cur] += g_val
		if cur == arr_work[i] and cur == tgt and not revoked and g_val < 82.0:
			arr_staff[cur] += 1

		sum_health += h_val
		sum_morale += m_val
		sum_grievance += g_val
		sum_trust += t_val
		st_griev[st] += g_val
		st_counts[st] += 1

	var inv_n := 1.0 / float(maxi(count, 1))
	avg_health = sum_health * inv_n
	avg_morale = sum_morale * inv_n
	avg_grievance = sum_grievance * inv_n
	avg_trust_in_it = sum_trust * inv_n
	for s in range(3):
		stratum_grievance[s] = st_griev[s] / float(maxi(st_counts[s], 1))

	return {
		"porter_parts_deliveries": _porter_deliveries_parts,
		"porter_rations_deliveries": _porter_deliveries_rations,
		"spine_commuters": spine_commuters,
	}


func get_room_avg_grievance(room_id: String) -> float:
	if not room_id_to_idx.has(room_id):
		return 0.0
	var idx: int = int(room_id_to_idx[room_id])
	var occ := room_occupant_counts[idx]
	if occ <= 0:
		return 0.0
	return room_grievance_sum[idx] / float(occ)


func get_room_staff_count(room_id: String) -> int:
	if not room_id_to_idx.has(room_id):
		return 0
	return room_staff_counts[int(room_id_to_idx[room_id])]


func get_room_occupant_count(room_id: String) -> int:
	if not room_id_to_idx.has(room_id):
		return 0
	return room_occupant_counts[int(room_id_to_idx[room_id])]


func get_citizen_dossier(idx: int, rumor_lookup: Dictionary) -> Dictionary:
	if idx < 0 or idx >= count:
		return {}
	var r_key := str(rumor_id[idx])
	return {
		"id": idx,
		"name": names[idx],
		"age": ages[idx],
		"stratum": STRATUM_NAMES[clampi(stratum[idx], 0, 2)],
		"department": DEPT_NAMES[clampi(department[idx], 0, DEPT_NAMES.size() - 1)],
		"is_porter": is_porter[idx] == 1,
		"home_room": room_ids[home_room_idx[idx]],
		"canteen_room": room_ids[canteen_room_idx[idx]],
		"work_room": room_ids[work_room_idx[idx]],
		"current_room": room_ids[current_room_idx[idx]],
		"target_room": room_ids[target_room_idx[idx]],
		"in_transit": current_room_idx[idx] != target_room_idx[idx],
		"health": health[idx],
		"morale": morale[idx],
		"grievance": grievance[idx],
		"trust_in_it": trust_in_it[idx],
		"rumor_id": rumor_id[idx],
		"rumor_text": str(rumor_lookup.get(r_key, "No active rumor")),
		"badge_revoked": (badge_flags[idx] & BADGE_REVOKED) != 0,
		"last_badge_room": room_ids[last_badge_room_idx[idx]],
		"last_badge_cycle": last_badge_cycle[idx],
		"tech_skill": int(tech_skill[idx]),
		"discretion": int(discretion[idx]),
		"ambition": int(ambition[idx]),
		"role_flags": int(role_flags[idx]),
		"is_informant": (role_flags[idx] & ROLE_INFORMANT) != 0,
		"is_it_shadow": (role_flags[idx] & ROLE_IT_SHADOW) != 0,
		"is_rival_shadow": (role_flags[idx] & ROLE_RIVAL_SHADOW) != 0,
		"is_agitator": (role_flags[idx] & ROLE_AGITATOR) != 0,
	}


func set_role_flag(idx: int, flag: int, enabled: bool) -> void:
	if idx < 0 or idx >= count:
		return
	if enabled:
		role_flags[idx] = role_flags[idx] | flag
	else:
		role_flags[idx] = role_flags[idx] & (~flag)


func has_role_flag(idx: int, flag: int) -> bool:
	if idx < 0 or idx >= count:
		return false
	return (role_flags[idx] & flag) != 0


func reassign_work_room(idx: int, room_id: String, new_dept: int = -1) -> void:
	if idx < 0 or idx >= count or not room_id_to_idx.has(room_id):
		return
	work_room_idx[idx] = int(room_id_to_idx[room_id])
	if new_dept >= 0 and new_dept < DEPT_NAMES.size():
		department[idx] = new_dept


func age_one_year(rng: SeededRandom = null, elder_age: int = 72) -> int:
	## Advances population age by 1 Silo Year. In multi-generational runs (when rng is passed),
	## retiring unflagged elders are cleanly replaced in-place by young adults to keep population stable.
	var replaced := 0
	for i in range(count):
		ages[i] = mini(ages[i] + 1, 92)
		if rng != null and ages[i] >= elder_age and role_flags[i] == ROLE_NONE:
			var fn: String = FIRST_NAMES[rng.range_int(0, FIRST_NAMES.size() - 1)]
			var ln: String = LAST_NAMES[rng.range_int(0, LAST_NAMES.size() - 1)]
			names[i] = "%s %s" % [fn, ln]
			ages[i] = rng.range_int(18, 22)
			health[i] = rng.range_float(88.0, 98.0)
			morale[i] = rng.range_float(68.0, 84.0)
			grievance[i] = rng.range_float(6.0, 18.0)
			trust_in_it[i] = rng.range_float(62.0, 82.0)
			rumor_id[i] = 0
			badge_flags[i] = 0
			tech_skill[i] = clampi(rng.range_int(28, 92), 15, 98)
			discretion[i] = clampi(rng.range_int(28, 92), 15, 98)
			ambition[i] = clampi(rng.range_int(24, 92), 15, 98)
			replaced += 1
	return replaced


func seed_stratum_rumor(target_stratum: int, p_rumor_id: int, fraction: float, rng: SeededRandom) -> void:
	for i in range(count):
		if target_stratum >= 0 and stratum[i] != target_stratum:
			continue
		if rng.chance(fraction):
			rumor_id[i] = p_rumor_id


func find_shadow_candidates(filter_mode: String = "balanced", limit: int = 8) -> Array[Dictionary]:
	## Filters the real 800-1,200 persistent population for IT Shadow candidates.
	var scored: Array[Dictionary] = []
	for i in range(count):
		if ages[i] < 20 or ages[i] > 52:
			continue
		if (badge_flags[i] & BADGE_REVOKED) != 0:
			continue
		if (role_flags[i] & (ROLE_IT_SHADOW | ROLE_RIVAL_SHADOW | ROLE_AGITATOR)) != 0:
			continue
		var t := float(tech_skill[i])
		var d := float(discretion[i])
		var a := float(ambition[i])
		var l := trust_in_it[i]
		var score := 0.0
		match filter_mode:
			"tech":
				score = t * 1.45 + d * 0.35 + l * 0.25
			"discretion":
				score = d * 1.50 + t * 0.30 + l * 0.30
			"loyalty":
				score = l * 1.50 + d * 0.35 + t * 0.25 - a * 0.20
			_:
				score = t * 0.72 + d * 0.68 + l * 0.50 + (8.0 if department[i] == DEPT_IT else 0.0)
		scored.append({
			"id": i,
			"name": names[i],
			"age": ages[i],
			"stratum": STRATUM_NAMES[clampi(stratum[i], 0, 2)],
			"department": DEPT_NAMES[clampi(department[i], 0, DEPT_NAMES.size() - 1)],
			"work_room": room_ids[work_room_idx[i]],
			"tech_skill": int(tech_skill[i]),
			"discretion": int(discretion[i]),
			"ambition": int(ambition[i]),
			"trust_in_it": int(round(trust_in_it[i])),
			"score": score,
		})
	scored.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["score"]) > float(y["score"]))
	if scored.size() > limit:
		scored.resize(limit)
	return scored


func find_department_candidates(dept_id_str: String, limit: int = 4, exclude_ids: Array[int] = []) -> Array[Dictionary]:
	var d_int := _dept_from_str(dept_id_str)
	var out: Array[Dictionary] = []
	for i in range(count):
		if department[i] != d_int or i in exclude_ids:
			continue
		if ages[i] < 24 or ages[i] > 50:
			continue
		if (badge_flags[i] & BADGE_REVOKED) != 0:
			continue
		if (role_flags[i] & (ROLE_IT_SHADOW | ROLE_RIVAL_SHADOW | ROLE_AGITATOR)) != 0:
			continue
		var score := float(tech_skill[i]) * 0.5 + float(ambition[i]) * 0.5 + float(discretion[i]) * 0.25
		out.append({
			"id": i,
			"name": names[i],
			"age": ages[i],
			"tech_skill": int(tech_skill[i]),
			"discretion": int(discretion[i]),
			"ambition": int(ambition[i]),
			"trust_in_it": trust_in_it[i],
			"score": score,
		})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["score"]) > float(y["score"]))
	if out.size() > limit:
		out.resize(limit)
	return out


func toggle_badge_revoked(idx: int) -> bool:
	if idx < 0 or idx >= count:
		return false
	badge_flags[idx] = badge_flags[idx] ^ BADGE_REVOKED
	return (badge_flags[idx] & BADGE_REVOKED) != 0


func apply_grievance_shift(delta: float, target_stratum: int = -1) -> void:
	for i in range(count):
		if target_stratum >= 0 and stratum[i] != target_stratum:
			continue
		grievance[i] = clampf(grievance[i] + delta, 0.0, 100.0)


func seed_rumor_wave(p_rumor_id: int, fraction: float, rng: SeededRandom) -> void:
	for i in range(count):
		if rng.chance(fraction):
			rumor_id[i] = p_rumor_id


func _allocate_arrays(n: int) -> void:
	names.resize(n)
	ages.resize(n)
	stratum.resize(n)
	department.resize(n)
	is_porter.resize(n)
	shift_group.resize(n)
	home_room_idx.resize(n)
	canteen_room_idx.resize(n)
	work_room_idx.resize(n)
	current_room_idx.resize(n)
	target_room_idx.resize(n)
	travel_progress.resize(n)
	room_slot_x.resize(n)
	health.resize(n)
	morale.resize(n)
	grievance.resize(n)
	trust_in_it.resize(n)
	rumor_id.resize(n)
	badge_flags.resize(n)
	last_badge_room_idx.resize(n)
	last_badge_cycle.resize(n)
	tech_skill.resize(n)
	discretion.resize(n)
	ambition.resize(n)
	role_flags.resize(n)


func _build_porter_pools() -> void:
	_porter_stops_parts = PackedInt32Array(_idxs([
		"l04_porter_hub", "l04_supply_warehouse", "l06_water_reservoir_tanks",
		"l08_engineering_shop", "l08_foundry_reclamation", "l09_main_generator_cavern"
	]))
	_porter_stops_rations = PackedInt32Array(_idxs([
		"l04_porter_hub", "l05_agro_farm_atrium", "l01_crown_cafeteria",
		"l03_mid_canteen", "l07_deep_mess_hall"
	]))
	_porter_stops_all = PackedInt32Array(_idxs([
		"l01_crown_cafeteria", "l03_mid_canteen", "l04_porter_hub",
		"l04_supply_warehouse", "l05_agro_farm_atrium", "l06_water_reservoir_tanks",
		"l07_deep_mess_hall", "l08_engineering_shop", "l09_main_generator_cavern"
	]))


func _pick_next_porter_stop(cur: int, porter_bias: int, rng: SeededRandom) -> int:
	var pool := _porter_stops_all
	if porter_bias == 1 and _porter_stops_parts.size() >= 2:
		pool = _porter_stops_parts
	elif porter_bias == 2 and _porter_stops_rations.size() >= 2:
		pool = _porter_stops_rations
	if pool.size() < 2:
		return cur
	var pick := pool[rng.range_int(0, pool.size() - 1)]
	if pick == cur:
		pick = pool[(rng.range_int(1, pool.size() - 1)) % pool.size()]
	return pick


func _is_parts_stop(r_idx: int) -> bool:
	for x in _porter_stops_parts:
		if x == r_idx:
			return true
	return false


func _is_ration_stop(r_idx: int) -> bool:
	for x in _porter_stops_rations:
		if x == r_idx:
			return true
	return false


func _idxs(id_list: Array[String]) -> Array[int]:
	var out: Array[int] = []
	for rid in id_list:
		if room_id_to_idx.has(rid):
			out.append(int(room_id_to_idx[rid]))
	if out.is_empty() and room_ids.size() > 0:
		out.append(0)
	return out


func _idx_or(rid: String, fallback: int) -> int:
	if room_id_to_idx.has(rid):
		return int(room_id_to_idx[rid])
	return clampi(fallback, 0, maxi(room_ids.size() - 1, 0))


func _dept_from_str(d: String) -> int:
	var idx := DEPT_NAMES.find(d)
	return idx if idx >= 0 else DEPT_DEEP_LABOR


func _recompute_aggregates() -> void:
	room_occupant_counts.fill(0)
	room_staff_counts.fill(0)
	room_grievance_sum.fill(0.0)
	for i in range(count):
		var cur := current_room_idx[i]
		room_occupant_counts[cur] += 1
		room_grievance_sum[cur] += grievance[i]
		if cur == work_room_idx[i] and cur == target_room_idx[i]:
			room_staff_counts[cur] += 1
