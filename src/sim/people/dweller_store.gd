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

# V3-3 compact physical logistics columns (ADR-032: 1 int + 2 bytes per dweller, zero extra SceneTree nodes!)
const ITEM_CODE_TO_ID: Array[String] = [
	"",
	"part_seal",
	"part_relay",
	"part_coil",
	"crate_rations",
	"kit_medical",
	"scrap_stock",
]
const ITEM_SHORT_TAGS: Array[String] = ["", "SEAL", "RELAY", "COIL", "RAT", "MED", "SCRAP"]
const ITEM_DISPLAY_NAMES: Dictionary = {
	"part_seal": "Impeller Seal",
	"part_relay": "Spare Relay",
	"part_coil": "Motor Coil",
	"crate_rations": "Ration Crate",
	"kit_medical": "Medical Kit",
	"scrap_stock": "Scrap Stock",
}

var active_job_id: PackedInt32Array = PackedInt32Array() # -1 = no logistics job
var carrying_item_code: PackedByteArray = PackedByteArray() # 0 = empty, 1..6 = ITEM_CODE_TO_ID index
var carrying_qty: PackedByteArray = PackedByteArray() # 0 = empty, >0 = discrete carried count

# Per-room aggregated counts updated each tick (no per-frame dictionary churn)
var room_occupant_counts: PackedInt32Array = PackedInt32Array()
var room_staff_counts: PackedInt32Array = PackedInt32Array()
var room_grievance_sum: PackedFloat32Array = PackedFloat32Array()

# Porter route pools & speed parameters
var _porter_stops_parts: PackedInt32Array = PackedInt32Array()
var _porter_stops_rations: PackedInt32Array = PackedInt32Array()
var _porter_stops_all: PackedInt32Array = PackedInt32Array()
var _room_is_parts_stop: PackedByteArray = PackedByteArray()
var _room_is_ration_stop: PackedByteArray = PackedByteArray()
var _room_stress_buf: PackedFloat32Array = PackedFloat32Array()
var _wellbeing_parity: int = 0
var _coh_h: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _coh_m: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _coh_t: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _coh_g: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _coh_stg0: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _coh_stg1: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _coh_stg2: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var _coh_stc0: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _coh_stc1: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _coh_stc2: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _max_g_id_p: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _max_g_val_p: PackedFloat64Array = PackedFloat64Array([-1.0, -1.0, -1.0, -1.0])
var _min_t_id_p: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _min_t_val_p: PackedFloat64Array = PackedFloat64Array([101.0, 101.0, 101.0, 101.0])
var _coh_ready: bool = false
var _last_shift_key: int = -1
var _last_locked_sig: int = -1
var _shift_settled: bool = false
var _dynamic_ids: PackedInt32Array = PackedInt32Array()
var _static_occ: PackedInt32Array = PackedInt32Array()
var _static_staff: PackedInt32Array = PackedInt32Array()
var _base_commute_speed: float = 0.16
var _porter_commute_speed: float = 0.24
var _porter_deliveries_parts: int = 0
var _porter_deliveries_rations: int = 0

