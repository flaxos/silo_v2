class_name VaultAndCrises
extends RefCounted
## Sprint 3 Smoke-and-Mirrors Event Chains, Legacy Vault Blackmail Dossiers,
## Contraband Relics, Topside Feed Dilemmas, Room Strikes/Riots & IT-Core Security Raid Escalation.
## 100% SceneTree-independent and deterministic via WorldState.rng.

const CRISIS_NONE := "none"
const CRISIS_STRIKE := "strike"
const CRISIS_RIOT := "riot"
const CRISIS_RAID := "raid"
const MAX_DOSSIERS := 24
const MAX_COMPLETED_PLAYS := 32

var _cfg: Dictionary = {}
var _chains_cfg: Dictionary = {}

# Active room wiretaps: room_id -> {remaining, uncover_timer, uncovered, target_dept}
var wiretaps: Dictionary = {}
# Legacy Vault Blackmail Dossiers: Array[Dictionary]
var dossiers: Array[Dictionary] = []
# Contraband Relics locker: Array[Dictionary]
var relics: Array[Dictionary] = []
# Active Topside Feed (Surface Lens) Dilemma (empty when resolved)
var active_topside_dilemma: Dictionary = {}
# Multi-step Smoke & Mirrors completed plays & active cover window
var completed_plays: Array[Dictionary] = []
var smoke_cover_cycles: float = 0.0

# Strikes, Riots & IT-Core Security Raid state
var strike_rooms: Dictionary = {} # room_id -> true
var riot_rooms: Dictionary = {} # room_id -> true
var audit_active: bool = false
var audit_progress: float = 0.0

var _next_id: int = 1
var _relic_timer: float = 0.65
var _topside_timer: float = 1.35
var _dilemma_cursor: int = 0
var _secret_cursor: int = 0


func configure(balance_cfg: Dictionary, chains_cfg: Dictionary) -> void:
	_cfg = balance_cfg.get("sprint3", {})
	_chains_cfg = chains_cfg
	wiretaps.clear()
	dossiers.clear()
	relics.clear()
	active_topside_dilemma.clear()
	completed_plays.clear()
	smoke_cover_cycles = 0.0
	strike_rooms.clear()
	riot_rooms.clear()
	audit_active = false
	audit_progress = 0.0
	_next_id = 1
	_dilemma_cursor = 0
	_secret_cursor = 0
	_relic_timer = float(_cfg.get("relics", {}).get("first_spawn_cycles", 0.65))
	_topside_timer = float(_cfg.get("topside", {}).get("first_dilemma_cycles", 1.35))


func step(ws: WorldState, cycle_dt: float) -> void:
	if cycle_dt <= 0.0 or ws.habitat.outcome != HabitatSim.OUTCOME_ACTIVE:
		return

	# 1. Smoke Cover bonus suspicion decay
	if smoke_cover_cycles > 0.0:
		smoke_cover_cycles = maxf(0.0, smoke_cover_cycles - cycle_dt)
		ws.habitat.it_suspicion = maxf(0.0, ws.habitat.it_suspicion - 2.6 * cycle_dt)

	# 2. Step Room Wiretaps -> uncover real Blackmail Dossiers!
	_step_wiretaps(ws, cycle_dt)

	# 3. Periodic Contraband Relic discovery
	_step_relics(ws, cycle_dt)

	# 4. Periodic Topside Feed (Surface Lens) Dilemmas
	_step_topside(ws, cycle_dt)

	# 5. Strikes, Sector Riots & IT-Core Security Raid (> 85% IT Suspicion)
	_step_strikes_and_riots(ws, cycle_dt)
	_step_security_audit(ws, cycle_dt)


