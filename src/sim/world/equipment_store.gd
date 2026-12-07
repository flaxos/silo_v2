class_name EquipmentStore
extends RefCounted
## Authoritative mutable runtime store for simulation-owned equipment & internal component slots (ADR-032).
## Zero SceneTree dependencies; deterministic iteration via equipment_order.

const STATE_OFF := "off"
const STATE_OPERATING := "operating"
const STATE_DEGRADED := "degraded"
const STATE_FAULTED := "faulted"
const STATE_REPAIRED := "repaired"

const COMP_NOMINAL := "nominal"
const COMP_DEGRADED := "degraded"
const COMP_FAILED := "failed"

const DEGRADED_HEALTH_THRESHOLD := 55.0
const FAILED_HEALTH_THRESHOLD := 15.0

const MAX_AUTO_RESETS_PER_EPISODE := 2
const AUTO_RESET_LOCKOUT_S := 36.0
const AUTO_RESET_CONTACTOR_WEAR_PCT := 14.0
const OVERTIME_REPAIR_MULT := 1.35
const HOT_SWAP_SPEED_MULT := 0.60

var catalog: EquipmentCatalog
var instances: Dictionary = {} # instance_id -> Dictionary
var order: Array[String] = []


func configure(blueprint: Dictionary, p_catalog: EquipmentCatalog) -> void:
	catalog = p_catalog if p_catalog != null else EquipmentCatalog.load_from_file()
	instances.clear()
	order.clear()

	for eq_raw in blueprint.get("equipment", []):
		if not (eq_raw is Dictionary):
			continue
		var ed := eq_raw as Dictionary
		var iid := str(ed.get("instance_id", ""))
		var def_id := str(ed.get("def_id", ""))
		if iid.is_empty() or not catalog.has_def(def_id):
			continue
		var eq_def := catalog.get_def(def_id)
		var init_st: Dictionary = ed.get("initial_state", {}) if ed.get("initial_state") is Dictionary else {}
		var init_comps: Dictionary = ed.get("initial_components", {}) if ed.get("initial_components") is Dictionary else {}

		var lp: Array = ed.get("local_pos", [0.0, 0.24])
		var lpos := Vector2(
			float(lp[0]) if lp.size() >= 1 else 0.0,
			float(lp[1]) if lp.size() >= 2 else 0.24
		)

		var comps: Dictionary = {}
		var comp_order: Array[String] = []
		for cdef_raw in eq_def.get("components", []):
			if not (cdef_raw is Dictionary):
				continue
			var cdef := cdef_raw as Dictionary
			var cid := str(cdef.get("id", ""))
			if cid.is_empty():
				continue
			var ov: Dictionary = init_comps.get(cid, {}) if init_comps.get(cid) is Dictionary else {}
			var h := clampf(float(ov.get("health", 100.0)), 0.0, 100.0)
			comps[cid] = {
				"id": cid,
				"name": str(cdef.get("name", cid)),
				"art_id": str(cdef.get("art_id", "")),
				"health": h,
				"wear_rate": float(cdef.get("wear_per_cycle", 1.5)),
				"repair_item": str(cdef.get("repair_item", "part_relay")),
				"repair_s": float(cdef.get("repair_s", 10.0)),
				"fault_state": _classify_comp_health(h),
				"symptom": (cdef.get("symptom", {}) as Dictionary).duplicate(true),
			}
			comp_order.append(cid)

		var prole := str(eq_def.get("power_role", "none"))
		var wrole := str(eq_def.get("water_role", "none"))
		var cis_cap := float(init_st.get("cistern_capacity_l", eq_def.get("cistern_capacity_l", 0.0)))
		var cis_init := float(init_st.get("cistern_stored_l", cis_cap * 0.80))
		var eq_label := str(ed.get("label", init_st.get("label", eq_def.get("name", iid))))
		instances[iid] = {
			"instance_id": iid,
			"def_id": def_id,
			"name": eq_label,
			"category": str(eq_def.get("category", "utility")),
			"owner_dept": str(eq_def.get("owner_dept", "engineering")),
			"asset_id": str(eq_def.get("asset_id", "")),
			"room_id": str(ed.get("room_id", "")),
			"local_pos": lpos,
			"power_role": prole,
			"data_role": str(eq_def.get("data_role", "none")),
			"water_role": wrole,
			"rated_supply_mw": float(init_st.get("rated_supply_mw", eq_def.get("rated_supply_mw", 0.0))),
			"base_demand_mw": float(init_st.get("power_demand_mw", eq_def.get("power_demand_mw", 0.0))),
			"air_scrub_output": float(init_st.get("air_scrub_output", eq_def.get("air_scrub_output", 0.0))),
			"rated_water_lpm": float(init_st.get("rated_water_lpm", eq_def.get("rated_water_lpm", 0.0))),
			"water_demand_lpm": float(init_st.get("water_demand_lpm", eq_def.get("water_demand_lpm", 0.0))),
			"cistern_capacity_l": cis_cap,
			"cistern_stored_l": clampf(cis_init, 0.0, maxf(cis_cap, 0.0)),
			"cistern_max_discharge_lpm": float(init_st.get("cistern_max_discharge_lpm", eq_def.get("cistern_max_discharge_lpm", 36.0))),
			"valve_open": bool(init_st.get("valve_open", true)),
			"water_ratio": 1.0 if wrole == "pump" else 0.0,
			"water_purity_pct": 100.0,
			"water_leaking": false,
			"heat_output_kw": float(init_st.get("heat_output_kw", eq_def.get("heat_output_kw", 0.0))),
			"cooling_kw": float(init_st.get("cooling_kw", eq_def.get("cooling_kw", 0.0))),
			"trip_rating_mw": float(init_st.get("trip_rating_mw", eq_def.get("trip_rating_mw", 24.0))),
			"trip_delay_s": float(init_st.get("trip_delay_s", eq_def.get("trip_delay_s", 3.0))),
			"isolated": bool(init_st.get("isolated", false)),
			"breaker_closed": bool(init_st.get("closed", true)),
			"breaker_tripped": bool(init_st.get("tripped", false)),
			"overload_timer_s": 0.0,
			"auto_reset_streak": 0,
			"auto_reset_lockout_s": 0.0,
			"active_swap": {},
			"last_load_mw": 0.0,
			"powered_ratio": 1.0 if prole == "generator" else 0.0,
			"operational_state": STATE_OPERATING,
			"repaired_pulse_s": 0.0,
			"worst_health": 100.0,
			"failed_comp_name": "",
			"components": comps,
			"component_order": comp_order,
		}
		order.append(iid)

	for iid in order:
		_refresh_operational_state(instances[iid])


