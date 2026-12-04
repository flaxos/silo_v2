class_name ShadowNetwork
extends RefCounted
## Sprint 2 Covert Social & Succession Engine (SceneTree-independent, deterministic):
## 1. Player IT Shadow designation, shadowing tasks, Legacy Vault access & Generational Succession Handover
## 2. Covert Informant Network recruited from the real 800-1,200 DwellerStore population
## 3. Emergent Agitators & Whistleblowers organically promoted from real habitat neglect or IT suspicion

const TASK_IDLE := "idle"
const TASK_TELEMETRY := "telemetry"
const TASK_VAULT := "vault"
const TASK_FIELD := "field"

const RECRUIT_RATION := "ration"
const RECRUIT_FAVOR := "favor"
const RECRUIT_LEVERAGE := "leverage"

const ORDER_WATCH := "watch"
const ORDER_COUNTER_RUMOR := "counter_rumor"
const ORDER_WATCH_HEAD := "watch_head"
const MAX_HANDOVER_LOG := 32

const IT_SHADOW_PORTRAITS: Array[String] = [
	"res://assets/portraits/portrait_shadow_candidate_a.png",
	"res://assets/portraits/portrait_shadow_candidate_b.png",
	"res://assets/portraits/portrait_shadow_candidate_c.png",
	"res://assets/portraits/portrait_div_it_archivist.png",
	"res://assets/portraits/portrait_div_mid_teacher.png",
]

const INFORMANT_PORTRAITS: Array[String] = [
	"res://assets/portraits/portrait_crowd_informant_porter.png",
	"res://assets/portraits/portrait_crowd_informant_splicer.png",
	"res://assets/portraits/portrait_crowd_shadow_council.png",
	"res://assets/portraits/portrait_crowd_shadow_medical.png",
	"res://assets/portraits/portrait_div_young_porter.png",
	"res://assets/portraits/portrait_div_clinic_nurse.png",
	"res://assets/portraits/portrait_div_elder_council.png",
]

const AGITATOR_PORTRAITS: Array[String] = [
	"res://assets/portraits/portrait_crowd_agitator_deep.png",
	"res://assets/portraits/portrait_crowd_agitator_hydro.png",
	"res://assets/portraits/portrait_crowd_informant_splicer.png",
	"res://assets/portraits/portrait_div_deep_welder.png",
	"res://assets/portraits/portrait_div_foundry_smith.png",
	"res://assets/portraits/portrait_div_hydro_botanist.png",
]

const WHISTLEBLOWER_PORTRAITS: Array[String] = [
	"res://assets/portraits/portrait_crowd_whistleblower.png",
	"res://assets/portraits/portrait_crowd_shadow_security.png",
	"res://assets/portraits/portrait_div_security_warden.png",
	"res://assets/portraits/portrait_div_it_archivist.png",
]

var _cfg: Dictionary = {}
var it_shadow: Dictionary = {} # Empty when unassigned
var informants: Dictionary = {} # dweller_id (int) -> Dictionary
var agitators: Dictionary = {} # dweller_id (int) -> Dictionary
var vault_handover_log: Array[Dictionary] = []
var pending_handover: Dictionary = {}

var _emergence_cooldown: float = 0.0
var _portrait_cursor: int = 0
var _last_aged_year: int = 0


func configure(balance_cfg: Dictionary) -> void:
	_cfg = balance_cfg.get("sprint2", {})
	it_shadow.clear()
	informants.clear()
	agitators.clear()
	vault_handover_log.clear()
	pending_handover.clear()
	_emergence_cooldown = 0.25
	_portrait_cursor = 0
	_last_aged_year = 0


func step(ws: WorldState, cycle_dt: float) -> void:
	if cycle_dt <= 0.0:
		return

	# 1. Annual aging & generational replacement every 12 Watch Cycles (1 Silo Year)
	var current_year := ws.clock.total_cycles / 12
	if current_year > _last_aged_year:
		_last_aged_year = current_year
		var elder_age := int(ws.campaign._cfg.get("elder_replacement_age", 72))
		var replaced := ws.dwellers.age_one_year(ws.rng, elder_age)
		ws.campaign.births_total += replaced
		ws.campaign.deaths_total += replaced
		if not it_shadow.is_empty():
			var sid := int(it_shadow["dweller_id"])
			it_shadow["age"] = ws.dwellers.ages[sid]
		var alert_cb := func(sev: String, title: String, detail: String, rid: String) -> void:
			ws.shadow_ops.push_alert(ws.clock.format_label(), sev, title, detail, rid)
		var player_retired := ws.heads.step_annual_aging(ws.dwellers, ws.rng, alert_cb)
		if player_retired:
			if not it_shadow.is_empty():
				execute_player_succession(ws, "retirement")
			else:
				execute_interim_succession(ws, "interim_retirement")

	# 2. Step IT Shadow Training & Passive Value
	_step_it_shadow(ws, cycle_dt)

	# 3. Step Informant Network (cooldowns + passive suspicion dampening)
	_step_informants(ws, cycle_dt)

	# 4. Step Active Agitators/Whistleblowers & Organic Emergence Check
	_step_agitators(ws, cycle_dt)


