class_name ITOperations
extends RefCounted
## Sprint 5 + 5B Dual-Duty IT Operations & Multi-Front Day-Job Engine.
## Models information mediation ("what each department learns, when, and on what evidence")
## across Ticket #01 (Contested Parts Shipment) and recurring multi-department IT tickets,
## tracking neglect fronts and the permanent signed_reports ledger.

const STATE_NONE := "none"
const STATE_ACTIVE := "active"
const STATE_AWAITING_FALLOUT := "awaiting_fallout"
const STATE_RESOLVED := "resolved"

const KIND_PRIMARY := "primary"
const KIND_RECURRING := "recurring"

const CHANNEL_CAMERA_BADGES := "camera_badges"
const CHANNEL_INFORMANT := "informant"

const CHOICE_HONEST := "honest"
const CHOICE_ALTER := "alter"
const CHOICE_EXPIRED := "expired"
const MAX_COMPLETED_INCIDENTS := 40
const MAX_SIGNED_REPORTS := 40

var _cfg: Dictionary = {}
var opening_prompt_title: String = ""
var opening_prompt_body: String = ""
var opening_prompt_dismissed: bool = false

var active_incident: Dictionary = {}
var completed_incidents: Array[Dictionary] = []
var signed_reports: Array[Dictionary] = []
var neglect_fronts: Dictionary = {} # dept_id -> int neglected tickets
var recurring_timer: float = 0.0
var recurring_resolved_count: int = 0
var _recurring_cursor: int = 0
var _next_report_id: int = 1


func configure(incidents_cfg: Dictionary, ws: WorldState) -> void:
	_cfg = incidents_cfg.duplicate(true)
	opening_prompt_title = str(_cfg.get("opening_prompt_title", "IT CORE PRIORITY DIRECTIVE"))
	opening_prompt_body = str(_cfg.get("opening_prompt_body", ""))
	opening_prompt_dismissed = false
	active_incident.clear()
	completed_incidents.clear()
	signed_reports.clear()
	neglect_fronts.clear()
	recurring_timer = float(_cfg.get("recurring_cadence_cycles", 2.6))
	recurring_resolved_count = 0
	_recurring_cursor = 0
	_next_report_id = 1

	var inc_def: Dictionary = _cfg.get("contested_parts_shipment", {})
	if inc_def.is_empty():
		return

	var rid := str(inc_def.get("room_id", ws.resolve_room_tag("water_reservoir")))
	var comp_rid := str(inc_def.get("competing_room_id", ws.resolve_room_tag("power_gen")))
	var deadline := float(inc_def.get("deadline_cycles", 1.65))
	var init_wear := float(inc_def.get("initial_pump_wear", 66.0))
	var init_cctv := bool(inc_def.get("initial_cctv_online", false))

	if ws.rooms.has(rid):
		ws.rooms[rid]["cctv_online"] = init_cctv
		ws.rooms[rid]["repair_hold_cycles"] = deadline + 0.50
	if ws.habitat.machines.has(rid):
		ws.habitat.machines[rid]["wear"] = maxf(float(ws.habitat.machines[rid]["wear"]), init_wear)

	active_incident = {
		"id": str(inc_def.get("id", "contested_parts_shipment")),
		"kind": KIND_PRIMARY,
		"template_idx": -1,
		"title": str(inc_def.get("title", "TICKET #01 — CONTESTED SPARE-PARTS SHIPMENT")),
		"room_id": rid,
		"competing_room_id": comp_rid,
		"state": STATE_ACTIVE,
		"choice": "",
		"elapsed_cycles": 0.0,
		"deadline_cycles": deadline,
		"extended": false,
		"fallout_timer": 0.0,
		"camera_badge_checked": init_cctv,
		"informant_checked": false,
		"held_reviewed": false,
		"outcome_summary": {},
	}

	ws.heads.set_directive("engineering", "Holding contested Spare Parts — awaiting IT's verified L06 Water Pump reading.")
	ws.heads.set_directive("deep_labor", "Watching L06 pump logs closely for signs of incoming water rationing.")
	ws.heads.set_directive("council", "Requesting shift calm before any public water-shortage announcement.")


