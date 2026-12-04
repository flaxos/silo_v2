class_name CounterEspionage
extends RefCounted
## Sprint 5B Rival Counter-Espionage Engine.
## Handles Signature Audit Probes (triggered on falsified IT filings or >=50% Suspicion)
## and Canary Wiretap Traps (testing room wiretaps when Suspicion >= 55%).
## 100% SceneTree-independent and deterministic.

const ACTION_SCRUB := "scrub"
const ACTION_DEFLECT := "deflect"
const ACTION_ADMIT := "admit"

var _cfg: Dictionary = {}
var active_probe: Dictionary = {}
var probes_resolved: int = 0
var canary_trips: int = 0
var _probe_cooldown: float = 0.0
var _next_probe_id: int = 1


func configure(incidents_cfg: Dictionary) -> void:
	_cfg = incidents_cfg.get("counter_espionage", {}).duplicate(true)
	active_probe.clear()
	probes_resolved = 0
	canary_trips = 0
	_probe_cooldown = 0.0
	_next_probe_id = 1


func step(ws: WorldState, cycle_dt: float) -> void:
	if cycle_dt <= 0.0 or _cfg.is_empty():
		return

	if _probe_cooldown > 0.0:
		_probe_cooldown = maxf(0.0, _probe_cooldown - cycle_dt)

	if active_probe.is_empty() and _probe_cooldown <= 0.0:
		_maybe_launch_probe(ws)
	elif not active_probe.is_empty():
		active_probe["elapsed"] = float(active_probe.get("elapsed", 0.0)) + cycle_dt
		if float(active_probe["elapsed"]) >= float(active_probe.get("deadline", 1.5)):
			_resolve_probe_internal(ws, ACTION_ADMIT, true)

	_step_canary_wiretaps(ws, cycle_dt)


func resolve_probe(ws: WorldState, action: String) -> bool:
	if active_probe.is_empty():
		return false
	if action not in [ACTION_SCRUB, ACTION_DEFLECT, ACTION_ADMIT]:
		return false
	return _resolve_probe_internal(ws, action, false)


func cancel_wiretap(ws: WorldState, room_id: String) -> bool:
	if not ws.vault.wiretaps.has(room_id):
		return false
	var cost := float(_cfg.get("cancel_wiretap_compute", 2.0))
	if ws.habitat.it_compute < cost:
		return false
	ws.habitat.it_compute -= cost
	ws.vault.wiretaps.erase(room_id)
	if ws.rooms.has(room_id):
		ws.rooms[room_id]["wiretap_cycles"] = 0.0
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"info",
		"WIRETAP PULLED SAFELY: %s" % str(ws.get_room(room_id).get("name", room_id)),
		"Disconnected tap before rival Security analysts sprung a canary leak (-%d CMP)." % int(cost),
		room_id
	)
	return true


func _maybe_launch_probe(ws: WorldState) -> void:
	var fals_th := float(_cfg.get("falsified_audit_suspicion_threshold", 32.0))
	var gen_th := float(_cfg.get("audit_suspicion_threshold", 50.0))
	var susp := ws.habitat.it_suspicion

	var target_report: Dictionary = {}
	for sr in ws.it_ops.signed_reports:
		if bool(sr.get("falsified", false)) and not bool(sr.get("audited", false)):
			target_report = sr
			break

	var triggered_by_falsified := (not target_report.is_empty()) and (susp >= fals_th)
	var triggered_by_heat := susp >= gen_th
	if not triggered_by_falsified and not triggered_by_heat:
		return

	var rep_rid := str(target_report.get("room_id", ""))
	var dept := "engineering" if (triggered_by_falsified and ws.resolver.has_room_tag(rep_rid, "water_reservoir")) else "security"
	if triggered_by_falsified and ws.resolver.has_room_tag(rep_rid, "air_scrubber"):
		dept = "engineering"
	elif triggered_by_falsified and ws.resolver.has_room_tag(rep_rid, "deep_mess"):
		dept = "deep_labor"

	var head := ws.heads.get_head(dept)
	var head_name := str(head.get("name", dept.to_upper()))
	var office := str(head.get("office_room", ws.resolve_room_tag("security_hq")))
	var rep_id := int(target_report.get("id", -1)) if not target_report.is_empty() else -1
	if not target_report.is_empty():
		target_report["audited"] = true

	var deadline := float(_cfg.get("audit_probe_deadline_cycles", 1.5))
	var reason_txt := (
		"%s pulled signed IT report #%d (%s) for forensic discrepancy audit!" % [head_name, rep_id, str(target_report.get("room_id", ""))]
		if rep_id > 0
		else "%s launched a spot check on IT Core telemetry signatures (>%d%% Suspicion)!" % [head_name, int(gen_th)]
	)

	var pid := _next_probe_id
	_next_probe_id += 1
	active_probe = {
		"id": pid,
		"probing_dept": dept,
		"probing_head": head_name,
		"office_room": office,
		"report_id": rep_id,
		"summary": reason_txt,
		"elapsed": 0.0,
		"deadline": deadline,
	}
	_probe_cooldown = float(_cfg.get("audit_probe_cooldown_cycles", 3.0))
	ws.heads.set_directive(dept, "Conducting live signature audit probe against IT Core!")
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"critical",
		"SIGNATURE AUDIT PROBE #%d!" % pid,
		"%s Open DESK [T] to Scrub, Deflect, or Admit within %.1f Cycles." % [reason_txt, deadline],
		office
	)