func execute_wiretap_room(ws: WorldState, room_id: String) -> bool:
	if not ws.blueprint_mode and not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_WIRETAP):
		return false
	if not ws.rooms.has(room_id):
		return false
	if wiretaps.has(room_id):
		return false
	var wcfg: Dictionary = _cfg.get("wiretap", {})
	var cost := 10.0 if ws.blueprint_mode else float(wcfg.get("compute_cost", 14.0))
	if not ws.dev_lab_enabled and ws.habitat.it_compute < cost:
		return false

	if not ws.dev_lab_enabled:
		ws.habitat.it_compute -= cost
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(wcfg.get("suspicion_delta", 2.5)), 0.0, 100.0)
	var dur := float(wcfg.get("duration_cycles", 3.0))
	var delay := 0.15 if ws.blueprint_mode else float(wcfg.get("uncover_delay_cycles", 0.55))
	var dept := _resolve_target_dept_for_room(ws.rooms[room_id])

	ws.rooms[room_id]["wiretap_cycles"] = dur
	wiretaps[room_id] = {
		"remaining": dur,
		"uncover_timer": delay,
		"uncovered": false,
		"target_dept": dept,
	}
	if ws.blueprint_mode:
		ws.sys_campaign.record_it_action(ws.clock.sim_elapsed_seconds)
		ws.causal_log.emit_event(
			ws.clock.sim_elapsed_seconds,
			ws.clock.format_label(),
			"wiretap_planted",
			"info",
			room_id,
			"",
			"WIRETAP PLANTED: %s" % str(ws.rooms[room_id]["name"]).to_upper(),
			"Intercepting %s traffic (+2.5%% Suspicion; grants local recon & +10 CMP intercept)." % dept.to_upper()
		)
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"ops",
		"WIRETAP PLANTED: %s" % str(ws.rooms[room_id]["name"]),
		"Monitoring %s comms for blackmail secrets (%.1f Cycles)." % [dept.to_upper(), dur],
		room_id
	)
	return true