func get_active_incident_def() -> Dictionary:
	var kind := str(active_incident.get("kind", KIND_PRIMARY))
	if kind == KIND_RECURRING:
		var list: Array = _cfg.get("recurring_tickets", [])
		var tidx := int(active_incident.get("template_idx", 0))
		if tidx >= 0 and tidx < list.size():
			return list[tidx]
	return _cfg.get("contested_parts_shipment", {})


func get_total_neglect_fronts() -> int:
	var sum := 0
	for k in neglect_fronts.keys():
		if int(neglect_fronts[k]) > 0:
			sum += 1
	return sum


func has_informant_in_room(ws: WorldState, room_id: String) -> bool:
	if ws == null or room_id.is_empty() or not ws.dwellers.room_id_to_idx.has(room_id):
		return false
	var target_idx := int(ws.dwellers.room_id_to_idx[room_id])
	for k in ws.network.informants.keys():
		var did := int(k)
		if did >= 0 and did < ws.dwellers.count and ws.dwellers.current_room_idx[did] == target_idx:
			return true
	return false


func has_deep_informant(ws: WorldState) -> bool:
	if ws == null:
		return false
	for k in ws.network.informants.keys():
		var did := int(k)
		if did >= 0 and did < ws.dwellers.count and ws.dwellers.stratum[did] == DwellerStore.STRATUM_DEEP:
			return true
	return false


func has_room_visual_feed(ws: WorldState, room_id: String) -> bool:
	if ws == null or not ws.rooms.has(room_id):
		return true
	if bool(ws.rooms[room_id].get("cctv_online", true)):
		return true
	return has_informant_in_room(ws, room_id)


func repair_cctv_relay(ws: WorldState, room_id: String) -> bool:
	if not ws.rooms.has(room_id) or bool(ws.rooms[room_id].get("cctv_online", true)):
		return false
	var inc_def: Dictionary = _cfg.get("contested_parts_shipment", {})
	var cost := float(inc_def.get("cctv_repair_compute", 10.0))
	if ws.habitat.it_compute < cost:
		return false
	ws.habitat.it_compute -= cost
	ws.rooms[room_id]["cctv_online"] = true
	if str(active_incident.get("state", STATE_NONE)) == STATE_ACTIVE and str(active_incident.get("room_id", "")) == room_id:
		active_incident["camera_badge_checked"] = true
	ws.shadow_ops.push_alert(
		ws.clock.format_label(), "info",
		"CCTV RELAY RESTORED: %s" % str(ws.rooms[room_id].get("name", room_id)),
		"Visual camera feed & badge swipe logs verified (-%d CMP)." % int(cost),
		room_id
	)
	return true


func check_evidence(ws: WorldState, channel: String) -> bool:
	if str(active_incident.get("state", STATE_NONE)) != STATE_ACTIVE:
		return false
	var inc_def: Dictionary = _cfg.get("contested_parts_shipment", {})
	var rid := str(active_incident.get("room_id", ws.resolve_room_tag("water_reservoir")))

	if channel == CHANNEL_CAMERA_BADGES:
		if bool(active_incident.get("camera_badge_checked", false)):
			return false
		if not bool(ws.rooms.get(rid, {}).get("cctv_online", true)):
			return repair_cctv_relay(ws, rid)
		active_incident["camera_badge_checked"] = true
		ws.shadow_ops.push_alert(ws.clock.format_label(), "info", "BADGE & CCTV VERIFIED: %s" % str(ws.get_room(rid).get("name", rid)), "Confirmed room telemetry & recent department badge logs (0 CMP).", rid)
		return true

	if channel == CHANNEL_INFORMANT:
		if bool(active_incident.get("informant_checked", false)):
			return false
		var has_free := has_deep_informant(ws)
		var cost := 0.0 if has_free else float(inc_def.get("informant_query_compute", 8.0))
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		active_incident["informant_checked"] = true
		ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "DEEP INFORMANT BRIEFING RECEIVED", "Verified street sentiment & crew expectations (%s)." % ("0 CMP via Network" if has_free else "-%d CMP" % int(cost)), rid)
		return true

	return false


