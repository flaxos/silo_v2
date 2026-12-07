class_name SystemicOps
extends RefCounted
## Modular V3-2 systemic command handlers, spare-parts consumption, hot-swap arc risk,
## data-relay restoration, IT disclosure routing, and CausalEventLog synchronization.
## Zero SceneTree dependencies; deterministic via ws.rng.

const RELAY_REPAIR_COMPUTE_COST := 8.0
const INFORMANT_QUERY_COMPUTE_COST := 6.0
const HOT_SWAP_ARC_RISK := 0.25


static func load_inventory_from_blueprint(blueprint: Dictionary) -> Dictionary:
	var pool: Dictionary = {}
	var inv_map: Variant = blueprint.get("initial_inventories", {})
	if inv_map is Dictionary:
		for rid in (inv_map as Dictionary).keys():
			var rec: Variant = (inv_map as Dictionary)[rid]
			if rec is Dictionary and (rec as Dictionary).get("items") is Dictionary:
				var items: Dictionary = (rec as Dictionary)["items"]
				for item_id in items.keys():
					pool[str(item_id)] = int(pool.get(str(item_id), 0)) + int(items[item_id])
	return pool


static func handle_repair_component(ws: WorldState, p: Dictionary) -> bool:
	if not ws.blueprint_mode:
		return false
	var eq_id := str(p.get("eq_id", ""))
	var comp_id := str(p.get("comp_id", ""))
	if not ws.equipment.instances.has(eq_id):
		return false
	var inst: Dictionary = ws.equipment.instances[eq_id]
	var comps: Dictionary = inst["components"]
	if not comps.has(comp_id):
		return false

	var comp: Dictionary = comps[comp_id]
	var part_id := str(comp.get("repair_item", "part_relay"))
	var room_id := str(inst["room_id"])
	var consume_part := bool(p.get("consume_part", not ws.dev_lab_enabled))
	var require_local := bool(p.get("require_local_part", false))
	var timed := bool(p.get("timed", false))

	if timed and ws.equipment.has_active_swap(eq_id):
		var cur_sw := ws.equipment.get_active_swap(eq_id)
		var rem := maxf(0.0, float(cur_sw.get("duration_s", 0.0)) - float(cur_sw.get("elapsed_s", 0.0)))
		ws.last_repair_feedback = {
			"ok": false,
			"eq_id": eq_id,
			"comp_id": comp_id,
			"reason": "swap_in_progress",
			"message": "Swap already underway on %s (%.1fs remaining)." % [str(inst["name"]), rem],
		}
		return false

	if consume_part:
		if not ws.logistics.consume_item_for_repair(room_id, part_id, require_local):
			var p_name := DwellerStore.item_display_name(part_id)
			var r_name := str(ws.rooms.get(room_id, {}).get("name", room_id))
			ws.last_repair_feedback = {
				"ok": false,
				"eq_id": eq_id,
				"comp_id": comp_id,
				"reason": "part_not_in_room" if require_local else "missing_part",
				"part_id": part_id,
				"message": "No %s on site in %s — dispatch a Porter to haul one from Silo reserves first!" % [p_name, r_name] if require_local else "No %s left in Silo stock!" % p_name,
			}
			return false
		ws.systemic_inventory = ws.logistics.get_inventory_summary()

	var is_live_energized := (not bool(inst["isolated"])) and (
		float(inst["powered_ratio"]) >= 0.45 or str(inst["power_role"]) == "generator"
	)
	var mode := str(p.get("mode", "hot_swap" if is_live_energized else "lockout"))

	if timed:
		var was_isolated := bool(inst["isolated"])
		if mode == "lockout" and not was_isolated:
			ws.equipment.set_isolated(eq_id, true)
		var fatigue := ws.standing_policies.crew_overtime_fatigue if ws.standing_policies != null else 0.0
		var dur_s := ws.equipment.compute_swap_duration_s(eq_id, comp_id, mode, fatigue)
		ws.equipment.start_active_swap(eq_id, comp_id, mode, dur_s, {
			"consume_part": consume_part,
			"part_id": part_id,
			"auto_unisolate": (mode == "lockout" and not was_isolated),
		})
		ws.last_repair_feedback = {
			"ok": true,
			"in_progress": true,
			"eq_id": eq_id,
			"comp_id": comp_id,
			"mode": mode,
			"duration_s": dur_s,
			"message": "SWAPPING %s (%s — %.1fs)..." % [
				str(comp["name"]).to_upper(),
				"SAFE LOCKOUT · 0% ARC" if mode == "lockout" else "LIVE HOT-SWAP · 25% ARC RISK",
				dur_s,
			],
		}
		ws.power_net.solve(0.0, ws.equipment, ws.rooms, ws.room_order)
		ws.fluid_net.solve(0.0, ws.equipment, ws.rooms, ws.room_order)
		ws.data_net.solve(ws.equipment, ws.rooms, ws.room_order)
		ws.knowledge.update_from_world(ws, ws.clock.sim_elapsed_seconds)
		ws._sync_systemic_rollups()
		return true

	return complete_repair_component(ws, eq_id, comp_id, mode, consume_part, is_live_energized)


