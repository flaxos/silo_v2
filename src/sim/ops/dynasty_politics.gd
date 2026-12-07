class_name DynastyPolitics
extends RefCounted
## Sprint 6 Generational Memory, Succession Baggage, Faction Coalitions & Counter-Intel Engine.
## Models non-reset generational consequences, cold-case leaks, rival department coalitions,
## informant favors / double-agent moles, and disloyal IT Shadow betrayal.
## 100% SceneTree-independent and deterministic via WorldState.rng.

const CASE_SUPPRESS := "suppress"
const CASE_DISOWN := "disown"
const CASE_OWN := "own"

const COAL_BROKER := "broker"
const COAL_SPLINTER := "splinter"
const COAL_CONCEDE := "concede"

const SHAD_REASSURE := "reassure"
const SHAD_PURGE := "purge"
const MAX_BURIED_ARCHIVE := 32

var _cfg: Dictionary = {}
var buried_archive: Array[Dictionary] = []
var active_cold_case: Dictionary = {}
var cold_cases_resolved: int = 0
var _cold_case_cooldown: float = 1.2
var _next_case_id: int = 1

var active_coalition: Dictionary = {}
var coalitions_resolved: int = 0
var _coalition_cooldown: float = 2.0

var _favor_timer: float = 4.0
var moles_stung: int = 0


func configure(balance_cfg: Dictionary) -> void:
	_cfg = balance_cfg.get("sprint6", {}).duplicate(true)
	buried_archive.clear()
	active_cold_case.clear()
	cold_cases_resolved = 0
	_cold_case_cooldown = float(_cfg.get("generational_memory", {}).get("resurface_cadence_cycles", 3.5))
	_next_case_id = 1
	active_coalition.clear()
	coalitions_resolved = 0
	_coalition_cooldown = float(_cfg.get("coalitions", {}).get("cooldown_cycles", 2.5))
	_favor_timer = float(_cfg.get("informants_s6", {}).get("favor_cadence_cycles", 4.0))
	moles_stung = 0


func get_difficulty_spec(ws: WorldState) -> Dictionary:
	var presets: Dictionary = _cfg.get("difficulty_presets", {})
	if presets.has(ws.difficulty_id):
		return presets[ws.difficulty_id]
	return presets.get("director", {})


func get_active_perk(ws: WorldState) -> String:
	return str(ws.heads.player_director.get("perk", ""))


func get_perk_label(perk_id: String) -> String:
	var pcfg: Dictionary = _cfg.get("shadow_perks", {}).get(perk_id, {})
	return str(pcfg.get("label", perk_id.to_upper())) if not perk_id.is_empty() else "NONE"


func get_vault_cost_mult(ws: WorldState) -> float:
	if get_active_perk(ws) == "ghost_archivist":
		return float(_cfg.get("shadow_perks", {}).get("ghost_archivist", {}).get("vault_cost_mult", 0.75))
	return 1.0


func get_informant_cost_mult(ws: WorldState) -> float:
	if get_active_perk(ws) == "field_handler":
		return float(_cfg.get("shadow_perks", {}).get("field_handler", {}).get("informant_cost_mult", 0.75))
	return 1.0


func get_mole_rate_mult(ws: WorldState) -> float:
	var diff_m := float(get_difficulty_spec(ws).get("mole_rate_mult", 1.0))
	var perk_m := float(_cfg.get("shadow_perks", {}).get("field_handler", {}).get("mole_rate_mult", 0.65)) if get_active_perk(ws) == "field_handler" else 1.0
	return diff_m * perk_m


func get_compute_regen_mult(ws: WorldState) -> float:
	if get_active_perk(ws) == "systems_architect":
		return float(_cfg.get("shadow_perks", {}).get("systems_architect", {}).get("compute_regen_mult", 1.12))
	return 1.0


func get_it_core_wear_mult(ws: WorldState) -> float:
	if get_active_perk(ws) == "systems_architect":
		return float(_cfg.get("shadow_perks", {}).get("systems_architect", {}).get("it_core_wear_mult", 0.85))
	return 1.0