func designate_it_shadow(ws: WorldState, dweller_idx: int) -> bool:
	if dweller_idx < 0 or dweller_idx >= ws.dwellers.count:
		return false
	if (ws.dwellers.badge_flags[dweller_idx] & DwellerStore.BADGE_REVOKED) != 0:
		return false
	if ws.dwellers.has_role_flag(dweller_idx, DwellerStore.ROLE_RIVAL_SHADOW | DwellerStore.ROLE_AGITATOR):
		return false

	var scfg: Dictionary = _cfg.get("it_shadow", {})
	var cost := float(scfg.get("designate_compute_cost", 14.0))
	if ws.habitat.it_compute < cost:
		return false
	ws.habitat.it_compute -= cost

	# Release previous IT Shadow if reassigning
	if not it_shadow.is_empty():
		var prev_id := int(it_shadow.get("dweller_id", -1))
		if prev_id >= 0:
			ws.dwellers.set_role_flag(prev_id, DwellerStore.ROLE_IT_SHADOW, false)
	# If citizen was an informant, graduate them smoothly into IT Shadow
	if informants.has(dweller_idx):
		informants.erase(dweller_idx)
		ws.dwellers.set_role_flag(dweller_idx, DwellerStore.ROLE_INFORMANT, false)

	var it_rid := ws.resolve_room_tag("it_core")
	ws.dwellers.set_role_flag(dweller_idx, DwellerStore.ROLE_IT_SHADOW, true)
	ws.dwellers.reassign_work_room(dweller_idx, it_rid, DwellerStore.DEPT_IT)

	var tech := int(ws.dwellers.tech_skill[dweller_idx])
	var disc := int(ws.dwellers.discretion[dweller_idx])
	var amb := int(ws.dwellers.ambition[dweller_idx])
	var trust := clampf(ws.dwellers.trust_in_it[dweller_idx], 38.0, 92.0)
	var start_ready := clampf(14.0 + float(tech) * 0.22, 18.0, 38.0)
	var portrait := IT_SHADOW_PORTRAITS[_portrait_cursor % IT_SHADOW_PORTRAITS.size()]
	_portrait_cursor += 1

	it_shadow = {
		"dweller_id": dweller_idx,
		"name": ws.dwellers.names[dweller_idx],
		"age": ws.dwellers.ages[dweller_idx],
		"portrait": portrait,
		"tech_skill": tech,
		"discretion": disc,
		"ambition": amb,
		"readiness": start_ready,
		"trust": trust,
		"vault_access": false,
		"task": TASK_TELEMETRY,
		"xp_telemetry": 0.0,
		"xp_vault": 0.0,
		"xp_field": 0.0,
		"perk": "",
		"betrayal_risk": 0.0,
	}

	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"ops",
		"IT SHADOW DESIGNATED: %s" % str(it_shadow["name"]),
		"Reassigned to IT Core (Tech %d · Disc %d). Train readiness & Vault trust." % [tech, disc],
		it_rid
	)
	return true


func set_shadow_task(ws: WorldState, task_id: String) -> bool:
	if it_shadow.is_empty():
		return false
	if task_id not in [TASK_IDLE, TASK_TELEMETRY, TASK_VAULT, TASK_FIELD]:
		return false
	if task_id == TASK_VAULT and not bool(it_shadow.get("vault_access", false)):
		return false
	it_shadow["task"] = task_id
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"info",
		"SHADOW ASSIGNMENT: %s" % task_id.to_upper(),
		"%s shifted to %s protocol inside IT Core." % [str(it_shadow["name"]), task_id],
		ws.resolve_room_tag("it_core")
	)
	return true


func grant_vault_access(ws: WorldState) -> bool:
	if it_shadow.is_empty() or bool(it_shadow.get("vault_access", false)):
		return false
	var scfg: Dictionary = _cfg.get("it_shadow", {})
	var cost := float(scfg.get("vault_grant_compute_cost", 16.0))
	if ws.habitat.it_compute < cost:
		return false

	ws.habitat.it_compute -= cost
	var susp := float(scfg.get("vault_grant_suspicion", 3.5))
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + susp, 0.0, 100.0)
	it_shadow["vault_access"] = true
	it_shadow["trust"] = clampf(float(it_shadow["trust"]) + 14.0, 0.0, 100.0)
	it_shadow["readiness"] = clampf(float(it_shadow["readiness"]) + 12.0, 0.0, 100.0)
	it_shadow["task"] = TASK_VAULT

	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"ops",
		"LEGACY VAULT KEY SHARED",
		"%s granted air-gapped Vault access (+14 Trust, +12 Readiness)." % str(it_shadow["name"]),
		ws.resolve_room_tag("legacy_vault", ws.resolve_room_tag("it_core"))
	)
	return true


