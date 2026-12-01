class_name DepartmentHeads
extends RefCounted
## Manages the Player IT Director, the 5 named Department Heads, their Loyalty/Suspicion,
## Rival Department Head Shadow shortlists, Aptitude Record Rigging, and generational retirement.

const DEFAULT_RIVAL_PORTRAITS: Dictionary = {
	"engineering": [
		"res://assets/portraits/portrait_crowd_shadow_engineering.png",
		"res://assets/portraits/portrait_shadow_candidate_c.png",
		"res://assets/portraits/portrait_div_deep_welder.png",
	],
	"security": [
		"res://assets/portraits/portrait_crowd_shadow_security.png",
		"res://assets/portraits/portrait_shadow_candidate_b.png",
		"res://assets/portraits/portrait_div_security_warden.png",
	],
	"medical": [
		"res://assets/portraits/portrait_crowd_shadow_medical.png",
		"res://assets/portraits/portrait_shadow_candidate_a.png",
		"res://assets/portraits/portrait_div_clinic_nurse.png",
	],
	"council": [
		"res://assets/portraits/portrait_crowd_shadow_council.png",
		"res://assets/portraits/portrait_shadow_candidate_b.png",
		"res://assets/portraits/portrait_div_elder_council.png",
	],
	"deep_labor": [
		"res://assets/portraits/portrait_crowd_informant_splicer.png",
		"res://assets/portraits/portrait_shadow_candidate_c.png",
		"res://assets/portraits/portrait_div_foundry_smith.png",
	],
}

var player_director: Dictionary = {}
var heads: Dictionary = {} # dept_id -> Dictionary
var head_order: Array[String] = []
var head_retirement_age: int = 65
var player_retirement_age: int = 62


func load_from_config(cfg: Dictionary, balance_cfg: Dictionary = {}) -> void:
	var s2: Dictionary = balance_cfg.get("sprint2", {})
	player_retirement_age = int(s2.get("player_retirement_age", 62))
	head_retirement_age = int(s2.get("rival_shadows", {}).get("head_retirement_age", 65))

	player_director = cfg.get("player_director", {}).duplicate(true)
	player_director["generation"] = int(player_director.get("generation", 1))
	player_director["tech_skill"] = int(player_director.get("tech_skill", 78))
	player_director["discretion"] = int(player_director.get("discretion", 74))
	player_director["retirement_age"] = player_retirement_age

	heads.clear()
	head_order.clear()
	for h in cfg.get("heads", []):
		var hid := str(h.get("id", ""))
		if hid.is_empty():
			continue
		heads[hid] = {
			"id": hid,
			"name": str(h.get("name", hid)),
			"title": str(h.get("title", "")),
			"age": int(h.get("age", 45)),
			"retirement_age": head_retirement_age,
			"office_room": str(h.get("office_room", "")),
			"portrait": str(h.get("portrait", "")),
			"loyalty": float(h.get("initial_loyalty", 55.0)),
			"suspicion": float(h.get("initial_suspicion", 20.0)),
			"agenda": str(h.get("agenda", "")),
			"directive": "Monitoring routine tier operations.",
			"shadow_dweller_id": -1,
			"shadow_name": "Unassigned",
			"shadow_portrait": "",
			"shadow_candidates": [],
		}
		head_order.append(hid)


func initialize_rival_shadows(dwellers: DwellerStore, rng: SeededRandom) -> void:
	## Populates each Department Head with a real 2-candidate Shadow shortlist from DwellerStore.
	var claimed: Array[int] = []
	for hid in head_order:
		_build_shortlist_for_head(hid, dwellers, rng, claimed)


