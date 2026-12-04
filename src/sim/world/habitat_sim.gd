class_name HabitatSim
extends RefCounted
## Thick-Rooms infrastructure, 5-resource economy, and 3-pressure causality engine (<= 4 links).
## Wear -> Output drop -> Localized brownouts/shortages -> Dweller grievance -> Unrest.

const BIAS_BALANCED := 0
const BIAS_A := 1 # Ration: Favor Crown | Porter: Prioritize Parts | Maint: Protect Generator/IT
const BIAS_B := 2 # Ration: Favor Deep  | Porter: Prioritize Rations | Maint: Protect Water/Air
const BIAS_REST := 3 # Porter only: Stand-down shift rotation on Spine to recover fatigue
const TIER_RESTORE_COMPUTE := 2.0
const OVERCLOCK_TOGGLE_COMPUTE := 2.0

const OUTCOME_ACTIVE := "active"
const OUTCOME_VICTORY := "campaign_victory"
const OUTCOME_COLLAPSE := "habitat_collapse"
const OUTCOME_REBELLION := "open_rebellion"
const OUTCOME_PURGED := "it_purged"

# 5 Core Resources
var power_output_mw: float = 108.0
var power_demand_mw: float = 96.0
var water_air_pct: float = 92.0
var rations_pct: float = 88.0
var spare_parts: float = 18.0
var max_parts: float = 60.0
var it_compute: float = 82.0
var max_compute: float = 100.0

# 3 Global Pressures
var habitat_integrity: float = 94.0
var civil_unrest: float = 16.0
var it_suspicion: float = 10.0
var outcome: String = OUTCOME_ACTIVE

# Algorithmic Biases (persistent player policy weights)
var ration_bias: int = BIAS_BALANCED
var porter_bias: int = BIAS_BALANCED
var maintenance_bias: int = BIAS_BALANCED

# Machine state per thick room: room_id -> Dictionary
var machines: Dictionary = {}
var _cfg_res: Dictionary = {}
var _cfg_press: Dictionary = {}
var _repair_accumulator: float = 0.0
var _warned_machines: Dictionary = {} # room_id -> bool to prevent alert spam

# Sprint 5B: Spine Logistics, Sub-Sector Tier Breakers & IT Core Overclock
var spine_congestion_pct: float = 0.0
var porter_fatigue_pct: float = 0.0
var tier_breakers_cut: Dictionary = {} # tier_key -> bool
var it_overclock_enabled: bool = false
var overclock_active_now: bool = false
var last_compute_regen: float = 0.0
var last_susp_delta: float = 0.0
var _cfg_5b: Dictionary = {}

# Dynamic priority order for automatic load-shedding brownouts (built from room tags in configure())
var _load_shed_order: Array[String] = []
var _it_core_room_id: String = ""
var _power_gen_room_id: String = ""
var _deep_mess_room_id: String = ""
var _locked_init_rooms: Dictionary = {}


func configure(balance_cfg: Dictionary, rooms: Dictionary) -> void:
	_cfg_res = balance_cfg.get("resources", {})
	_cfg_press = balance_cfg.get("pressures", {})
	_cfg_5b = balance_cfg.get("sprint5b", {})
	_build_semantic_room_refs(rooms)

	spare_parts = float(_cfg_res.get("starting_parts", 18.0))
	max_parts = float(_cfg_res.get("max_parts", 60.0))
	water_air_pct = float(_cfg_res.get("starting_water_air", 92.0))
	rations_pct = float(_cfg_res.get("starting_rations", 88.0))
	it_compute = float(_cfg_res.get("starting_compute", 82.0))
	max_compute = float(_cfg_res.get("max_compute", 100.0))

	habitat_integrity = float(_cfg_press.get("starting_habitat", 94.0))
	civil_unrest = float(_cfg_press.get("starting_unrest", 16.0))
	it_suspicion = float(_cfg_press.get("starting_suspicion", 10.0))
	outcome = OUTCOME_ACTIVE
	ration_bias = BIAS_BALANCED
	porter_bias = BIAS_BALANCED
	maintenance_bias = BIAS_BALANCED
	_repair_accumulator = 0.0
	_warned_machines.clear()
	spine_congestion_pct = 0.0
	porter_fatigue_pct = 0.0
	tier_breakers_cut.clear()
	it_overclock_enabled = false
	overclock_active_now = false
	last_compute_regen = float(_cfg_res.get("compute_regen_per_cycle", 34.0))
	last_susp_delta = 0.0

	machines.clear()
	var m_defs: Dictionary = balance_cfg.get("machines", {})
	for rid in m_defs.keys():
		if not rooms.has(rid):
			continue
		var d: Dictionary = m_defs[rid]
		machines[rid] = {
			"room_id": rid,
			"role": str(d.get("role", "utility")),
			"max_output": float(d.get("max_output", 100.0)),
			"wear": float(d.get("initial_wear", 25.0)),
			"wear_per_cycle": float(d.get("wear_per_cycle", 3.0)),
			"staff_needed": int(d.get("staff_needed", 12)),
			"efficiency": 1.0,
		}