func can_voluntary_succession() -> bool:
	if it_shadow.is_empty():
		return false
	var req := float(_cfg.get("min_voluntary_succession_readiness", 50.0))
	return float(it_shadow.get("readiness", 0.0)) >= req


func can_emergency_purge_succession() -> bool:
	if it_shadow.is_empty() or not bool(it_shadow.get("vault_access", false)):
		return false
	var req := float(_cfg.get("emergency_succession_readiness", 60.0))
	return float(it_shadow.get("readiness", 0.0)) >= req


func execute_player_succession(ws: WorldState, reason: String = "voluntary") -> bool:
	if it_shadow.is_empty():
		return false
	if reason == "voluntary" and not can_voluntary_succession():
		return false
	if reason == "purge_escape":
		if not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_CONTRABAND) or not can_emergency_purge_succession():
			return false

	var old_dir := ws.heads.player_director.duplicate(true)
	var old_gen := int(old_dir.get("generation", 1))
	var new_gen := old_gen + 1
	var sid := int(it_shadow["dweller_id"])
	var disc := float(it_shadow.get("discretion", 60))
	var tech := int(it_shadow.get("tech_skill", 70))

	var base_relief := float(_cfg.get("succession_suspicion_relief_base", 28.0))
	var relief := base_relief * (0.75 + 0.50 * (disc / 100.0))
	if reason == "purge_escape":
		relief = maxf(relief, 42.0)
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion - relief, 4.0, 100.0)
	ws.habitat.outcome = HabitatSim.OUTCOME_ACTIVE
	ws.campaign.clear_ending_on_recovery()
	ws.clock.set_paused(false)
	ws.vault.audit_active = false
	ws.vault.audit_progress = 0.0
	var it_rid := ws.resolve_room_tag("it_core")
	var vault_rid := ws.resolve_room_tag("legacy_vault", it_rid)
	if ws.rooms.has(it_rid):
		ws.rooms[it_rid]["crisis_state"] = VaultAndCrises.CRISIS_NONE

	ws.dwellers.set_role_flag(sid, DwellerStore.ROLE_IT_SHADOW, false)

	var inherited_perk := str(it_shadow.get("perk", ""))
	if inherited_perk.is_empty():
		var tx := float(it_shadow.get("xp_telemetry", 0.0))
		var vx := float(it_shadow.get("xp_vault", 0.0))
		var fx := float(it_shadow.get("xp_field", 0.0))
		if vx >= tx and vx >= fx and vx >= 0.4:
			inherited_perk = "ghost_archivist"
		elif fx >= tx and fx >= vx and fx >= 0.4:
			inherited_perk = "field_handler"
		elif tx >= 0.4:
			inherited_perk = "systems_architect"

	for sr in ws.it_ops.signed_reports:
		if bool(sr.get("falsified", false)):
			sr["inherited"] = true
	var baggage := ws.dynasty.build_inherited_baggage(ws)

	var new_dir := {
		"id": "it_director_gen_%d" % new_gen,
		"name": str(it_shadow["name"]),
		"title": "Head of Information Systems",
		"age": int(it_shadow["age"]),
		"office_room": it_rid,
		"portrait": str(it_shadow["portrait"]),
		"generation": new_gen,
		"tech_skill": tech,
		"discretion": int(disc),
		"retirement_age": ws.heads.player_retirement_age,
		"perk": inherited_perk,
	}
	ws.heads.player_director = new_dir

	var record := {
		"cycle": ws.clock.format_label(),
		"outgoing_name": str(old_dir.get("name", "Rowan Mercer")),
		"outgoing_gen": old_gen,
		"incoming_name": str(new_dir["name"]),
		"incoming_age": int(new_dir["age"]),
		"incoming_portrait": str(new_dir["portrait"]),
		"incoming_gen": new_gen,
		"tech_skill": tech,
		"discretion": int(disc),
		"reason": reason,
		"suspicion_dropped": int(round(relief)),
		"inherited_perk": inherited_perk,
		"inherited_baggage": baggage,
	}
	vault_handover_log.push_front(record)
	if vault_handover_log.size() > MAX_HANDOVER_LOG:
		vault_handover_log.resize(MAX_HANDOVER_LOG)
	pending_handover = record.duplicate(true)
	it_shadow.clear()

	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"ops",
		"SUCCESSION COMPLETE — GEN %d" % new_gen,
		"You now lead IT as %s (-%d%% Suspicion). Designate your next IT Shadow." % [str(new_dir["name"]), int(round(relief))],
		vault_rid
	)
	return true