func archive_buried_secret(ws: WorldState, dos: Dictionary) -> void:
	buried_archive.append({
		"id": int(dos.get("id", 0)),
		"title": str(dos.get("title", "Buried Vault File")),
		"target_dept": str(dos.get("target_dept", "council")),
		"source_kind": str(dos.get("source_kind", "wiretap")),
		"detail": str(dos.get("summary", dos.get("detail", ""))),
		"buried_gen": int(ws.heads.player_director.get("generation", 1)),
		"cycle": ws.clock.total_cycles,
		"surfaced": false,
	})
	while buried_archive.size() > MAX_BURIED_ARCHIVE:
		var removed := false
		for i in range(buried_archive.size()):
			if bool(buried_archive[i].get("surfaced", false)):
				buried_archive.remove_at(i)
				removed = true
				break
		if not removed:
			buried_archive.pop_front()


func build_inherited_baggage(ws: WorldState) -> Dictionary:
	var fals_cnt := 0
	for sr in ws.it_ops.signed_reports:
		if bool(sr.get("falsified", false)):
			fals_cnt += 1
	var buried_cnt := 0
	for ba in buried_archive:
		if not bool(ba.get("surfaced", false)):
			buried_cnt += 1
	var favors_cnt := 0
	for k in ws.network.informants.keys():
		if bool(ws.network.informants[k].get("owed_favor", false)):
			favors_cnt += 1
	var worn_cnt := 0
	for rid in ws.habitat.machines.keys():
		if float(ws.habitat.machines[rid].get("wear", 0.0)) >= 45.0:
			worn_cnt += 1
	var neg_cnt := ws.it_ops.get_total_neglect_fronts()
	var parts := PackedStringArray()
	if fals_cnt > 0:
		parts.append("%d falsified report(s)" % fals_cnt)
	if buried_cnt > 0:
		parts.append("%d buried secret(s)" % buried_cnt)
	if favors_cnt > 0:
		parts.append("%d owed favor(s)" % favors_cnt)
	if neg_cnt > 0:
		parts.append("%d neglect front(s)" % neg_cnt)
	if worn_cnt > 0:
		parts.append("%d worn machine(s)" % worn_cnt)
	return {
		"falsified_reports": fals_cnt,
		"buried_secrets": buried_cnt,
		"owed_favors": favors_cnt,
		"neglect_fronts": neg_cnt,
		"worn_machines": worn_cnt,
		"summary": ", ".join(parts) if not parts.is_empty() else "Clean ledger (hardware wear still carries over)",
	}


func step(ws: WorldState, cycle_dt: float) -> void:
	if cycle_dt <= 0.0 or _cfg.is_empty():
		return
	_step_generational_memory(ws, cycle_dt)
	_step_coalitions(ws, cycle_dt)
	_step_informants_s6(ws, cycle_dt)
	_step_shadow_betrayal(ws, cycle_dt)


func _step_generational_memory(ws: WorldState, cycle_dt: float) -> void:
	var gcfg: Dictionary = _cfg.get("generational_memory", {})
	var cur_gen := int(ws.heads.player_director.get("generation", 1))
	if not active_cold_case.is_empty():
		active_cold_case["elapsed"] = float(active_cold_case.get("elapsed", 0.0)) + cycle_dt
		if float(active_cold_case["elapsed"]) >= float(active_cold_case.get("deadline", 2.0)):
			_resolve_cold_case_internal(ws, CASE_DISOWN, true)
		return

	if _cold_case_cooldown > 0.0:
		_cold_case_cooldown = maxf(0.0, _cold_case_cooldown - cycle_dt)
	if cur_gen < int(gcfg.get("resurface_min_gen", 2)) or _cold_case_cooldown > 0.0:
		return

	for ba in buried_archive:
		if not bool(ba.get("surfaced", false)) and int(ba.get("buried_gen", cur_gen)) < cur_gen:
			ba["surfaced"] = true
			_launch_cold_case(ws, str(ba["title"]), str(ba["target_dept"]), "buried_dossier", int(ba["buried_gen"]), str(ba.get("detail", "")))
			return

	for sr in ws.it_ops.signed_reports:
		if bool(sr.get("falsified", false)) and not bool(sr.get("cold_cased", false)) and int(sr.get("generation", cur_gen)) < cur_gen:
			sr["cold_cased"] = true
			var rdept := "council" if str(sr.get("room_id", "")).begins_with("l01") else "engineering"
			_launch_cold_case(ws, "Predecessor Signed Filing #%d" % int(sr.get("id", 0)), rdept, "falsified_report", int(sr.get("generation", 1)), str(sr.get("summary", "")))
			return


