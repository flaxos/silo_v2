class_name ShadowOps
extends RefCounted
## Executes the first 4 Shadow-Ops levers (Spoof, Frame/Spin, Algorithmic Bias, Hard Override)
## cleanly against WorldState with upfront Compute costs, Suspicion risk, and immediate visible fallout.

const MAX_ALERTS := 24

var _cfg: Dictionary = {}
var _rumors: Dictionary = {}
var frame_cooldown_cycles: float = 0.0
var active_frame_rumor: int = 0
var active_frame_timer: float = 0.0
var alerts: Array[Dictionary] = []
var alert_seq: int = 0


func configure(balance_cfg: Dictionary) -> void:
	_cfg = balance_cfg.get("shadow_ops", {})
	_rumors = balance_cfg.get("rumors", {})
	frame_cooldown_cycles = 0.0
	active_frame_rumor = 0
	active_frame_timer = 0.0
	alerts.clear()
	alert_seq = 0


func step_timers(cycle_dt: float) -> void:
	if frame_cooldown_cycles > 0.0:
		frame_cooldown_cycles = maxf(0.0, frame_cooldown_cycles - cycle_dt)
	if active_frame_timer > 0.0:
		active_frame_timer = maxf(0.0, active_frame_timer - cycle_dt)
		if active_frame_timer <= 0.0:
			active_frame_rumor = 0


func push_alert(cycle_label: String, severity: String, title: String, detail: String, room_id: String = "") -> void:
	alert_seq += 1
	alerts.push_front({
		"cycle": cycle_label,
		"severity": severity,
		"title": title,
		"detail": detail,
		"room_id": room_id,
	})
	if alerts.size() > MAX_ALERTS:
		alerts.resize(MAX_ALERTS)
	if DisplayServer.get_name() != "headless":
		print("[SILO %s] [%s] %s :: %s" % [cycle_label, severity.to_upper(), title, detail])


func get_rumor_lookup() -> Dictionary:
	return _rumors


func get_op_spec(op_key: String) -> Dictionary:
	return _cfg.get(op_key, {})


func execute_spoof_mask_fault(ws: WorldState, room_id: String) -> bool:
	if not ws.blueprint_mode and not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF):
		return false
	if not ws.rooms.has(room_id):
		return false
	var spec := get_op_spec("spoof_mask_fault")
	var cost := 14.0 if ws.blueprint_mode else float(spec.get("compute_cost", 18.0))
	if not ws.dev_lab_enabled and ws.habitat.it_compute < cost:
		return false

	if not ws.dev_lab_enabled:
		ws.habitat.it_compute -= cost
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(spec.get("suspicion_delta", 5.0)), 0.0, 100.0)
	ws.rooms[room_id]["spoof_mask_cycles"] = float(spec.get("duration_cycles", 2.5))
	var rname := str(ws.rooms[room_id]["name"])
	if ws.blueprint_mode:
		ws.sys_campaign.record_it_action(ws.clock.sim_elapsed_seconds)
		ws.dwellers.apply_room_grievance_shift(room_id, -4.5)
		if str(ws.rooms[room_id].get("crisis_state", "")) == VaultAndCrises.CRISIS_STRIKE:
			ws.rooms[room_id]["crisis_state"] = VaultAndCrises.CRISIS_NONE
		ws.causal_log.emit_event(
			ws.clock.sim_elapsed_seconds,
			ws.clock.format_label(),
			"spoof_mask_fault",
			"warn",
			room_id,
			"",
			"TELEMETRY MASKED: %s" % rname.to_upper(),
			"Suppressed crew warning indicators for 2.5 cycles (-4.5 room grievance, +5% Suspicion)."
		)

	push_alert(ws.clock.format_label(), "ops", "TELEMETRY SPOOFED: %s" % rname, "Diagnostic wear masked from Council & Engineering for 2.5 Cycles.", room_id)
	return true