func hold_report(ws: WorldState, extend_window: bool = false) -> bool:
	if str(active_incident.get("state", STATE_NONE)) != STATE_ACTIVE:
		return false
	active_incident["held_reviewed"] = true
	if not extend_window or bool(active_incident.get("extended", false)):
		return not extend_window
	var primary_def: Dictionary = _cfg.get("contested_parts_shipment", {})
	var cost := float(primary_def.get("hold_extension_compute", 4.0))
	var bonus := float(primary_def.get("hold_extension_cycles", 0.55))
	if ws.habitat.it_compute < cost:
		return false
	ws.habitat.it_compute -= cost
	active_incident["extended"] = true
	active_incident["deadline_cycles"] = float(active_incident.get("deadline_cycles", 1.65)) + bonus
	var rid := str(active_incident.get("room_id", ws.resolve_room_tag("water_reservoir")))
	if ws.rooms.has(rid):
		ws.rooms[rid]["repair_hold_cycles"] = float(ws.rooms[rid].get("repair_hold_cycles", 0.0)) + bonus
	ws.shadow_ops.push_alert(ws.clock.format_label(), "info", "DEADLINE EXTENDED (+%.2f CYCLES)" % bonus, "Stalled cutoff briefly to cross-check evidence (-%d CMP)." % int(cost), rid)
	return true


func file_report(ws: WorldState, choice: String) -> bool:
	if str(active_incident.get("state", STATE_NONE)) != STATE_ACTIVE:
		return false
	if choice != CHOICE_HONEST and choice != CHOICE_ALTER:
		return false
	if str(active_incident.get("kind", KIND_PRIMARY)) == KIND_RECURRING:
		return _file_recurring_report(ws, choice)
	return _file_primary_report(ws, choice)


func step(ws: WorldState, cycle_dt: float) -> void:
	if cycle_dt <= 0.0:
		return

	# Multi-front neglect escalation when >= 2 departments hold unresolved neglect complaints
	var fronts := get_total_neglect_fronts()
	var n_th := int(_cfg.get("neglect_front_threshold", 2))
	if fronts >= n_th:
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(_cfg.get("neglect_suspicion_per_cycle", 1.6)) * cycle_dt, 0.0, 100.0)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest + float(_cfg.get("neglect_unrest_per_cycle", 1.4)) * cycle_dt, 0.0, 100.0)

	if active_incident.is_empty():
		return
	var st := str(active_incident.get("state", STATE_NONE))
	if st == STATE_ACTIVE:
		active_incident["elapsed_cycles"] = float(active_incident.get("elapsed_cycles", 0.0)) + cycle_dt
		if float(active_incident["elapsed_cycles"]) >= float(active_incident.get("deadline_cycles", 1.65)):
			if str(active_incident.get("kind", KIND_PRIMARY)) == KIND_RECURRING:
				_expire_recurring(ws)
			else:
				_resolve_primary_expired(ws)
	elif st == STATE_AWAITING_FALLOUT:
		active_incident["fallout_timer"] = maxf(0.0, float(active_incident.get("fallout_timer", 0.0)) - cycle_dt)
		if float(active_incident["fallout_timer"]) <= 0.0:
			if str(active_incident.get("kind", KIND_PRIMARY)) == KIND_RECURRING:
				_apply_recurring_fallout(ws)
			else:
				_apply_primary_fallout(ws)
	elif st == STATE_RESOLVED:
		# V3-4: Retire timer-spam recurring tickets in systemic blueprint mode (incidents emerge from CausalEventLog!)
		if ws.blueprint_mode:
			return
		var rec_list: Array = _cfg.get("recurring_tickets", [])
		if not rec_list.is_empty():
			recurring_timer -= cycle_dt
			if recurring_timer <= 0.0:
				recurring_timer = float(_cfg.get("recurring_cadence_cycles", 2.6))
				_spawn_next_recurring(ws)


func dismiss_opening_prompt() -> bool:
	opening_prompt_dismissed = true
	return true