func _launch_cold_case(ws: WorldState, title: String, dept: String, kind: String, origin_gen: int, summary: String) -> void:
	var gcfg: Dictionary = _cfg.get("generational_memory", {})
	var cid := _next_case_id
	_next_case_id += 1
	var deadline := float(gcfg.get("deadline_cycles", 2.0))
	active_cold_case = {
		"id": cid,
		"title": title,
		"target_dept": dept,
		"source_kind": kind,
		"origin_gen": origin_gen,
		"summary": summary,
		"elapsed": 0.0,
		"deadline": deadline,
	}
	_cold_case_cooldown = float(gcfg.get("resurface_cadence_cycles", 3.5))
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"critical",
		"COLD-CASE SECRET RESURFACED (#%d)" % cid,
		"Gen %d '%s' leaked toward %s! Resolve in DESK [T] within %.1f cyc." % [origin_gen, title, dept.to_upper(), deadline],
		ws.resolve_room_tag("legacy_vault", ws.resolve_room_tag("it_core"))
	)


func resolve_cold_case(ws: WorldState, action: String) -> bool:
	if active_cold_case.is_empty():
		return false
	if action not in [CASE_SUPPRESS, CASE_DISOWN, CASE_OWN]:
		return false
	return _resolve_cold_case_internal(ws, action, false)


func _resolve_cold_case_internal(ws: WorldState, action: String, expired: bool) -> bool:
	var gcfg: Dictionary = _cfg.get("generational_memory", {})
	var dept := str(active_cold_case.get("target_dept", "council"))
	var title := str(active_cold_case.get("title", "Legacy Secret"))
	var cid := int(active_cold_case.get("id", 0))

	var vault_rid := ws.resolve_room_tag("legacy_vault", ws.resolve_room_tag("it_core"))
	if action == CASE_SUPPRESS:
		var cost := float(gcfg.get("suppress_compute", 18.0)) * get_vault_cost_mult(ws)
		if ws.habitat.it_compute < cost:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(gcfg.get("suppress_suspicion", 4.0)), 0.0, 100.0)
		ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "COLD CASE RE-BURIED (#%d)" % cid, "Scrubbed traces of '%s' (-%d CMP)." % [title, int(round(cost))], vault_rid)
	elif action == CASE_DISOWN:
		if not expired:
			var dcost := float(gcfg.get("disown_compute", 10.0))
			if ws.habitat.it_compute < dcost:
				return false
			ws.habitat.it_compute -= dcost
		var u_hit := float(gcfg.get("disown_unrest", 5.5)) + (2.5 if expired else 0.0)
		var s_hit := float(gcfg.get("disown_suspicion", 2.5)) + (2.0 if expired else 0.0)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest + u_hit, 0.0, 100.0)
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + s_hit, 0.0, 100.0)
		ws.heads.adjust_head(dept, -8.0, 5.0)
		ws.shadow_ops.push_alert(ws.clock.format_label(), "warn", "COLD CASE EXPOSED (#%d)" % cid if expired else "PREDECESSOR DISOWNED (#%d)" % cid, "Blamed Gen %d predecessor for '%s' (+%.1f Unrest)." % [int(active_cold_case.get("origin_gen", 1)), title, u_hit], vault_rid)
	else:
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest + float(gcfg.get("own_unrest", -4.0)), 0.0, 100.0)
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(gcfg.get("own_suspicion", 10.0)), 0.0, 100.0)
		ws.heads.adjust_head(dept, float(gcfg.get("own_loyalty", 6.0)), 6.0)
		ws.heads.adjust_head("council", float(gcfg.get("own_loyalty", 6.0)), 4.0)
		ws.shadow_ops.push_alert(ws.clock.format_label(), "info", "COLD CASE DISCLOSED HONESTLY (#%d)" % cid, "Owned predecessor record cleanly (-4 Unrest, +%d Loyalty, +10 Susp)." % int(gcfg.get("own_loyalty", 6.0)), vault_rid)

	active_cold_case.clear()
	cold_cases_resolved += 1
	return true