func execute_interim_succession(ws: WorldState, reason: String = "interim_retirement") -> bool:
	## Fallback generational continuity when the Head of IT retires with no groomed IT Shadow:
	## promotes a Council/Engineering interim appointee cleanly so 50-year runs never stall.
	var old_dir := ws.heads.player_director.duplicate(true)
	var old_gen := int(old_dir.get("generation", 1))
	var new_gen := old_gen + 1

	var pick_id := -1
	var cands := ws.dwellers.find_shadow_candidates("balanced", 4)
	if not cands.is_empty():
		pick_id = int(cands[0]["id"])
	else:
		for i in range(ws.dwellers.count):
			if ws.dwellers.role_flags[i] == DwellerStore.ROLE_NONE and (ws.dwellers.badge_flags[i] & DwellerStore.BADGE_REVOKED) == 0:
				pick_id = i
				break

	var appointee_name := ""
	var appointee_age := 36
	var tech := 64
	var disc := 58
	var it_rid := ws.resolve_room_tag("it_core")
	var vault_rid := ws.resolve_room_tag("legacy_vault", it_rid)
	if pick_id >= 0:
		appointee_name = ws.dwellers.names[pick_id]
		appointee_age = clampi(ws.dwellers.ages[pick_id], 24, 48)
		tech = maxi(58, int(ws.dwellers.tech_skill[pick_id]))
		disc = maxi(52, int(ws.dwellers.discretion[pick_id]))
		ws.dwellers.set_role_flag(pick_id, DwellerStore.ROLE_IT_SHADOW, false)
		ws.dwellers.reassign_work_room(pick_id, it_rid, DwellerStore.DEPT_IT)
	else:
		var fn: String = DwellerStore.FIRST_NAMES[ws.rng.range_int(0, DwellerStore.FIRST_NAMES.size() - 1)]
		var ln: String = DwellerStore.LAST_NAMES[ws.rng.range_int(0, DwellerStore.LAST_NAMES.size() - 1)]
		appointee_name = "%s %s" % [fn, ln]
		appointee_age = ws.rng.range_int(32, 44)

	var portrait := IT_SHADOW_PORTRAITS[_portrait_cursor % IT_SHADOW_PORTRAITS.size()]
	_portrait_cursor += 1
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + 10.0, 0.0, 100.0)
	ws.habitat.outcome = HabitatSim.OUTCOME_ACTIVE
	ws.campaign.clear_ending_on_recovery()
	ws.clock.set_paused(false)
	ws.vault.audit_active = false
	ws.vault.audit_progress = 0.0
	if ws.rooms.has(it_rid):
		ws.rooms[it_rid]["crisis_state"] = VaultAndCrises.CRISIS_NONE

	for sr in ws.it_ops.signed_reports:
		if bool(sr.get("falsified", false)):
			sr["inherited"] = true
	var baggage := ws.dynasty.build_inherited_baggage(ws)

	var new_dir := {
		"id": "it_director_gen_%d" % new_gen,
		"name": appointee_name,
		"title": "Head of Information Systems",
		"age": appointee_age,
		"office_room": it_rid,
		"portrait": portrait,
		"generation": new_gen,
		"tech_skill": tech,
		"discretion": disc,
		"retirement_age": ws.heads.player_retirement_age,
		"perk": "",
	}
	ws.heads.player_director = new_dir

	var record := {
		"cycle": ws.clock.format_label(),
		"outgoing_name": str(old_dir.get("name", "Rowan Mercer")),
		"outgoing_gen": old_gen,
		"incoming_name": appointee_name,
		"incoming_age": appointee_age,
		"incoming_portrait": portrait,
		"incoming_gen": new_gen,
		"tech_skill": tech,
		"discretion": disc,
		"reason": reason,
		"suspicion_dropped": 0,
		"inherited_perk": "",
		"inherited_baggage": baggage,
	}
	vault_handover_log.push_front(record)
	if vault_handover_log.size() > MAX_HANDOVER_LOG:
		vault_handover_log.resize(MAX_HANDOVER_LOG)
	pending_handover = record.duplicate(true)

	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"warn",
		"INTERIM IT SUCCESSION — GEN %d" % new_gen,
		"%s retired without an IT Shadow. Interim Director %s appointed (+10%% Suspicion)." % [str(old_dir.get("name", "Director")), appointee_name],
		vault_rid
	)
	return true


func acknowledge_handover() -> void:
	pending_handover = {}


func execute_rig_rival_aptitude(
	ws: WorldState,
	dept_id: String,
	candidate_idx: int,
	boost: bool
) -> bool:
	if not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_RIGGING):
		return false
	var rcfg: Dictionary = _cfg.get("rival_shadows", {})
	var mult := float(rcfg.get("informant_watch_discount", 0.60)) if has_informant_watching_dept(dept_id) else 1.0
	var cost := float(rcfg.get("rig_compute_cost", 16.0)) * mult
	var susp := float(rcfg.get("rig_suspicion_delta", 4.5)) * mult
	var delta := float(rcfg.get("rig_score_delta", 24.0)) * (1.0 if boost else -1.0)
	if ws.habitat.it_compute < cost:
		return false

	var res := ws.heads.rig_rival_aptitude(dept_id, candidate_idx, delta, ws.dwellers)
	if not bool(res.get("ok", false)):
		return false

	ws.habitat.it_compute -= cost
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + susp, 0.0, 100.0)
	var verb := "Boosted" if boost else "Sank"
	var detail := "%s %s's exam ledger." % [verb, str(res["target_name"])]
	if bool(res.get("flipped", false)):
		detail += " %s switched Shadow to %s!" % [str(res["head_name"]), str(res["new_shadow_name"])]
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"ops",
		"APTITUDE LEDGER RIGGED (%s)" % dept_id.to_upper(),
		detail,
		str(res.get("office_room", ws.resolve_room_tag("it_core")))
	)
	return true