func execute_dossier_action(ws: WorldState, dossier_id: int, action: String) -> bool:
	var dos := _find_dossier(dossier_id)
	if dos.is_empty() or str(dos.get("status", "")) != "active":
		return false
	var vcfg: Dictionary = _cfg.get("vault", {})
	var target_dept := str(dos.get("target_dept", "council"))
	var h := ws.heads.get_head(target_dept)
	var head_name := str(h.get("name", target_dept.to_upper()))
	var it_rid := ws.resolve_room_tag("it_core")
	var vault_rid := ws.resolve_room_tag("legacy_vault", it_rid)
	var office_rid := str(h.get("office_room", vault_rid))

	if action == "coerce":
		if not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_BLACKMAIL):
			return false
		var cost := float(vcfg.get("coerce_compute", 12.0)) * ws.dynasty.get_vault_cost_mult(ws)
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(vcfg.get("coerce_suspicion", 3.5)), 0.0, 100.0)
		ws.heads.adjust_head(
			target_dept,
			float(vcfg.get("coerce_loyalty_boost", 26.0)),
			-float(vcfg.get("coerce_head_suspicion_drop", 24.0))
		)
		dos["status"] = "spent"
		ws.heads.set_directive(target_dept, "Coerced into silence by IT Vault dossier — cooperating quietly.")

		# Crisis Climax Counterplay: Coercing Security Chief aborts an active IT-Core Audit Raid!
		if target_dept == "security" and audit_active:
			audit_active = false
			audit_progress = 0.0
			ws.habitat.it_suspicion = maxf(25.0, ws.habitat.it_suspicion - 22.0)
			if ws.rooms.has(it_rid):
				ws.rooms[it_rid]["crisis_state"] = CRISIS_NONE
			ws.shadow_ops.push_alert(
				ws.clock.format_label(),
				"ops",
				"SECURITY RAID ABORTED VIA BLACKMAIL!",
				"Coerced %s with '%s' — audit called off (-22%% IT Suspicion)!" % [head_name, str(dos["title"])],
				it_rid
			)
		else:
			ws.shadow_ops.push_alert(
				ws.clock.format_label(),
				"ops",
				"HEAD COERCED: %s" % head_name.to_upper(),
				"Leveraged '%s' (+26 Loyalty, -24 Head Suspicion)." % str(dos["title"]),
				office_rid
			)

		if str(dos.get("source_kind", "")) == "planted_relic":
			_record_play(ws, "contraband_frame", "The Contraband Frame-Up", "Planted relic -> Coerced %s from the Legacy Vault!" % head_name)
		return true

	if action == "leak":
		if not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_BLACKMAIL):
			return false
		var cost := float(vcfg.get("leak_compute", 14.0)) * ws.dynasty.get_vault_cost_mult(ws)
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(vcfg.get("leak_suspicion", 2.5)), 0.0, 100.0)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - float(vcfg.get("leak_unrest_relief", 14.0)), 0.0, 100.0)
		ws.dwellers.apply_grievance_shift(-8.5)
		ws.heads.adjust_head(target_dept, -16.0, 6.0)
		smoke_cover_cycles = maxf(smoke_cover_cycles, float(vcfg.get("leak_smoke_cover_cycles", 2.5)))
		dos["status"] = "spent"

		var rcode := _rumor_code_for_dept(target_dept)
		ws.dwellers.seed_rumor_wave(rcode, 0.32, ws.rng)

		if audit_active:
			audit_progress = maxf(0.0, audit_progress - 35.0)
			ws.habitat.it_suspicion = maxf(20.0, ws.habitat.it_suspicion - 16.0)

		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"ops",
			"DOSSIER LEAKED: %s" % str(dos["title"]).to_upper(),
			"Public uproar shifted onto %s (-14 Unrest + 2.5 Cyc Smoke Cover!)." % target_dept.to_upper(),
			office_rid
		)
		if str(dos.get("source_kind", "")) == "wiretap":
			_record_play(ws, "scapegoat_cascade", "The Scapegoat Cascade", "Wiretap -> Uncovered secret -> Leaked to deflect Unrest under Smoke Cover!")
		elif str(dos.get("source_kind", "")) == "planted_relic":
			_record_play(ws, "contraband_frame", "The Contraband Frame-Up", "Planted contraband -> Leaked scandal onto %s!" % target_dept.to_upper())
		return true

	if action == "bury":
		var cost := float(vcfg.get("bury_compute", 4.0)) * ws.dynasty.get_vault_cost_mult(ws)
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = maxf(0.0, ws.habitat.it_suspicion - float(vcfg.get("bury_suspicion_relief", 2.5)))
		dos["status"] = "buried"
		ws.dynasty.archive_buried_secret(ws, dos)
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"info",
			"SECRET BURIED IN LEGACY VAULT",
			"Archived '%s' air-gapped for future generations (-2.5 Susp)." % str(dos["title"]),
			vault_rid
		)
		return true

	return false


func execute_relic_action(ws: WorldState, relic_id: int, action: String, target_dept: String = "security") -> bool:
	var idx := _find_relic_idx(relic_id)
	if idx < 0:
		return false
	var rel: Dictionary = relics[idx]
	var rcfg: Dictionary = _cfg.get("relics", {})

	if action == "plant":
		if not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_CONTRABAND):
			return false
		if not ws.heads.heads.has(target_dept):
			target_dept = "security"
		var cost := float(rcfg.get("plant_compute", 16.0)) * ws.dynasty.get_vault_cost_mult(ws)
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(rcfg.get("plant_suspicion", 3.5)), 0.0, 100.0)
		relics.remove_at(idx)
		var h := ws.heads.get_head(target_dept)
		var it_rid := ws.resolve_room_tag("it_core")
		var vault_rid := ws.resolve_room_tag("legacy_vault", it_rid)
		var d_id := _add_dossier(
			"Planted %s (%s)" % [str(rel["name"]), str(h.get("name", target_dept))],
			target_dept,
			str(h.get("office_room", it_rid)),
			"contraband",
			"planted_relic",
			"IT planted pre-Silo contraband inside %s's office locker — ready to Coerce or Leak!" % str(h.get("name", target_dept)),
			ws.clock.total_cycles
		)
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"ops",
			"CONTRABAND PLANTED ON %s" % target_dept.to_upper(),
			"Fabricated Dossier #%d in Legacy Vault [V]. Coerce or Leak to finish the Frame-Up!" % d_id,
			str(h.get("office_room", vault_rid))
		)
		return true

	if action == "barter":
		relics.remove_at(idx)
		var gain := float(rcfg.get("barter_compute_gain", 16.0))
		var relief := float(rcfg.get("barter_unrest_relief", 8.0))
		ws.habitat.it_compute = minf(ws.habitat.max_compute, ws.habitat.it_compute + gain)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - relief, 0.0, 100.0)
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"ops",
			"RELIC BARTERED UNDERGROUND",
			"Traded %s for favors (+%d CMP, -%d Unrest)." % [str(rel["name"]), int(gain), int(relief)],
			str(rel.get("room_id", ws.resolve_room_tag("supply_warehouse")))
		)
		return true

	if action == "suppress":
		var cost := float(rcfg.get("suppress_compute", 6.0)) * ws.dynasty.get_vault_cost_mult(ws)
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		var s_drop := float(rcfg.get("suppress_suspicion_relief", 4.5))
		ws.habitat.it_suspicion = maxf(0.0, ws.habitat.it_suspicion - s_drop)
		relics.remove_at(idx)
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"info",
			"CONTRABAND SUPPRESSED IN VAULT",
			"Locked %s inside the Legacy Vault (-%.1f IT Suspicion)." % [str(rel["name"]), s_drop],
			ws.resolve_room_tag("legacy_vault", ws.resolve_room_tag("it_core"))
		)
		return true

	return false