func _build_shortlist_for_head(
	hid: String,
	dwellers: DwellerStore,
	rng: SeededRandom,
	claimed: Array[int]
) -> void:
	if not heads.has(hid):
		return
	var h: Dictionary = heads[hid]
	var pool := dwellers.find_department_candidates(hid, 8, claimed)
	if pool.size() < 2:
		# Fallback to broader non-IT candidates if a small department is depleted
		var broad := dwellers.find_shadow_candidates("balanced", 12)
		for b in broad:
			var bid := int(b["id"])
			if bid not in claimed and pool.size() < 2:
				pool.append(b)
	if pool.size() < 2:
		return

	var portraits: Array = DEFAULT_RIVAL_PORTRAITS.get(hid, [
		"res://assets/portraits/portrait_shadow_candidate_b.png",
		"res://assets/portraits/portrait_shadow_candidate_a.png",
	])

	var c0: Dictionary = pool[0]
	var c1: Dictionary = pool[1]
	var id0 := int(c0["id"])
	var id1 := int(c1["id"])
	claimed.append(id0)
	claimed.append(id1)

	# Candidate 0: Hardliner frontrunner (higher initial aptitude, skeptic of IT)
	# Candidate 1: Pliant runner-up (slightly lower initial score, receptive to IT)
	var cand_a := {
		"dweller_id": id0,
		"name": str(c0["name"]),
		"age": int(c0["age"]),
		"archetype": "HARDLINER",
		"aptitude_score": float(rng.range_int(74, 82)),
		"it_affinity": float(rng.range_int(28, 44)),
		"portrait": str(portraits[0]),
		"rigged_delta": 0.0,
	}
	var cand_b := {
		"dweller_id": id1,
		"name": str(c1["name"]),
		"age": int(c1["age"]),
		"archetype": "PLIANT",
		"aptitude_score": float(rng.range_int(62, 70)),
		"it_affinity": float(rng.range_int(70, 86)),
		"portrait": str(portraits[1 % portraits.size()]),
		"rigged_delta": 0.0,
	}

	h["shadow_candidates"] = [cand_a, cand_b]
	_sync_leading_shadow(hid, dwellers)


func rig_rival_aptitude(
	dept_id: String,
	candidate_idx: int,
	score_delta: float,
	dwellers: DwellerStore
) -> Dictionary:
	if not heads.has(dept_id):
		return {"ok": false}
	var h: Dictionary = heads[dept_id]
	var cands: Array = h.get("shadow_candidates", [])
	if candidate_idx < 0 or candidate_idx >= cands.size():
		return {"ok": false}

	var prev_shadow_id := int(h.get("shadow_dweller_id", -1))
	var target: Dictionary = cands[candidate_idx]
	target["aptitude_score"] = clampf(float(target["aptitude_score"]) + score_delta, 10.0, 100.0)
	target["rigged_delta"] = float(target.get("rigged_delta", 0.0)) + score_delta

	_sync_leading_shadow(dept_id, dwellers)
	var new_shadow_id := int(h.get("shadow_dweller_id", -1))
	return {
		"ok": true,
		"flipped": new_shadow_id != prev_shadow_id,
		"target_name": str(target["name"]),
		"new_shadow_name": str(h.get("shadow_name", "")),
		"head_name": str(h.get("name", dept_id)),
		"office_room": str(h.get("office_room", "")),
	}


func _sync_leading_shadow(dept_id: String, dwellers: DwellerStore) -> void:
	var h: Dictionary = heads[dept_id]
	var cands: Array = h.get("shadow_candidates", [])
	if cands.is_empty():
		return

	var old_id := int(h.get("shadow_dweller_id", -1))
	var best_idx := 0
	var best_score := -1.0
	for i in range(cands.size()):
		var sc := float(cands[i].get("aptitude_score", 0.0))
		if sc > best_score:
			best_score = sc
			best_idx = i

	var winner: Dictionary = cands[best_idx]
	var new_id := int(winner["dweller_id"])
	if old_id >= 0 and old_id != new_id:
		dwellers.set_role_flag(old_id, DwellerStore.ROLE_RIVAL_SHADOW, false)
	dwellers.set_role_flag(new_id, DwellerStore.ROLE_RIVAL_SHADOW, true)

	h["shadow_dweller_id"] = new_id
	h["shadow_name"] = str(winner["name"])
	h["shadow_portrait"] = str(winner["portrait"])