func recruit_informant(ws: WorldState, dweller_idx: int, method: String = RECRUIT_RATION) -> bool:
	if not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_INFORMANTS):
		return false
	if dweller_idx < 0 or dweller_idx >= ws.dwellers.count:
		return false
	var icfg: Dictionary = _cfg.get("informants", {})
	var max_inf := int(icfg.get("max_informants", 8))
	if informants.size() >= max_inf or informants.has(dweller_idx):
		return false
	if ws.dwellers.has_role_flag(dweller_idx, DwellerStore.ROLE_IT_SHADOW | DwellerStore.ROLE_AGITATOR):
		return false

	var m_key := "recruit_" + method
	var spec: Dictionary = icfg.get(m_key, {})
	if spec.is_empty():
		return false
	var cost := float(spec.get("compute_cost", 14.0)) * ws.dynasty.get_informant_cost_mult(ws)
	var ration_cost := float(spec.get("ration_cost", 0.0))
	if ws.habitat.it_compute < cost or ws.habitat.rations_pct < ration_cost + 5.0:
		return false

	ws.habitat.it_compute -= cost
	if ration_cost > 0.0:
		ws.habitat.rations_pct = maxf(5.0, ws.habitat.rations_pct - ration_cost)
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(spec.get("suspicion_delta", 2.5)), 0.0, 100.0)
	ws.dwellers.set_role_flag(dweller_idx, DwellerStore.ROLE_INFORMANT, true)
	if method == RECRUIT_RATION or method == RECRUIT_FAVOR:
		ws.dwellers.grievance[dweller_idx] = maxf(0.0, ws.dwellers.grievance[dweller_idx] - 18.0)
		ws.dwellers.trust_in_it[dweller_idx] = minf(95.0, ws.dwellers.trust_in_it[dweller_idx] + 15.0)

	var st_i := ws.dwellers.stratum[dweller_idx]
	var dept_s := DwellerStore.DEPT_NAMES[clampi(ws.dwellers.department[dweller_idx], 0, DwellerStore.DEPT_NAMES.size() - 1)]
	var portrait := INFORMANT_PORTRAITS[_portrait_cursor % INFORMANT_PORTRAITS.size()]
	_portrait_cursor += 1
	var cur_rid := ws.dwellers.room_ids[ws.dwellers.current_room_idx[dweller_idx]]

	informants[dweller_idx] = {
		"dweller_id": dweller_idx,
		"name": ws.dwellers.names[dweller_idx],
		"stratum_idx": st_i,
		"stratum": DwellerStore.STRATUM_NAMES[clampi(st_i, 0, 2)],
		"department": dept_s,
		"work_room": ws.dwellers.room_ids[ws.dwellers.work_room_idx[dweller_idx]],
		"portrait": portrait,
		"method": method,
		"order": ORDER_WATCH,
		"watched_dept": "",
		"cooldown_cycles": 0.0,
		"owed_favor": (method == RECRUIT_FAVOR),
		"is_mole": false,
		"mole_checked": false,
		"mole_exposed": false,
		"mole_risk": 0.0,
		"recruited_gen": int(ws.heads.player_director.get("generation", 1)),
	}

	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"ops",
		"INFORMANT RECRUITED: %s" % ws.dwellers.names[dweller_idx],
		"Active covert asset in %s (%s) via %s." % [DwellerStore.STRATUM_NAMES[st_i], dept_s.to_upper(), method],
		cur_rid
	)
	return true