func execute_topside_choice(ws: WorldState, choice: String) -> bool:
	if active_topside_dilemma.is_empty():
		return false
	var tcfg: Dictionary = _cfg.get("topside", {})
	var rid := str(active_topside_dilemma.get("room_id", ws.resolve_room_tag("crown_cafeteria", ws.resolve_room_tag("canteen"))))

	if choice == "filter":
		var cost := float(tcfg.get("filter_compute", 14.0))
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(tcfg.get("filter_suspicion", 3.0)), 0.0, 100.0)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - float(tcfg.get("filter_unrest_relief", 6.0)), 0.0, 100.0)
		active_topside_dilemma.clear()
		ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "TOPSIDE FEED FILTERED", "Scrubbed horizon anomaly cleanly (-6 Unrest, low Suspicion).", rid)
		return true

	if choice == "spin":
		if not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_RIGGING):
			return false
		var cost := float(tcfg.get("spin_compute", 18.0))
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(tcfg.get("spin_suspicion", 4.5)), 0.0, 100.0)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - float(tcfg.get("spin_unrest_relief", 11.0)), 0.0, 100.0)
		ws.heads.adjust_head("council", 10.0, -4.0)
		smoke_cover_cycles = maxf(smoke_cover_cycles, 1.5)
		active_topside_dilemma.clear()
		ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "TOPSIDE FEED SPUN AS TOXIC STORM", "Turned external fear into compliance (-11 Unrest, +10 Council Loyalty).", rid)
		return true

	if choice == "censor":
		var cost := float(tcfg.get("censor_compute", 8.0))
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(tcfg.get("censor_suspicion", 9.5)), 0.0, 100.0)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - float(tcfg.get("censor_unrest_relief", 4.0)), 0.0, 100.0)
		active_topside_dilemma.clear()
		ws.shadow_ops.push_alert(ws.clock.format_label(), "warn", "TOPSIDE FEED BLACKED OUT", "Censored Crown viewscreen immediately (+9.5 IT Suspicion).", rid)
		return true

	return false