func _step_coalitions(ws: WorldState, cycle_dt: float) -> void:
	var ccfg: Dictionary = _cfg.get("coalitions", {})
	if not active_coalition.is_empty():
		active_coalition["elapsed"] = float(active_coalition.get("elapsed", 0.0)) + cycle_dt
		if float(active_coalition["elapsed"]) >= float(active_coalition.get("deadline", 2.2)):
			_resolve_coalition_internal(ws, COAL_CONCEDE, true)
		return

	if _coalition_cooldown > 0.0:
		var rmult := maxf(0.25, float(get_difficulty_spec(ws).get("coalition_rate_mult", 1.0)))
		_coalition_cooldown = maxf(0.0, _coalition_cooldown - cycle_dt * rmult)
		return

	var th := float(ccfg.get("loyalty_threshold", 52.0))
	var eng_loy := float(ws.heads.get_head("engineering").get("loyalty", 60.0))
	var dl_loy := float(ws.heads.get_head("deep_labor").get("loyalty", 60.0))
	var sec_susp := float(ws.heads.get_head("security").get("suspicion", 20.0))
	var cn_loy := float(ws.heads.get_head("council").get("loyalty", 60.0))
	var med_loy := float(ws.heads.get_head("medical").get("loyalty", 60.0))

	var bloc_id := ""
	if eng_loy < th and dl_loy < th:
		bloc_id = "deep_compact"
	elif sec_susp >= 55.0 and cn_loy < th:
		bloc_id = "order_bloc"
	elif med_loy < th and (ws.habitat.water_air_pct < 74.0 or ws.habitat.rations_pct < 74.0):
		bloc_id = "civic_front"
	if bloc_id.is_empty():
		return

	var spec: Dictionary = ccfg.get("blocs", {}).get(bloc_id, {})
	if spec.is_empty():
		return
	var deadline := float(ccfg.get("deadline_cycles", 2.2))
	active_coalition = {
		"id": bloc_id,
		"label": str(spec.get("label", bloc_id.to_upper())),
		"depts": (spec.get("depts", ["council", "security"]) as Array).duplicate(),
		"demand": str(spec.get("demand", "Rival Heads formed a tactical coalition against IT.")),
		"elapsed": 0.0,
		"deadline": deadline,
	}
	_coalition_cooldown = float(ccfg.get("cooldown_cycles", 2.5))
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"critical",
		"FACTION COALITION FORMED: %s" % str(active_coalition["label"]),
		"%s Answer in HEADS [H] within %.1f cyc." % [str(active_coalition["demand"]), deadline],
		ws.resolve_room_tag("council")
	)


func resolve_coalition(ws: WorldState, action: String) -> bool:
	if active_coalition.is_empty():
		return false
	if action not in [COAL_BROKER, COAL_SPLINTER, COAL_CONCEDE]:
		return false
	return _resolve_coalition_internal(ws, action, false)


func _resolve_coalition_internal(ws: WorldState, action: String, expired: bool) -> bool:
	var ccfg: Dictionary = _cfg.get("coalitions", {})
	var label := str(active_coalition.get("label", "COALITION"))
	var depts: Array = active_coalition.get("depts", [])

	var council_rid := ws.resolve_room_tag("council")
	if action == COAL_BROKER:
		var cost := float(ccfg.get("broker_compute", 14.0))
		var rat := float(ccfg.get("broker_rations", 3.0))
		if ws.habitat.it_compute < cost or ws.habitat.rations_pct < rat + 5.0:
			return false
		ws.habitat.it_compute -= cost
		ws.habitat.rations_pct = maxf(5.0, ws.habitat.rations_pct - rat)
		var l_gain := float(ccfg.get("broker_loyalty", 14.0))
		for d in depts:
			ws.heads.adjust_head(str(d), l_gain, -6.0)
			ws.heads.set_directive(str(d), "Truce brokered with IT Core — coalition stood down.")
		ws.shadow_ops.push_alert(ws.clock.format_label(), "info", "COALITION BROKERED: %s" % label, "Backchannel deal calmed bloc (+%d Loyalty, -%.0f CMP)." % [int(l_gain), cost], council_rid)
	elif action == COAL_SPLINTER:
		var scost := float(ccfg.get("splinter_compute", 18.0))
		if ws.habitat.it_compute < scost:
			return false
		ws.habitat.it_compute -= scost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(ccfg.get("splinter_suspicion", 5.5)), 0.0, 100.0)
		if depts.size() >= 1:
			ws.heads.adjust_head(str(depts[0]), float(ccfg.get("splinter_loyalty_hit", -10.0)), 6.0)
			ws.heads.set_directive(str(depts[0]), "Leaked rival memos shattered coalition trust!")
		if depts.size() >= 2:
			ws.heads.adjust_head(str(depts[1]), 6.0, -4.0)
		ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "COALITION SPLINTERED: %s" % label, "Wedge leak broke rival alliance (+%.1f Susp)." % float(ccfg.get("splinter_suspicion", 5.5)), council_rid)
	else:
		var s_hit := float(ccfg.get("expire_suspicion", 10.0)) if expired else float(ccfg.get("concede_suspicion", 8.5))
		var u_hit := float(ccfg.get("expire_unrest", 8.0)) if expired else float(ccfg.get("concede_unrest", 6.0))
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + s_hit, 0.0, 100.0)
		ws.habitat.civil_unrest = clampf(ws.habitat.civil_unrest + u_hit, 0.0, 100.0)
		if expired:
			for d in depts:
				ws.heads.adjust_head(str(d), float(ccfg.get("expire_loyalty_hit", -10.0)), 6.0)
		ws.shadow_ops.push_alert(ws.clock.format_label(), "warn", "COALITION SOFT COUP: %s" % label if expired else "CONCEDED TO %s" % label, "Bloc forced concessions (+%.1f Susp, +%.1f Unrest)." % [s_hit, u_hit], council_rid)

	active_coalition.clear()
	coalitions_resolved += 1
	return true