func step_annual_aging(
	dwellers: DwellerStore,
	rng: SeededRandom,
	alert_cb: Callable
) -> bool:
	## Advances Director & Head ages by 1 Silo Year (every 12 Watch Cycles).
	## Returns true if the Player Director reached mandatory retirement age.
	player_director["age"] = int(player_director.get("age", 42)) + 1

	for hid in head_order:
		var h: Dictionary = heads[hid]
		h["age"] = int(h.get("age", 45)) + 1
		if int(h["age"]) >= int(h.get("retirement_age", head_retirement_age)):
			promote_rival_shadow(hid, dwellers, rng, alert_cb)

	return int(player_director["age"]) >= int(player_director.get("retirement_age", player_retirement_age))


func promote_rival_shadow(
	dept_id: String,
	dwellers: DwellerStore,
	rng: SeededRandom,
	alert_cb: Callable
) -> bool:
	## Executes succession for a rival Department Head, promoting their active Shadow into leadership!
	if not heads.has(dept_id):
		return false
	var h: Dictionary = heads[dept_id]
	var cands: Array = h.get("shadow_candidates", [])
	var chosen: Dictionary = {}
	var sid := int(h.get("shadow_dweller_id", -1))
	for c in cands:
		var cid := int(c.get("dweller_id", -2))
		if cid >= 0:
			dwellers.set_role_flag(cid, DwellerStore.ROLE_RIVAL_SHADOW, false)
		if cid == sid and chosen.is_empty():
			chosen = c
	if chosen.is_empty() and not cands.is_empty():
		chosen = cands[0]
		sid = int(chosen.get("dweller_id", -1))

	var old_name := str(h.get("name", dept_id))
	if chosen.is_empty():
		var fn: String = DwellerStore.FIRST_NAMES[rng.range_int(0, DwellerStore.FIRST_NAMES.size() - 1)]
		var ln: String = DwellerStore.LAST_NAMES[rng.range_int(0, DwellerStore.LAST_NAMES.size() - 1)]
		var portraits: Array = DEFAULT_RIVAL_PORTRAITS.get(dept_id, [
			"res://assets/portraits/portrait_shadow_candidate_b.png",
		])
		chosen = {
			"dweller_id": -1,
			"name": "%s %s" % [fn, ln],
			"age": rng.range_int(34, 42),
			"it_affinity": 50.0,
			"portrait": str(portraits[0]),
		}
		sid = -1

	var affinity := float(chosen.get("it_affinity", 50.0))
	if sid >= 0:
		dwellers.set_role_flag(sid, DwellerStore.ROLE_RIVAL_SHADOW, false)

	h["name"] = str(chosen["name"])
	h["age"] = int(chosen["age"])
	h["portrait"] = str(chosen["portrait"])
	h["loyalty"] = clampf(affinity, 20.0, 92.0)
	h["suspicion"] = clampf(72.0 - affinity * 0.65, 8.0, 75.0)
	h["directive"] = "Assuming %s command following %s's retirement." % [str(h["title"]), old_name]
	h["shadow_dweller_id"] = -1

	var claimed: Array[int] = []
	if sid >= 0:
		claimed.append(sid)
	for other_id in head_order:
		var osid := int(heads[other_id].get("shadow_dweller_id", -1))
		if osid >= 0:
			claimed.append(osid)
		for oc in heads[other_id].get("shadow_candidates", []):
			var ocid := int(oc.get("dweller_id", -1))
			if ocid >= 0 and ocid not in claimed:
				claimed.append(ocid)
	_build_shortlist_for_head(dept_id, dwellers, rng, claimed)

	var lean := "pliant to IT" if affinity >= 60.0 else "skeptical of IT"
	alert_cb.call(
		"ops",
		"RIVAL SUCCESSION: %s" % str(h["title"]).to_upper(),
		"%s retired. Shadow %s assumed command (%s)." % [old_name, str(h["name"]), lean],
		str(h.get("office_room", ""))
	)
	return true