func on_fake_hazard_triggered(ws: WorldState, room_id: String) -> void:
	## Chainable Misdirection Hook: Fake Hazard Alarm on a Striking/Rioting/Restless room = The Phantom Leak!
	var was_crisis := strike_rooms.has(room_id) or riot_rooms.has(room_id)
	var avg_g := ws.dwellers.get_room_avg_grievance(room_id)
	var is_hot_room := avg_g >= 35.0 or (ws.habitat.civil_unrest >= 25.0 and ws.dwellers.get_room_occupant_count(room_id) >= 4)
	if was_crisis or is_hot_room:
		strike_rooms.erase(room_id)
		riot_rooms.erase(room_id)
		if ws.rooms.has(room_id) and str(ws.rooms[room_id].get("crisis_state", "")) != CRISIS_RAID:
			ws.rooms[room_id]["crisis_state"] = CRISIS_NONE
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - 8.0, 0.0, 100.0)
		ws.habitat.it_suspicion = maxf(0.0, ws.habitat.it_suspicion - 3.0)
		smoke_cover_cycles = maxf(smoke_cover_cycles, 2.0)
		_record_play(ws, "phantom_leak", "The Phantom Leak", "Evacuated restless %s via fake hazard without calling Security!" % str(ws.get_room(room_id).get("name", room_id)))


func get_active_dossier_count() -> int:
	var n := 0
	for d in dossiers:
		if str(d.get("status", "")) == "active":
			n += 1
	return n


func get_buried_dossier_count() -> int:
	var n := 0
	for d in dossiers:
		if str(d.get("status", "")) == "buried":
			n += 1
	return n


func has_completed_play(play_id: String) -> bool:
	for p in completed_plays:
		if str(p.get("id", "")) == play_id:
			return true
	return false


func _step_wiretaps(ws: WorldState, cycle_dt: float) -> void:
	var expired: Array[String] = []
	for rid in wiretaps.keys():
		var wt: Dictionary = wiretaps[rid]
		wt["remaining"] = maxf(0.0, float(wt["remaining"]) - cycle_dt)
		if ws.rooms.has(rid):
			ws.rooms[rid]["wiretap_cycles"] = float(wt["remaining"])
		if not bool(wt["uncovered"]):
			wt["uncover_timer"] = float(wt["uncover_timer"]) - cycle_dt
			if float(wt["uncover_timer"]) <= 0.0:
				wt["uncovered"] = true
				_uncover_wiretap_secret(ws, rid, str(wt["target_dept"]))
		if float(wt["remaining"]) <= 0.0:
			expired.append(rid)
	for rid in expired:
		wiretaps.erase(rid)


func _uncover_wiretap_secret(ws: WorldState, room_id: String, target_dept: String) -> void:
	if ws.blueprint_mode:
		ws.knowledge.record_informant_intel(ws, room_id, ws.clock.sim_elapsed_seconds)
		ws.habitat.it_compute = minf(50.0, ws.habitat.it_compute + 10.0)
	var all_secrets: Dictionary = _chains_cfg.get("wiretap_secrets", {})
	var list: Array = all_secrets.get(target_dept, all_secrets.get("council", []))
	var pick := {
		"title": "%s Intercepted Shift Ledger" % str(ws.get_room(room_id).get("name", room_id)),
		"secret_type": "skimming",
		"summary": "Captured %s shift override log from %s (+10 CMP & local telemetry intel)." % [target_dept.to_upper(), str(ws.get_room(room_id).get("name", room_id))],
	}
	if not list.is_empty():
		pick = list[_secret_cursor % list.size()]
	_secret_cursor += 1
	var d_id := _add_dossier(
		str(pick["title"]),
		target_dept,
		room_id,
		str(pick.get("secret_type", "skimming")),
		"wiretap",
		str(pick["summary"]),
		ws.clock.total_cycles
	)
	if ws.blueprint_mode:
		ws.causal_log.emit_event(
			ws.clock.sim_elapsed_seconds,
			ws.clock.format_label(),
			"wiretap_intercept",
			"info",
			room_id,
			"",
			"WIRETAP INTERCEPT (#%d): %s" % [d_id, str(pick["title"]).to_upper()],
			"Local bug captured %s comms & restored bay recon (+10 CMP)." % target_dept.to_upper()
		)
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"ops",
		"WIRETAP SECRET UNCOVERED (#%d)" % d_id,
		"'%s' stored in Legacy Vault [V] — Coerce, Leak, or Bury!" % str(pick["title"]),
		room_id
	)