func _file_primary_report(ws: WorldState, choice: String) -> bool:
	var inc_def := get_active_incident_def()
	var rid := str(active_incident.get("room_id", ws.resolve_room_tag("water_reservoir")))
	var comp_rid := str(active_incident.get("competing_room_id", ws.resolve_room_tag("power_gen")))

	if choice == CHOICE_HONEST:
		var hcfg: Dictionary = inc_def.get("honest", {})
		var cost := float(hcfg.get("compute_cost", 10.0))
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		opening_prompt_dismissed = true
		if ws.rooms.has(rid):
			ws.rooms[rid]["repair_hold_cycles"] = 0.0
		if ws.habitat.machines.has(rid):
			ws.habitat.machines[rid]["wear"] = maxf(8.0, float(ws.habitat.machines[rid]["wear"]) - float(hcfg.get("target_wear_drop", 34.0)))
			ws.habitat._warned_machines[rid] = false
		ws.heads.adjust_head("engineering", float(hcfg.get("eng_loyalty", 14.0)), float(hcfg.get("eng_susp", -10.0)))
		ws.heads.adjust_head("council", float(hcfg.get("council_loyalty", -12.0)), float(hcfg.get("council_susp", 8.0)))
		var buffered := bool(active_incident.get("informant_checked", false))
		var g_shock := float(hcfg.get("deep_grievance_buffered", 4.0)) if buffered else float(hcfg.get("deep_grievance_shock", 9.0))
		ws.dwellers.apply_grievance_shift(g_shock, DwellerStore.STRATUM_DEEP)
		ws.dwellers.seed_rumor_wave(1, 0.20, ws.rng)
		ws.heads.adjust_head("deep_labor", float(hcfg.get("deep_labor_loyalty_buffered", -2.0)) if buffered else float(hcfg.get("deep_labor_loyalty", -6.0)), 1.0 if buffered else 3.0)
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(hcfg.get("global_susp", -4.0)), 0.0, 100.0)
		_set_directives_dict(ws, {"engineering": str(hcfg.get("eng_directive", "")), "council": str(hcfg.get("council_directive", "")), "deep_labor": str(hcfg.get("labor_directive", ""))})
		_record_signed_report(ws, rid, CHOICE_HONEST, false, "Verified L06 piston wear & authorized emergency parts diversion.")
		_finalize_incident(ws, CHOICE_HONEST, {
			"choice": CHOICE_HONEST,
			"who_got_parts": "L06 Water Reservoir received the 8.0 Spare Parts immediately (L06 Wear -%d%%)." % int(hcfg.get("target_wear_drop", 34.0)),
			"water_impact": "Water service stabilized above critical thresholds before pressure collapsed.",
			"trust_impact": "Engineering Loyalty +14 (trusted telemetry); Council Loyalty -12 & Suspicion +8 (angered by unbuffered shortage); Deep grievance +%d%%%s." % [int(g_shock), " (buffered by Informant Intel)" if buffered else ""],
			"vault_hook": "",
		})
		ws.shadow_ops.push_alert(ws.clock.format_label(), "info", "PARTS DIVERTED TO L06 — HONEST FILING", "Engineering repaired L06 Water Reservoir (-34% wear). Council & Deep Labor reacted to the shortfall.", rid)
		return true

	var acfg: Dictionary = inc_def.get("alter", {})
	var cost := float(acfg.get("compute_cost", 8.0))
	if ws.habitat.it_compute < cost:
		return false
	ws.habitat.it_compute -= cost
	opening_prompt_dismissed = true
	if ws.rooms.has(rid):
		ws.rooms[rid]["repair_hold_cycles"] = float(acfg.get("repair_hold_cycles", 1.4))
	if ws.habitat.machines.has(comp_rid):
		ws.habitat.machines[comp_rid]["wear"] = maxf(8.0, float(ws.habitat.machines[comp_rid]["wear"]) - float(acfg.get("competing_wear_drop", 26.0)))
	ws.heads.adjust_head("council", float(acfg.get("council_loyalty", 12.0)), float(acfg.get("council_susp", -6.0)))
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(acfg.get("immediate_susp", 3.5)), 0.0, 100.0)
	_set_directives_dict(ws, {"engineering": str(acfg.get("immediate_eng_directive", "")), "council": str(acfg.get("immediate_council_directive", "")), "deep_labor": str(acfg.get("immediate_labor_directive", ""))})
	_record_signed_report(ws, rid, CHOICE_ALTER, true, "Signed 'L06 intake within tolerance' — redirected parts shipment to L09 Main Generator.")
	active_incident["state"] = STATE_AWAITING_FALLOUT
	active_incident["choice"] = CHOICE_ALTER
	active_incident["fallout_timer"] = float(inc_def.get("alter_fallout_delay_cycles", 0.55))
	active_incident["outcome_summary"] = {
		"choice": CHOICE_ALTER,
		"who_got_parts": "L09 Main Generator received the 8.0 Spare Parts (-%d%% wear)." % int(acfg.get("competing_wear_drop", 26.0)),
		"water_impact": "L06 was held off repairs as 'nominal' — real pump fatigue still climbing...",
		"trust_impact": "Council pleased (+12 Loyalty) by quiet shift. Engineering still assumes L06 is safe.",
		"vault_hook": str(acfg.get("vault_hook", "")),
	}
	ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "ALTERED REPORT FILED — PARTS SENT TO L09", "Council calmed for this shift & L09 Generator serviced — but uncalibrated L06 pump remains exposed!", comp_rid)
	return true