func step(sim_dt: float, seconds_per_cycle: float, wear_mult: float = 1.0, rooms: Dictionary = {}) -> void:
	if sim_dt <= 0.0 or order.is_empty():
		return
	var cycle_dt := sim_dt / maxf(seconds_per_cycle, 1.0)
	for iid in order:
		var inst: Dictionary = instances[iid]
		var state_dirty := false
		if float(inst.get("auto_reset_lockout_s", 0.0)) > 0.0:
			var next_lock := maxf(0.0, float(inst["auto_reset_lockout_s"]) - sim_dt)
			inst["auto_reset_lockout_s"] = next_lock
			if next_lock <= 0.0:
				inst["auto_reset_streak"] = 0
		if float(inst["repaired_pulse_s"]) > 0.0:
			inst["repaired_pulse_s"] = maxf(0.0, float(inst["repaired_pulse_s"]) - sim_dt)
			state_dirty = true

		var prole := str(inst["power_role"])
		var is_active := (not bool(inst["isolated"])) and (
			prole == "generator"
			or prole == "none"
			or float(inst["powered_ratio"]) >= 0.45
		)
		if prole == "breaker" and (not bool(inst["breaker_closed"]) or bool(inst["breaker_tripped"])):
			is_active = false

		if is_active:
			var room_t := 22.0
			if not rooms.is_empty():
				var rvar: Variant = rooms.get(inst.get("room_id", ""))
				if rvar is Dictionary:
					room_t = float((rvar as Dictionary).get("temp_c", 22.0))
			var thermal_mult := 1.0 + clampf((room_t - 34.0) * 0.08, 0.0, 1.4) if room_t >= 36.0 else 1.0
			var comps: Dictionary = inst["components"]
			var worst_h := 100.0
			for cid in inst["component_order"]:
				var c: Dictionary = comps[cid]
				var cur_h := float(c["health"])
				var wr := float(c["wear_rate"])
				if wr > 0.0 and cur_h > 0.0:
					cur_h = clampf(cur_h - wr * cycle_dt * wear_mult * thermal_mult, 0.0, 100.0)
					c["health"] = cur_h
					var next_fs := _classify_comp_health(cur_h)
					if next_fs != str(c["fault_state"]):
						c["fault_state"] = next_fs
						state_dirty = true
				if cur_h < worst_h:
					worst_h = cur_h
			inst["worst_health"] = worst_h

		if state_dirty:
			_refresh_operational_state(inst)