func execute_spoof_fake_hazard(ws: WorldState, room_id: String) -> bool:
	if not ws.blueprint_mode and not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF):
		return false
	if not ws.rooms.has(room_id):
		return false
	var spec := get_op_spec("spoof_fake_hazard")
	var cost := 18.0 if ws.blueprint_mode else float(spec.get("compute_cost", 22.0))
	if not ws.dev_lab_enabled and ws.habitat.it_compute < cost:
		return false

	if not ws.dev_lab_enabled:
		ws.habitat.it_compute -= cost
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(spec.get("suspicion_delta", 7.0)), 0.0, 100.0)
	ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - float(spec.get("unrest_relief", 6.5)), 0.0, 100.0)
	ws.rooms[room_id]["fake_hazard_cycles"] = float(spec.get("duration_cycles", 2.0))
	ws.dwellers.seed_rumor_wave(7, 0.14, ws.rng)

	var rname := str(ws.rooms[room_id]["name"])
	if ws.blueprint_mode:
		ws.sys_campaign.record_it_action(ws.clock.sim_elapsed_seconds)
		ws.dwellers.apply_room_grievance_shift(room_id, -5.5)
		if str(ws.rooms[room_id].get("crisis_state", "")) == VaultAndCrises.CRISIS_STRIKE:
			ws.rooms[room_id]["crisis_state"] = VaultAndCrises.CRISIS_NONE
		ws._fill_room_buffers()
		ws.causal_log.emit_event(
			ws.clock.sim_elapsed_seconds,
			ws.clock.format_label(),
			"spoof_fake_hazard",
			"warn",
			room_id,
			"",
			"FAKE HAZARD ALARM: %s" % rname.to_upper(),
			"Triggered false hazard evacuation clearing bay strike & diverting workers (+7% Suspicion)."
		)
	ws.heads.set_directive("security", "Responding to emergency gas telemetry alarm in %s." % rname)
	push_alert(ws.clock.format_label(), "ops", "FAKE HAZARD ALARM: %s" % rname, "Evacuating floor & diverting crews along The Spine.", room_id)
	ws.vault.on_fake_hazard_triggered(ws, room_id)
	return true


func execute_frame_department(ws: WorldState, target_dept: String) -> bool:
	if not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_WIRETAP):
		return false
	if frame_cooldown_cycles > 0.0 or not ws.heads.heads.has(target_dept):
		return false
	var spec := get_op_spec("frame_department")
	var cost := float(spec.get("compute_cost", 24.0))
	if ws.habitat.it_compute < cost:
		return false

	ws.habitat.it_compute -= cost
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(spec.get("suspicion_delta", 6.0)), 0.0, 100.0)
	ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - float(spec.get("unrest_relief", 11.5)), 0.0, 100.0)
	ws.dwellers.apply_grievance_shift(-7.5)

	ws.heads.adjust_head(
		target_dept,
		float(spec.get("target_loyalty_delta", -14.0)),
		float(spec.get("target_suspicion_delta", 9.0))
	)
	frame_cooldown_cycles = float(spec.get("cooldown_cycles", 1.25))

	var rumor_code := 2
	match target_dept:
		"council":
			rumor_code = 2
		"engineering":
			rumor_code = 3
		"security":
			rumor_code = 4
		"deep_labor":
			rumor_code = 5
	active_frame_rumor = rumor_code
	active_frame_timer = 2.0
	ws.dwellers.seed_rumor_wave(rumor_code, 0.35, ws.rng)

	var h := ws.heads.get_head(target_dept)
	var office := str(h.get("office_room", ""))
	push_alert(ws.clock.format_label(), "ops", "REPORT SPUN: BLAMED %s" % target_dept.to_upper(), "Leaked doctored logs targeting %s. Public unrest deflected!" % str(h.get("name", target_dept)), office)
	return true


func execute_set_bias(ws: WorldState, axis: String, mode: int) -> bool:
	var max_mode := HabitatSim.BIAS_REST if axis == "porter" else HabitatSim.BIAS_B
	var clamped := clampi(mode, 0, max_mode)
	var spec := get_op_spec("bias_update")
	var cost := float(spec.get("compute_cost", 10.0))
	if ws.habitat.it_compute < cost:
		return false

	var changed := false
	match axis:
		"ration":
			changed = (ws.habitat.ration_bias != clamped)
			ws.habitat.ration_bias = clamped
		"porter":
			changed = (ws.habitat.porter_bias != clamped)
			ws.habitat.porter_bias = clamped
		"maintenance":
			changed = (ws.habitat.maintenance_bias != clamped)
			ws.habitat.maintenance_bias = clamped
		_:
			return false

	if not changed:
		return true

	ws.habitat.it_compute -= cost
	if clamped == HabitatSim.BIAS_A or clamped == HabitatSim.BIAS_B:
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(spec.get("suspicion_delta", 2.5)), 0.0, 100.0)
	push_alert(ws.clock.format_label(), "ops", "ALGORITHMIC BIAS UPDATED", "Reweighted %s dispatch logic across Silo terminals." % axis.to_upper(), ws.resolve_room_tag("it_core"))
	return true