func order_informant(ws: WorldState, dweller_idx: int, order_type: String, target_dept: String = "") -> bool:
	if not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_INFORMANTS):
		return false
	if not informants.has(dweller_idx):
		return false
	var inf: Dictionary = informants[dweller_idx]
	var icfg: Dictionary = _cfg.get("informants", {})

	if order_type == ORDER_WATCH:
		inf["order"] = ORDER_WATCH
		inf["watched_dept"] = ""
		return true

	if order_type == ORDER_COUNTER_RUMOR:
		if float(inf.get("cooldown_cycles", 0.0)) > 0.0:
			return false
		var cost := float(icfg.get("counter_rumor_compute", 10.0)) * ws.dynasty.get_informant_cost_mult(ws)
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		var is_mole := bool(inf.get("is_mole", false))
		var s_add := float(icfg.get("counter_rumor_suspicion", 1.5)) + (1.5 if is_mole else 0.0)
		var u_rel := float(icfg.get("counter_rumor_unrest_relief", 4.8)) * (0.5 if is_mole else 1.0)
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + s_add, 0.0, 100.0)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest - u_rel, 0.0, 100.0)
		var st_i := int(inf["stratum_idx"])
		ws.dwellers.apply_grievance_shift(-4.5, st_i)
		ws.dwellers.seed_stratum_rumor(st_i, 8, 0.35, ws.rng)
		inf["cooldown_cycles"] = float(icfg.get("counter_rumor_cooldown_cycles", 1.0))
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"ops",
			"COVERT COUNTER-RUMOR: %s" % str(inf["stratum"]),
			"%s seeded calming whispers across %s (-4.8 Unrest)." % [str(inf["name"]), str(inf["stratum"])],
			str(inf["work_room"])
		)
		return true

	if order_type == ORDER_WATCH_HEAD:
		var dept := target_dept if ws.heads.heads.has(target_dept) else str(inf["department"])
		if not ws.heads.heads.has(dept):
			dept = "engineering"
		var cost := float(icfg.get("watch_head_compute", 12.0)) * ws.dynasty.get_informant_cost_mult(ws)
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(icfg.get("watch_head_suspicion", 2.0)), 0.0, 100.0)
		inf["order"] = ORDER_WATCH_HEAD
		inf["watched_dept"] = dept
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"ops",
			"ASSET TAILING %s HEAD" % dept.to_upper(),
			"%s now monitoring %s — 40%% discount on rigging their Shadow ledger!" % [str(inf["name"]), dept],
			str(ws.heads.get_head(dept).get("office_room", ""))
		)
		return true

	return false


func dismiss_informant(ws: WorldState, dweller_idx: int) -> bool:
	if not informants.has(dweller_idx):
		return false
	var cname := str(informants[dweller_idx].get("name", ""))
	informants.erase(dweller_idx)
	ws.dwellers.set_role_flag(dweller_idx, DwellerStore.ROLE_INFORMANT, false)
	ws.shadow_ops.push_alert(ws.clock.format_label(), "info", "INFORMANT DISMISSED", "Cut covert comms with %s." % cname, ws.resolve_room_tag("it_core"))
	return true


func arrest_informant(ws: WorldState, dweller_idx: int, reason: String = "security_arrest") -> bool:
	if not informants.has(dweller_idx):
		return false
	var inf: Dictionary = informants[dweller_idx]
	var cname := str(inf.get("name", "Operative #%d" % dweller_idx))
	var room_id := str(inf.get("work_room", ws.resolve_room_tag("security_hq")))
	informants.erase(dweller_idx)
	if dweller_idx >= 0 and dweller_idx < ws.dwellers.count:
		ws.dwellers.set_role_flag(dweller_idx, DwellerStore.ROLE_INFORMANT, false)
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + 4.0, 0.0, 100.0)
	ws.heads.adjust_head("security", 0.0, 6.0)
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"critical",
		"INFORMANT ARRESTED MID-OP: %s" % cname,
		"Security detained covert asset (%s) — links purged (+4%% Global Susp, +6 Sec Susp)." % reason,
		room_id
	)
	return true


func has_informant_watching_dept(dept_id: String) -> bool:
	for k in informants.keys():
		var inf: Dictionary = informants[k]
		if str(inf.get("order", "")) == ORDER_WATCH_HEAD and str(inf.get("watched_dept", "")) == dept_id:
			return true
	return false


func counter_agitator(ws: WorldState, dweller_idx: int, action: String) -> bool:
	if not agitators.has(dweller_idx):
		return false
	var ag: Dictionary = agitators[dweller_idx]
	var acfg: Dictionary = _cfg.get("agitators", {})
	var cur_rid := ws.dwellers.room_ids[ws.dwellers.current_room_idx[dweller_idx]]

	if action == "discredit":
		var cost := float(acfg.get("discredit_compute", 18.0))
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(acfg.get("discredit_suspicion", 4.0)), 0.0, 100.0)
		ag["momentum"] = maxf(0.0, float(ag["momentum"]) - float(acfg.get("discredit_momentum_hit", 55.0)))
		ws.dwellers.grievance[dweller_idx] = maxf(10.0, ws.dwellers.grievance[dweller_idx] - 24.0)
		if float(ag["momentum"]) <= 0.0:
			_neutralize_agitator(ws, dweller_idx, "Discredited via leaked dossier — lost crowd following.")
		else:
			ws.shadow_ops.push_alert(
				ws.clock.format_label(),
				"ops",
				"AGITATOR DISCREDITED: %s" % str(ag["name"]),
				"Momentum cut to %d%%. One more hit will neutralize them." % int(round(float(ag["momentum"]))),
				cur_rid
			)
		return true

	if action == "coopt":
		var cost := float(acfg.get("coopt_compute", 20.0))
		var rat := float(acfg.get("coopt_ration_cost", 2.0))
		if ws.habitat.it_compute < cost or ws.habitat.rations_pct < rat + 5.0:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.rations_pct = maxf(5.0, ws.habitat.rations_pct - rat)
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(acfg.get("coopt_suspicion", 2.5)), 0.0, 100.0)
		ws.dwellers.grievance[dweller_idx] = maxf(5.0, ws.dwellers.grievance[dweller_idx] - 42.0)
		ws.dwellers.trust_in_it[dweller_idx] = minf(92.0, ws.dwellers.trust_in_it[dweller_idx] + 28.0)
		_neutralize_agitator(ws, dweller_idx, "Quietly pacified with covert ration & perk concession.")
		return true

	return false