func _resolve_primary_expired(ws: WorldState) -> void:
	var inc_def := get_active_incident_def()
	var ecfg: Dictionary = inc_def.get("expire", {})
	var rid := str(active_incident.get("room_id", ws.resolve_room_tag("water_reservoir")))
	var comp_rid := str(active_incident.get("competing_room_id", ws.resolve_room_tag("power_gen")))
	opening_prompt_dismissed = true
	if ws.rooms.has(rid):
		ws.rooms[rid]["repair_hold_cycles"] = float(ecfg.get("repair_hold_cycles", 1.0))
	if ws.habitat.machines.has(comp_rid):
		ws.habitat.machines[comp_rid]["wear"] = maxf(8.0, float(ws.habitat.machines[comp_rid]["wear"]) - float(ecfg.get("competing_wear_drop", 22.0)))
	active_incident["state"] = STATE_AWAITING_FALLOUT
	active_incident["choice"] = CHOICE_EXPIRED
	active_incident["fallout_timer"] = float(inc_def.get("expire_fallout_delay_cycles", 0.45))
	ws.heads.set_directive("engineering", str(ecfg.get("eng_directive", "")))
	ws.shadow_ops.push_alert(ws.clock.format_label(), "warn", "SHIPMENT DEADLINE EXPIRED ON L06", "IT held without filing — Vance defaulted parts to L09 while L06 pump pressure keeps dropping!", rid)


func _apply_primary_fallout(ws: WorldState) -> void:
	var inc_def := get_active_incident_def()
	var choice := str(active_incident.get("choice", CHOICE_ALTER))
	var fcfg: Dictionary = inc_def.get("expire" if choice == CHOICE_EXPIRED else "alter", {})
	var rid := str(active_incident.get("room_id", ws.resolve_room_tag("water_reservoir")))
	var w_surge := float(fcfg.get("l06_wear_surge", 14.0))
	if ws.habitat.machines.has(rid):
		ws.habitat.machines[rid]["wear"] = clampf(float(ws.habitat.machines[rid]["wear"]) + w_surge, 0.0, 96.0)
	if ws.rooms.has(rid):
		ws.rooms[rid]["repair_hold_cycles"] = 0.0
	var h2o_drop := float(fcfg.get("water_drop", 14.0))
	ws.habitat.water_air_pct = clampf(ws.habitat.water_air_pct - h2o_drop, 12.0, 100.0)
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(fcfg.get("fallout_susp", 4.5)), 0.0, 100.0)
	ws.heads.adjust_head("engineering", float(fcfg.get("eng_loyalty", -16.0)), float(fcfg.get("eng_susp", 14.0)))
	if choice == CHOICE_EXPIRED:
		ws.heads.adjust_head("council", float(fcfg.get("council_loyalty", -8.0)), float(fcfg.get("council_susp", 6.0)))
		_add_neglect_front("engineering")
	ws.dwellers.seed_rumor_wave(1, 0.25, ws.rng)
	_set_directives_dict(ws, {"council": str(fcfg.get("council_directive", "")), "deep_labor": str(fcfg.get("labor_directive", fcfg.get("fallout_labor_directive", ""))), "engineering": str(fcfg.get("fallout_eng_directive", ""))})
	var trust_msg := "Engineering Loyalty -10 / Council Loyalty -8 (angry over IT delay)." if choice == CHOICE_EXPIRED else "Engineering Loyalty -16 & Suspicion +14 (Vance discovered your falsified IT signature); Council kept quiet (+12)."
	_finalize_incident(ws, choice, {
		"choice": choice,
		"who_got_parts": "L09 Main Generator took the 8.0 Spare Parts (%s)." % ("cutoff expired" if choice == CHOICE_EXPIRED else "diverted via altered report"),
		"water_impact": "L06 reservoir buckled! Pump Wear +%d%% -> Water & Air dropped -%d%% across the Silo." % [int(w_surge), int(h2o_drop)],
		"trust_impact": trust_msg,
		"vault_hook": str(inc_def.get("alter", {}).get("vault_hook", "")),
	})
	ws.shadow_ops.push_alert(ws.clock.format_label(), "critical", "L06 WATER FALLOUT — %s" % ("SHIPMENT EXPIRED" if choice == CHOICE_EXPIRED else "ALTERED LOG EXPOSED"), "Water/Air dropped -%d%%! %s Open DESK [T] for full breakdown." % [int(h2o_drop), trust_msg], rid)