# Cached global averages & agitator extremum candidates updated each tick
var avg_health: float = 90.0
var avg_morale: float = 74.0
var avg_grievance: float = 16.0
var avg_trust_in_it: float = 72.0
var stratum_grievance: PackedFloat32Array = PackedFloat32Array([10.0, 15.0, 22.0])
var porter_count: int = 0
var max_unflagged_grievance_id: int = -1
var max_unflagged_grievance: float = -1.0
var min_unflagged_trust_id: int = -1
var min_unflagged_trust: float = 101.0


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
	_room_stress_buf.resize(num_rooms)
	_wellbeing_parity = 0
	_coh_ready = false

	_allocate_arrays(count)
	_build_porter_pools(rooms_dict)

	var all_housing := _idxs_by_tags(rooms_dict, ["housing"])
	var crown_homes := _idxs_by_tags(rooms_dict, ["hab_crown"])
	var mids_homes := _idxs_by_tags(rooms_dict, ["hab_mid"])
	var deep_homes := _idxs_by_tags(rooms_dict, ["hab_deep"])
	if crown_homes.is_empty():
		crown_homes = all_housing.duplicate() if not all_housing.is_empty() else [0]
	if mids_homes.is_empty():
		mids_homes = all_housing.duplicate() if not all_housing.is_empty() else [0]
	if deep_homes.is_empty():
		deep_homes = all_housing.duplicate() if not all_housing.is_empty() else [0]

	var supply_idxs := _idxs_by_tags(rooms_dict, ["supply_warehouse", "porter_hub"])
	var fallback_canteen := supply_idxs[0] if not supply_idxs.is_empty() else crown_homes[0]
	var crown_canteen := _first_idx_by_tag(rooms_dict, "crown_cafeteria", _first_idx_by_tag(rooms_dict, "canteen", fallback_canteen))
	var mids_canteen := _first_idx_by_tag(rooms_dict, "mid_canteen", crown_canteen)
	var deep_canteen := _first_idx_by_tag(rooms_dict, "deep_mess", mids_canteen)

	var crown_works := _idxs_by_tags(rooms_dict, ["council", "topside", "medical", "security_hq", "jail", "it_core"])
	var mids_works := _idxs_by_tags(rooms_dict, ["it_core", "school", "porter_hub", "supply_warehouse", "agro_farm", "water_filtration"])
	var deep_works := _idxs_by_tags(rooms_dict, ["water_reservoir", "air_scrubber", "engineering_shop", "foundry", "turbine_control", "power_gen", "substation", "deep_sump"])
	var fallback_works: Array[int] = []
	for r_i in range(num_rooms):
		var rd_f: Dictionary = rooms_dict.get(room_ids[r_i], {})
		var rtags_f: Array = _room_tags(rd_f)
		if "supply_warehouse" in rtags_f or "porter_hub" in rtags_f or not ("housing" in rtags_f):
			fallback_works.append(r_i)
	if fallback_works.is_empty():
		for r_i in range(num_rooms):
			fallback_works.append(r_i)
	if crown_works.is_empty():
		crown_works = fallback_works
	if mids_works.is_empty():
		mids_works = fallback_works
	if deep_works.is_empty():
		deep_works = fallback_works
	var porter_hub := _first_idx_by_tag(rooms_dict, "porter_hub", supply_idxs[0] if not supply_idxs.is_empty() else mids_works[0])

	porter_count = 0
	var crown_cutoff := int(round(float(count) * crown_ratio))
	var mids_cutoff := crown_cutoff + int(round(float(count) * mids_ratio))
	var room_shift_cursor := PackedInt32Array()
	room_shift_cursor.resize(num_rooms)
	room_shift_cursor.fill(0)

	for i in range(count):
		var fn: String = FIRST_NAMES[rng.range_int(0, FIRST_NAMES.size() - 1)]
		var ln: String = LAST_NAMES[rng.range_int(0, LAST_NAMES.size() - 1)]
		names[i] = "%s %s" % [fn, ln]
		ages[i] = rng.range_int(18, 66)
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
		shift_group[i] = room_shift_cursor[w_idx] % 3
		room_shift_cursor[w_idx] += 1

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

	# Guarantee primary power_gen room has at least 33 workers when aux rooms exist
	# so unlucky 800-pop RNG rolls never start in a Cycle-1 shift-brownout soft-lock.
	var gen_idx := _first_idx_by_tag(rooms_dict, "power_gen", -1)
	if gen_idx >= 0:
		var min_gen := mini(33, maxi(count / 24, 12))
		var gen_cnt := room_shift_cursor[gen_idx]
		if gen_cnt < min_gen:
			var aux_rooms := _idxs_by_tags(rooms_dict, ["deep_sump", "substation", "turbine_control"])
			var gen_rid := room_ids[gen_idx]
			var gen_dept := _dept_from_str(str(rooms_dict.get(gen_rid, {}).get("department", "engineering")))
			for i in range(count):
				if gen_cnt >= min_gen:
					break
				if is_porter[i] == 0 and aux_rooms.has(work_room_idx[i]):
					var prev_w := work_room_idx[i]
					work_room_idx[i] = gen_idx
					shift_group[i] = gen_cnt % 3
					department[i] = gen_dept
					if current_room_idx[i] == prev_w:
						current_room_idx[i] = gen_idx
						last_badge_room_idx[i] = gen_idx
					if target_room_idx[i] == prev_w:
						target_room_idx[i] = gen_idx
					gen_cnt += 1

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
	active_frame_rumor: int,
	has_logistics_jobs: bool = true,
	overtime_grievance_rate: float = 0.0
) -> Dictionary:
	## Hot-loop flat-array update for all 800-1,200 dwellers. Target < 1 ms per tick!
	_porter_deliveries_parts = 0
	_porter_deliveries_rations = 0

	var num_rooms := room_ids.size()
	if not _coh_ready:
		_recompute_aggregates()
		_shift_settled = false
	room_occupant_counts.fill(0)
	room_staff_counts.fill(0)
	room_grievance_sum.fill(0.0)

	var cohort := _wellbeing_parity & 3
	_wellbeing_parity = (cohort + 1) & 3

	var sum_health := 0.0
	var sum_morale := 0.0
	var sum_grievance := 0.0
	var sum_trust := 0.0
	var spine_commuters := 0
	var arr_rlevels := room_levels
	var st_g0 := 0.0
	var st_g1 := 0.0
	var st_g2 := 0.0
	var st_c0 := 0
	var st_c1 := 0
	var st_c2 := 0
	var best_g_id := -1
	var best_g_val := -1.0
	var min_t_id := -1
	var min_t_val := 101.0

	var base_step := cycle_dt / maxf(_base_commute_speed, 0.02)
	var porter_step := cycle_dt / maxf(_porter_commute_speed, 0.02)
	var dt4 := cycle_dt * 4.0
	var water_shortage := maxf(0.0, (70.0 - water_air_pct) / 70.0)
	var ration_shortage := maxf(0.0, (72.0 - rations_pct) / 72.0)
	var high_susp := global_it_suspicion > 55.0
	var water_rumor_active := water_shortage > 0.25
	var m_lerp := clampf(dt4 * 2.5, 0.0, 1.0)
	var t_lerp := clampf(dt4 * 1.4, 0.0, 1.0)
	var base_t_target := 84.0 - global_it_suspicion * 0.72
	var base_g_water := water_shortage * 20.0
	var base_h_water := 3.5 - water_shortage * 16.0
	var has_frame_rumor := active_frame_rumor > 0
	var frame_prob := dt4 * 0.45
	var susp_prob := dt4 * 0.12
	var water_prob := dt4 * 0.16
	var has_rbias := ration_bias != 0
	var h_balanced_delta := (base_h_water - ration_shortage * 7.0) * dt4
	var g_balanced_common := (base_g_water + ration_shortage * 18.0) * dt4
	var quiet_water := water_shortage < 0.08
	var quiet_ration := ration_shortage < 0.08
	var raw_rng: RandomNumberGenerator = rng._rng

	if _room_stress_buf.size() != num_rooms:
		_room_stress_buf.resize(num_rooms)
	var arr_rstress := _room_stress_buf
	var any_hazard := false
	var locked_sig := 17
	for r in range(num_rooms):
		var ps := room_power_state[r]
		var ls := 0.0
		if ps == 1:
			ls = 7.5
		elif ps == 2:
			ls = 22.0
		elif ps == 3:
			ls = 12.0
		var rl := room_locked[r]
		if rl == 1:
			ls += 18.0
		locked_sig = (locked_sig * 31 + rl) & 0x7FFFFFFF
		if room_hazard[r] == 1:
			any_hazard = true
		arr_rstress[r] = ls

	var porter_pool := _porter_stops_all
	if porter_bias == 1 and _porter_stops_parts.size() >= 2:
		porter_pool = _porter_stops_parts
	elif porter_bias == 2 and _porter_stops_rations.size() >= 2:
		porter_pool = _porter_stops_rations
	var porter_pool_len := porter_pool.size()
	var porter_can_roam := porter_pool_len >= 2

	# Hoist packed arrays into local refs to avoid repeated property lookups in the 1,200-dweller hot loop
	var arr_cur := current_room_idx
	var arr_tgt := target_room_idx
	var arr_prog := travel_progress
	var arr_porter := is_porter
	var arr_dept := department
	var arr_strat := stratum
	var arr_flags := badge_flags
	var arr_roles := role_flags
	var arr_home := home_room_idx
	var arr_cant := canteen_room_idx
	var arr_work := work_room_idx
	var arr_shift := shift_group
	var arr_health := health
	var arr_morale := morale
	var arr_griev := grievance
	var arr_trust := trust_in_it
	var arr_rumor := rumor_id
	var arr_b_room := last_badge_room_idx
	var arr_b_cyc := last_badge_cycle
	var arr_job := active_job_id
	var has_jobs := has_logistics_jobs and arr_job.size() == count
	var arr_occ := room_occupant_counts
	var arr_staff := room_staff_counts
	var arr_gsum := room_grievance_sum
	var arr_parts_mask := _room_is_parts_stop
	var arr_rat_mask := _room_is_ration_stop
	var rlevels_ok := arr_rlevels.size() == num_rooms
	var masks_ok := arr_parts_mask.size() == num_rooms

	var _sh_p0 := clock_phase
	var _sh_p1 := clock_phase + 0.3333
	if _sh_p1 >= 1.0:
		_sh_p1 -= 1.0
	var _sh_p2 := clock_phase + 0.6666
	if _sh_p2 >= 1.0:
		_sh_p2 -= 1.0
	var s0_stage := 0 if _sh_p0 < 0.48 else (1 if _sh_p0 < 0.68 else 2)
	var s1_stage := 0 if _sh_p1 < 0.48 else (1 if _sh_p1 < 0.68 else 2)
	var s2_stage := 0 if _sh_p2 < 0.48 else (1 if _sh_p2 < 0.68 else 2)
	var shift_key := (s0_stage << 4) | (s1_stage << 2) | s2_stage
	var full_pass := (not _shift_settled) or (shift_key != _last_shift_key) or (locked_sig != _last_locked_sig) or any_hazard or has_jobs or _static_occ.size() != num_rooms
	_last_shift_key = shift_key
	_last_locked_sig = locked_sig
	_shift_settled = (not any_hazard) and (not has_jobs)

	# Pass 1: 5.0 Hz exact movement, Porters, shift transitions & exact room occupancy/staffing
	if full_pass:
		_static_occ.resize(num_rooms)
		_static_staff.resize(num_rooms)
		_static_occ.fill(0)
		_static_staff.fill(0)
		var dyn_buf: Array[int] = []
		for i in range(count):
			var cur := arr_cur[i]
			var tgt := arr_tgt[i]
			if cur != tgt:
				dyn_buf.append(i)
				if rlevels_ok and arr_rlevels[cur] != arr_rlevels[tgt]:
					spine_commuters += 1
				var prog := arr_prog[i]
				if room_locked[tgt] == 1 or (prog < 0.08 and room_locked[cur] == 1):
					var locked_g := arr_griev[i] + cycle_dt * 18.0
					arr_griev[i] = 100.0 if locked_g > 100.0 else locked_g
				else:
					var porter := arr_porter[i] == 1
					var move_step := (porter_step if porter else base_step)
					if has_jobs and arr_job[i] >= 0:
						move_step = maxf(move_step, cycle_dt * 30.0)
					prog += move_step
					if prog >= 1.0:
						cur = tgt
						arr_cur[i] = cur
						prog = 1.0
						arr_b_room[i] = cur
						arr_b_cyc[i] = total_cycles
						if porter:
							if masks_ok:
								if arr_parts_mask[cur] == 1:
									_porter_deliveries_parts += 1
								elif arr_rat_mask[cur] == 1:
									_porter_deliveries_rations += 1
							else:
								if _is_parts_stop(cur):
									_porter_deliveries_parts += 1
								elif _is_ration_stop(cur):
									_porter_deliveries_rations += 1
					arr_prog[i] = prog
				arr_occ[cur] += 1
				if cur == tgt and cur == arr_work[i] and arr_griev[i] < 82.0 and (arr_flags[i] & BADGE_REVOKED) == 0:
					arr_staff[cur] += 1
			else:
				arr_occ[cur] += 1
				var at_work := cur == arr_work[i] and arr_griev[i] < 82.0 and (arr_flags[i] & BADGE_REVOKED) == 0
				if at_work:
					arr_staff[cur] += 1
				if arr_porter[i] == 1:
					dyn_buf.append(i)
					if not (has_jobs and arr_job[i] >= 0):
						var desired_p := cur
						var revoked_p := (arr_flags[i] & BADGE_REVOKED) != 0
						if room_hazard[cur] == 1 and room_locked[cur] == 0:
							desired_p = arr_home[i] if cur != arr_home[i] else arr_cant[i]
						elif porter_bias == 3:
							desired_p = arr_home[i]
						elif not revoked_p and porter_can_roam:
							var pick := porter_pool[raw_rng.randi_range(0, porter_pool_len - 1)]
							if pick == cur:
								pick = porter_pool[(raw_rng.randi_range(1, porter_pool_len - 1)) % porter_pool_len]
							desired_p = pick
						if desired_p != cur and room_locked[cur] == 0 and room_locked[desired_p] == 0:
							arr_tgt[i] = desired_p
							arr_prog[i] = 0.0
				else:
					var started_move := false
					if not (has_jobs and arr_job[i] >= 0):
						var desired := cur
						if room_hazard[cur] == 1 and room_locked[cur] == 0:
							desired = arr_home[i] if cur != arr_home[i] else arr_cant[i]
						else:
							var sg := arr_shift[i]
							var stg := s0_stage if sg == 0 else (s1_stage if sg == 1 else s2_stage)
							desired = arr_work[i] if stg == 0 else (arr_cant[i] if stg == 1 else arr_home[i])
							if (arr_flags[i] & BADGE_REVOKED) != 0 and desired == arr_work[i]:
								desired = arr_home[i]
						if desired != cur and room_locked[cur] == 0 and room_locked[desired] == 0:
							arr_tgt[i] = desired
							arr_prog[i] = 0.0
							started_move = true
					if started_move or (has_jobs and arr_job[i] >= 0):
						dyn_buf.append(i)
					else:
						_static_occ[cur] += 1
						if at_work:
							_static_staff[cur] += 1
		_dynamic_ids = PackedInt32Array(dyn_buf)
	else:
		# Fast steady-state pass: copy static room counts + step ONLY moving citizens & Porters, compacting arrivals!
		for r_c in range(num_rooms):
			arr_occ[r_c] = _static_occ[r_c]
			arr_staff[r_c] = _static_staff[r_c]
		var dyn_arr := _dynamic_ids
		var dyn_n := dyn_arr.size()
		var write_idx := 0
		for d_i in range(dyn_n):
			var i := dyn_arr[d_i]
			var cur := arr_cur[i]
			var tgt := arr_tgt[i]
			if cur != tgt:
				if rlevels_ok and arr_rlevels[cur] != arr_rlevels[tgt]:
					spine_commuters += 1
				var prog := arr_prog[i]
				if room_locked[tgt] == 1 or (prog < 0.08 and room_locked[cur] == 1):
					var locked_g := arr_griev[i] + cycle_dt * 18.0
					arr_griev[i] = 100.0 if locked_g > 100.0 else locked_g
					arr_occ[cur] += 1
					dyn_arr[write_idx] = i
					write_idx += 1
				else:
					var porter := arr_porter[i] == 1
					prog += (porter_step if porter else base_step)
					if prog < 1.0:
						arr_prog[i] = prog
						arr_occ[cur] += 1
						dyn_arr[write_idx] = i
						write_idx += 1
					else:
						cur = tgt
						arr_cur[i] = cur
						arr_prog[i] = 1.0
						arr_b_room[i] = cur
						arr_b_cyc[i] = total_cycles
						arr_occ[cur] += 1
						var at_work_a := cur == arr_work[i] and arr_griev[i] < 82.0 and (arr_flags[i] & BADGE_REVOKED) == 0
						if at_work_a:
							arr_staff[cur] += 1
						if porter:
							if masks_ok:
								if arr_parts_mask[cur] == 1:
									_porter_deliveries_parts += 1
								elif arr_rat_mask[cur] == 1:
									_porter_deliveries_rations += 1
							else:
								if _is_parts_stop(cur):
									_porter_deliveries_parts += 1
								elif _is_ration_stop(cur):
									_porter_deliveries_rations += 1
							dyn_arr[write_idx] = i
							write_idx += 1
						else:
							var sg_a := arr_shift[i]
							var stg_a := s0_stage if sg_a == 0 else (s1_stage if sg_a == 1 else s2_stage)
							var des_a := arr_work[i] if stg_a == 0 else (arr_cant[i] if stg_a == 1 else arr_home[i])
							if (arr_flags[i] & BADGE_REVOKED) != 0 and des_a == arr_work[i]:
								des_a = arr_home[i]
							if des_a == cur:
								_static_occ[cur] += 1
								if at_work_a:
									_static_staff[cur] += 1
							else:
								dyn_arr[write_idx] = i
								write_idx += 1
			else:
				arr_occ[cur] += 1
				var at_work_s := cur == arr_work[i] and arr_griev[i] < 82.0 and (arr_flags[i] & BADGE_REVOKED) == 0
				if at_work_s:
					arr_staff[cur] += 1
				if arr_porter[i] == 1:
					var desired_p := cur
					var revoked_p := (arr_flags[i] & BADGE_REVOKED) != 0
					if porter_bias == 3:
						desired_p = arr_home[i]
					elif not revoked_p and porter_can_roam:
						var pick := porter_pool[raw_rng.randi_range(0, porter_pool_len - 1)]
						if pick == cur:
							pick = porter_pool[(raw_rng.randi_range(1, porter_pool_len - 1)) % porter_pool_len]
						desired_p = pick
					if desired_p != cur and room_locked[cur] == 0 and room_locked[desired_p] == 0:
						arr_tgt[i] = desired_p
						arr_prog[i] = 0.0
					dyn_arr[write_idx] = i
					write_idx += 1
				else:
					var sg_s := arr_shift[i]
					var stg_s := s0_stage if sg_s == 0 else (s1_stage if sg_s == 1 else s2_stage)
					var des_s := arr_work[i] if stg_s == 0 else (arr_cant[i] if stg_s == 1 else arr_home[i])
					if (arr_flags[i] & BADGE_REVOKED) != 0 and des_s == arr_work[i]:
						des_s = arr_home[i]
					if des_s != cur and room_locked[cur] == 0 and room_locked[des_s] == 0:
						arr_tgt[i] = des_s
						arr_prog[i] = 0.0
						dyn_arr[write_idx] = i
						write_idx += 1
					else:
						_static_occ[cur] += 1
						if at_work_s:
							_static_staff[cur] += 1
		if write_idx < dyn_n:
			dyn_arr.resize(write_idx)
		_dynamic_ids = dyn_arr

	# Pass 2: 4-cohort staggered wellbeing, grievance & stratum stats (300 citizens/tick = 1.25 Hz each)
	for i in range(cohort, count, 4):
		var cur := arr_cur[i]
		var prev_g := arr_griev[i]
		var g_val := prev_g
		var revoked := (arr_flags[i] & BADGE_REVOKED) != 0
		var st := arr_strat[i]
		var h_val := arr_health[i]
		var m_val := arr_morale[i]
		var t_val := arr_trust[i]
		var local_stress := arr_rstress[cur]
		var g_delta := 0.0
		if not has_rbias:
			h_val += h_balanced_delta
			g_delta = local_stress * dt4 + g_balanced_common
			var crew_overtime := 0.0
			if overtime_grievance_rate > 0.0:
				if arr_porter[i] == 1 or arr_dept[i] == DEPT_ENGINEERING:
					crew_overtime = overtime_grievance_rate
				elif st == STRATUM_DEEP:
					crew_overtime = overtime_grievance_rate * 0.35
				g_delta += crew_overtime * dt4
			if revoked:
				g_delta += 14.0 * dt4
			elif local_stress < 1.0 and quiet_water and quiet_ration and crew_overtime <= 0.1:
				g_delta -= 5.5 * dt4
		else:
			var local_ration_pain := ration_shortage
			if ration_bias == 1:
				if st == STRATUM_CROWN:
					local_ration_pain *= 0.35
					m_val += dt4 * 3.0
				elif st == STRATUM_DEEP:
					local_ration_pain += 0.28
			else:
				if st == STRATUM_DEEP:
					local_ration_pain *= 0.35
					m_val += dt4 * 3.0
				elif st == STRATUM_CROWN:
					local_ration_pain += 0.25
			h_val += (base_h_water - local_ration_pain * 7.0) * dt4
			g_delta = (local_stress + base_g_water + local_ration_pain * 18.0) * dt4
			if revoked:
				g_delta += 14.0 * dt4
			elif local_stress < 1.0 and quiet_water and local_ration_pain < 0.08:
				g_delta -= 5.5 * dt4

		if h_val < 10.0:
			h_val = 10.0
		elif h_val > 100.0:
			h_val = 100.0

		g_val += g_delta
		if g_val < 0.0:
			g_val = 0.0
		elif g_val > 100.0:
			g_val = 100.0

		var m_target := h_val * 0.48 + (100.0 - g_val) * 0.52
		if m_target < 5.0:
			m_target = 5.0
		elif m_target > 100.0:
			m_target = 100.0
		m_val += (m_target - m_val) * m_lerp

		var t_target := base_t_target - (35.0 if revoked else 0.0)
		if t_target < 5.0:
			t_target = 5.0
		elif t_target > 95.0:
			t_target = 95.0
		t_val += (t_target - t_val) * t_lerp

		if has_frame_rumor and arr_rumor[i] != active_frame_rumor and raw_rng.randf() < frame_prob:
			arr_rumor[i] = active_frame_rumor
		elif room_hazard[cur] == 1:
			arr_rumor[i] = 7
		elif high_susp and raw_rng.randf() < susp_prob:
			arr_rumor[i] = 6
		elif water_rumor_active and raw_rng.randf() < water_prob:
			arr_rumor[i] = 1

		arr_health[i] = h_val
		arr_morale[i] = m_val
		arr_griev[i] = g_val
		arr_trust[i] = t_val
		if (prev_g < 82.0) != (g_val < 82.0):
			_shift_settled = false
		sum_health += h_val
		sum_morale += m_val
		sum_grievance += g_val
		sum_trust += t_val
		if st == 0:
			st_g0 += g_val
			st_c0 += 1
		elif st == 1:
			st_g1 += g_val
			st_c1 += 1
		else:
			st_g2 += g_val
			st_c2 += 1
		if arr_roles[i] == ROLE_NONE and not revoked:
			if t_val < min_t_val:
				min_t_val = t_val
				min_t_id = i
			if g_val > best_g_val:
				best_g_val = g_val
				best_g_id = i

	# Exact per-room grievance sum (branchless tight loop; honors immediate out-of-band grievance edits!)
	for i_g in range(count):
		arr_gsum[arr_cur[i_g]] += arr_griev[i_g]

	_coh_h[cohort] = sum_health
	_coh_m[cohort] = sum_morale
	_coh_t[cohort] = sum_trust
	_coh_g[cohort] = sum_grievance
	_coh_stg0[cohort] = st_g0
	_coh_stg1[cohort] = st_g1
	_coh_stg2[cohort] = st_g2
	_coh_stc0[cohort] = st_c0
	_coh_stc1[cohort] = st_c1
	_coh_stc2[cohort] = st_c2
	_min_t_id_p[cohort] = min_t_id
	_min_t_val_p[cohort] = min_t_val
	_max_g_id_p[cohort] = best_g_id
	_max_g_val_p[cohort] = best_g_val

	var inv_n := 1.0 / float(maxi(count, 1))
	avg_health = (_coh_h[0] + _coh_h[1] + _coh_h[2] + _coh_h[3]) * inv_n
	avg_morale = (_coh_m[0] + _coh_m[1] + _coh_m[2] + _coh_m[3]) * inv_n
	avg_grievance = (_coh_g[0] + _coh_g[1] + _coh_g[2] + _coh_g[3]) * inv_n
	avg_trust_in_it = (_coh_t[0] + _coh_t[1] + _coh_t[2] + _coh_t[3]) * inv_n
	stratum_grievance[0] = (_coh_stg0[0] + _coh_stg0[1] + _coh_stg0[2] + _coh_stg0[3]) / float(maxi(_coh_stc0[0] + _coh_stc0[1] + _coh_stc0[2] + _coh_stc0[3], 1))
	stratum_grievance[1] = (_coh_stg1[0] + _coh_stg1[1] + _coh_stg1[2] + _coh_stg1[3]) / float(maxi(_coh_stc1[0] + _coh_stc1[1] + _coh_stc1[2] + _coh_stc1[3], 1))
	stratum_grievance[2] = (_coh_stg2[0] + _coh_stg2[1] + _coh_stg2[2] + _coh_stg2[3]) / float(maxi(_coh_stc2[0] + _coh_stc2[1] + _coh_stc2[2] + _coh_stc2[3], 1))
	var best_g := -1.0
	var best_gid := -1
	var best_t := 101.0
	var best_tid := -1
	for c_idx in range(4):
		if _max_g_val_p[c_idx] > best_g:
			best_g = _max_g_val_p[c_idx]
			best_gid = _max_g_id_p[c_idx]
		if _min_t_val_p[c_idx] < best_t:
			best_t = _min_t_val_p[c_idx]
			best_tid = _min_t_id_p[c_idx]
	max_unflagged_grievance_id = best_gid
	max_unflagged_grievance = best_g
	min_unflagged_trust_id = best_tid
	min_unflagged_trust = best_t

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
	_coh_ready = false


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
	_coh_ready = false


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
	if replaced > 0:
		_coh_ready = false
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
	_coh_ready = false
	return (badge_flags[idx] & BADGE_REVOKED) != 0