func _step_informants_s6(ws: WorldState, cycle_dt: float) -> void:
	if ws.network.informants.is_empty():
		return
	var icfg: Dictionary = _cfg.get("informants_s6", {})
	_favor_timer -= cycle_dt
	var inf_keys: Array = ws.network.informants.keys()
	if _favor_timer <= 0.0:
		_favor_timer = float(icfg.get("favor_cadence_cycles", 4.0))
		var candidates: Array[int] = []
		for k in inf_keys:
			var inf: Dictionary = ws.network.informants[k]
			if not bool(inf.get("owed_favor", false)) and not bool(inf.get("is_mole", false)):
				candidates.append(int(k))
		if not candidates.is_empty():
			var pick := candidates[ws.rng.range_int(0, candidates.size() - 1)]
			ws.network.informants[pick]["owed_favor"] = true
			ws.shadow_ops.push_alert(
				ws.clock.format_label(),
				"warn",
				"INFORMANT OWED FAVOR: %s" % str(ws.network.informants[pick]["name"]),
				"Asset demands covert favor inside NET [N] — unpaid favors double Mole flip risk!",
				str(ws.network.informants[pick].get("work_room", ws.resolve_room_tag("it_core")))
			)

	var susp_th := float(icfg.get("mole_suspicion_threshold", 45.0))
	var sec_loy := float(ws.heads.get_head("security").get("loyalty", 60.0))
	var flip_rate := float(icfg.get("mole_flip_rate_per_cycle", 0.22)) * get_mole_rate_mult(ws)
	var unpaid_mult := float(icfg.get("mole_unpaid_favor_mult", 2.2))
	var leak_rate := float(icfg.get("mole_suspicion_leak_per_cycle", 1.5))

	for k in inf_keys:
		var inf: Dictionary = ws.network.informants[k]
		if bool(inf.get("is_mole", false)):
			ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + leak_rate * cycle_dt, 0.0, 100.0)
			continue
		var pressured := (ws.habitat.it_suspicion >= susp_th) or (sec_loy < 45.0) or bool(inf.get("owed_favor", false))
		if pressured:
			var mult := unpaid_mult if bool(inf.get("owed_favor", false)) else 1.0
			var next_risk := float(inf.get("mole_risk", 0.0)) + flip_rate * mult * cycle_dt
			inf["mole_risk"] = minf(1.0, next_risk)
			if next_risk >= 1.0:
				inf["is_mole"] = true


func fulfill_informant_favor(ws: WorldState, dweller_id: int) -> bool:
	if not ws.network.informants.has(dweller_id):
		return false
	var inf: Dictionary = ws.network.informants[dweller_id]
	if not bool(inf.get("owed_favor", false)):
		return false
	var icfg: Dictionary = _cfg.get("informants_s6", {})
	var cost := float(icfg.get("fulfill_compute", 8.0)) * get_informant_cost_mult(ws)
	var rat := float(icfg.get("fulfill_rations", 2.0))
	if ws.habitat.it_compute < cost or ws.habitat.rations_pct < rat + 5.0:
		return false
	ws.habitat.it_compute -= cost
	ws.habitat.rations_pct = maxf(5.0, ws.habitat.rations_pct - rat)
	inf["owed_favor"] = false
	inf["mole_risk"] = maxf(0.0, float(inf.get("mole_risk", 0.0)) - 0.60)
	if dweller_id >= 0 and dweller_id < ws.dwellers.count:
		ws.dwellers.trust_in_it[dweller_id] = minf(98.0, ws.dwellers.trust_in_it[dweller_id] + float(icfg.get("fulfill_trust", 18.0)))
	ws.shadow_ops.push_alert(ws.clock.format_label(), "info", "FAVOR SETTLED: %s" % str(inf["name"]), "Kept asset loyal (-60% mole exposure risk).", str(inf.get("work_room", ws.resolve_room_tag("it_core"))))
	return true