static func complete_repair_component(
	ws: WorldState,
	eq_id: String,
	comp_id: String,
	mode: String = "lockout",
	consume_part: bool = true,
	force_live_energized: Variant = null
) -> bool:
	if ws == null or not ws.equipment.instances.has(eq_id):
		return false
	var inst: Dictionary = ws.equipment.instances[eq_id]
	var comps: Dictionary = inst["components"]
	if not comps.has(comp_id):
		return false
	var comp: Dictionary = comps[comp_id]
	var part_id := str(comp.get("repair_item", "part_relay"))
	var room_id := str(inst["room_id"])
	var was_healthy := str(comp["fault_state"]) == EquipmentStore.COMP_NOMINAL and float(comp["health"]) >= 80.0
	var is_live_energized: bool = bool(force_live_energized) if force_live_energized is bool else (
		(not bool(inst["isolated"])) and (float(inst["powered_ratio"]) >= 0.45 or str(inst["power_role"]) == "generator")
	)
	var arc_fault := false
	var tripped_upstream := ""

	# Risky Hot-Swap while energized carries deterministic 25% arc-fault risk (ADR-033)!
	if not ws.dev_lab_enabled and is_live_energized and mode != "lockout":
		var roll := ws.rng.next_float()
		if roll < HOT_SWAP_ARC_RISK:
			arc_fault = true
			tripped_upstream = _trip_upstream_breaker(ws, eq_id)
			if not tripped_upstream.is_empty():
				ws.equipment.damage_contactor_wear(tripped_upstream, 16.0)
			var brk_label := str(ws.equipment.get_instance(tripped_upstream).get("name", "upstream breaker")) if not tripped_upstream.is_empty() else "upstream breaker"
			ws.eng_standing = clampf(ws.eng_standing - 10.0, 0.0, 100.0)
			ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest + 6.0, 0.0, 100.0)
			ws.causal_log.emit_event(
				ws.clock.sim_elapsed_seconds,
				ws.clock.format_label(),
				"arc_fault",
				"crit",
				room_id,
				eq_id,
				"HOT-SWAP ARC FAULT: %s" % str(inst["name"]),
				"Live swap arced across bus (%s tripped; technician shaken)." % brk_label,
				ws.causal_log.get_active_id("comp_failed:%s:%s" % [eq_id, comp_id])
			)
			ws.shadow_ops.push_alert(
				ws.clock.format_label(),
				"crit",
				"ARC FAULT DURING HOT-SWAP",
				"Live repair on %s arced and tripped %s! Engage Safe Lockout next time." % [str(inst["name"]), brk_label],
				room_id
			)

	if was_healthy:
		ws.last_repair_feedback = {
			"ok": true,
			"wrong_component": true,
			"arc_fault": arc_fault,
			"tripped_upstream": tripped_upstream,
			"eq_id": eq_id,
			"comp_id": comp_id,
			"part_used": part_id if consume_part else "",
			"message": "WRONG COMPONENT: %s was already healthy! Consumed 1x %s — original fault still active." % [str(comp["name"]), DwellerStore.item_display_name(part_id)],
		}
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"warn",
			"WRONG COMPONENT SWAPPED",
			"%s was healthy — check symptom gauges again (consumed 1x %s)." % [str(comp["name"]), DwellerStore.item_display_name(part_id)],
			room_id
		)
	else:
		ws.equipment.repair_component(eq_id, comp_id)
		var salvaged_to := ""
		if consume_part:
			salvaged_to = ws.logistics.salvage_scrap_to_room(room_id, ws.get_primary_warehouse_room())
			ws.systemic_inventory = ws.logistics.get_inventory_summary()
		if ws.equipment.get_worst_component_health(eq_id) >= EquipmentStore.DEGRADED_HEALTH_THRESHOLD:
			ws.knowledge.mark_reports_resolved_for(eq_id)
		ws.causal_log.resolve_dedup("comp_failed:%s:%s" % [eq_id, comp_id])
		var brk_name := str(ws.equipment.get_instance(tripped_upstream).get("name", "Upstream Breaker")) if not tripped_upstream.is_empty() else ""
		var salv_tag := " (+1 Scrap salvaged)" if not salvaged_to.is_empty() else ""
		ws.causal_log.emit_event(
			ws.clock.sim_elapsed_seconds,
			ws.clock.format_label(),
			"comp_repaired",
			"info",
			room_id,
			eq_id,
			"REPAIRED: %s (%s)" % [str(inst["name"]), str(comp["name"])],
			"Swapped %s via %s%s%s." % [
				str(comp["name"]),
				"SAFE LOCKOUT" if mode == "lockout" or not is_live_energized else "LIVE HOT-SWAP",
				" (ARC FAULT!)" if arc_fault else "",
				salv_tag,
			],
			ws.causal_log.get_active_id("comp_failed:%s:%s" % [eq_id, comp_id])
		)
		ws.eng_standing = clampf(ws.eng_standing + (4.0 if not arc_fault else 0.0), 0.0, 100.0)
		ws.last_repair_feedback = {
			"ok": true,
			"wrong_component": false,
			"arc_fault": arc_fault,
			"tripped_upstream": tripped_upstream,
			"salvaged_scrap": not salvaged_to.is_empty(),
			"eq_id": eq_id,
			"comp_id": comp_id,
			"part_used": part_id if consume_part else "",
			"message": "SWAPPED %s cleanly%s%s." % [
				str(comp["name"]),
				" — WARNING: arc tripped %s!" % brk_name if arc_fault else " (safe zero-arc repair)",
				salv_tag,
			],
		}

	ws.power_net.solve(0.0, ws.equipment, ws.rooms, ws.room_order)
	ws.fluid_net.solve(0.0, ws.equipment, ws.rooms, ws.room_order)
	ws.data_net.solve(ws.equipment, ws.rooms, ws.room_order)
	ws.knowledge.update_from_world(ws, ws.clock.sim_elapsed_seconds)
	ws._sync_systemic_rollups()
	return true


