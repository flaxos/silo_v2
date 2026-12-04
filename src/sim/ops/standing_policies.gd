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

var auto_dispatch_hauls: bool = false
var auto_routine_repairs: bool = false
var auto_reset_cleared_breakers: bool = false
var actions_taken: int = 0
var last_action_text: String = "Manual control — toggle policies to automate routine upkeep."
var _accum_s: float = 0.0


func reset() -> void:
	auto_dispatch_hauls = false
	auto_routine_repairs = false
	auto_reset_cleared_breakers = false
	actions_taken = 0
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


func step(ws: WorldState, sim_dt: float) -> void:
	if ws == null or not ws.blueprint_mode or sim_dt <= 0.0:
		return
	if ws.active_role_id != KnowledgeStore.ROLE_ENG:
		return
	if not (auto_dispatch_hauls or auto_routine_repairs or auto_reset_cleared_breakers):
		return

	_accum_s += sim_dt
	if _accum_s < CADENCE_S:
		return
	_accum_s = fmod(_accum_s, CADENCE_S)

	# 1. Auto-dispatch Porters to haul spare parts to rooms with worn Engineering machinery
	if auto_dispatch_hauls:
		for iid in ws.equipment.order:
			var inst: Dictionary = ws.equipment.instances[iid]
			if str(inst.get("owner_dept", "engineering")) != "engineering":
				continue
			var rid := str(inst["room_id"])
			var comps: Dictionary = inst["components"]
			for cid in inst["component_order"]:
				var c: Dictionary = comps[cid]
				if float(c["health"]) <= HAUL_HEALTH_THRESHOLD:
					var part_id := str(c.get("repair_item", "part_relay"))
					if ws.logistics.get_room_available(rid, part_id) < 1:
						var hres := ws.logistics.enqueue_haul_job(part_id, rid, "", "haul:%s:%s" % [part_id, rid])
						if bool(hres.get("ok", false)) and not bool(hres.get("dedup", false)):
							actions_taken += 1
							last_action_text = "Auto-Haul: Porter sent with %s -> %s" % [
								DwellerStore.item_display_name(part_id),
								str(ws.rooms.get(rid, {}).get("name", rid)),
							]
							return

	# 2. Auto-dispatch safe lockout Technicians when the required part is already on site
	if auto_routine_repairs:
		for iid in ws.equipment.order:
			var inst: Dictionary = ws.equipment.instances[iid]
			if str(inst.get("owner_dept", "engineering")) != "engineering":
				continue
			var rid := str(inst["room_id"])
			var comps: Dictionary = inst["components"]
			for cid in inst["component_order"]:
				var c: Dictionary = comps[cid]
				if float(c["health"]) <= REPAIR_HEALTH_THRESHOLD:
					var part_id := str(c.get("repair_item", "part_relay"))
					if ws.logistics.get_room_available(rid, part_id) >= 1:
						var rres := ws.logistics.enqueue_repair_job(ws, iid, str(cid), "lockout")
						if bool(rres.get("ok", false)) and not bool(rres.get("dedup", false)):
							actions_taken += 1
							last_action_text = "Auto-Repair: Tech servicing %s (%s)" % [str(inst["name"]), str(c["name"])]
							return

	# 3. Auto-reset tripped breakers & clear lockout on repaired healthy machinery!
	if auto_reset_cleared_breakers:
		var meta := {"role_id": KnowledgeStore.ROLE_ENG, "authority": "role"}
		for bid in ws.power_net.tripped_breakers:
			if _is_breaker_subtree_clear(ws, bid):
				ws.command_bus.enqueue(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": bid, "force_close": true}, meta)
				actions_taken += 1
				last_action_text = "Auto-Reset: Re-energized cleared %s" % str(ws.equipment.get_instance(bid).get("name", bid))
				return
		for iid in ws.equipment.order:
			var inst_i: Dictionary = ws.equipment.instances[iid]
			if str(inst_i.get("owner_dept", "engineering")) == "engineering" and bool(inst_i.get("isolated", false)) and ws.equipment.get_worst_component_health(iid) >= 85.0:
				ws.command_bus.enqueue(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": iid, "isolated": false}, meta)
				actions_taken += 1
				last_action_text = "Auto-Reset: Cleared Lockout on %s" % str(inst_i["name"])
				return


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
		"last_action_text": last_action_text,
		"accum_s": _accum_s,
	}


func from_dict(data: Dictionary) -> void:
	auto_dispatch_hauls = bool(data.get("auto_dispatch_hauls", false))
	auto_routine_repairs = bool(data.get("auto_routine_repairs", false))
	auto_reset_cleared_breakers = bool(data.get("auto_reset_cleared_breakers", false))
	actions_taken = int(data.get("actions_taken", 0))
	last_action_text = str(data.get("last_action_text", "Manual control — toggle policies to automate routine upkeep."))
	_accum_s = float(data.get("accum_s", 0.0))
