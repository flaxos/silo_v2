class_name ITOperations
extends RefCounted
## Sprint 5 Dual-Duty IT Operations & Mediated Evidence Engine.
## Models information mediation ("what each department learns, when, and on what evidence")
## with multi-channel blind spots (Sensor vs. CCTV/Badges vs. Informant) and signed IT filings.
## 100% SceneTree-independent and deterministic via WorldState.rng.

const STATE_NONE := "none"
const STATE_ACTIVE := "active"
const STATE_AWAITING_FALLOUT := "awaiting_fallout"
const STATE_RESOLVED := "resolved"

const CHANNEL_CAMERA_BADGES := "camera_badges"
const CHANNEL_INFORMANT := "informant"

const CHOICE_HONEST := "honest"
const CHOICE_ALTER := "alter"
const CHOICE_EXPIRED := "expired"

var _cfg: Dictionary = {}
var opening_prompt_title: String = ""
var opening_prompt_body: String = ""
var opening_prompt_dismissed: bool = false

var active_incident: Dictionary = {}
var completed_incidents: Array[Dictionary] = []
var signed_reports: Array[Dictionary] = []
var _next_report_id: int = 1


func configure(incidents_cfg: Dictionary, ws: WorldState) -> void:
	_cfg = incidents_cfg.duplicate(true)
	opening_prompt_title = str(_cfg.get("opening_prompt_title", "IT CORE PRIORITY DIRECTIVE"))
	opening_prompt_body = str(_cfg.get("opening_prompt_body", ""))
	opening_prompt_dismissed = false
	active_incident.clear()
	completed_incidents.clear()
	signed_reports.clear()
	_next_report_id = 1

	var inc_def: Dictionary = _cfg.get("contested_parts_shipment", {})
	if inc_def.is_empty():
		return

	var rid := str(inc_def.get("room_id", "l06_water_reservoir_tanks"))
	var comp_rid := str(inc_def.get("competing_room_id", "l09_main_generator_cavern"))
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


func has_informant_in_room(ws: WorldState, room_id: String) -> bool:
	if ws == null or room_id.is_empty():
		return false
	if not ws.dwellers.room_id_to_idx.has(room_id):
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
	if not ws.rooms.has(room_id):
		return false
	if bool(ws.rooms[room_id].get("cctv_online", true)):
		return false
	var inc_def := _get_incident_def()
	var cost := float(inc_def.get("cctv_repair_compute", 10.0))
	if ws.habitat.it_compute < cost:
		return false

	ws.habitat.it_compute -= cost
	ws.rooms[room_id]["cctv_online"] = true
	if str(active_incident.get("state", STATE_NONE)) == STATE_ACTIVE and str(active_incident.get("room_id", "")) == room_id:
		active_incident["camera_badge_checked"] = true

	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"info",
		"CCTV RELAY RESTORED: %s" % str(ws.rooms[room_id].get("name", room_id)),
		"Visual camera feed & badge swipe logs verified (-%d CMP)." % int(cost),
		room_id
	)
	return true


func check_evidence(ws: WorldState, channel: String) -> bool:
	if str(active_incident.get("state", STATE_NONE)) != STATE_ACTIVE:
		return false
	var inc_def := _get_incident_def()
	var rid := str(active_incident.get("room_id", "l06_water_reservoir_tanks"))

	if channel == CHANNEL_CAMERA_BADGES:
		if bool(active_incident.get("camera_badge_checked", false)):
			return false
		if not bool(ws.rooms.get(rid, {}).get("cctv_online", true)):
			return repair_cctv_relay(ws, rid)
		active_incident["camera_badge_checked"] = true
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"info",
			"BADGE & CCTV VERIFIED: %s" % str(ws.get_room(rid).get("name", rid)),
			"Confirmed real piston wear & Engineering crew badge history (0 CMP).",
			rid
		)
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
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"ops",
			"DEEP INFORMANT BRIEFING RECEIVED",
			"Confirmed Deep crews expect ration cuts — forewarning stewards reduces Labor panic (%s)." % ("0 CMP via Network" if has_free else "-%d CMP" % int(cost)),
			rid
		)
		return true

	return false