func apply_grievance_shift(delta: float, target_stratum: int = -1) -> void:
	for i in range(count):
		if target_stratum >= 0 and stratum[i] != target_stratum:
			continue
		grievance[i] = clampf(grievance[i] + delta, 0.0, 100.0)
	_coh_ready = false


func apply_room_grievance_shift(room_id: String, delta: float) -> void:
	var ridx := int(room_id_to_idx.get(room_id, -1))
	if ridx < 0:
		return
	for i in range(count):
		if current_room_idx[i] == ridx or work_room_idx[i] == ridx:
			grievance[i] = clampf(grievance[i] + delta, 0.0, 100.0)
	_coh_ready = false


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
	active_job_id.resize(n)
	carrying_item_code.resize(n)
	carrying_qty.resize(n)
	active_job_id.fill(-1)
	carrying_item_code.fill(0)
	carrying_qty.fill(0)


static func item_id_to_code(item_id: String) -> int:
	var idx := ITEM_CODE_TO_ID.find(item_id)
	return idx if idx > 0 else 0


static func item_code_to_id(code: int) -> String:
	if code > 0 and code < ITEM_CODE_TO_ID.size():
		return ITEM_CODE_TO_ID[code]
	return ""


static func item_display_name(item_id: String) -> String:
	return str(ITEM_DISPLAY_NAMES.get(item_id, item_id))