func execute_toggle_door_lock(ws: WorldState, room_id: String) -> bool:
	if not ws.rooms.has(room_id):
		return false
	var r: Dictionary = ws.rooms[room_id]
	var currently_locked := bool(r.get("door_locked", false))
	var spec := get_op_spec("override_lock_door")
	var cost := float(spec.get("compute_cost", 14.0)) if not currently_locked else 4.0
	if not ws.dev_lab_enabled and ws.habitat.it_compute < cost:
		return false

	if not ws.dev_lab_enabled:
		ws.habitat.it_compute -= cost
	r["door_locked"] = not currently_locked
	if ws.blueprint_mode:
		ws.sys_campaign.record_it_action(ws.clock.sim_elapsed_seconds)
		ws._fill_room_buffers()
		ws.causal_log.emit_event(
			ws.clock.sim_elapsed_seconds,
			ws.clock.format_label(),
			"door_lock_override",
			"warn" if not currently_locked else "info",
			room_id,
			"",
			"%s: %s" % ["BLAST DOORS SEALED" if not currently_locked else "BLAST DOORS RELEASED", str(r["name"]).to_upper()],
			"Lockdown blocks Porters and seals vents in %s." % str(r["name"]) if not currently_locked else "Cleared bulkhead lockdown on %s." % str(r["name"])
		)
	if not currently_locked:
		ws.campaign.record_hard_override()
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(spec.get("suspicion_delta", 11.5)), 0.0, 100.0)
		push_alert(ws.clock.format_label(), "warn", "HARD OVERRIDE: BLAST DOORS SEALED", "Locked bulkheads on %s (+11.5 IT Suspicion)." % str(r["name"]), room_id)
	else:
		push_alert(ws.clock.format_label(), "info", "BLAST DOORS RELEASED", "Restored normal passage into %s." % str(r["name"]), room_id)
	return true


func execute_toggle_breaker(ws: WorldState, room_id: String) -> bool:
	if not ws.rooms.has(room_id):
		return false
	var r: Dictionary = ws.rooms[room_id]
	var currently_cut := bool(r.get("breaker_cut", false))
	var spec := get_op_spec("override_cut_breaker")
	var cost := float(spec.get("compute_cost", 10.0)) if not currently_cut else 2.0
	if ws.habitat.it_compute < cost:
		return false

	ws.habitat.it_compute -= cost
	r["breaker_cut"] = not currently_cut
	if not currently_cut:
		ws.campaign.record_hard_override()
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(spec.get("suspicion_delta", 8.5)), 0.0, 100.0)
		push_alert(ws.clock.format_label(), "warn", "HARD OVERRIDE: BREAKER KILLED", "Cut power to %s to shed grid load (+8.5 IT Suspicion)." % str(r["name"]), room_id)
	else:
		push_alert(ws.clock.format_label(), "info", "BREAKER RESTORED", "Re-energized %s." % str(r["name"]), room_id)
	return true


func execute_toggle_badge(ws: WorldState, dweller_idx: int) -> bool:
	if dweller_idx < 0 or dweller_idx >= ws.dwellers.count:
		return false
	var spec := get_op_spec("override_revoke_badge")
	var cost := float(spec.get("compute_cost", 12.0))
	if ws.habitat.it_compute < cost:
		return false

	if not ws.dev_lab_enabled:
		ws.habitat.it_compute -= cost
	var now_revoked := ws.dwellers.toggle_badge_revoked(dweller_idx)
	var cname := ws.dwellers.names[dweller_idx]
	var croom := ws.dwellers.room_ids[ws.dwellers.current_room_idx[dweller_idx]]
	if ws.blueprint_mode:
		ws.sys_campaign.record_it_action(ws.clock.sim_elapsed_seconds)
		ws.dwellers.apply_grievance_shift(2.0 if now_revoked else -1.5, ws.dwellers.stratum[dweller_idx])
	if now_revoked:
		ws.campaign.record_hard_override()
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(spec.get("suspicion_delta", 7.5)), 0.0, 100.0)
		push_alert(ws.clock.format_label(), "warn", "BADGE REVOKED: %s" % cname, "Locked citizen out of work terminals (+7.5 IT Suspicion).", croom)
	else:
		push_alert(ws.clock.format_label(), "info", "BADGE RESTORED: %s" % cname, "Reinstated standard Silo access clearance.", croom)
	return true