static func handle_repair_data_relay(ws: WorldState, p: Dictionary) -> bool:
	if not ws.blueprint_mode:
		return false
	var eq_id := str(p.get("eq_id", ""))
	if not ws.equipment.instances.has(eq_id):
		return false
	var inst: Dictionary = ws.equipment.instances[eq_id]
	if str(inst.get("data_role", "none")) not in ["bus", "leaf", "root"]:
		return false
	if str(inst.get("power_role", "none")) != "none" and float(inst.get("powered_ratio", 0.0)) < 0.45:
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"warn",
			"RELAY UNPOWERED",
			"%s has no electrical feed — request Engineering to restore upstream breaker first." % str(inst["name"]),
			str(inst["room_id"])
		)
		return false
	if not ws.dev_lab_enabled and ws.habitat.it_compute < RELAY_REPAIR_COMPUTE_COST:
		return false
	if not ws.dev_lab_enabled:
		ws.habitat.it_compute = maxf(0.0, ws.habitat.it_compute - RELAY_REPAIR_COMPUTE_COST)
	ws.sys_campaign.record_it_action(ws.clock.sim_elapsed_seconds)

	for cid in inst["component_order"]:
		ws.equipment.repair_component(eq_id, str(cid))
		ws.causal_log.resolve_dedup("comp_failed:%s:%s" % [eq_id, str(cid)])
	ws.causal_log.resolve_dedup("data_link_down:%s" % eq_id)
	ws.data_net.solve(ws.equipment, ws.rooms, ws.room_order)
	ws.knowledge.update_from_world(ws, ws.clock.sim_elapsed_seconds)
	ws.last_signal_traces.append(ws.data_net.get_signal_trace(eq_id, ws.equipment))
	if ws.last_signal_traces.size() > 32:
		ws.last_signal_traces.pop_front()
	ws.causal_log.emit_event(
		ws.clock.sim_elapsed_seconds,
		ws.clock.format_label(),
		"data_relay_restored",
		"info",
		str(inst["room_id"]),
		eq_id,
		"DATA TRUNK RESTORED: %s" % str(inst["name"]),
		"IT Core re-synced repeater link (-%d CMP); downstream telemetry live." % int(RELAY_REPAIR_COMPUTE_COST)
	)
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"info",
		"DATA RELAY RESTORED: %s" % str(inst["name"]).to_upper(),
		"Downstream sensors and CCTV links back online.",
		str(inst["room_id"])
	)
	return true