func _step_it_shadow(ws: WorldState, cycle_dt: float) -> void:
	if it_shadow.is_empty():
		return
	var scfg: Dictionary = _cfg.get("it_shadow", {})
	var task := str(it_shadow.get("task", TASK_IDLE))
	var drain_map: Dictionary = scfg.get("task_compute_drain_per_cycle", {})
	var drain := float(drain_map.get(task, 0.0)) * cycle_dt
	if drain > ws.habitat.it_compute:
		task = TASK_IDLE
	else:
		ws.habitat.it_compute = maxf(0.0, ws.habitat.it_compute - drain)

	var ready_map: Dictionary = scfg.get("task_readiness_per_cycle", {})
	var trust_map: Dictionary = scfg.get("task_trust_per_cycle", {})
	it_shadow["readiness"] = clampf(float(it_shadow["readiness"]) + float(ready_map.get(task, 3.5)) * cycle_dt, 0.0, 100.0)
	it_shadow["trust"] = clampf(float(it_shadow["trust"]) + float(trust_map.get(task, 1.0)) * cycle_dt, 0.0, 100.0)

	if task == TASK_TELEMETRY:
		it_shadow["xp_telemetry"] = float(it_shadow.get("xp_telemetry", 0.0)) + cycle_dt
	elif task == TASK_VAULT:
		it_shadow["xp_vault"] = float(it_shadow.get("xp_vault", 0.0)) + cycle_dt
	elif task == TASK_FIELD:
		it_shadow["xp_field"] = float(it_shadow.get("xp_field", 0.0)) + cycle_dt
		var relief := float(scfg.get("field_suspicion_relief_per_cycle", 1.4)) * (0.6 + 0.6 * float(it_shadow["discretion"]) / 100.0)
		ws.habitat.it_suspicion = maxf(0.0, ws.habitat.it_suspicion - relief * cycle_dt)
	if task == TASK_VAULT and int(it_shadow["ambition"]) > int(round(float(it_shadow["trust"]))):
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + 0.65 * cycle_dt, 0.0, 100.0)

	if str(it_shadow.get("perk", "")).is_empty():
		var req_xp := float(ws.dynasty._cfg.get("shadow_perks", {}).get("unlock_xp_cycles", 1.5))
		var unlocked := ""
		if float(it_shadow.get("xp_vault", 0.0)) >= req_xp:
			unlocked = "ghost_archivist"
		elif float(it_shadow.get("xp_field", 0.0)) >= req_xp:
			unlocked = "field_handler"
		elif float(it_shadow.get("xp_telemetry", 0.0)) >= req_xp:
			unlocked = "systems_architect"
		if not unlocked.is_empty():
			it_shadow["perk"] = unlocked
			ws.shadow_ops.push_alert(
				ws.clock.format_label(),
				"info",
				"SHADOW PERK EARNED: %s" % ws.dynasty.get_perk_label(unlocked),
				"%s mastered %s specialization for the next generation." % [str(it_shadow["name"]), ws.dynasty.get_perk_label(unlocked)],
				ws.resolve_room_tag("it_core")
			)


func promote_defected_shadow(ws: WorldState, dweller_idx: int) -> void:
	_promote_flashpoint(ws, dweller_idx, "whistleblower")


func _step_informants(ws: WorldState, cycle_dt: float) -> void:
	var icfg: Dictionary = _cfg.get("informants", {})
	var dampen := float(icfg.get("passive_suspicion_dampen_per_watcher", 0.35))
	var active_watchers := 0
	var to_arrest: Array[int] = []
	for k in informants.keys():
		var did := int(k)
		if did < 0 or did >= ws.dwellers.count or (ws.dwellers.badge_flags[did] & DwellerStore.BADGE_REVOKED) != 0:
			to_arrest.append(did)
			continue
		var inf: Dictionary = informants[k]
		if float(inf.get("cooldown_cycles", 0.0)) > 0.0:
			inf["cooldown_cycles"] = maxf(0.0, float(inf["cooldown_cycles"]) - cycle_dt)
		if str(inf.get("order", ORDER_WATCH)) == ORDER_WATCH:
			active_watchers += 1
	for did in to_arrest:
		arrest_informant(ws, did, "badge_detained")
	if active_watchers > 0:
		ws.habitat.it_suspicion = maxf(0.0, ws.habitat.it_suspicion - float(active_watchers) * dampen * cycle_dt)