func set_worker_destination(dweller_id: int, room_id: String) -> bool:
	if dweller_id < 0 or dweller_id >= count or not room_id_to_idx.has(room_id):
		return false
	var ridx := int(room_id_to_idx[room_id])
	if current_room_idx[dweller_id] == ridx:
		target_room_idx[dweller_id] = ridx
		travel_progress[dweller_id] = 1.0
		return true
	if target_room_idx[dweller_id] != ridx:
		target_room_idx[dweller_id] = ridx
		travel_progress[dweller_id] = 0.0
	return true


func get_worker_room_id(dweller_id: int) -> String:
	if dweller_id < 0 or dweller_id >= count:
		return ""
	var ridx := current_room_idx[dweller_id]
	return room_ids[ridx] if ridx >= 0 and ridx < room_ids.size() else ""


func rebuild_systemic_porter_pools(rooms_dict: Dictionary) -> void:
	## Deterministic semantic porter-pool rebuild for SaveManager v2 blueprint restoration.
	if room_ids.is_empty():
		return
	_build_porter_pools(rooms_dict)
	_room_stress_buf.resize(room_ids.size())


func _room_tags(rd: Dictionary) -> Array:
	var t: Variant = rd.get("tags", [])
	if t is Array and not (t as Array).is_empty():
		return t as Array
	return BlueprintSchema._infer_legacy_tags(rd)