static func handle_query_informant(ws: WorldState, p: Dictionary) -> bool:
	if not ws.blueprint_mode:
		return false
	var rid := str(p.get("room_id", ""))
	if not ws.rooms.has(rid):
		return false
	if not ws.dev_lab_enabled and ws.habitat.it_compute < INFORMANT_QUERY_COMPUTE_COST:
		return false
	if not ws.dev_lab_enabled:
		ws.habitat.it_compute = maxf(0.0, ws.habitat.it_compute - INFORMANT_QUERY_COMPUTE_COST)
	ws.sys_campaign.record_it_action(ws.clock.sim_elapsed_seconds)
	var intel := ws.knowledge.record_informant_intel(ws, rid, ws.clock.sim_elapsed_seconds)
	ws.causal_log.emit_event(
		ws.clock.sim_elapsed_seconds,
		ws.clock.format_label(),
		"informant_intel",
		"info",
		rid,
		str(intel.get("eq_id", "")),
		"HUMAN EYES: %s" % str(ws.rooms[rid]["name"]),
		str(intel.get("summary", "Informant reported room status."))
	)
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"info",
		"INFORMANT REPORT: %s" % str(ws.rooms[rid]["name"]).to_upper(),
		str(intel.get("summary", "")),
		rid
	)
	return true