func get_head(dept_id: String) -> Dictionary:
	return heads.get(dept_id, {})


func adjust_head(dept_id: String, loyalty_delta: float, suspicion_delta: float) -> void:
	if not heads.has(dept_id):
		return
	var h: Dictionary = heads[dept_id]
	h["loyalty"] = clampf(float(h["loyalty"]) + loyalty_delta, 0.0, 100.0)
	h["suspicion"] = clampf(float(h["suspicion"]) + suspicion_delta, 0.0, 100.0)


func set_directive(dept_id: String, text: String) -> void:
	if heads.has(dept_id):
		heads[dept_id]["directive"] = text


func step_attitudes(
	cycle_dt: float,
	global_suspicion: float,
	civil_unrest: float,
	water_air_pct: float,
	rations_pct: float,
	ration_bias: int,
	power_deficit_mw: float
) -> void:
	if heads.has("engineering"):
		var eng: Dictionary = heads["engineering"]
		if power_deficit_mw > 4.0:
			eng["loyalty"] = clampf(float(eng["loyalty"]) - cycle_dt * 1.8, 0.0, 100.0)
		else:
			eng["loyalty"] = clampf(float(eng["loyalty"]) + cycle_dt * 0.6, 0.0, 100.0)
		eng["suspicion"] = lerpf(float(eng["suspicion"]), clampf(global_suspicion * 0.9, 5.0, 100.0), clampf(cycle_dt * 0.8, 0.0, 1.0))

	if heads.has("security"):
		var sec: Dictionary = heads["security"]
		sec["suspicion"] = lerpf(float(sec["suspicion"]), clampf(global_suspicion * 1.18 + 6.0, 8.0, 100.0), clampf(cycle_dt * 1.1, 0.0, 1.0))
		if global_suspicion >= 55.0:
			sec["directive"] = "Auditing IT telemetry overrides & Spine checkpoints!"
		elif civil_unrest >= 45.0:
			sec["directive"] = "Deploying patrols to restless decks."
		else:
			sec["directive"] = "Standard Spine & Holding Cell watch."

	if heads.has("medical"):
		var med: Dictionary = heads["medical"]
		if water_air_pct < 65.0:
			med["loyalty"] = clampf(float(med["loyalty"]) - cycle_dt * 2.5, 0.0, 100.0)
			med["directive"] = "Treating rising water/air sickness in Central Hospital!"
		else:
			med["loyalty"] = clampf(float(med["loyalty"]) + cycle_dt * 0.9, 0.0, 100.0)
			med["directive"] = "Triage beds stable across Crown & Mids."

	if heads.has("council"):
		var cn: Dictionary = heads["council"]
		if ration_bias == 1:
			cn["loyalty"] = clampf(float(cn["loyalty"]) + cycle_dt * 2.2, 0.0, 100.0)
		elif ration_bias == 2:
			cn["loyalty"] = clampf(float(cn["loyalty"]) - cycle_dt * 2.4, 0.0, 100.0)
		if civil_unrest > 50.0:
			cn["directive"] = "Demanding immediate unrest containment before panic hits Crown."
		else:
			cn["directive"] = "Maintaining Crown rations & Topside Feed order."

	if heads.has("deep_labor"):
		var dl: Dictionary = heads["deep_labor"]
		if ration_bias == 2:
			dl["loyalty"] = clampf(float(dl["loyalty"]) + cycle_dt * 2.4, 0.0, 100.0)
		elif ration_bias == 1 or rations_pct < 65.0:
			dl["loyalty"] = clampf(float(dl["loyalty"]) - cycle_dt * 2.8, 0.0, 100.0)
		if float(dl["loyalty"]) < 35.0:
			dl["directive"] = "Organizing Down-Deep slowdown — furious over shortages!"
		else:
			dl["directive"] = "Coordinating Porter Brigades & Deep shift rotations."