func hold_report(ws: WorldState, extend_window: bool = false) -> bool:
	if str(active_incident.get("state", STATE_NONE)) != STATE_ACTIVE:
		return false
	active_incident["held_reviewed"] = true
	if not extend_window:
		return true
	if bool(active_incident.get("extended", false)):
		return false
	var inc_def := _get_incident_def()
	var cost := float(inc_def.get("hold_extension_compute", 4.0))
	var bonus := float(inc_def.get("hold_extension_cycles", 0.55))
	if ws.habitat.it_compute < cost:
		return false

	ws.habitat.it_compute -= cost
	active_incident["extended"] = true
	active_incident["deadline_cycles"] = float(active_incident.get("deadline_cycles", 1.65)) + bonus
	var rid := str(active_incident.get("room_id", "l06_water_reservoir_tanks"))
	if ws.rooms.has(rid):
		ws.rooms[rid]["repair_hold_cycles"] = float(ws.rooms[rid].get("repair_hold_cycles", 0.0)) + bonus
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"info",
		"SHIPMENT STALLED (+%.2f CYCLES)" % bonus,
		"Held Engineering parts dispatch briefly to cross-check evidence (-%d CMP)." % int(cost),
		rid
	)
	return true


func file_report(ws: WorldState, choice: String) -> bool:
	if str(active_incident.get("state", STATE_NONE)) != STATE_ACTIVE:
		return false
	if choice != CHOICE_HONEST and choice != CHOICE_ALTER:
		return false

	var inc_def := _get_incident_def()
	var rid := str(active_incident.get("room_id", "l06_water_reservoir_tanks"))
	var comp_rid := str(active_incident.get("competing_room_id", "l09_main_generator_cavern"))

	if choice == CHOICE_HONEST:
		var hcfg: Dictionary = inc_def.get("honest", {})
		var cost := float(hcfg.get("compute_cost", 10.0))
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		opening_prompt_dismissed = true

		# Release L06 repair hold & apply contested parts repair directly to L06 Water Reservoir!
		if ws.rooms.has(rid):
			ws.rooms[rid]["repair_hold_cycles"] = 0.0
		if ws.habitat.machines.has(rid):
			ws.habitat.machines[rid]["wear"] = maxf(8.0, float(ws.habitat.machines[rid]["wear"]) - float(hcfg.get("target_wear_drop", 34.0)))
			ws.habitat._warned_machines[rid] = false

		# Distinct behavioral responses across all 3 watching departments
		ws.heads.adjust_head("engineering", float(hcfg.get("eng_loyalty", 14.0)), float(hcfg.get("eng_susp", -10.0)))
		ws.heads.adjust_head("council", float(hcfg.get("council_loyalty", -12.0)), float(hcfg.get("council_susp", 8.0)))

		var buffered := bool(active_incident.get("informant_checked", false))
		var g_shock := float(hcfg.get("deep_grievance_buffered", 4.0)) if buffered else float(hcfg.get("deep_grievance_shock", 9.0))
		var labor_loy := float(hcfg.get("deep_labor_loyalty_buffered", -2.0)) if buffered else float(hcfg.get("deep_labor_loyalty", -6.0))
		ws.dwellers.apply_grievance_shift(g_shock, DwellerStore.STRATUM_DEEP)
		ws.dwellers.seed_rumor_wave(1, 0.20, ws.rng)
		ws.heads.adjust_head("deep_labor", labor_loy, 3.0 if not buffered else 1.0)

		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(hcfg.get("global_susp", -4.0)), 0.0, 100.0)
		ws.heads.set_directive("engineering", str(hcfg.get("eng_directive", "")))
		ws.heads.set_directive("council", str(hcfg.get("council_directive", "")))
		ws.heads.set_directive("deep_labor", str(hcfg.get("labor_directive", "")))

		_record_signed_report(ws, rid, CHOICE_HONEST, false, "Verified L06 piston wear & authorized emergency parts diversion.")
		var summary := {
			"choice": CHOICE_HONEST,
			"who_got_parts": "L06 Water Reservoir received the 8.0 Spare Parts immediately (L06 Wear -%d%%)." % int(hcfg.get("target_wear_drop", 34.0)),
			"water_impact": "Water service stabilized above critical thresholds before pressure collapsed.",
			"trust_impact": "Engineering Loyalty +14 (trusted telemetry); Council Loyalty -12 & Suspicion +8 (angered by unbuffered shortage); Deep grievance +%d%%%s." % [
				int(g_shock), " (buffered by Informant Intel)" if buffered else ""
			],
			"vault_hook": "",
		}
		_finalize_incident(ws, CHOICE_HONEST, summary)
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"info",
			"PARTS DIVERTED TO L06 — HONEST FILING",
			"Engineering repaired L06 Water Reservoir (-34% wear). Council & Deep Labor reacted to the shortfall.",
			rid
		)
		return true

	# CHOICE_ALTER: Smooth report diverts parts to L09, pleases Council now, then triggers delayed L06 fallout!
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
	ws.heads.set_directive("engineering", str(acfg.get("immediate_eng_directive", "")))
	ws.heads.set_directive("council", str(acfg.get("immediate_council_directive", "")))
	ws.heads.set_directive("deep_labor", str(acfg.get("immediate_labor_directive", "")))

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
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"ops",
		"ALTERED REPORT FILED — PARTS SENT TO L09",
		"Council calmed for this shift & L09 Generator serviced — but uncalibrated L06 pump remains exposed!",
		comp_rid
	)
	return true