static func handle_file_it_disclosure(ws: WorldState, p: Dictionary) -> bool:
	if not ws.blueprint_mode:
		return false
	var eq_id := str(p.get("eq_id", ""))
	var choice := str(p.get("choice", KnowledgeStore.CHOICE_VERIFIED))
	var divert_eq := str(p.get("divert_eq_id", ""))
	if not ws.equipment.instances.has(eq_id):
		return false
	var parent_evt := ws.find_active_comp_fault_causal_id(eq_id)
	if parent_evt.is_empty():
		var hab_rid := ws.resolve_room_tag("housing")
		if not hab_rid.is_empty():
			parent_evt = ws.causal_log.get_active_id("room_air_drop:%s" % hab_rid)
	var rep := ws.knowledge.file_it_disclosure(ws, eq_id, choice, divert_eq, parent_evt)
	if rep.is_empty():
		return false
	ws.sys_campaign.record_it_action(ws.clock.sim_elapsed_seconds)

	var rep_rid := str(rep["room_id"])
	var sev := "info" if choice == KnowledgeStore.CHOICE_VERIFIED else "warn"
	if choice == KnowledgeStore.CHOICE_VERIFIED:
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion - 3.5, 0.0, 100.0)
		var inst_v := ws.equipment.get_instance(eq_id)
		var crit_bay := (
			float(inst_v.get("air_scrub_output", 0.0)) > 0.0
			or str(inst_v.get("power_role", "none")) == "generator"
			or str(inst_v.get("water_role", "none")) in ["pump", "filter"]
			or str(inst_v.get("fuel_role", "none")) == "reactor"
		)
		if crit_bay and (float(rep.get("true_health", 100.0)) < 48.0 or bool(inst_v.get("breaker_tripped", false))):
			ws.dwellers.apply_room_grievance_shift(rep_rid, 4.5)
			ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest + 2.0, 0.0, 100.0)
			ws.shadow_ops.push_alert(
				ws.clock.format_label(),
				"warn",
				"PUBLIC ALARM IN %s" % str(ws.rooms.get(rep_rid, {}).get("name", "Sector Bay")).to_upper(),
				"Verified critical fault stirred shift anxiety until repaired (-3.5% Suspicion).",
				rep_rid
			)
	elif choice == KnowledgeStore.CHOICE_ALTER:
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + 6.0, 0.0, 100.0)
		ws.dwellers.apply_room_grievance_shift(rep_rid, -3.5)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - 2.5, 0.0, 100.0)
	elif choice == KnowledgeStore.CHOICE_SUPPRESS:
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + 4.0, 0.0, 100.0)
		ws.dwellers.apply_room_grievance_shift(rep_rid, -3.0)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - 2.0, 0.0, 100.0)
		ws.dept_ai.suppress_room_until(rep_rid, ws.clock.sim_elapsed_seconds + 12.0)

	ws.causal_log.emit_event(
		ws.clock.sim_elapsed_seconds,
		ws.clock.format_label(),
		"it_disclosure_filed",
		sev,
		str(rep["room_id"]),
		eq_id,
		"IT DISCLOSURE (%s): %s" % [choice.to_upper(), str(rep["report_id"])],
		str(rep["note"]),
		parent_evt
	)
	ws.last_signal_traces.append(ws.data_net.get_signal_trace(eq_id, ws.equipment))
	if ws.last_signal_traces.size() > 32:
		ws.last_signal_traces.pop_front()
	return true


static func handle_dispatch_eng_inspect(ws: WorldState, p: Dictionary) -> bool:
	if not ws.blueprint_mode:
		return false
	var rid := str(p.get("room_id", ""))
	if not ws.rooms.has(rid):
		return false
	var res := ws.knowledge.record_visual_inspection(KnowledgeStore.ROLE_ENG, rid, ws)
	ws.causal_log.emit_event(
		ws.clock.sim_elapsed_seconds,
		ws.clock.format_label(),
		"eng_walkthrough",
		"info",
		rid,
		"",
		"CREW WALKTHROUGH: %s" % str(ws.rooms[rid]["name"]),
		"Engineering visually verified bay (%d faulted machines%s)." % [
			(res.get("faulted_eq_ids", []) as Array).size(),
			"; IT DISCREPANCY EXPOSED!" if bool(res.get("discrepancy_detected", false)) else "",
		]
	)
	return true


static func handle_request_eng_power(ws: WorldState, p: Dictionary) -> bool:
	if not ws.blueprint_mode:
		return false
	ws.sys_campaign.record_it_action(ws.clock.sim_elapsed_seconds)
	var rid := str(p.get("room_id", ""))
	var rname := str(ws.rooms.get(rid, {}).get("name", "Sub-Sector Trunk")) if not rid.is_empty() else "Sub-Sector Trunk"
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"info",
		"POWER REQUEST SENT TO ENGINEERING",
		"IT requested breaker restoration for %s." % rname,
		rid
	)
	return true