func _first_idx_by_tag(rooms_dict: Dictionary, tag: String, fallback: int) -> int:
	for r_i in range(room_ids.size()):
		if tag in _room_tags(rooms_dict.get(room_ids[r_i], {})):
			return r_i
	return fallback


func _idxs_by_tags(rooms_dict: Dictionary, tags: Array[String]) -> Array[int]:
	var out: Array[int] = []
	var seen: Dictionary = {}
	for t in tags:
		for r_i in range(room_ids.size()):
			if seen.has(r_i):
				continue
			var rtags := _room_tags(rooms_dict.get(room_ids[r_i], {}))
			if t in rtags:
				seen[r_i] = true
				out.append(r_i)
	return out


func _build_porter_pools(rooms_dict: Dictionary = {}) -> void:
	var n_rooms := room_ids.size()
	var parts_arr := _idxs_by_tags(rooms_dict, ["porter_hub", "supply_warehouse", "water_reservoir", "engineering_shop", "foundry", "power_gen"])
	var rat_arr := _idxs_by_tags(rooms_dict, ["porter_hub", "agro_farm", "crown_cafeteria", "mid_canteen", "deep_mess"])
	var all_arr := _idxs_by_tags(rooms_dict, ["crown_cafeteria", "mid_canteen", "porter_hub", "supply_warehouse", "agro_farm", "water_reservoir", "deep_mess", "engineering_shop", "power_gen"])
	if parts_arr.size() < 2:
		parts_arr.clear()
		for r_i in range(n_rooms):
			if not ("housing" in _room_tags(rooms_dict.get(room_ids[r_i], {}))):
				parts_arr.append(r_i)
	if rat_arr.size() < 2:
		rat_arr = _idxs_by_tags(rooms_dict, ["housing", "supply_warehouse", "porter_hub", "canteen"])
	if all_arr.size() < 2:
		all_arr.clear()
		for r_i in range(n_rooms):
			all_arr.append(r_i)
	_porter_stops_parts = PackedInt32Array(parts_arr)
	_porter_stops_rations = PackedInt32Array(rat_arr)
	_porter_stops_all = PackedInt32Array(all_arr)
	_room_is_parts_stop.resize(n_rooms)
	_room_is_ration_stop.resize(n_rooms)
	_room_is_parts_stop.fill(0)
	_room_is_ration_stop.fill(0)
	for x in _porter_stops_parts:
		if x >= 0 and x < n_rooms:
			_room_is_parts_stop[x] = 1
	for x in _porter_stops_rations:
		if x >= 0 and x < n_rooms:
			_room_is_ration_stop[x] = 1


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
	var n_rooms := room_ids.size()
	room_occupant_counts.resize(n_rooms)
	room_staff_counts.resize(n_rooms)
	room_grievance_sum.resize(n_rooms)
	room_occupant_counts.fill(0)
	room_staff_counts.fill(0)
	room_grievance_sum.fill(0.0)
	_coh_h.fill(0.0)
	_coh_m.fill(0.0)
	_coh_t.fill(0.0)
	_coh_g.fill(0.0)
	_coh_stg0.fill(0.0)
	_coh_stg1.fill(0.0)
	_coh_stg2.fill(0.0)
	_coh_stc0.fill(0)
	_coh_stc1.fill(0)
	_coh_stc2.fill(0)
	_max_g_id_p.fill(-1)
	_max_g_val_p.fill(-1.0)
	_min_t_id_p.fill(-1)
	_min_t_val_p.fill(101.0)

	for i in range(count):
		var p := i & 3
		var cur := current_room_idx[i]
		var g := grievance[i]
		var revoked := (badge_flags[i] & BADGE_REVOKED) != 0
		room_occupant_counts[cur] += 1
		room_grievance_sum[cur] += g
		if cur == work_room_idx[i] and cur == target_room_idx[i] and not revoked and g < 82.0:
			room_staff_counts[cur] += 1
		_coh_h[p] += health[i]
		_coh_m[p] += morale[i]
		var t := trust_in_it[i]
		_coh_t[p] += t
		_coh_g[p] += g
		var st := stratum[i]
		if st == 0:
			_coh_stg0[p] += g
			_coh_stc0[p] += 1
		elif st == 1:
			_coh_stg1[p] += g
			_coh_stc1[p] += 1
		else:
			_coh_stg2[p] += g
			_coh_stc2[p] += 1
		if role_flags[i] == ROLE_NONE and not revoked:
			if g > _max_g_val_p[p]:
				_max_g_val_p[p] = g
				_max_g_id_p[p] = i
			if t < _min_t_val_p[p]:
				_min_t_val_p[p] = t
				_min_t_id_p[p] = i
	var inv := 1.0 / float(maxi(count, 1))
	avg_health = (_coh_h[0] + _coh_h[1] + _coh_h[2] + _coh_h[3]) * inv
	avg_morale = (_coh_m[0] + _coh_m[1] + _coh_m[2] + _coh_m[3]) * inv
	avg_grievance = (_coh_g[0] + _coh_g[1] + _coh_g[2] + _coh_g[3]) * inv
	avg_trust_in_it = (_coh_t[0] + _coh_t[1] + _coh_t[2] + _coh_t[3]) * inv
	stratum_grievance[0] = (_coh_stg0[0] + _coh_stg0[1] + _coh_stg0[2] + _coh_stg0[3]) / float(maxi(_coh_stc0[0] + _coh_stc0[1] + _coh_stc0[2] + _coh_stc0[3], 1))
	stratum_grievance[1] = (_coh_stg1[0] + _coh_stg1[1] + _coh_stg1[2] + _coh_stg1[3]) / float(maxi(_coh_stc1[0] + _coh_stc1[1] + _coh_stc1[2] + _coh_stc1[3], 1))
	stratum_grievance[2] = (_coh_stg2[0] + _coh_stg2[1] + _coh_stg2[2] + _coh_stg2[3]) / float(maxi(_coh_stc2[0] + _coh_stc2[1] + _coh_stc2[2] + _coh_stc2[3], 1))
	var best_g := -1.0
	var best_gid := -1
	var best_t := 101.0
	var best_tid := -1
	for c_idx in range(4):
		if _max_g_val_p[c_idx] > best_g:
			best_g = _max_g_val_p[c_idx]
			best_gid = _max_g_id_p[c_idx]
		if _min_t_val_p[c_idx] < best_t:
			best_t = _min_t_val_p[c_idx]
			best_tid = _min_t_id_p[c_idx]
	max_unflagged_grievance_id = best_gid
	max_unflagged_grievance = best_g
	min_unflagged_trust_id = best_tid
	min_unflagged_trust = best_t
	_shift_settled = false
	_last_shift_key = -1
	_last_locked_sig = -1
	_coh_ready = true