func _spawn_next_recurring(ws: WorldState) -> void:
	var rec_list: Array = _cfg.get("recurring_tickets", [])
	if rec_list.is_empty():
		return
	var tidx := _recurring_cursor % rec_list.size()
	_recurring_cursor += 1
	var t: Dictionary = rec_list[tidx]
	var rid := str(t.get("room_id", ws.resolve_room_tag("it_core")))
	var deadline := float(t.get("deadline_cycles", 1.8))
	active_incident = {
		"id": str(t.get("id", "routine_ticket")),
		"kind": KIND_RECURRING,
		"template_idx": tidx,
		"title": str(t.get("title", "ROUTINE IT TICKET")),
		"room_id": rid,
		"competing_room_id": ws.resolve_room_tag("power_gen"),
		"state": STATE_ACTIVE,
		"choice": "",
		"elapsed_cycles": 0.0,
		"deadline_cycles": deadline,
		"extended": false,
		"fallout_timer": 0.0,
		"camera_badge_checked": false,
		"informant_checked": false,
		"held_reviewed": false,
		"outcome_summary": {},
	}
	ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "NEW DAY-JOB TICKET: %s" % str(t.get("title", "IT TICKET")), "Routine department filing awaiting IT sign-off inside DESK [T] (%.1f cyc cutoff)." % deadline, rid)