func _step_relics(ws: WorldState, cycle_dt: float) -> void:
	var rcfg: Dictionary = _cfg.get("relics", {})
	var max_held := int(rcfg.get("max_held", 5))
	_relic_timer -= cycle_dt
	if _relic_timer > 0.0 or relics.size() >= max_held:
		return
	_relic_timer = float(rcfg.get("spawn_interval_cycles", 2.4))

	var catalog: Array = _chains_cfg.get("contraband_relics", [])
	if catalog.is_empty():
		return
	var pick: Dictionary = catalog[ws.rng.range_int(0, catalog.size() - 1)]
	var sample_rooms: Array[String] = []
	for tag_k: String in ["supply_warehouse", "deep_mess", "hab_mid", "foundry", "jail"]:
		var tr := ws.resolve_room_tag(tag_k, "")
		if not tr.is_empty() and tr not in sample_rooms:
			sample_rooms.append(tr)
	if sample_rooms.is_empty() and not ws.room_order.is_empty():
		sample_rooms.append(ws.room_order[0])
	var found_rid := sample_rooms[ws.rng.range_int(0, sample_rooms.size() - 1)]
	var r_id := _next_id
	_next_id += 1
	relics.append({
		"id": r_id,
		"code": str(pick["code"]),
		"name": str(pick["name"]),
		"description": str(pick["description"]),
		"room_id": found_rid,
		"cycle_found": ws.clock.total_cycles,
	})
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"ops",
		"CONTRABAND RELIC LOGGED: %s" % str(pick["name"]).to_upper(),
		"Intercepted near %s. Open VAULT [V] to Plant, Barter, or Suppress." % str(ws.get_room(found_rid).get("name", found_rid)),
		found_rid
	)


func _step_topside(ws: WorldState, cycle_dt: float) -> void:
	var tcfg: Dictionary = _cfg.get("topside", {})
	if not active_topside_dilemma.is_empty():
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest + float(tcfg.get("unresolved_unrest_per_cycle", 2.4)) * cycle_dt, 0.0, 100.0)
		var g_drift := float(tcfg.get("unresolved_grievance_per_cycle", 3.2)) * cycle_dt
		if g_drift > 0.0:
			ws.dwellers.apply_grievance_shift(g_drift)
		ws.dwellers.seed_rumor_wave(10, clampf(cycle_dt * 0.28, 0.0, 0.5), ws.rng)
		return

	_topside_timer -= cycle_dt
	if _topside_timer > 0.0:
		return
	_topside_timer = float(tcfg.get("interval_cycles", 3.2))

	var pool: Array = _chains_cfg.get("topside_dilemmas", [])
	if pool.is_empty():
		return
	var pick: Dictionary = pool[_dilemma_cursor % pool.size()].duplicate(true)
	_dilemma_cursor += 1
	active_topside_dilemma = pick
	ws.dwellers.seed_rumor_wave(10, 0.22, ws.rng)
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"warn",
		str(pick["title"]),
		"Existential rumors spreading! Open VAULT [V] to Filter, Spin, or Censor.",
		str(pick.get("room_id", ws.resolve_room_tag("crown_cafeteria", ws.resolve_room_tag("canteen"))))
	)