func step(ws: WorldState, cycle_dt: float) -> void:
	if cycle_dt <= 0.0 or active_incident.is_empty():
		return
	var st := str(active_incident.get("state", STATE_NONE))
	if st == STATE_ACTIVE:
		active_incident["elapsed_cycles"] = float(active_incident.get("elapsed_cycles", 0.0)) + cycle_dt
		if float(active_incident["elapsed_cycles"]) >= float(active_incident.get("deadline_cycles", 1.65)):
			_resolve_expired(ws)
	elif st == STATE_AWAITING_FALLOUT:
		active_incident["fallout_timer"] = maxf(0.0, float(active_incident.get("fallout_timer", 0.0)) - cycle_dt)
		if float(active_incident["fallout_timer"]) <= 0.0:
			_apply_delayed_fallout(ws)


func dismiss_opening_prompt() -> bool:
	opening_prompt_dismissed = true
	return true


func _resolve_expired(ws: WorldState) -> void:
	var inc_def := _get_incident_def()
	var ecfg: Dictionary = inc_def.get("expire", {})
	var rid := str(active_incident.get("room_id", "l06_water_reservoir_tanks"))
	var comp_rid := str(active_incident.get("competing_room_id", "l09_main_generator_cavern"))

	opening_prompt_dismissed = true
	if ws.rooms.has(rid):
		ws.rooms[rid]["repair_hold_cycles"] = float(ecfg.get("repair_hold_cycles", 1.0))
	if ws.habitat.machines.has(comp_rid):
		ws.habitat.machines[comp_rid]["wear"] = maxf(8.0, float(ws.habitat.machines[comp_rid]["wear"]) - float(ecfg.get("competing_wear_drop", 22.0)))

	active_incident["state"] = STATE_AWAITING_FALLOUT
	active_incident["choice"] = CHOICE_EXPIRED
	active_incident["fallout_timer"] = float(inc_def.get("expire_fallout_delay_cycles", 0.45))
	ws.heads.set_directive("engineering", str(ecfg.get("eng_directive", "")))
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"warn",
		"SHIPMENT DEADLINE EXPIRED ON L06",
		"IT held without filing — Vance defaulted parts to L09 while L06 pump pressure keeps dropping!",
		rid
	)