func _file_recurring_report(ws: WorldState, choice: String) -> bool:
	var t := get_active_incident_def()
	var rid := str(active_incident.get("room_id", ""))
	if choice == CHOICE_HONEST:
		var hcfg: Dictionary = t.get("honest", {})
		var cost := float(hcfg.get("compute_cost", 10.0))
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(hcfg.get("global_susp", -2.0)), 0.0, 100.0)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest + float(hcfg.get("unrest_delta", 0.0)), 0.0, 100.0)
		var wrid := str(hcfg.get("wear_room_id", ""))
		if not wrid.is_empty() and ws.habitat.machines.has(wrid):
			ws.habitat.machines[wrid]["wear"] = maxf(8.0, float(ws.habitat.machines[wrid]["wear"]) - float(hcfg.get("wear_drop", 20.0)))
		if float(hcfg.get("grievance_delta", 0.0)) != 0.0:
			var gdelta := float(hcfg["grievance_delta"])
			if bool(active_incident.get("informant_checked", false)):
				gdelta *= 0.5
			ws.dwellers.apply_grievance_shift(gdelta, int(hcfg.get("grievance_stratum", 2)))
		_apply_head_deltas(ws, hcfg.get("head_deltas", {}))
		_set_directives_dict(ws, hcfg.get("directives", {}))
		_clear_one_neglect_front()
		recurring_resolved_count += 1
		_record_signed_report(ws, rid, CHOICE_HONEST, false, str(hcfg.get("parts_note", "")))
		_finalize_incident(ws, CHOICE_HONEST, {"choice": CHOICE_HONEST, "who_got_parts": str(hcfg.get("parts_note", "")), "water_impact": str(hcfg.get("service_note", "")), "trust_impact": str(hcfg.get("trust_note", "")), "vault_hook": ""})
		ws.shadow_ops.push_alert(ws.clock.format_label(), "info", "TICKET FILED HONESTLY", str(hcfg.get("parts_note", "")), rid)
		return true

	var acfg: Dictionary = t.get("alter", {})
	var cost := float(acfg.get("compute_cost", 8.0))
	if ws.habitat.it_compute < cost:
		return false
	ws.habitat.it_compute -= cost
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(acfg.get("immediate_susp", 3.0)), 0.0, 100.0)
	ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest + float(acfg.get("unrest_delta", 0.0)), 0.0, 100.0)
	_apply_head_deltas(ws, acfg.get("immediate_head_deltas", {}))
	_set_directives_dict(ws, acfg.get("directives", {}))
	_record_signed_report(ws, rid, CHOICE_ALTER, true, str(acfg.get("parts_note", "")))
	active_incident["state"] = STATE_AWAITING_FALLOUT
	active_incident["choice"] = CHOICE_ALTER
	active_incident["fallout_timer"] = float(t.get("fallout_delay_cycles", 0.55))
	active_incident["outcome_summary"] = {"choice": CHOICE_ALTER, "who_got_parts": str(acfg.get("parts_note", "")), "water_impact": "Immediate calm holds for now — awaiting downstream fallout...", "trust_impact": str(acfg.get("trust_note", "")), "vault_hook": str(acfg.get("vault_hook", ""))}
	ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "ALTERED DAY-JOB FILING", str(acfg.get("parts_note", "")), rid)
	return true


func _expire_recurring(ws: WorldState) -> void:
	var t := get_active_incident_def()
	active_incident["state"] = STATE_AWAITING_FALLOUT
	active_incident["choice"] = CHOICE_EXPIRED
	active_incident["fallout_timer"] = 0.05
	_apply_recurring_fallout(ws)


func _apply_recurring_fallout(ws: WorldState) -> void:
	var t := get_active_incident_def()
	var choice := str(active_incident.get("choice", CHOICE_EXPIRED))
	var fcfg: Dictionary = t.get("expire" if choice == CHOICE_EXPIRED else "alter", {})
	var rid := str(active_incident.get("room_id", ""))
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(fcfg.get("fallout_susp", 3.0)), 0.0, 100.0)
	var wrid := str(fcfg.get("wear_room_id", ""))
	if not wrid.is_empty() and ws.habitat.machines.has(wrid) and float(fcfg.get("fallout_wear_surge", 0.0)) > 0.0:
		ws.habitat.machines[wrid]["wear"] = clampf(float(ws.habitat.machines[wrid]["wear"]) + float(fcfg["fallout_wear_surge"]), 0.0, 96.0)
	var g_key := "grievance_delta" if choice == CHOICE_EXPIRED else "fallout_grievance_delta"
	var s_key := "grievance_stratum" if choice == CHOICE_EXPIRED else "fallout_grievance_stratum"
	if float(fcfg.get(g_key, 0.0)) != 0.0:
		ws.dwellers.apply_grievance_shift(float(fcfg[g_key]), int(fcfg.get(s_key, 2)))
	_apply_head_deltas(ws, fcfg.get("head_deltas" if choice == CHOICE_EXPIRED else "fallout_head_deltas", {}))
	_set_directives_dict(ws, fcfg.get("directives", {}))
	if choice == CHOICE_EXPIRED:
		_add_neglect_front(str(fcfg.get("neglect_dept", t.get("primary_dept", "council"))))
	else:
		recurring_resolved_count += 1
	_finalize_incident(ws, choice, {"choice": choice, "who_got_parts": str(fcfg.get("parts_note", "")), "water_impact": str(fcfg.get("service_note", "")), "trust_impact": str(fcfg.get("trust_note", "")), "vault_hook": str(fcfg.get("vault_hook", ""))})
	ws.shadow_ops.push_alert(ws.clock.format_label(), "warn" if choice == CHOICE_EXPIRED else "critical", "DAY-JOB TICKET NEGLECTED" if choice == CHOICE_EXPIRED else "ALTERED FILING FALLOUT", str(fcfg.get("service_note", "")), rid)