func _step_strikes_and_riots(ws: WorldState, cycle_dt: float) -> void:
	var ccfg: Dictionary = _cfg.get("crises", {})
	var strike_th := float(ccfg.get("strike_room_grievance", 48.0))
	var dark_strike_th := float(ccfg.get("strike_dark_room_grievance", 38.0))
	var clear_th := float(ccfg.get("strike_clear_grievance", 34.0))
	var riot_g := float(ccfg.get("riot_room_grievance", 68.0))
	var riot_u := float(ccfg.get("riot_global_unrest", 66.0))
	var riot_unrest := float(ccfg.get("riot_unrest_per_cycle", 3.0))
	var riot_wear := float(ccfg.get("riot_wear_per_cycle", 7.5))

	var occ_arr := ws.dwellers.room_occupant_counts
	var gsum_arr := ws.dwellers.room_grievance_sum
	var r_order := ws.room_order
	var has_fast := occ_arr.size() == r_order.size() and gsum_arr.size() == r_order.size()
	var it_rid := ws.habitat._it_core_room_id if not ws.habitat._it_core_room_id.is_empty() else ws.resolve_room_tag("it_core")
	var locked_init := ws.habitat._locked_init_rooms
	for r_i in range(r_order.size()):
		var rid := r_order[r_i]
		if locked_init.has(rid):
			continue
		var r: Dictionary = ws.rooms[rid]
		if audit_active and rid == it_rid:
			r["crisis_state"] = CRISIS_RAID
			continue
		if float(r.get("fake_hazard_cycles", 0.0)) > 0.0:
			strike_rooms.erase(rid)
			riot_rooms.erase(rid)
			r["crisis_state"] = CRISIS_NONE
			continue
		var occ := occ_arr[r_i] if has_fast else ws.dwellers.get_room_occupant_count(rid)
		var avg_g := ((gsum_arr[r_i] / float(occ)) if occ > 0 else 0.0) if has_fast else ws.dwellers.get_room_avg_grievance(rid)
		var pwr_str := str(r.get("power_state", WorldState.POWER_POWERED))
		var is_dark := (pwr_str == WorldState.POWER_BLACKOUT or pwr_str == WorldState.POWER_BROWNOUT)
		var eff_strike_th := dark_strike_th if is_dark else strike_th

		if riot_rooms.has(rid):
			ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest + riot_unrest * cycle_dt, 0.0, 100.0)
			if ws.habitat.machines.has(rid):
				ws.habitat.machines[rid]["wear"] = clampf(float(ws.habitat.machines[rid]["wear"]) + riot_wear * cycle_dt, 0.0, 100.0)
			if avg_g < clear_th and ws.habitat.civil_unrest < 48.0:
				riot_rooms.erase(rid)
				r["crisis_state"] = CRISIS_NONE
			else:
				r["crisis_state"] = CRISIS_RIOT
		elif strike_rooms.has(rid):
			if avg_g >= riot_g or ws.habitat.civil_unrest >= riot_u:
				strike_rooms.erase(rid)
				riot_rooms[rid] = true
				r["crisis_state"] = CRISIS_RIOT
				ws.shadow_ops.push_alert(ws.clock.format_label(), "critical", "SECTOR RIOT: %s" % str(r["name"]), "Strike boiled over! Barricades up — Fake Hazard or Leak needed!", rid)
			elif avg_g < clear_th:
				strike_rooms.erase(rid)
				r["crisis_state"] = CRISIS_NONE
			else:
				r["crisis_state"] = CRISIS_STRIKE
		else:
			if occ >= 4 and avg_g >= eff_strike_th and strike_rooms.size() + riot_rooms.size() < 6:
				strike_rooms[rid] = true
				r["crisis_state"] = CRISIS_STRIKE
				ws.shadow_ops.push_alert(ws.clock.format_label(), "warn", "WORK STOPPAGE / STRIKE: %s" % str(r["name"]), "Workers halted shifts (Avg Grievance %d%%). Evacuate with Fake Hazard or calm tier!" % int(round(avg_g)), rid)
			else:
				r["crisis_state"] = CRISIS_NONE