func refresh_all_states() -> void:
	for iid in order:
		_refresh_operational_state(instances[iid])


func get_instance(iid: String) -> Dictionary:
	return instances.get(iid, {})


func has_open_circuit_fault(inst: Dictionary) -> bool:
	var comps: Dictionary = inst.get("components", {})
	for cid in inst.get("component_order", []):
		var c: Dictionary = comps[cid]
		if str(c["fault_state"]) == COMP_FAILED and bool((c.get("symptom", {}) as Dictionary).get("open_circuit", false)):
			return true
	return false


func is_breaker_conducting(iid: String) -> bool:
	if not instances.has(iid):
		return false
	var inst: Dictionary = instances[iid]
	if bool(inst["isolated"]) or has_open_circuit_fault(inst):
		return false
	if str(inst["power_role"]) == "breaker":
		return bool(inst["breaker_closed"]) and not bool(inst["breaker_tripped"])
	return true


func get_effective_supply_mw(iid: String) -> float:
	if not instances.has(iid):
		return 0.0
	var inst: Dictionary = instances[iid]
	if str(inst["power_role"]) != "generator" or bool(inst["isolated"]):
		return 0.0
	var supply := float(inst["rated_supply_mw"])
	var eff := _compute_output_efficiency(inst)
	return supply * eff


func get_effective_power_draw_mw(iid: String) -> float:
	if not instances.has(iid):
		return 0.0
	var inst: Dictionary = instances[iid]
	if bool(inst["isolated"]):
		return 0.0
	var prole := str(inst["power_role"])
	if prole == "generator" or prole == "none":
		return 0.0
	if prole == "breaker" and (not bool(inst["breaker_closed"]) or bool(inst["breaker_tripped"])):
		return 0.0
	var draw := float(inst["base_demand_mw"])
	var mult := 1.0
	var comps: Dictionary = inst["components"]
	for cid in inst["component_order"]:
		var c: Dictionary = comps[cid]
		var sym: Dictionary = c.get("symptom", {})
		var st := str(c["fault_state"])
		if st == COMP_FAILED:
			mult *= float(sym.get("power_draw_mult_failed", 1.0))
		elif st == COMP_DEGRADED and float(sym.get("power_draw_mult_failed", 1.0)) > 1.0:
			var excess := float(sym.get("power_draw_mult_failed", 1.0)) - 1.0
			mult *= (1.0 + excess * 0.35)
	return maxf(draw * mult, 0.0)


func get_effective_air_output(iid: String) -> float:
	if not instances.has(iid):
		return 0.0
	var inst: Dictionary = instances[iid]
	var base_air := float(inst["air_scrub_output"])
	if base_air <= 0.0 or bool(inst["isolated"]):
		return 0.0
	var p_ratio := float(inst["powered_ratio"])
	if p_ratio < 0.45:
		return 0.0
	return base_air * p_ratio * _compute_output_efficiency(inst)


func is_fluid_conducting(iid: String) -> bool:
	if not instances.has(iid):
		return false
	var inst: Dictionary = instances[iid]
	if bool(inst.get("isolated", false)):
		return false
	if str(inst.get("water_role", "none")) == "valve":
		return bool(inst.get("valve_open", true))
	return true