func _apply_head_deltas(ws: WorldState, deltas: Dictionary) -> void:
	for dept in deltas.keys():
		var pair: Array = deltas[dept]
		if pair.size() >= 2:
			ws.heads.adjust_head(str(dept), float(pair[0]), float(pair[1]))


func _set_directives_dict(ws: WorldState, dirs: Dictionary) -> void:
	for dept in dirs.keys():
		var txt := str(dirs[dept])
		if not txt.is_empty():
			ws.heads.set_directive(str(dept), txt)


func _add_neglect_front(dept: String) -> void:
	neglect_fronts[dept] = int(neglect_fronts.get(dept, 0)) + 1


func _clear_one_neglect_front() -> void:
	for k in neglect_fronts.keys():
		if int(neglect_fronts[k]) > 0:
			neglect_fronts[k] = int(neglect_fronts[k]) - 1
			if int(neglect_fronts[k]) <= 0:
				neglect_fronts.erase(k)
			return


func _finalize_incident(ws: WorldState, choice: String, summary: Dictionary) -> void:
	active_incident["state"] = STATE_RESOLVED
	active_incident["choice"] = choice
	active_incident["outcome_summary"] = summary
	recurring_timer = float(_cfg.get("recurring_cadence_cycles", 2.6))
	completed_incidents.append({"id": str(active_incident.get("id", "")), "choice": choice, "cycle": ws.clock.total_cycles, "summary": summary.duplicate(true)})
	while completed_incidents.size() > MAX_COMPLETED_INCIDENTS:
		completed_incidents.pop_front()


func _record_signed_report(ws: WorldState, room_id: String, kind: String, falsified: bool, summary: String) -> void:
	var rid_num := _next_report_id
	_next_report_id += 1
	signed_reports.push_front({
		"id": rid_num, "cycle": ws.clock.total_cycles, "generation": int(ws.heads.player_director.get("generation", 1)),
		"director_name": str(ws.heads.player_director.get("name", "Rowan Mercer")), "room_id": room_id,
		"kind": kind, "falsified": falsified, "audited": false, "summary": summary,
	})
	if signed_reports.size() > MAX_SIGNED_REPORTS:
		signed_reports.resize(MAX_SIGNED_REPORTS)


func to_dict() -> Dictionary:
	return {
		"opening_prompt_title": opening_prompt_title, "opening_prompt_body": opening_prompt_body,
		"opening_prompt_dismissed": opening_prompt_dismissed, "active_incident": active_incident.duplicate(true),
		"completed_incidents": completed_incidents.duplicate(true), "signed_reports": signed_reports.duplicate(true),
		"neglect_fronts": neglect_fronts.duplicate(true), "recurring_timer": recurring_timer,
		"recurring_resolved_count": recurring_resolved_count, "recurring_cursor": _recurring_cursor, "next_report_id": _next_report_id,
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	opening_prompt_title = str(data.get("opening_prompt_title", opening_prompt_title))
	opening_prompt_body = str(data.get("opening_prompt_body", opening_prompt_body))
	opening_prompt_dismissed = bool(data.get("opening_prompt_dismissed", false))
	active_incident = (data.get("active_incident", {}) as Dictionary).duplicate(true)
	completed_incidents.clear()
	for ci in data.get("completed_incidents", []):
		if ci is Dictionary:
			completed_incidents.append((ci as Dictionary).duplicate(true))
	signed_reports.clear()
	for sr in data.get("signed_reports", []):
		if sr is Dictionary:
			signed_reports.append((sr as Dictionary).duplicate(true))
	neglect_fronts = (data.get("neglect_fronts", {}) as Dictionary).duplicate(true)
	recurring_timer = float(data.get("recurring_timer", 2.6))
	recurring_resolved_count = int(data.get("recurring_resolved_count", 0))
	_recurring_cursor = int(data.get("recurring_cursor", 0))
	_next_report_id = int(data.get("next_report_id", 1))