func audit_informant(ws: WorldState, dweller_id: int) -> bool:
	if not ws.network.informants.has(dweller_id):
		return false
	var icfg: Dictionary = _cfg.get("informants_s6", {})
	var cost := float(icfg.get("audit_compute", 8.0)) * get_informant_cost_mult(ws)
	if ws.habitat.it_compute < cost:
		return false
	ws.habitat.it_compute -= cost
	var inf: Dictionary = ws.network.informants[dweller_id]
	inf["mole_checked"] = true
	var is_m := bool(inf.get("is_mole", false))
	inf["mole_exposed"] = is_m
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"critical" if is_m else "info",
		"MOLE UNMASKED: %s" % str(inf["name"]) if is_m else "BADGE AUDIT CLEAN: %s" % str(inf["name"]),
		"Cross-referenced Security pings — asset compromised! Run Sting in NET [N]." if is_m else "Asset badge logs verified clean (-%.0f CMP)." % cost,
		str(inf.get("work_room", ws.resolve_room_tag("security_hq")))
	)
	return true


func sting_mole(ws: WorldState, dweller_id: int) -> bool:
	if not ws.network.informants.has(dweller_id):
		return false
	var inf: Dictionary = ws.network.informants[dweller_id]
	if not bool(inf.get("mole_exposed", false)):
		return false
	var icfg: Dictionary = _cfg.get("informants_s6", {})
	var cost := float(icfg.get("sting_compute", 14.0)) * get_informant_cost_mult(ws)
	if ws.habitat.it_compute < cost:
		return false
	ws.habitat.it_compute -= cost
	var s_rel := float(icfg.get("sting_suspicion_relief", -7.5))
	var sec_drop := float(icfg.get("sting_sec_suspicion", -12.0))
	ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + s_rel, 0.0, 100.0)
	ws.heads.adjust_head("security", 0.0, sec_drop)
	var mname := str(inf["name"])
	var wroom := str(inf.get("work_room", ws.resolve_room_tag("security_hq")))
	ws.network.informants.erase(dweller_id)
	if dweller_id >= 0 and dweller_id < ws.dwellers.count:
		ws.dwellers.set_role_flag(dweller_id, DwellerStore.ROLE_INFORMANT, false)
	moles_stung += 1
	ws.shadow_ops.push_alert(ws.clock.format_label(), "ops", "DISINFO STING COMPLETE: %s" % mname, "Fed false dossier through exposed mole (-%.1f Global Susp, -%.0f Sec Susp)." % [absf(s_rel), absf(sec_drop)], wroom)
	return true


func _step_shadow_betrayal(ws: WorldState, cycle_dt: float) -> void:
	var sh := ws.network.it_shadow
	if sh.is_empty():
		return
	var bcfg: Dictionary = _cfg.get("shadow_betrayal", {})
	var trust := float(sh.get("trust", 60.0))
	var amb := int(sh.get("ambition", 40))
	var ready := float(sh.get("readiness", 0.0))
	var task := str(sh.get("task", ShadowNetwork.TASK_IDLE))
	var v_acc := bool(sh.get("vault_access", false))

	var strained := (trust < float(bcfg.get("low_trust_threshold", 42.0))) or (amb >= int(bcfg.get("high_ambition_threshold", 68)) and ((task == ShadowNetwork.TASK_IDLE) or (ready >= 55.0 and not v_acc)))
	var prev_risk := float(sh.get("betrayal_risk", 0.0))
	if strained:
		var next_risk := minf(100.0, prev_risk + float(bcfg.get("risk_gain_per_cycle", 18.0)) * cycle_dt)
		sh["betrayal_risk"] = next_risk
		var w_th := float(bcfg.get("warn_threshold", 40.0))
		if prev_risk < w_th and next_risk >= w_th:
			ws.shadow_ops.push_alert(ws.clock.format_label(), "warn", "DISLOYAL IT SHADOW: %s" % str(sh["name"]), "Heir is restless & alienated — Reassure or Purge inside SHADOW [U]!", ws.resolve_room_tag("it_core"))
		if next_risk >= 100.0:
			var sid := int(sh["dweller_id"])
			ws.dwellers.set_role_flag(sid, DwellerStore.ROLE_IT_SHADOW, false)
			ws.network.it_shadow.clear()
			ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(bcfg.get("defect_suspicion_hit", 18.0)), 0.0, 100.0)
			ws.network.promote_defected_shadow(ws, sid)
	else:
		sh["betrayal_risk"] = maxf(0.0, prev_risk - 6.0 * cycle_dt)