static func handle_dispatch_haul_part(ws: WorldState, p: Dictionary) -> bool:
	if not ws.blueprint_mode:
		return false
	var item_id := str(p.get("item_id", "part_seal"))
	var dst_rid := str(p.get("to_room_id", ""))
	var src_rid := str(p.get("from_room_id", ""))
	var res := ws.logistics.enqueue_haul_job(item_id, dst_rid, src_rid)
	if bool(res.get("ok", false)):
		ws.systemic_inventory = ws.logistics.get_inventory_summary()
		return true
	return false


static func handle_dispatch_repair_job(ws: WorldState, p: Dictionary) -> bool:
	if not ws.blueprint_mode:
		return false
	var eq_id := str(p.get("eq_id", ""))
	var comp_id := str(p.get("comp_id", ""))
	var mode := str(p.get("mode", "lockout"))
	var res := ws.logistics.enqueue_repair_job(ws, eq_id, comp_id, mode)
	return bool(res.get("ok", false))


static func handle_cancel_work_job(ws: WorldState, p: Dictionary) -> bool:
	if not ws.blueprint_mode:
		return false
	var jid := int(p.get("job_id", -1))
	var ok := ws.logistics.cancel_job(jid, ws.dwellers, str(p.get("reason", "cancelled")))
	if ok:
		ws.systemic_inventory = ws.logistics.get_inventory_summary()
	return ok


