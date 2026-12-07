class_name StandingPolicies
extends RefCounted
## V3-4 Chief Engineer Standing Maintenance Policies (anti-chore delegation, ADR-042).
## Opt-in autonomous policies that delegate repetitive hauling, routine wear repairs,
## and cleared-breaker resets to Engineering crews once the player masters the loop.
## Zero SceneTree dependencies; deterministic and persisted in SaveManager v2.

const POLICY_AUTO_HAUL := "auto_dispatch_hauls"
const POLICY_AUTO_REPAIR := "auto_routine_repairs"
const POLICY_AUTO_RESET := "auto_reset_cleared_breakers"

const CADENCE_S := 1.5
const HAUL_HEALTH_THRESHOLD := 59.0
const REPAIR_HEALTH_THRESHOLD := 57.0
const FATIGUE_PER_DISPATCH := 7.0
const FATIGUE_MULTI_POLICY_EXTRA := 2.0
const FATIGUE_COOL_OFF_PER_S := 4.5
const FATIGUE_COOL_ON_PER_S := 2.0
const FATIGUE_STRAIN_THRESHOLD := 65.0
const FATIGUE_EXHAUST_THRESHOLD := 90.0
const REST_COOLDOWN_S := 10.0

var auto_dispatch_hauls: bool = false
var auto_routine_repairs: bool = false
var auto_reset_cleared_breakers: bool = false
var actions_taken: int = 0
var crew_overtime_fatigue: float = 0.0
var rest_cooldown_s: float = 0.0
var last_action_text: String = "Manual control — toggle policies to automate routine upkeep."
var _accum_s: float = 0.0


func reset() -> void:
	auto_dispatch_hauls = false
	auto_routine_repairs = false
	auto_reset_cleared_breakers = false
	actions_taken = 0
	crew_overtime_fatigue = 0.0
	rest_cooldown_s = 0.0
	last_action_text = "Manual control — toggle policies to automate routine upkeep."
	_accum_s = 0.0


func set_policy(policy_id: String, enabled: bool) -> bool:
	match policy_id:
		POLICY_AUTO_HAUL:
			auto_dispatch_hauls = enabled
			last_action_text = "Auto-Haul Parts %s." % ("ENABLED" if enabled else "OFF")
			return true
		POLICY_AUTO_REPAIR:
			auto_routine_repairs = enabled
			last_action_text = "Auto-Repair Wear %s." % ("ENABLED" if enabled else "OFF")
			return true
		POLICY_AUTO_RESET:
			auto_reset_cleared_breakers = enabled
			last_action_text = "Auto-Reset Cleared Breakers %s." % ("ENABLED" if enabled else "OFF")
			return true
		_:
			return false


func get_policy(policy_id: String) -> bool:
	match policy_id:
		POLICY_AUTO_HAUL:
			return auto_dispatch_hauls
		POLICY_AUTO_REPAIR:
			return auto_routine_repairs
		POLICY_AUTO_RESET:
			return auto_reset_cleared_breakers
		_:
			return false


func get_enabled_count() -> int:
	return int(auto_dispatch_hauls) + int(auto_routine_repairs) + int(auto_reset_cleared_breakers)


func get_overtime_grievance_rate() -> float:
	if crew_overtime_fatigue < FATIGUE_STRAIN_THRESHOLD:
		return 0.0
	return clampf((crew_overtime_fatigue - FATIGUE_STRAIN_THRESHOLD) * 0.42, 0.0, 14.0)


func is_strained() -> bool:
	return crew_overtime_fatigue >= FATIGUE_STRAIN_THRESHOLD


func is_resting() -> bool:
	return rest_cooldown_s > 0.0


func _record_dispatch_fatigue() -> void:
	var gain := FATIGUE_PER_DISPATCH + (FATIGUE_MULTI_POLICY_EXTRA if get_enabled_count() >= 2 else 0.0)
	crew_overtime_fatigue = minf(100.0, crew_overtime_fatigue + gain)
	if crew_overtime_fatigue >= FATIGUE_EXHAUST_THRESHOLD:
		rest_cooldown_s = REST_COOLDOWN_S