func get_tier_blackout_rooms() -> Dictionary:
	var out: Dictionary = {}
	var tiers: Dictionary = _cfg_5b.get("tier_breakers", {}).get("tiers", {})
	for tkey in tier_breakers_cut:
		if not bool(tier_breakers_cut[tkey]):
			continue
		var spec: Dictionary = tiers.get(str(tkey), {})
		for rid in spec.get("rooms", []):
			out[str(rid)] = true
	return out


func toggle_tier_breaker(tier_key: String, rooms: Dictionary, alert_cb: Callable = Callable()) -> bool:
	var tb_cfg: Dictionary = _cfg_5b.get("tier_breakers", {})
	var tiers: Dictionary = tb_cfg.get("tiers", {})
	if not tiers.has(tier_key):
		return false
	var spec: Dictionary = tiers[tier_key]
	var is_cut := bool(tier_breakers_cut.get(tier_key, false))
	if not is_cut:
		var cost := float(tb_cfg.get("toggle_compute_cost", 4.0))
		if it_compute < cost:
			return false
		it_compute -= cost
		var susp_delta := float(tb_cfg.get("toggle_suspicion_delta", 2.0))
		it_suspicion = clampf(it_suspicion + susp_delta, 0.0, 100.0)
		tier_breakers_cut[tier_key] = true
		for rid in spec.get("rooms", []):
			var rkey := str(rid)
			if rooms.has(rkey):
				rooms[rkey]["power_state"] = WorldState.POWER_BLACKOUT
		if alert_cb.is_valid():
			alert_cb.call(
				"warn",
				"TIER SHED: %s" % str(spec.get("label", tier_key)),
				"Non-essential sub-sector breaker cut to save MW load (-%.0f CMP, +%.0f%% Susp)." % [cost, susp_delta],
				str(spec.get("rooms", [""])[0])
			)
		return true

	var restore_cost := float(tb_cfg.get("restore_compute_cost", TIER_RESTORE_COMPUTE))
	if it_compute < restore_cost:
		return false
	it_compute -= restore_cost
	tier_breakers_cut.erase(tier_key)
	for rid in spec.get("rooms", []):
		var rkey := str(rid)
		if rooms.has(rkey) and not bool(rooms[rkey].get("breaker_cut", false)):
			rooms[rkey]["power_state"] = WorldState.POWER_POWERED
	if alert_cb.is_valid():
		alert_cb.call(
			"info",
			"TIER RESTORED: %s" % str(spec.get("label", tier_key)),
			"Sub-sector breaker re-energized (-%.0f CMP)." % restore_cost,
			str(spec.get("rooms", [""])[0])
		)
	return true


func toggle_it_overclock(alert_cb: Callable = Callable()) -> bool:
	var oc_cfg: Dictionary = _cfg_5b.get("it_overclock", {})
	var cost := float(oc_cfg.get("toggle_compute_cost", OVERCLOCK_TOGGLE_COMPUTE))
	if it_compute < cost:
		return false
	it_compute -= cost
	it_overclock_enabled = not it_overclock_enabled
	if not it_overclock_enabled:
		overclock_active_now = false
	if alert_cb.is_valid():
		alert_cb.call(
			"warn" if it_overclock_enabled else "info",
			"IT CORE OVERCLOCK %s" % ("ARMED" if it_overclock_enabled else "DISENGAGED"),
			"Draws surplus grid MW (>= %.0f MW margin) for +35%% Compute throughput at elevated IT Core wear & Suspicion." % float(oc_cfg.get("min_surplus_mw", 6.0)) if it_overclock_enabled else "IT Core servers returned to nominal clock speed.",
			_it_core_room_id
		)
	return true