func get_effective_water_supply_lpm(iid: String) -> float:
	if not instances.has(iid):
		return 0.0
	var inst: Dictionary = instances[iid]
	if str(inst.get("water_role", "none")) != "pump" or bool(inst.get("isolated", false)):
		return 0.0
	var p_ratio := float(inst.get("powered_ratio", 0.0))
	if str(inst.get("power_role", "none")) != "none" and p_ratio < 0.45:
		return 0.0
	return float(inst.get("rated_water_lpm", 0.0)) * maxf(p_ratio, 0.45 if str(inst.get("power_role", "none")) == "none" else 0.0) * _compute_output_efficiency(inst)


func get_effective_water_demand_lpm(iid: String) -> float:
	if not instances.has(iid):
		return 0.0
	var inst: Dictionary = instances[iid]
	if bool(inst.get("isolated", false)):
		return 0.0
	var base := float(inst.get("water_demand_lpm", 0.0))
	if base <= 0.0:
		return 0.0
	if str(inst.get("power_role", "none")) == "consumer" and float(inst.get("powered_ratio", 0.0)) < 0.45:
		return 0.0
	return base


func get_water_leak_lpm(iid: String) -> float:
	if not instances.has(iid):
		return 0.0
	var inst: Dictionary = instances[iid]
	if bool(inst.get("isolated", false)) or str(inst.get("water_role", "none")) == "none":
		return 0.0
	var leak := 0.0
	var comps: Dictionary = inst["components"]
	for cid in inst["component_order"]:
		var c: Dictionary = comps[cid]
		var sym: Dictionary = c.get("symptom", {})
		var is_seal_leak := bool(sym.get("water_leak", false)) or (str(cid) == "impeller_seal" and str(inst.get("water_role", "none")) == "pump")
		if not is_seal_leak:
			continue
		var st := str(c["fault_state"])
		if st == COMP_FAILED:
			leak += FluidNetworkSim.FAILED_SEAL_LEAK_LPM
		elif st == COMP_DEGRADED:
			leak += FluidNetworkSim.DEGRADED_SEAL_LEAK_LPM
	return leak


func toggle_fluid_valve(iid: String) -> bool:
	if not instances.has(iid):
		return false
	var inst: Dictionary = instances[iid]
	if str(inst.get("water_role", "none")) != "valve":
		return false
	inst["valve_open"] = not bool(inst.get("valve_open", true))
	_refresh_operational_state(inst)
	return true


func get_effective_heat_output_kw(iid: String) -> float:
	if not instances.has(iid):
		return 0.0
	var inst: Dictionary = instances[iid]
	var base_h := float(inst.get("heat_output_kw", 0.0))
	if base_h <= 0.0 or bool(inst.get("isolated", false)):
		return 0.0
	var prole := str(inst.get("power_role", "none"))
	var active_scale := 1.0
	if prole == "consumer":
		var pr := float(inst.get("powered_ratio", 0.0))
		if pr < 0.45:
			return 0.0
		active_scale = pr
	elif prole == "generator":
		active_scale = maxf(0.35, _compute_output_efficiency(inst))
	var fault_mult := 1.35 if str(inst.get("operational_state", "")) == STATE_FAULTED else 1.0
	return base_h * active_scale * fault_mult


func get_effective_cooling_kw(iid: String) -> float:
	if not instances.has(iid):
		return 0.0
	var inst: Dictionary = instances[iid]
	var base_c := float(inst.get("cooling_kw", 0.0))
	if base_c <= 0.0 or bool(inst.get("isolated", false)):
		return 0.0
	var prole := str(inst.get("power_role", "none"))
	if prole == "consumer" and float(inst.get("powered_ratio", 0.0)) < 0.45:
		return 0.0
	var water_mult := 1.0
	if str(inst.get("water_role", "none")) in ["consumer", "valve"]:
		water_mult = 0.45 + 0.55 * clampf(float(inst.get("water_ratio", 0.0)), 0.0, 1.0)
	return base_c * water_mult * _compute_output_efficiency(inst)


func is_sensor_corrupted(iid: String) -> bool:
	if not instances.has(iid):
		return false
	var inst: Dictionary = instances[iid]
	var comps: Dictionary = inst["components"]
	for cid in inst["component_order"]:
		var c: Dictionary = comps[cid]
		if str(c["fault_state"]) == COMP_FAILED and bool((c.get("symptom", {}) as Dictionary).get("sensor_corrupt", false)):
			return true
	return false