func step(ws: WorldState, sim_dt: float) -> void:
	if ws == null or not ws.blueprint_mode or sim_dt <= 0.0:
		return
	var en_cnt := get_enabled_count()
	if rest_cooldown_s > 0.0:
		rest_cooldown_s = maxf(0.0, rest_cooldown_s - sim_dt)
		crew_overtime_fatigue = maxf(0.0, crew_overtime_fatigue - 4.5 * sim_dt)
		if rest_cooldown_s <= 0.0 and crew_overtime_fatigue > 55.0:
			crew_overtime_fatigue = 55.0
	elif en_cnt == 0:
		crew_overtime_fatigue = maxf(0.0, crew_overtime_fatigue - FATIGUE_COOL_OFF_PER_S * sim_dt)
		return
	else:
		var cool_rate := FATIGUE_COOL_ON_PER_S if ws.logistics.active_job_count == 0 else (FATIGUE_COOL_ON_PER_S * 0.35)
		crew_overtime_fatigue = maxf(0.0, crew_overtime_fatigue - cool_rate * sim_dt)

	if ws.active_role_id != KnowledgeStore.ROLE_ENG or en_cnt == 0:
		return

	var cadence := CADENCE_S * (2.0 if crew_overtime_fatigue >= FATIGUE_STRAIN_THRESHOLD else 1.0)
	_accum_s += sim_dt
	if _accum_s < cadence - 0.0001:
		return
	_accum_s = maxf(0.0, _accum_s - cadence)

	# 1. & 2. Auto-Haul & Auto-Repair pause briefly when Auto-Crew hits shift exhaustion cooldown!
	# Always service lowest-health / critical life-support & power hardware BEFORE routine benches!
	if rest_cooldown_s <= 0.0:
		var cand_list := _collect_sorted_wear_candidates(ws, maxf(HAUL_HEALTH_THRESHOLD, REPAIR_HEALTH_THRESHOLD))
		if auto_dispatch_hauls:
			for cand in cand_list:
				if float(cand["health"]) > HAUL_HEALTH_THRESHOLD:
					continue
				var part_id := str(cand["part_id"])
				if not bool(cand["critical"]) and ws.logistics.get_silo_available(part_id) <= 1:
					continue
				var rid := str(cand["room_id"])
				if ws.logistics.get_room_available(rid, part_id) < 1:
					var hres := ws.logistics.enqueue_haul_job(part_id, rid, "", "haul:%s:%s" % [part_id, rid])
					if bool(hres.get("ok", false)) and not bool(hres.get("dedup", false)):
						actions_taken += 1
						_record_dispatch_fatigue()
						last_action_text = "Auto-Haul%s: Porter sent with %s -> %s" % [
							" (OVERTIME)" if is_strained() else "",
							DwellerStore.item_display_name(part_id),
							str(ws.rooms.get(rid, {}).get("name", rid)),
						]
						return

		if auto_routine_repairs:
			for cand in cand_list:
				if float(cand["health"]) > REPAIR_HEALTH_THRESHOLD:
					continue
				var rid := str(cand["room_id"])
				var part_id := str(cand["part_id"])
				if ws.logistics.get_room_available(rid, part_id) >= 1:
					var rres := ws.logistics.enqueue_repair_job(ws, str(cand["eq_id"]), str(cand["comp_id"]), "lockout")
					if bool(rres.get("ok", false)) and not bool(rres.get("dedup", false)):
						actions_taken += 1
						_record_dispatch_fatigue()
						last_action_text = "Auto-Repair%s: Tech servicing %s (%s)" % [
							" (STRAIN)" if is_strained() else "",
							str(cand["eq_name"]),
							str(cand["comp_name"]),
						]
						return
	elif auto_dispatch_hauls or auto_routine_repairs:
		last_action_text = "Auto-Crew Resting (Shift Fatigue Recovery %.0fs) — manual Workbench available." % rest_cooldown_s

	# 3. Auto-reset tripped breakers & clear lockout on repaired healthy machinery (respecting thermal contactor lockouts)!
	if auto_reset_cleared_breakers:
		var meta := {"role_id": KnowledgeStore.ROLE_ENG, "authority": "role"}
		for bid in ws.power_net.tripped_breakers:
			if _is_breaker_subtree_clear(ws, bid):
				var binst := ws.equipment.get_instance(bid)
				var bname := str(binst.get("name", "Breaker"))
				if not ws.equipment.can_auto_reset_breaker(bid):
					var rem := float(binst.get("auto_reset_lockout_s", 0.0))
					last_action_text = "LOCKED OUT: %s contactor hot (%.0fs) — Manual Reset!" % [bname, rem]
					continue
				ws.command_bus.enqueue(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": bid, "force_close": true, "auto_policy_reset": true}, meta)
				actions_taken += 1
				crew_overtime_fatigue = minf(100.0, crew_overtime_fatigue + 5.0)
				last_action_text = "Auto-Reset: Re-energized cleared %s" % bname
				return
		if rest_cooldown_s <= 0.0:
			for iid in ws.equipment.order:
				var inst_i: Dictionary = ws.equipment.instances[iid]
				if str(inst_i.get("owner_dept", "engineering")) == "engineering" and bool(inst_i.get("isolated", false)) and not ws.equipment.has_active_swap(iid) and ws.equipment.get_worst_component_health(iid) >= EquipmentStore.DEGRADED_HEALTH_THRESHOLD:
					ws.command_bus.enqueue(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": iid, "isolated": false}, meta)
					actions_taken += 1
					last_action_text = "Auto-Reset: Cleared Lockout on %s" % str(inst_i["name"])
					return


func _collect_sorted_wear_candidates(ws: WorldState, threshold: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iid in ws.equipment.order:
		var inst: Dictionary = ws.equipment.instances[iid]
		if str(inst.get("owner_dept", "engineering")) != "engineering":
			continue
		var rid := str(inst["room_id"])
		var is_gen_or_brk := str(inst.get("power_role", "")) in ["generator", "breaker"]
		var is_crit_sys := float(inst.get("air_scrub_output", 0.0)) > 0.0 or is_gen_or_brk or str(inst.get("water_role", "")) == "pump"
		var comps: Dictionary = inst["components"]
		for cid in inst["component_order"]:
			var c: Dictionary = comps[cid]
			var h := float(c["health"])
			if h <= threshold:
				var prio := h - (35.0 if is_gen_or_brk else (25.0 if is_crit_sys else 0.0))
				out.append({
					"eq_id": iid,
					"room_id": rid,
					"eq_name": str(inst["name"]),
					"comp_id": str(cid),
					"comp_name": str(c["name"]),
					"part_id": str(c.get("repair_item", "part_relay")),
					"health": h,
					"critical": is_crit_sys,
					"prio": prio,
				})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["prio"]) < float(b["prio"])
	)
	return out


func _is_breaker_subtree_clear(ws: WorldState, breaker_id: String) -> bool:
	var visited: Dictionary = {breaker_id: true}
	var q: Array[String] = [breaker_id]
	while not q.is_empty():
		var cur: String = q.pop_front()
		for edge in ws.power_net.edges:
			if str(edge["from_eq"]) == cur:
				var nxt := str(edge["to_eq"])
				if not visited.has(nxt):
					visited[nxt] = true
					q.append(nxt)
					if ws.equipment.instances.has(nxt):
						var inst: Dictionary = ws.equipment.instances[nxt]
						var comps: Dictionary = inst["components"]
						for cid in inst["component_order"]:
							var c: Dictionary = comps[cid]
							var sym: Dictionary = c.get("symptom", {})
							if str(c["fault_state"]) in [EquipmentStore.COMP_FAILED, EquipmentStore.COMP_DEGRADED] and float(sym.get("power_draw_mult_failed", 1.0)) > 1.0:
								return false
	return true


func to_dict() -> Dictionary:
	return {
		"auto_dispatch_hauls": auto_dispatch_hauls,
		"auto_routine_repairs": auto_routine_repairs,
		"auto_reset_cleared_breakers": auto_reset_cleared_breakers,
		"actions_taken": actions_taken,
		"crew_overtime_fatigue": crew_overtime_fatigue,
		"rest_cooldown_s": rest_cooldown_s,
		"last_action_text": last_action_text,
		"accum_s": _accum_s,
	}


func from_dict(data: Dictionary) -> void:
	auto_dispatch_hauls = bool(data.get("auto_dispatch_hauls", false))
	auto_routine_repairs = bool(data.get("auto_routine_repairs", false))
	auto_reset_cleared_breakers = bool(data.get("auto_reset_cleared_breakers", false))
	actions_taken = int(data.get("actions_taken", 0))
	crew_overtime_fatigue = float(data.get("crew_overtime_fatigue", 0.0))
	rest_cooldown_s = float(data.get("rest_cooldown_s", 0.0))
	last_action_text = str(data.get("last_action_text", "Manual control — toggle policies to automate routine upkeep."))
	_accum_s = float(data.get("accum_s", 0.0))