func _apply_delayed_fallout(ws: WorldState) -> void:
	var inc_def := _get_incident_def()
	var choice := str(active_incident.get("choice", CHOICE_ALTER))
	var cfg_key := "expire" if choice == CHOICE_EXPIRED else "alter"
	var fcfg: Dictionary = inc_def.get(cfg_key, {})
	var rid := str(active_incident.get("room_id", "l06_water_reservoir_tanks"))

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
	ws.dwellers.seed_rumor_wave(1, 0.25, ws.rng)

	if choice == CHOICE_EXPIRED:
		ws.heads.set_directive("council", str(fcfg.get("council_directive", "")))
		ws.heads.set_directive("deep_labor", str(fcfg.get("labor_directive", "")))
	else:
		ws.heads.set_directive("engineering", str(fcfg.get("fallout_eng_directive", "")))
		ws.heads.set_directive("deep_labor", str(fcfg.get("fallout_labor_directive", "")))

	var summary := {
		"choice": choice,
		"who_got_parts": "L09 Main Generator took the 8.0 Spare Parts (%s)." % ("cutoff expired" if choice == CHOICE_EXPIRED else "diverted via altered report"),
		"water_impact": "L06 reservoir buckled! Pump Wear +%d%% -> Water & Air dropped -%d%% across the Silo." % [int(w_surge), int(h2o_drop)],
		"trust_impact": (
			"Engineering Loyalty -10 / Council Loyalty -8 (angry over IT delay)."
			if choice == CHOICE_EXPIRED
			else "Engineering Loyalty -16 & Suspicion +14 (Vance discovered your falsified IT signature); Council kept quiet (+12)."
		),
		"vault_hook": str(inc_def.get("alter", {}).get("vault_hook", "")),
	}
	_finalize_incident(ws, choice, summary)
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"critical",
		"L06 WATER FALLOUT — %s" % ("SHIPMENT EXPIRED" if choice == CHOICE_EXPIRED else "ALTERED LOG EXPOSED"),
		"Water/Air dropped -%d%%! %s Open DESK [T] for full breakdown." % [int(h2o_drop), summary["trust_impact"]],
		rid
	)


func _finalize_incident(ws: WorldState, choice: String, summary: Dictionary) -> void:
	active_incident["state"] = STATE_RESOLVED
	active_incident["choice"] = choice
	active_incident["outcome_summary"] = summary
	completed_incidents.append({
		"id": str(active_incident.get("id", "")),
		"choice": choice,
		"cycle": ws.clock.total_cycles,
		"summary": summary.duplicate(true),
	})


func _record_signed_report(ws: WorldState, room_id: String, kind: String, falsified: bool, summary: String) -> void:
	var rid_num := _next_report_id
	_next_report_id += 1
	signed_reports.push_front({
		"id": rid_num,
		"cycle": ws.clock.total_cycles,
		"generation": int(ws.heads.player_director.get("generation", 1)),
		"director_name": str(ws.heads.player_director.get("name", "Rowan Mercer")),
		"room_id": room_id,
		"kind": kind,
		"falsified": falsified,
		"summary": summary,
	})


func _get_incident_def() -> Dictionary:
	return _cfg.get("contested_parts_shipment", {})


func to_dict() -> Dictionary:
	return {
		"opening_prompt_title": opening_prompt_title,
		"opening_prompt_body": opening_prompt_body,
		"opening_prompt_dismissed": opening_prompt_dismissed,
		"active_incident": active_incident.duplicate(true),
		"completed_incidents": completed_incidents.duplicate(true),
		"signed_reports": signed_reports.duplicate(true),
		"next_report_id": _next_report_id,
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
	_next_report_id = int(data.get("next_report_id", 1))