func get_worst_component_health(iid: String) -> float:
	if not instances.has(iid):
		return 100.0
	var inst: Dictionary = instances[iid]
	if inst.has("worst_health"):
		return float(inst["worst_health"])
	var worst := 100.0
	var comps: Dictionary = inst["components"]
	for cid in inst["component_order"]:
		worst = minf(worst, float(comps[cid]["health"]))
	return worst


func toggle_breaker(iid: String, force_close: bool = false) -> bool:
	if not instances.has(iid):
		return false
	var inst: Dictionary = instances[iid]
	if str(inst["power_role"]) != "breaker":
		return false
	if force_close:
		if bool(inst["breaker_closed"]) and not bool(inst["breaker_tripped"]):
			return false
		inst["breaker_tripped"] = false
		inst["breaker_closed"] = true
		inst["overload_timer_s"] = 0.0
	elif bool(inst["breaker_tripped"]):
		inst["breaker_tripped"] = false
		inst["breaker_closed"] = true
		inst["overload_timer_s"] = 0.0
	else:
		inst["breaker_closed"] = not bool(inst["breaker_closed"])
		inst["overload_timer_s"] = 0.0
	_refresh_operational_state(inst)
	return true


func can_auto_reset_breaker(iid: String) -> bool:
	if not instances.has(iid):
		return false
	var inst: Dictionary = instances[iid]
	return float(inst.get("auto_reset_lockout_s", 0.0)) <= 0.0


func record_manual_breaker_reset(iid: String) -> void:
	if not instances.has(iid):
		return
	var inst: Dictionary = instances[iid]
	inst["auto_reset_streak"] = 0
	inst["auto_reset_lockout_s"] = 0.0


func apply_auto_reset_breaker(iid: String) -> Dictionary:
	## Enforces contactor thermal wear & streak lockout on Standing Policy Auto-Reset (V3-12).
	if not instances.has(iid):
		return {"ok": false, "locked_out": false, "error": "invalid_equipment"}
	var inst: Dictionary = instances[iid]
	if str(inst.get("power_role", "none")) != "breaker":
		return {"ok": false, "locked_out": false, "error": "not_breaker"}
	if float(inst.get("auto_reset_lockout_s", 0.0)) > 0.0:
		return {"ok": false, "locked_out": true, "lockout_s": float(inst["auto_reset_lockout_s"])}

	var streak := int(inst.get("auto_reset_streak", 0)) + 1
	inst["auto_reset_streak"] = streak
	damage_contactor_wear(iid, AUTO_RESET_CONTACTOR_WEAR_PCT)
	if streak >= MAX_AUTO_RESETS_PER_EPISODE:
		inst["auto_reset_lockout_s"] = AUTO_RESET_LOCKOUT_S
		_refresh_operational_state(inst)
		return {"ok": false, "locked_out": true, "lockout_s": AUTO_RESET_LOCKOUT_S, "streak": streak}

	var closed_ok := toggle_breaker(iid, true)
	return {"ok": closed_ok, "locked_out": false, "streak": streak}


func damage_contactor_wear(iid: String, wear_pct: float) -> void:
	if not instances.has(iid) or wear_pct <= 0.0:
		return
	var inst: Dictionary = instances[iid]
	var comps: Dictionary = inst.get("components", {})
	if comps.has("power_contactor"):
		var c: Dictionary = comps["power_contactor"]
		var nh := clampf(float(c.get("health", 100.0)) - wear_pct, 16.0, 100.0)
		c["health"] = nh
		c["fault_state"] = _classify_comp_health(nh)
		_refresh_operational_state(inst)


func decay_quiet_breaker_streaks() -> void:
	for iid in order:
		var inst: Dictionary = instances[iid]
		if str(inst.get("power_role", "none")) == "breaker" and not bool(inst.get("breaker_tripped", false)) and float(inst.get("auto_reset_lockout_s", 0.0)) <= 0.0:
			var st := int(inst.get("auto_reset_streak", 0))
			if st > 0:
				inst["auto_reset_streak"] = st - 1