func _step_agitators(ws: WorldState, cycle_dt: float) -> void:
	var acfg: Dictionary = _cfg.get("agitators", {})
	var ag_unrest := float(acfg.get("agitator_unrest_per_cycle", 1.8))
	var wb_susp := float(acfg.get("whistleblower_suspicion_per_cycle", 2.2))

	var to_clear: Array[int] = []
	for k in agitators.keys():
		var did := int(k)
		var ag: Dictionary = agitators[k]
		var cur_rid := ws.dwellers.room_ids[ws.dwellers.current_room_idx[did]]
		ag["current_room"] = cur_rid
		if (ws.dwellers.badge_flags[did] & DwellerStore.BADGE_REVOKED) != 0:
			ag["momentum"] = maxf(0.0, float(ag["momentum"]) - 42.0 * cycle_dt)
			if float(ag["momentum"]) <= 0.0:
				to_clear.append(did)
		else:
			if str(ag["kind"]) == "whistleblower":
				ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + wb_susp * cycle_dt, 0.0, 100.0)
				ws.dwellers.rumor_id[did] = 6
			else:
				ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest + ag_unrest * cycle_dt, 0.0, 100.0)
				ws.dwellers.rumor_id[did] = 9

	for did in to_clear:
		_neutralize_agitator(ws, did, "Locked out via revoked Silo badge credentials.")

	if _emergence_cooldown > 0.0:
		_emergence_cooldown = maxf(0.0, _emergence_cooldown - cycle_dt)
	if _emergence_cooldown > 0.0:
		return

	var max_ag := int(acfg.get("max_active", 5))
	if agitators.size() >= max_ag:
		return

	var g_thresh := float(acfg.get("grievance_threshold", 68.0))
	var s_thresh := float(acfg.get("whistleblower_suspicion_threshold", 42.0))
	var t_max := float(acfg.get("whistleblower_trust_max", 44.0))

	var d := ws.dwellers
	var best_ag_id := d.max_unflagged_grievance_id if d.max_unflagged_grievance > g_thresh - 0.001 else -1
	var best_wb_id := d.min_unflagged_trust_id if (ws.habitat.it_suspicion >= s_thresh and d.min_unflagged_trust < t_max + 0.001) else -1

	if best_ag_id >= 0:
		_promote_flashpoint(ws, best_ag_id, "agitator")
		_emergence_cooldown = float(acfg.get("emergence_cooldown_cycles", 0.85))
	elif best_wb_id >= 0:
		_promote_flashpoint(ws, best_wb_id, "whistleblower")
		_emergence_cooldown = float(acfg.get("emergence_cooldown_cycles", 0.85))


func _promote_flashpoint(ws: WorldState, dweller_idx: int, kind: String) -> void:
	ws.dwellers.set_role_flag(dweller_idx, DwellerStore.ROLE_AGITATOR, true)
	var st_name := DwellerStore.STRATUM_NAMES[clampi(ws.dwellers.stratum[dweller_idx], 0, 2)]
	var cur_rid := ws.dwellers.room_ids[ws.dwellers.current_room_idx[dweller_idx]]
	var cur_rname := str(ws.get_room(cur_rid).get("name", cur_rid))
	var portrait := ""
	var agenda := ""
	if kind == "whistleblower":
		portrait = WHISTLEBLOWER_PORTRAITS[_portrait_cursor % WHISTLEBLOWER_PORTRAITS.size()]
		agenda = "Exposing doctored IT telemetry logs around %s (+Suspicion/Cycle)." % cur_rname
	else:
		portrait = AGITATOR_PORTRAITS[_portrait_cursor % AGITATOR_PORTRAITS.size()]
		agenda = "Organizing angry %s workers near %s (+Unrest/Cycle)." % [st_name, cur_rname]
	_portrait_cursor += 1

	agitators[dweller_idx] = {
		"dweller_id": dweller_idx,
		"name": ws.dwellers.names[dweller_idx],
		"kind": kind,
		"stratum": st_name,
		"current_room": cur_rid,
		"portrait": portrait,
		"agenda": agenda,
		"momentum": 80.0,
		"emergence_cycle": ws.clock.total_cycles,
	}

	var headline := "WHISTLEBLOWER EMERGED: %s" % ws.dwellers.names[dweller_idx] if kind == "whistleblower" else "EMERGENT AGITATOR: %s" % ws.dwellers.names[dweller_idx]
	ws.shadow_ops.push_alert(ws.clock.format_label(), "critical", headline, agenda, cur_rid)


func _neutralize_agitator(ws: WorldState, dweller_idx: int, reason: String) -> void:
	if not agitators.has(dweller_idx):
		return
	var ag: Dictionary = agitators[dweller_idx]
	var cname := str(ag.get("name", ""))
	var cur_rid := str(ag.get("current_room", ws.resolve_room_tag("it_core")))
	agitators.erase(dweller_idx)
	ws.dwellers.set_role_flag(dweller_idx, DwellerStore.ROLE_AGITATOR, false)
	ws.shadow_ops.push_alert(ws.clock.format_label(), "info", "FLASHPOINT NEUTRALIZED: %s" % cname, reason, cur_rid)