func _build_semantic_room_refs(rooms: Dictionary) -> void:
	_load_shed_order.clear()
	_it_core_room_id = ""
	_power_gen_room_id = ""
	_deep_mess_room_id = ""
	_locked_init_rooms.clear()

	var by_tag: Dictionary = {}
	for rid in rooms.keys():
		var r: Dictionary = rooms[rid]
		var tags: Array = r.get("tags", [])
		if tags.is_empty():
			tags = BlueprintSchema._infer_legacy_tags(r)
		for t in tags:
			var ts := str(t)
			if not by_tag.has(ts):
				by_tag[ts] = []
			(by_tag[ts] as Array).append(str(rid))
		if "locked_init" in tags or "legacy_vault" in tags or "sealed_vault" in tags:
			_locked_init_rooms[str(rid)] = true

	var first_tag := func(tag: String) -> String:
		var arr: Array = by_tag.get(tag, [])
		return str(arr[0]) if not arr.is_empty() else ""

	_it_core_room_id = first_tag.call("it_core")
	_power_gen_room_id = first_tag.call("power_gen")
	_deep_mess_room_id = first_tag.call("deep_mess")
	if _deep_mess_room_id.is_empty():
		_deep_mess_room_id = first_tag.call("canteen")

	# Canonical load-shed priority order derived purely from semantic tags (Deep dorms -> Mid habs -> Crown -> Critical)!
	var tag_groups: Array = [
		["hab_deep", false], ["deep_mess", false],
		["hab_mid", true], ["school", false], ["mid_canteen", false], ["supply_warehouse", false],
		["hab_crown", true], ["crown_cafeteria", false],
		["foundry", false], ["engineering_shop", false], ["agro_farm", false],
		["air_scrubber", false], ["water_reservoir", false], ["it_core", false],
	]
	var seen: Dictionary = {}
	for spec in tag_groups:
		var arr: Array = (by_tag.get(str(spec[0]), []) as Array).duplicate()
		if bool(spec[1]):
			arr.reverse()
		for r_id in arr:
			var rs := str(r_id)
			if not seen.has(rs):
				seen[rs] = true
				_load_shed_order.append(rs)