func compute_swap_duration_s(iid: String, comp_id: String, mode: String = "lockout", overtime_fatigue: float = 0.0) -> float:
	## Scales EquipmentCatalog repair_s cleanly between Safe Lockout, faster Hot-Swap, and Crew Fatigue.
	var raw_s := 10.0
	if instances.has(iid):
		var comps: Dictionary = instances[iid].get("components", {})
		if comps.has(comp_id):
			raw_s = float((comps[comp_id] as Dictionary).get("repair_s", 10.0))
	var dur := clampf(raw_s * 0.50, 3.0, 9.0)
	if mode != "lockout":
		dur *= HOT_SWAP_SPEED_MULT
	if overtime_fatigue >= 65.0:
		dur *= OVERTIME_REPAIR_MULT
	return snappedf(maxf(dur, 1.8), 0.1)


func has_active_swap(iid: String) -> bool:
	if not instances.has(iid):
		return false
	var sw: Variant = instances[iid].get("active_swap", {})
	return sw is Dictionary and not (sw as Dictionary).is_empty()


func get_active_swap(iid: String) -> Dictionary:
	if not instances.has(iid):
		return {}
	var sw: Variant = instances[iid].get("active_swap", {})
	return sw as Dictionary if sw is Dictionary else {}


func start_active_swap(iid: String, comp_id: String, mode: String, duration_s: float, meta: Dictionary = {}) -> Dictionary:
	if not instances.has(iid):
		return {}
	var inst: Dictionary = instances[iid]
	var swap := {
		"eq_id": iid,
		"comp_id": comp_id,
		"mode": mode,
		"elapsed_s": 0.0,
		"duration_s": maxf(duration_s, 0.5),
		"consume_part": bool(meta.get("consume_part", true)),
		"part_id": str(meta.get("part_id", "")),
		"auto_unisolate": bool(meta.get("auto_unisolate", false)),
	}
	inst["active_swap"] = swap
	return swap


func step_active_swaps(sim_dt: float) -> Array[Dictionary]:
	var completed: Array[Dictionary] = []
	if sim_dt <= 0.0:
		return completed
	for iid in order:
		var inst: Dictionary = instances[iid]
		var sw_v: Variant = inst.get("active_swap", {})
		if not (sw_v is Dictionary) or (sw_v as Dictionary).is_empty():
			continue
		var sw := sw_v as Dictionary
		sw["elapsed_s"] = float(sw.get("elapsed_s", 0.0)) + sim_dt
		if float(sw["elapsed_s"]) >= float(sw.get("duration_s", 1.0)):
			completed.append(sw.duplicate(true))
			inst["active_swap"] = {}
	return completed


func set_isolated(iid: String, isolated_flag: bool) -> bool:
	if not instances.has(iid):
		return false
	var inst: Dictionary = instances[iid]
	inst["isolated"] = isolated_flag
	inst["overload_timer_s"] = 0.0
	_refresh_operational_state(inst)
	return true


func repair_component(iid: String, comp_id: String) -> bool:
	if not instances.has(iid):
		return false
	var inst: Dictionary = instances[iid]
	var comps: Dictionary = inst["components"]
	if not comps.has(comp_id):
		return false
	comps[comp_id]["health"] = 100.0
	comps[comp_id]["fault_state"] = COMP_NOMINAL
	inst["repaired_pulse_s"] = 3.0
	if comp_id == "power_contactor":
		record_manual_breaker_reset(iid)
	if bool(inst["breaker_tripped"]) and not has_open_circuit_fault(inst):
		inst["breaker_tripped"] = false
		inst["breaker_closed"] = true
		inst["overload_timer_s"] = 0.0
	_refresh_operational_state(inst)
	return true


func inject_component_health(iid: String, comp_id: String, health: float) -> bool:
	if not instances.has(iid):
		return false
	var inst: Dictionary = instances[iid]
	var comps: Dictionary = inst["components"]
	if not comps.has(comp_id):
		return false
	var h := clampf(health, 0.0, 100.0)
	comps[comp_id]["health"] = h
	comps[comp_id]["fault_state"] = _classify_comp_health(h)
	_refresh_operational_state(inst)
	return true