func _step_security_audit(ws: WorldState, cycle_dt: float) -> void:
	var ccfg: Dictionary = _cfg.get("crises", {})
	var threshold := float(ccfg.get("audit_suspicion_threshold", 85.0))
	var rate := float(ccfg.get("audit_progress_per_cycle", 34.0))
	var lock_mult := float(ccfg.get("audit_locked_door_mult", 0.35))

	var it_rid := ws.resolve_room_tag("it_core")
	if not audit_active:
		if ws.habitat.it_suspicion >= threshold:
			audit_active = true
			audit_progress = 12.0
			if ws.rooms.has(it_rid):
				ws.rooms[it_rid]["crisis_state"] = CRISIS_RAID
				ws.rooms[it_rid]["power_state"] = WorldState.POWER_EMERGENCY
			ws.heads.set_directive("security", "RAIDING IT CORE! Seizing telemetry terminals & Legacy Vault logs!")
			ws.shadow_ops.push_alert(
				ws.clock.format_label(),
				"critical",
				"SECURITY RAID ON IT CORE (>85% SUSP)!",
				"Open VAULT [V]: Coerce Security Chief, Leak a Dossier, Seal IT Core doors, or Hand Over to Shadow!",
				it_rid
			)
		return

	# Audit is active: check if cooled down below 72%
	if ws.habitat.it_suspicion < 72.0:
		audit_active = false
		audit_progress = 0.0
		if ws.rooms.has(it_rid):
			ws.rooms[it_rid]["crisis_state"] = CRISIS_NONE
		ws.shadow_ops.push_alert(ws.clock.format_label(), "info", "SECURITY AUDIT STAND-DOWN", "IT Suspicion fell below 72% — Security squads withdrew from IT Core.", it_rid)
		return

	var stall := 1.0
	if ws.is_room_door_locked(it_rid) or float(ws.get_room(it_rid).get("fake_hazard_cycles", 0.0)) > 0.0:
		stall = lock_mult
	var pressure_mult := 1.45 if ws.habitat.it_suspicion >= 98.0 else 1.0
	audit_progress = clampf(audit_progress + rate * stall * pressure_mult * cycle_dt, 0.0, 100.0)
	if ws.rooms.has(it_rid):
		ws.rooms[it_rid]["crisis_state"] = CRISIS_RAID
		ws.rooms[it_rid]["power_state"] = WorldState.POWER_EMERGENCY
	if audit_progress >= 100.0:
		ws.habitat.outcome = HabitatSim.OUTCOME_PURGED
		ws.shadow_ops.push_alert(ws.clock.format_label(), "critical", "IT CORE BREACHED BY SECURITY", "Audit raid hit 100% — Security seized the server core.", it_rid)


func _add_dossier(
	title: String,
	target_dept: String,
	source_room: String,
	secret_type: String,
	source_kind: String,
	summary: String,
	cycle_found: int
) -> int:
	var did := _next_id
	_next_id += 1
	dossiers.push_front({
		"id": did,
		"title": title,
		"target_dept": target_dept,
		"source_room": source_room,
		"secret_type": secret_type,
		"source_kind": source_kind,
		"summary": summary,
		"cycle_found": cycle_found,
		"status": "active",
	})
	while dossiers.size() > MAX_DOSSIERS:
		var pruned := false
		for i in range(dossiers.size() - 1, -1, -1):
			if str(dossiers[i].get("status", "")) != "active":
				dossiers.remove_at(i)
				pruned = true
				break
		if not pruned:
			dossiers.pop_back()
	return did


func _record_play(ws: WorldState, play_id: String, play_name: String, detail: String) -> void:
	completed_plays.push_front({
		"id": play_id,
		"name": play_name,
		"detail": detail,
		"cycle": ws.clock.format_label(),
	})
	if completed_plays.size() > MAX_COMPLETED_PLAYS:
		completed_plays.resize(MAX_COMPLETED_PLAYS)
	ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "SMOKE & MIRRORS: %s" % play_name.to_upper(), detail, ws.resolve_room_tag("legacy_vault", ws.resolve_room_tag("it_core")))


func _find_dossier(dossier_id: int) -> Dictionary:
	for d in dossiers:
		if int(d.get("id", -1)) == dossier_id:
			return d
	return {}


func _find_relic_idx(relic_id: int) -> int:
	for i in range(relics.size()):
		if int(relics[i].get("id", -1)) == relic_id:
			return i
	return -1


func _resolve_target_dept_for_room(room_dict: Dictionary) -> String:
	var d := str(room_dict.get("department", "council"))
	if d in ["council", "engineering", "security", "medical", "deep_labor"]:
		return d
	var tier := str(room_dict.get("tier", "mid_deck"))
	if tier == "crown":
		return "council"
	if tier == "deep_mechanical":
		return "engineering"
	return "deep_labor"


func _rumor_code_for_dept(dept: String) -> int:
	match dept:
		"council":
			return 2
		"engineering":
			return 3
		"security":
			return 4
		"deep_labor":
			return 5
		_:
			return 2