func manage_shadow_loyalty(ws: WorldState, action: String) -> bool:
	var sh := ws.network.it_shadow
	if sh.is_empty():
		return false
	var bcfg: Dictionary = _cfg.get("shadow_betrayal", {})
	if action == SHAD_REASSURE:
		var rcost := float(bcfg.get("reassure_compute", 12.0))
		if ws.habitat.it_compute < rcost:
			return false
		ws.habitat.it_compute -= rcost
		sh["trust"] = clampf(float(sh.get("trust", 50.0)) + float(bcfg.get("reassure_trust_gain", 18.0)), 0.0, 100.0)
		sh["betrayal_risk"] = maxf(0.0, float(sh.get("betrayal_risk", 0.0)) - float(bcfg.get("reassure_risk_drop", 45.0)))
		ws.shadow_ops.push_alert(ws.clock.format_label(), "info", "SHADOW REASSURED: %s" % str(sh["name"]), "Shared confidence calmed apprentice (+18 Trust, -45 Betrayal Risk).", ws.resolve_room_tag("it_core"))
		return true
	if action == SHAD_PURGE:
		var pcost := float(bcfg.get("purge_compute", 8.0))
		if ws.habitat.it_compute < pcost:
			return false
		ws.habitat.it_compute -= pcost
		ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + float(bcfg.get("purge_suspicion", 4.5)), 0.0, 100.0)
		var sid := int(sh["dweller_id"])
		var sname := str(sh["name"])
		ws.dwellers.set_role_flag(sid, DwellerStore.ROLE_IT_SHADOW, false)
		ws.dwellers.reassign_work_room(sid, ws.dwellers.room_ids[ws.dwellers.home_room_idx[sid]], ws.dwellers.department[sid])
		ws.network.it_shadow.clear()
		ws.shadow_ops.push_alert(ws.clock.format_label(), "warn", "IT SHADOW PURGED: %s" % sname, "Stripped heir clearance quietly before defection (+%.1f Susp)." % float(bcfg.get("purge_suspicion", 4.5)), ws.resolve_room_tag("it_core"))
		return true
	return false


func to_dict() -> Dictionary:
	return {
		"buried_archive": buried_archive.duplicate(true),
		"active_cold_case": active_cold_case.duplicate(true),
		"cold_cases_resolved": cold_cases_resolved,
		"cold_case_cooldown": _cold_case_cooldown,
		"next_case_id": _next_case_id,
		"active_coalition": active_coalition.duplicate(true),
		"coalitions_resolved": coalitions_resolved,
		"coalition_cooldown": _coalition_cooldown,
		"favor_timer": _favor_timer,
		"moles_stung": moles_stung,
	}


func from_dict(data: Dictionary) -> void:
	buried_archive.clear()
	for ba in data.get("buried_archive", []):
		if ba is Dictionary:
			buried_archive.append((ba as Dictionary).duplicate(true))
	active_cold_case = (data.get("active_cold_case", {}) as Dictionary).duplicate(true)
	cold_cases_resolved = int(data.get("cold_cases_resolved", 0))
	_cold_case_cooldown = float(data.get("cold_case_cooldown", 3.5))
	_next_case_id = int(data.get("next_case_id", 1))
	active_coalition = (data.get("active_coalition", {}) as Dictionary).duplicate(true)
	coalitions_resolved = int(data.get("coalitions_resolved", 0))
	_coalition_cooldown = float(data.get("coalition_cooldown", 2.5))
	_favor_timer = float(data.get("favor_timer", 4.0))
	moles_stung = int(data.get("moles_stung", 0))