func get_diagnostic_gauges(iid: String) -> Dictionary:
	## Produces physical symptom gauges for the Chief Engineer Cutaway Workbench (ADR-033).
	## Deliberately exposes physical clues (draw spike, airflow drop, vibration, sensor drift)
	## rather than handing away the exact broken component ID!
	if not instances.has(iid):
		return {}
	var inst: Dictionary = instances[iid]
	var nominal_mw := float(inst["base_demand_mw"])
	var draw_mw := get_effective_power_draw_mw(iid)
	var eff := _compute_output_efficiency(inst)
	var p_ratio := float(inst["powered_ratio"])
	var isolated := bool(inst["isolated"])
	var sensor_bad := is_sensor_corrupted(iid)

	var draw_pct := (draw_mw / maxf(nominal_mw, 0.01) * 100.0) if nominal_mw > 0.01 else 0.0
	var output_pct := 0.0 if isolated else (eff * 100.0 if (p_ratio >= 0.45 or str(inst["power_role"]) in ["generator", "none"]) else 0.0)

	var vibration := "NOMINAL"
	var clues: Array[String] = []
	var comps: Dictionary = inst["components"]
	for cid in inst["component_order"]:
		var c: Dictionary = comps[cid]
		var st := str(c["fault_state"])
		var sym: Dictionary = c.get("symptom", {})
		if st == COMP_FAILED or st == COMP_DEGRADED:
			var draw_m := float(sym.get("power_draw_mult_failed", 1.0))
			var out_m := float(sym.get("output_mult_failed", 1.0))
			if draw_m > 1.05:
				vibration = "SEVERE" if st == COMP_FAILED else "ELEVATED"
				clues.append("Mechanical resistance: motor drawing +%.0f%% overload current while output choked to %.0f%%." % [(draw_m - 1.0) * 100.0, eff * 100.0])
			elif out_m <= 0.05 and not bool(sym.get("open_circuit", false)):
				vibration = "STALLED (0 RPM)"
				clues.append("Zero rotor torque / output dead despite line voltage.")
			elif bool(sym.get("open_circuit", false)):
				clues.append("Open internal circuit: contact continuity broken across terminal bus.")
			elif bool(sym.get("sensor_corrupt", false)):
				clues.append("Erratic telemetry readings (+/-45%% drift) while mechanical output stays steady.")
			elif out_m < 0.9:
				clues.append("Degraded output efficiency (%.0f%% rated)." % (eff * 100.0))

	if isolated:
		clues.push_front("LOCKOUT ENGAGED: unit safely de-energized for zero-arc component swap.")
	elif str(inst["power_role"]) == "consumer" and p_ratio < 0.45:
		clues.push_front("LINE UNPOWERED: upstream breaker open or tripped (safe to inspect; reset breaker after swap).")
	elif clues.is_empty():
		clues.append("All mechanical, electrical, and telemetry gauges within nominal tolerances.")

	return {
		"eq_id": iid,
		"name": str(inst["name"]),
		"operational_state": str(inst["operational_state"]),
		"isolated": isolated,
		"powered_ratio": p_ratio,
		"input_power_pct": p_ratio * 100.0,
		"nominal_draw_mw": nominal_mw,
		"actual_draw_mw": draw_mw,
		"draw_pct": draw_pct,
		"output_efficiency_pct": eff * 100.0,
		"live_output_pct": output_pct,
		"vibration": vibration,
		"telemetry_status": "DRIFT / CORRUPT" if sensor_bad else "CONSISTENT",
		"is_energized_live": (not isolated) and (p_ratio >= 0.45 or str(inst["power_role"]) == "generator"),
		"clues": clues,
	}


func _compute_output_efficiency(inst: Dictionary) -> float:
	var eff := 1.0
	var comps: Dictionary = inst["components"]
	for cid in inst["component_order"]:
		var c: Dictionary = comps[cid]
		var sym: Dictionary = c.get("symptom", {})
		var st := str(c["fault_state"])
		var fail_mult := float(sym.get("output_mult_failed", 1.0))
		if st == COMP_FAILED:
			eff *= fail_mult
		elif st == COMP_DEGRADED and fail_mult < 1.0:
			var h := float(c["health"])
			var t := clampf((h - FAILED_HEALTH_THRESHOLD) / (DEGRADED_HEALTH_THRESHOLD - FAILED_HEALTH_THRESHOLD), 0.0, 1.0)
			eff *= lerpf(maxf(fail_mult, 0.55), 1.0, t)
	return clampf(eff, 0.0, 1.0)