static func track_causal_events(ws: WorldState) -> void:
	if ws == null or not ws.blueprint_mode:
		return
	var sim_t := ws.clock.sim_elapsed_seconds
	var clbl := ws.clock.format_label()

	var has_active_dedup: bool = not ws.causal_log._active_dedup.is_empty()

	# 1. Component failures (zero-allocation fast path when components are healthy!)
	for iid in ws.equipment.order:
		var inst: Dictionary = ws.equipment.instances[iid]
		var comps: Dictionary = inst["components"]
		for cid in inst["component_order"]:
			var c: Dictionary = comps[cid]
			var is_failed := str(c["fault_state"]) == EquipmentStore.COMP_FAILED
			if not is_failed and not has_active_dedup:
				continue
			var dkey := "comp_failed:%s:%s" % [iid, str(cid)]
			if is_failed:
				ws.causal_log.emit_event(
					sim_t, clbl, "comp_failed", "crit",
					str(inst["room_id"]), iid,
					"COMPONENT FAILED: %s" % str(c["name"]),
					"%s in %s failed (%.0f%% health)." % [str(c["name"]), str(inst["name"]), float(c["health"])],
					"", dkey
				)
			elif ws.causal_log.has_active_dedup(dkey):
				ws.causal_log.resolve_dedup(dkey)

	# 2. Data relay outages
	for iid in ws.equipment.order:
		var inst_d: Dictionary = ws.equipment.instances[iid]
		if str(inst_d.get("data_role", "none")) == "bus":
			var is_off := not ws.data_net.is_equipment_online(iid)
			if not is_off and not has_active_dedup:
				continue
			var dk_data := "data_link_down:%s" % iid
			if is_off:
				var parent_c := ""
				for cid in inst_d["component_order"]:
					var p_try := ws.causal_log.get_active_id("comp_failed:%s:%s" % [iid, str(cid)])
					if not p_try.is_empty():
						parent_c = p_try
						break
				ws.causal_log.emit_event(
					sim_t, clbl, "data_link_down", "warn",
					str(inst_d["room_id"]), iid,
					"DATA TRUNK SEVERED: %s" % str(inst_d["name"]),
					"Downstream telemetry & CCTV blind (%s)." % str(ws.data_net.eq_fail_reason.get(iid, "offline")),
					parent_c, dk_data
				)
			elif ws.causal_log.has_active_dedup(dk_data):
				ws.causal_log.resolve_dedup(dk_data)

	# 3. Room air drops linked to active breaker trip or scrubber fault!
	var parent_air := ""
	var resolved_parent_air := false

	for rid in ws.room_order:
		var air := float(ws.atmosphere.room_air.get(rid, 100.0))
		if air >= 84.0 and not has_active_dedup:
			continue
		var dk_air := "room_air_drop:%s" % rid
		if air < 84.0:
			if not resolved_parent_air:
				resolved_parent_air = true
				for bid in ws.power_net.tripped_breakers:
					var bt_id := ws.causal_log.get_active_id("breaker_tripped:%s" % bid)
					if not bt_id.is_empty():
						parent_air = bt_id
						break
				if parent_air.is_empty():
					var primary_eq := ws.get_primary_fault_target()
					if not primary_eq.is_empty():
						parent_air = ws.find_active_comp_fault_causal_id(primary_eq)
			ws.causal_log.emit_event(
				sim_t, clbl, "room_air_drop", "crit" if air < 65.0 else "warn",
				rid, "",
				"AIR QUALITY DROP: %s" % str(ws.rooms[rid]["name"]),
				"Room air fell to %d%% — check life-support scrubber & breaker." % int(round(air)),
				parent_air, dk_air
			)
		elif air >= 90.0 and ws.causal_log.has_active_dedup(dk_air):
			ws.causal_log.resolve_dedup(dk_air)

	# 4. Water leaks / pressure drops & room overheating alerts (V3-7, zero-allocation fast path!)
	if ws.fluid_net.has_water_network:
		for rid in ws.room_order:
			var leak := bool(ws.fluid_net.room_water_leak.get(rid, false))
			var wp := float(ws.fluid_net.room_water_pressure.get(rid, 100.0))
			if not leak and wp >= 65.0 and not has_active_dedup:
				continue
			var dk_w := "water_pressure:%s" % rid
			if leak or wp < 65.0:
				ws.causal_log.emit_event(
					sim_t, clbl, "water_fault", "crit" if (leak or wp < 35.0) else "warn",
					rid, "",
					"WATER LEAK: %s" % str(ws.rooms[rid]["name"]) if leak else "WATER PRESSURE LOW: %s" % str(ws.rooms[rid]["name"]),
					"Pipe leak detected or pressure dropped to %d%% — inspect water pump, seal, or isolation valve." % int(round(wp)),
					"", dk_w
				)
			elif wp >= 82.0 and ws.causal_log.has_active_dedup(dk_w):
				ws.causal_log.resolve_dedup(dk_w)

	for rid in ws.room_order:
		var tc := float(ws.atmosphere.room_temp_c.get(rid, RoomAtmosphereSim.INITIAL_TEMP_C))
		if tc < RoomAtmosphereSim.HEAT_WARN_C and not has_active_dedup:
			continue
		var dk_h := "room_overheat:%s" % rid
		if tc >= RoomAtmosphereSim.HEAT_WARN_C:
			ws.causal_log.emit_event(
				sim_t, clbl, "room_overheat", "crit" if tc >= RoomAtmosphereSim.HEAT_CRIT_C else "warn",
				rid, "",
				"OVERHEATING BAY: %s (%.0f°C)" % [str(ws.rooms[rid]["name"]), tc],
				"Thermal load climbed to %.1f°C — power coolant chiller or isolate hot bay." % tc,
				"", dk_h
			)
		elif tc <= 30.0 and ws.causal_log.has_active_dedup(dk_h):
			ws.causal_log.resolve_dedup(dk_h)


static func _trip_upstream_breaker(ws: WorldState, eq_id: String) -> String:
	for edge in ws.power_net.edges:
		if str(edge["to_eq"]) == eq_id:
			var up_id := str(edge["from_eq"])
			if ws.equipment.instances.has(up_id):
				var up_inst: Dictionary = ws.equipment.instances[up_id]
				if str(up_inst["power_role"]) == "breaker":
					up_inst["breaker_tripped"] = true
					up_inst["breaker_closed"] = false
					return up_id
	return ""