func step(
	cycle_dt: float,
	rooms: Dictionary,
	room_order: Array[String],
	dwellers: DwellerStore,
	heads: DepartmentHeads,
	porter_stats: Dictionary,
	alert_cb: Callable,
	wear_mult: float = 1.0,
	unrest_mult: float = 1.0,
	compute_mult: float = 1.0,
	it_core_wear_mult: float = 1.0,
	susp_mult: float = 1.0
) -> void:
	if outcome != OUTCOME_ACTIVE or cycle_dt <= 0.0:
		return

	# 1. Tick temporary room spoof/hazard timers & compute active room power demand
	var active_rooms := 0
	for rid in room_order:
		var r: Dictionary = rooms[rid]
		if float(r.get("spoof_mask_cycles", 0.0)) > 0.0:
			r["spoof_mask_cycles"] = maxf(0.0, float(r["spoof_mask_cycles"]) - cycle_dt)
		if float(r.get("fake_hazard_cycles", 0.0)) > 0.0:
			r["fake_hazard_cycles"] = maxf(0.0, float(r["fake_hazard_cycles"]) - cycle_dt)
		if float(r.get("repair_hold_cycles", 0.0)) > 0.0:
			r["repair_hold_cycles"] = maxf(0.0, float(r["repair_hold_cycles"]) - cycle_dt)
		if not bool(r.get("breaker_cut", false)):
			active_rooms += 1

	var tier_blackout_set := get_tier_blackout_rooms()
	for tb_rid in tier_blackout_set:
		if rooms.has(tb_rid) and not bool(rooms[tb_rid].get("breaker_cut", false)):
			active_rooms = maxi(0, active_rooms - 1)

	var base_dem := float(_cfg_res.get("base_power_demand_mw", 84.0))
	var per_room_dem := float(_cfg_res.get("power_demand_per_room_mw", 1.15))
	var cut_tier_count := 0
	for tkey in tier_breakers_cut:
		if bool(tier_breakers_cut[tkey]):
			cut_tier_count += 1
	var mw_per_tier := float(_cfg_5b.get("tier_breakers", {}).get("mw_shed_per_tier", 6.5))
	power_demand_mw = maxf(40.0, base_dem + float(active_rooms) * per_room_dem - float(cut_tier_count) * mw_per_tier)

	# 2. Machine Wear & Staffing -> Real Output Calculation
	var water_out := 0.0
	var air_out := 0.0
	var rations_out := 0.0
	var parts_rate := 0.0
	var it_eff := 1.0
	var gen_out := 0.0
	var unmasked_critical_faults := 0

	for rid in machines.keys():
		var m: Dictionary = machines[rid]
		var r: Dictionary = rooms[rid]
		var is_cut := bool(r.get("breaker_cut", false))
		var is_hazard := float(r.get("fake_hazard_cycles", 0.0)) > 0.0
		var is_masked := float(r.get("spoof_mask_cycles", 0.0)) > 0.0

		var staff := dwellers.get_room_staff_count(rid)
		var needed := maxi(int(m["staff_needed"]), 1)
		var staff_factor := clampf(0.45 + 0.55 * (float(staff) / float(needed)), 0.35, 1.15)
		var crisis_st := str(r.get("crisis_state", VaultAndCrises.CRISIS_NONE))
		if is_hazard:
			staff_factor *= 0.35 # Evacuated room operates at minimal skeleton automation
		elif crisis_st == VaultAndCrises.CRISIS_STRIKE:
			staff_factor *= 0.40 # Striking crews halt most shift output!
		elif crisis_st == VaultAndCrises.CRISIS_RIOT:
			staff_factor *= 0.20 # Rioting room suffers severe work stoppage

		# Wear ticks steadily when running (scaled gently by Act / Endless generational entropy)
		var wear_rate := float(m["wear_per_cycle"]) * wear_mult * (0.35 if is_cut else 1.0)
		if rid == _it_core_room_id:
			wear_rate *= it_core_wear_mult
		m["wear"] = clampf(float(m["wear"]) + wear_rate * cycle_dt, 0.0, 100.0)

		# Wear degrades efficiency smoothly above 35% wear
		var wear_val := float(m["wear"])
		var wear_factor := 1.0 if wear_val < 35.0 else clampf(1.0 - ((wear_val - 35.0) / 72.0), 0.12, 1.0)
		var eff := 0.0 if is_cut else (wear_factor * staff_factor)
		m["efficiency"] = eff

		var out_val := float(m["max_output"]) * eff
		match str(m["role"]):
			"power":
				gen_out += out_val
			"water":
				water_out += out_val
			"air":
				air_out += out_val
			"rations":
				rations_out += out_val
			"parts":
				parts_rate += out_val
			"compute":
				it_eff = eff

		# Emit crisp alert when a major machine crosses 70% critical wear
		if wear_val >= 70.0 and not is_masked:
			unmasked_critical_faults += 1
			if not _warned_machines.get(rid, false):
				_warned_machines[rid] = true
				alert_cb.call("critical", "CRITICAL WEAR: %s" % str(r["name"]), "Wear reached %d%% — output dropping across tiers." % int(round(wear_val)), rid)
		elif wear_val < 58.0:
			_warned_machines[rid] = false

	power_output_mw = gen_out

	# 3. Apply Power Grid Balance -> Real Visual Room Brownouts & Blackouts!
	var power_deficit := maxf(0.0, power_demand_mw - power_output_mw)
	var rooms_to_brownout := int(ceil(power_deficit / 4.2)) if power_deficit > 0.0 else 0
	var rooms_to_blackout := int(maxf(0.0, floor((power_deficit - 16.0) / 6.5))) if power_deficit > 16.0 else 0

	# Reset non-override rooms to powered, then shed load down priority list
	var shed_brown_set: Dictionary = {}
	var shed_black_set: Dictionary = {}
	if rooms_to_brownout > 0 or rooms_to_blackout > 0:
		for i in range(_load_shed_order.size()):
			var rid := _load_shed_order[i]
			if i < rooms_to_blackout:
				shed_black_set[rid] = true
			elif i < rooms_to_brownout:
				shed_brown_set[rid] = true

	var has_shed := not shed_brown_set.is_empty() or not shed_black_set.is_empty()
	for rid in room_order:
		var r: Dictionary = rooms[rid]
		var cs_r := str(r.get("crisis_state", ""))
		if bool(r.get("breaker_cut", false)):
			r["power_state"] = WorldState.POWER_BLACKOUT
		elif float(r.get("fake_hazard_cycles", 0.0)) > 0.0 or cs_r == VaultAndCrises.CRISIS_RIOT or cs_r == VaultAndCrises.CRISIS_RAID:
			r["power_state"] = WorldState.POWER_EMERGENCY
		elif has_shed and shed_black_set.has(rid):
			r["power_state"] = WorldState.POWER_BLACKOUT
		elif has_shed and shed_brown_set.has(rid):
			r["power_state"] = WorldState.POWER_BROWNOUT
		elif machines.has(rid) and float(machines[rid]["wear"]) >= 78.0 and float(r.get("spoof_mask_cycles", 0.0)) <= 0.0:
			r["power_state"] = WorldState.POWER_EMERGENCY
		else:
			r["power_state"] = WorldState.POWER_POWERED

	# 4. Update Water/Air, Rations, Spare Parts & IT Compute
	var grid_factor := clampf(power_output_mw / maxf(power_demand_mw, 1.0), 0.25, 1.0)
	var target_water_air := clampf(((water_out * 0.55) + (air_out * 0.45)) * grid_factor, 5.0, 100.0)
	water_air_pct = lerpf(water_air_pct, target_water_air, clampf(cycle_dt * 1.4, 0.0, 1.0))

	var log_cfg: Dictionary = _cfg_5b.get("spine_logistics", {})
	var commuters := float(porter_stats.get("spine_commuters", 0))
	var comm_scale := maxf(1.0, float(log_cfg.get("congestion_commuter_scale", 120.0)))
	var target_cong := clampf((commuters / comm_scale) * 100.0, 0.0, 100.0)
	spine_congestion_pct = lerpf(spine_congestion_pct, target_cong, clampf(cycle_dt * 1.6, 0.0, 1.0))
	if porter_bias == BIAS_REST:
		porter_fatigue_pct = clampf(porter_fatigue_pct - float(log_cfg.get("fatigue_rest_recovery_per_cycle", 18.0)) * cycle_dt, 0.0, 100.0)
	elif porter_bias == BIAS_A or porter_bias == BIAS_B:
		var fat_gain := float(log_cfg.get("fatigue_gain_per_cycle", 5.5)) * float(log_cfg.get("fatigue_bias_mult", 1.45)) * (0.6 + 0.8 * (spine_congestion_pct / 100.0))
		porter_fatigue_pct = clampf(porter_fatigue_pct + fat_gain * cycle_dt, 0.0, 100.0)
	else:
		porter_fatigue_pct = clampf(porter_fatigue_pct - float(log_cfg.get("fatigue_idle_recovery_per_cycle", 3.0)) * cycle_dt, 0.0, 100.0)

	var high_fatigue := porter_fatigue_pct >= float(log_cfg.get("high_fatigue_threshold", 65.0))
	var delivery_mult := (1.0 - float(log_cfg.get("fatigue_delivery_penalty", 0.35))) if high_fatigue else 1.0

	var porter_ration_bonus := float(porter_stats.get("porter_rations_deliveries", 0)) * 0.28 * delivery_mult
	var target_rations := clampf(rations_out * (0.75 + 0.25 * grid_factor) + porter_ration_bonus, 5.0, 100.0)
	rations_pct = lerpf(rations_pct, target_rations, clampf(cycle_dt * 1.2, 0.0, 1.0))

	var porter_parts_bonus := float(porter_stats.get("porter_parts_deliveries", 0)) * 0.045 * delivery_mult
	if porter_bias == BIAS_A: # Prioritize Parts
		porter_parts_bonus *= 1.45
	spare_parts = clampf(spare_parts + (parts_rate * cycle_dt) + porter_parts_bonus, 0.0, max_parts)

	var oc_cfg: Dictionary = _cfg_5b.get("it_overclock", {})
	var grid_margin_mw := power_output_mw - power_demand_mw
	overclock_active_now = it_overclock_enabled and (grid_margin_mw >= float(oc_cfg.get("min_surplus_mw", 6.0)))
	var oc_regen_mult := float(oc_cfg.get("compute_regen_mult", 1.35)) if overclock_active_now else 1.0
	if overclock_active_now and not _it_core_room_id.is_empty() and machines.has(_it_core_room_id):
		var it_m: Dictionary = machines[_it_core_room_id]
		var extra_wear := float(it_m.get("wear_per_cycle", 1.0)) * wear_mult * maxf(0.0, float(oc_cfg.get("it_core_wear_mult", 1.85)) - 1.0)
		it_m["wear"] = clampf(float(it_m.get("wear", 0.0)) + extra_wear * cycle_dt, 0.0, 100.0)

	var compute_regen := float(_cfg_res.get("compute_regen_per_cycle", 34.0)) * it_eff * grid_factor * oc_regen_mult * compute_mult
	last_compute_regen = compute_regen
	it_compute = clampf(it_compute + compute_regen * cycle_dt, 0.0, max_compute)

	# 5. Autonomous Engineering Maintenance Crews (Respects Wear, Parts, Spoofs & Bias!)
	_step_engineering_repairs(cycle_dt, rooms, heads, alert_cb)

	# 6. Compute the 3 Global Pressures (Habitat Integrity, Civil Unrest, IT Suspicion)
	var power_score := clampf((power_output_mw / maxf(power_demand_mw, 1.0)) * 100.0, 0.0, 100.0)
	var hab_target := power_score * 0.30 + water_air_pct * 0.30 + rations_pct * 0.20 + dwellers.avg_health * 0.20
	habitat_integrity = lerpf(habitat_integrity, hab_target, clampf(cycle_dt * 1.5, 0.0, 1.0))

	var unrest_target := clampf((dwellers.avg_grievance * 1.05 + float(unmasked_critical_faults) * 8.5) * unrest_mult, 0.0, 100.0)
	var unrest_rate := 1.15 if unrest_target > civil_unrest else 0.75
	civil_unrest = clampf(lerpf(civil_unrest, unrest_target, clampf(cycle_dt * unrest_rate, 0.0, 1.0)), 0.0, 100.0)

	# Suspicion decays slowly if quiet, ticks up gently if Algorithmic Biases are skewed
	var susp_decay := float(_cfg_press.get("suspicion_passive_decay_per_cycle", 2.4))
	var active_skews := (1 if ration_bias != BIAS_BALANCED else 0) + (1 if (porter_bias == BIAS_A or porter_bias == BIAS_B) else 0) + (1 if maintenance_bias != BIAS_BALANCED else 0)
	var skew_heat := float(active_skews) * 1.1
	# Locked doors & cut breakers keep generating active Suspicion heat while held!
	var locked_count := 0
	var cut_count := 0
	for rid in room_order:
		if bool(rooms[rid].get("door_locked", false)) and not _locked_init_rooms.has(rid):
			locked_count += 1
		if bool(rooms[rid].get("breaker_cut", false)):
			cut_count += 1
	var ongoing_override_heat := float(locked_count) * 2.2 + float(cut_count) * 1.6
	var oc_susp_rate := float(_cfg_5b.get("it_overclock", {}).get("suspicion_per_cycle", 1.8)) if overclock_active_now else 0.0
	var susp_delta := (skew_heat + ongoing_override_heat + oc_susp_rate) * susp_mult - susp_decay
	last_susp_delta = susp_delta
	it_suspicion = clampf(it_suspicion + susp_delta * cycle_dt, 0.0, 100.0)

	for tb_rid in tier_blackout_set:
		if rooms.has(tb_rid):
			rooms[tb_rid]["power_state"] = WorldState.POWER_BLACKOUT

	var tiers_cfg: Dictionary = _cfg_5b.get("tier_breakers", {}).get("tiers", {})
	for tkey in tier_breakers_cut:
		if not bool(tier_breakers_cut[tkey]):
			continue
		var spec: Dictionary = tiers_cfg.get(str(tkey), {})
		var dept := str(spec.get("dept", ""))
		if not dept.is_empty():
			heads.adjust_head(dept, float(spec.get("head_loyalty_per_cycle", -3.0)) * cycle_dt, 0.0)

	# 7. Update Department Head attitudes
	heads.step_attitudes(cycle_dt, it_suspicion, civil_unrest, water_air_pct, rations_pct, ration_bias, power_deficit)

	# 8. Check Crisp Failure Gates (Note: >=85% IT Suspicion triggers interactive Security Audit Raid in VaultAndCrises -> OUTCOME_PURGED at 100% raid breach!)
	if habitat_integrity <= 12.0:
		outcome = OUTCOME_COLLAPSE
		alert_cb.call("critical", "SILO LIFE SUPPORT COLLAPSE", "Habitat integrity failed catastrophically across all strata.", _power_gen_room_id)
	elif civil_unrest >= 100.0:
		outcome = OUTCOME_REBELLION
		alert_cb.call("critical", "OPEN REBELLION ON THE SPINE", "Unrest reached 100% — rioters stormed the upper landings.", _deep_mess_room_id)