func _refresh_operational_state(inst: Dictionary) -> void:
	var has_failed := false
	var has_degraded := false
	var worst_h := 100.0
	var failed_name := ""
	var degraded_name := ""
	var comps: Dictionary = inst["components"]
	for cid in inst["component_order"]:
		var c: Dictionary = comps[cid]
		var h := float(c["health"])
		if h < worst_h:
			worst_h = h
		var st := str(c["fault_state"])
		if st == COMP_FAILED:
			has_failed = true
			if failed_name.is_empty():
				failed_name = str(c["name"])
		elif st == COMP_DEGRADED:
			has_degraded = true
			if degraded_name.is_empty():
				degraded_name = str(c["name"])
	inst["worst_health"] = worst_h
	inst["failed_comp_name"] = failed_name if not failed_name.is_empty() else degraded_name

	if bool(inst["isolated"]):
		inst["operational_state"] = STATE_OFF
		return
	if str(inst["power_role"]) == "breaker":
		if bool(inst["breaker_tripped"]) or has_open_circuit_fault(inst):
			inst["operational_state"] = STATE_FAULTED
			return
		if not bool(inst["breaker_closed"]):
			inst["operational_state"] = STATE_OFF
			return
	if has_failed:
		inst["operational_state"] = STATE_FAULTED
		return
	var prole := str(inst["power_role"])
	if prole == "consumer" and float(inst["powered_ratio"]) < 0.45:
		inst["operational_state"] = STATE_OFF
		return
	if float(inst["repaired_pulse_s"]) > 0.0:
		inst["operational_state"] = STATE_REPAIRED
		return
	if has_degraded or (prole == "consumer" and float(inst["powered_ratio"]) < 0.92):
		inst["operational_state"] = STATE_DEGRADED
		return
	inst["operational_state"] = STATE_OPERATING


static func _classify_comp_health(h: float) -> String:
	if h < FAILED_HEALTH_THRESHOLD:
		return COMP_FAILED
	if h < DEGRADED_HEALTH_THRESHOLD:
		return COMP_DEGRADED
	return COMP_NOMINAL


func to_dict() -> Dictionary:
	var inst_ser: Dictionary = {}
	for iid in order:
		var cp: Dictionary = (instances[iid] as Dictionary).duplicate(true)
		var lp: Vector2 = cp.get("local_pos", Vector2.ZERO)
		cp["local_pos"] = [lp.x, lp.y]
		inst_ser[iid] = cp
	return {
		"order": order.duplicate(),
		"instances": inst_ser,
	}


func from_dict(data: Dictionary) -> void:
	order.clear()
	instances.clear()
	var raw_insts: Dictionary = data.get("instances", {})
	for iid_raw in data.get("order", []):
		var iid := str(iid_raw)
		if not raw_insts.has(iid):
			continue
		var cp: Dictionary = (raw_insts[iid] as Dictionary).duplicate(true)
		var lp_raw: Variant = cp.get("local_pos", [0.0, 0.24])
		if lp_raw is Array and (lp_raw as Array).size() >= 2:
			cp["local_pos"] = Vector2(float((lp_raw as Array)[0]), float((lp_raw as Array)[1]))
		else:
			cp["local_pos"] = Vector2(0.0, 0.24)
		var co: Array[String] = []
		for cid in cp.get("component_order", []):
			co.append(str(cid))
		cp["component_order"] = co
		if not cp.has("auto_reset_streak"):
			cp["auto_reset_streak"] = 0
		if not cp.has("auto_reset_lockout_s"):
			cp["auto_reset_lockout_s"] = 0.0
		if not (cp.get("active_swap", {}) is Dictionary):
			cp["active_swap"] = {}
		elif not cp.has("active_swap"):
			cp["active_swap"] = {}
		instances[iid] = cp
		order.append(iid)
	refresh_all_states()