func _resolve_probe_internal(ws: WorldState, action: String, expired: bool) -> bool:
	var dept := str(active_probe.get("probing_dept", "security"))
	var hname := str(active_probe.get("probing_head", dept.to_upper()))
	var office := str(active_probe.get("office_room", ws.resolve_room_tag("security_hq")))
	var pid := int(active_probe.get("id", 0))

	if action == ACTION_SCRUB:
		if not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF):
			return false
		var cost := float(_cfg.get("scrub_compute", 16.0)) * ws.dynasty.get_vault_cost_mult(ws)
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(_cfg.get("scrub_suspicion", 3.5)), 0.0, 100.0)
		ws.heads.set_directive(dept, "Audit inconclusive — checksums matched clean baseline.")
		ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "AUDIT TRAIL SCRUBBED (#%d)" % pid, "Patched checksum logs before %s locked evidence (-%d CMP)." % [hname, int(cost)], office)
	elif action == ACTION_DEFLECT:
		if not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_WIRETAP):
			return false
		var cost := float(_cfg.get("deflect_compute", 14.0))
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(_cfg.get("deflect_suspicion", 2.0)), 0.0, 100.0)
		var l_hit := float(_cfg.get("deflect_loyalty_hit", -12.0))
		ws.heads.adjust_head(dept, l_hit, 6.0)
		ws.heads.set_directive(dept, "Blamed external sensor interference — resentful of IT deflection.")
		ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "AUDIT DEFLECTED (#%d)" % pid, "Shifted blame onto faulty field relays (-%d CMP, %s %d Loyalty)." % [int(cost), dept.to_upper(), int(l_hit)], office)
	else:
		var s_hit := float(_cfg.get("admit_suspicion", 9.0))
		var l_hit := float(_cfg.get("admit_loyalty_hit", -12.0))
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + s_hit, 0.0, 100.0)
		ws.heads.adjust_head(dept, l_hit, 10.0)
		ws.heads.set_directive(dept, "Confirmed IT reporting irregularities during audit!")
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"warn",
			"AUDIT PROBE EXPOSED (#%d)" % pid if expired else "DRIFT ADMITTED (#%d)" % pid,
			"%s logged discrepancy (+%.1f Susp, %d Loyalty)." % [hname, s_hit, int(l_hit)],
			office
		)

	active_probe.clear()
	probes_resolved += 1
	return true


func _step_canary_wiretaps(ws: WorldState, cycle_dt: float) -> void:
	var th := float(_cfg.get("canary_wiretap_suspicion_threshold", 55.0))
	var rate := float(_cfg.get("canary_risk_per_cycle", 0.65))
	var susp_hit := float(_cfg.get("canary_trip_suspicion", 8.5))
	if ws.vault.wiretaps.is_empty():
		return

	var tripped: Array[String] = []
	for rid in ws.vault.wiretaps.keys():
		var wt: Dictionary = ws.vault.wiretaps[rid]
		if ws.habitat.it_suspicion >= th:
			var next_risk := float(wt.get("canary_risk", 0.0)) + rate * cycle_dt
			wt["canary_risk"] = minf(1.0, next_risk)
			if next_risk >= 1.0:
				tripped.append(str(rid))
		else:
			wt["canary_risk"] = maxf(0.0, float(wt.get("canary_risk", 0.0)) - 0.25 * cycle_dt)

	for rid in tripped:
		ws.vault.wiretaps.erase(rid)
		if ws.rooms.has(rid):
			ws.rooms[rid]["wiretap_cycles"] = 0.0
		canary_trips += 1
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + susp_hit, 0.0, 100.0)
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"critical",
			"WIRETAP CANARY TRIPPED: %s" % str(ws.get_room(rid).get("name", rid)),
			"Rivals fed a marked decoy memo! Tap burned (+%.1f IT Suspicion)." % susp_hit,
			rid
		)


func to_dict() -> Dictionary:
	return {
		"active_probe": active_probe.duplicate(true),
		"probes_resolved": probes_resolved,
		"canary_trips": canary_trips,
		"probe_cooldown": _probe_cooldown,
		"next_probe_id": _next_probe_id,
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	active_probe = (data.get("active_probe", {}) as Dictionary).duplicate(true)
	probes_resolved = int(data.get("probes_resolved", 0))
	canary_trips = int(data.get("canary_trips", 0))
	_probe_cooldown = float(data.get("probe_cooldown", 0.0))
	_next_probe_id = int(data.get("next_probe_id", 1))