func _step_engineering_repairs(cycle_dt: float, rooms: Dictionary, heads: DepartmentHeads, alert_cb: Callable) -> void:
	var repair_cadence := float(_cfg_res.get("repair_cadence_cycles", 0.58))
	if porter_bias == BIAS_A: # Prioritize Parts speeds up turnaround
		repair_cadence = float(_cfg_res.get("repair_cadence_parts_bias_cycles", 0.38))
	_repair_accumulator += cycle_dt
	if _repair_accumulator < repair_cadence:
		return
	_repair_accumulator -= repair_cadence

	var parts_cost := float(_cfg_res.get("parts_per_repair", 2.5))
	if spare_parts < parts_cost:
		heads.set_directive("engineering", "Stalled: waiting on Porters & Foundry for Spare Parts!")
		return

	# Pick highest priority visible (non-masked!) worn machine >= 42% wear
	var best_rid := ""
	var best_score := 0.0
	for rid in machines.keys():
		var m: Dictionary = machines[rid]
		var r: Dictionary = rooms[rid]
		if float(r.get("spoof_mask_cycles", 0.0)) > 0.0 or float(r.get("repair_hold_cycles", 0.0)) > 0.0:
			continue # Masked by IT Telemetry Spoof OR Engineering waiting on IT diagnostic clearance!
		var wear := float(m["wear"])
		if wear < 42.0:
			continue
		var score := wear
		var role := str(m["role"])
		if maintenance_bias == BIAS_A and (role == "power" or role == "compute"):
			score += 24.0
		elif maintenance_bias == BIAS_B and (role == "water" or role == "air"):
			score += 24.0
		if score > best_score:
			best_score = score
			best_rid = rid

	if best_rid.is_empty():
		heads.set_directive("engineering", "All visible machinery within nominal wear limits.")
		return

	var repair_amt := float(_cfg_res.get("repair_wear_amount", 28.0))
	spare_parts = maxf(0.0, spare_parts - parts_cost)
	machines[best_rid]["wear"] = maxf(8.0, float(machines[best_rid]["wear"]) - repair_amt)
	var r_name := str(rooms[best_rid].get("name", best_rid))
	heads.set_directive("engineering", "Crews serviced %s (-%d%% wear)." % [r_name, int(repair_amt)])
	alert_cb.call("info", "MAINTENANCE COMPLETED", "Engineering serviced %s using %.1f Spare Parts." % [r_name, parts_cost], best_rid)
