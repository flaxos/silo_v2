class_name CampaignDirector
extends RefCounted
## Sprint 4 "First Watch" 30-Cycle Campaign Director, Legacy Vault Protocol Decryption Tree,
## 5 Distinct Campaign Endings, and Seamless Multi-Generational Endless Mode Handoff.
## 100% SceneTree-independent and deterministic via WorldState.rng.

const MODE_CAMPAIGN := "campaign"
const MODE_ENDLESS := "endless"

const PROTO_SPOOF := "telemetry_spoof"
const PROTO_WIRETAP := "comms_wiretap"
const PROTO_INFORMANTS := "informant_network"
const PROTO_RIGGING := "aptitude_rigging"
const PROTO_BLACKMAIL := "vault_blackmail"
const PROTO_CONTRABAND := "contraband_ops"

const ENDING_UNSEEN_HAND := "the_unseen_hand"
const ENDING_GLASS_SILO := "the_glass_silo"
const ENDING_IRON_SPINE := "iron_spine"
const ENDING_PURGED := "purged_from_vault"
const ENDING_DARK_SILO := "dark_silo"

var _cfg: Dictionary = {}
var _protocols: Array[Dictionary] = []
var _protocols_by_id: Dictionary = {}

var mode: String = MODE_CAMPAIGN
var difficulty_id: String = "director"
var target_cycles: int = 30
var unlock_all_protocols: bool = true
var unlocked_protocols: Dictionary = {} # protocol_id -> true
var current_act: int = 1

var ending_id: String = ""
var ending_stats: Dictionary = {}

# Run telemetry for ending evaluation & post-mortem summary
var hard_overrides_used: int = 0
var births_total: int = 0
var deaths_total: int = 0
var endless_handoff_count: int = 0
var _act_announced: int = 1


func configure(campaign_cfg: Dictionary, p_mode: String = MODE_CAMPAIGN, p_unlock_all: bool = true, p_difficulty: String = "director") -> void:
	_cfg = campaign_cfg
	mode = p_mode if p_mode in [MODE_CAMPAIGN, MODE_ENDLESS] else MODE_CAMPAIGN
	difficulty_id = p_difficulty if p_difficulty in ["archivist", "director", "puppetmaster"] else "director"
	target_cycles = int(_cfg.get("campaign_target_cycles", 30))
	unlock_all_protocols = p_unlock_all or (mode == MODE_ENDLESS) or _cfg.is_empty()
	unlocked_protocols.clear()
	_protocols.clear()
	_protocols_by_id.clear()

	for p in _cfg.get("protocols", []):
		if p is Dictionary and not str(p.get("id", "")).is_empty():
			var d: Dictionary = p.duplicate(true)
			_protocols.append(d)
			_protocols_by_id[str(d["id"])] = d

	current_act = 4 if mode == MODE_ENDLESS else 1
	_act_announced = current_act
	ending_id = ""
	ending_stats.clear()
	hard_overrides_used = 0
	births_total = 0
	deaths_total = 0
	endless_handoff_count = 0


func get_tab_unlock_cycle(tab_idx: int) -> int:
	match tab_idx:
		0, 1, 6, 7: # INSP, OPS, DESK, MON
			return 1
		2: # VAULT
			return 2
		5: # HEADS
			return 2
		3: # SHAD
			return 3
		4: # NET
			return 4
	return 1


func is_tab_introduced(ws: WorldState, tab_idx: int) -> bool:
	if unlock_all_protocols or mode == MODE_ENDLESS or ws == null:
		return true
	var cur_cycle := ws.clock.total_cycles + 1
	if cur_cycle >= get_tab_unlock_cycle(tab_idx):
		return true
	match tab_idx:
		2:
			return ws.vault.audit_active or ws.vault.get_active_dossier_count() > 0 or not ws.vault.relics.is_empty() or not ws.vault.active_topside_dilemma.is_empty()
		3:
			return not ws.network.it_shadow.is_empty() or ws.network.can_voluntary_succession()
		4:
			return not ws.network.informants.is_empty() or not ws.network.agitators.is_empty()
		5:
			return not ws.dynasty.active_coalition.is_empty()
	return false


func get_protocols() -> Array[Dictionary]:
	return _protocols


func is_protocol_unlocked(protocol_id: String) -> bool:
	if unlock_all_protocols:
		return true
	return unlocked_protocols.has(protocol_id)


func get_protocol_name(protocol_id: String) -> String:
	if _protocols_by_id.has(protocol_id):
		return str(_protocols_by_id[protocol_id].get("name", protocol_id))
	return protocol_id


func can_decrypt_protocol(ws: WorldState, protocol_id: String) -> Dictionary:
	if is_protocol_unlocked(protocol_id):
		return {"ok": false, "reason": "Already decrypted.", "cost": 0.0, "discounted": false}
	if not _protocols_by_id.has(protocol_id):
		return {"ok": false, "reason": "Unknown Vault protocol.", "cost": 0.0, "discounted": false}

	var spec: Dictionary = _protocols_by_id[protocol_id]
	var min_act := int(spec.get("min_act", 1))
	var layer := int(spec.get("layer", 1))
	var prev_layer_ready := _is_layer_complete(layer - 1)
	if current_act < min_act and not prev_layer_ready:
		return {
			"ok": false,
			"reason": "Requires Act %d or all Layer %d protocols decrypted." % [min_act, layer - 1],
			"cost": float(spec.get("compute_cost", 20.0)),
			"discounted": false,
		}

	var shadow_vault_study := (
		not ws.network.it_shadow.is_empty()
		and str(ws.network.it_shadow.get("task", "")) == ShadowNetwork.TASK_VAULT
	)
	var disc := float(_cfg.get("shadow_vault_decrypt_discount", 0.65)) if shadow_vault_study else 1.0
	var cost := float(spec.get("compute_cost", 20.0)) * disc * ws.dynasty.get_vault_cost_mult(ws)
	if ws.habitat.it_compute < cost:
		return {"ok": false, "reason": "Need %.0f IT Compute." % ceil(cost), "cost": cost, "discounted": shadow_vault_study}

	return {"ok": true, "reason": "Ready to decrypt.", "cost": cost, "discounted": shadow_vault_study}


func decrypt_protocol(ws: WorldState, protocol_id: String) -> bool:
	var check := can_decrypt_protocol(ws, protocol_id)
	if not bool(check.get("ok", false)):
		return false
	var cost := float(check["cost"])
	ws.habitat.it_compute = maxf(0.0, ws.habitat.it_compute - cost)
	unlocked_protocols[protocol_id] = true
	var spec: Dictionary = _protocols_by_id[protocol_id]
	ws.shadow_ops.push_alert(
		ws.clock.format_label(),
		"ops",
		"VAULT PROTOCOL DECRYPTED: %s" % str(spec["name"]).to_upper(),
		str(spec.get("summary", "New Shadowcraft protocol unlocked.")),
		ws.resolve_room_tag("legacy_vault", ws.resolve_room_tag("it_core"))
	)
	return true


func get_wear_multiplier(ws: WorldState) -> float:
	var diff_m := float(ws.dynasty.get_difficulty_spec(ws).get("wear_mult", 1.0))
	if mode == MODE_ENDLESS:
		var ec: Dictionary = _cfg.get("endless", {})
		var gen := int(ws.heads.player_director.get("generation", 1))
		var over := maxi(0, ws.clock.total_cycles - target_cycles)
		var m := 1.0 + float(maxi(0, gen - 1)) * float(ec.get("wear_mult_per_gen", 0.05)) + float(over) * float(ec.get("wear_mult_per_cycle_over_30", 0.008))
		return clampf(m, 1.0, float(ec.get("max_wear_mult", 1.35))) * diff_m

	for a in _cfg.get("acts", []):
		if int(a.get("act", 1)) == current_act:
			return float(a.get("wear_mult", 1.0)) * diff_m
	return diff_m


func get_unrest_multiplier(ws: WorldState = null) -> float:
	var diff_m := float(ws.dynasty.get_difficulty_spec(ws).get("unrest_mult", 1.0)) if ws != null else 1.0
	if mode == MODE_ENDLESS:
		return 1.15 * diff_m
	for a in _cfg.get("acts", []):
		if int(a.get("act", 1)) == current_act:
			return float(a.get("unrest_mult", 1.0)) * diff_m
	return diff_m


func get_suspicion_multiplier(ws: WorldState) -> float:
	return float(ws.dynasty.get_difficulty_spec(ws).get("susp_mult", 1.0))


func get_act_label(ws: WorldState) -> String:
	if mode == MODE_ENDLESS:
		return "ENDLESS · GEN %d · C%02d" % [int(ws.heads.player_director.get("generation", 1)), ws.clock.total_cycles + 1]
	var roman := "I" if current_act == 1 else ("II" if current_act == 2 else "III")
	return "ACT %s · C%02d/%d" % [roman, mini(ws.clock.total_cycles + 1, target_cycles), target_cycles]


func record_hard_override() -> void:
	hard_overrides_used += 1


func clear_ending_on_recovery() -> void:
	## Clears recorded defeat state when an emergency recovery (e.g. Purge Escape Succession)
	## returns the Silo to active play so Cycle 30 Victory remains reachable.
	ending_id = ""
	ending_stats.clear()


func step(ws: WorldState) -> void:
	# 1. Evaluate Defeat Ending cleanly whenever HabitatSim exits ACTIVE
	if ws.habitat.outcome != HabitatSim.OUTCOME_ACTIVE and ws.habitat.outcome != HabitatSim.OUTCOME_VICTORY:
		if ending_id.is_empty():
			var eid := ENDING_PURGED if ws.habitat.outcome == HabitatSim.OUTCOME_PURGED else ENDING_DARK_SILO
			_finalize_ending(ws, eid)
		return

	if mode != MODE_CAMPAIGN or _cfg.is_empty():
		return

	# 2. 3-Act Escalation Pacing (Cycles 0-9 -> 10-19 -> 20-29)
	var cyc := ws.clock.total_cycles
	var desired_act := 1
	if cyc >= 20:
		desired_act = 3
	elif cyc >= 10:
		desired_act = 2
	current_act = desired_act

	if current_act > _act_announced:
		_act_announced = current_act
		_trigger_act_transition(ws, current_act)

	# 3. Cycle 30 Campaign Victory Gate!
	if cyc >= target_cycles and ending_id.is_empty():
		var win_id := _choose_victory_ending(ws)
		ws.habitat.outcome = HabitatSim.OUTCOME_VICTORY
		ws.clock.paused = true
		_finalize_ending(ws, win_id)


func continue_into_endless(ws: WorldState) -> bool:
	if ws.habitat.outcome != HabitatSim.OUTCOME_VICTORY:
		return false
	mode = MODE_ENDLESS
	current_act = 4
	_act_announced = 4
	unlock_all_protocols = true
	ending_id = ""
	ending_stats.clear()
	ws.habitat.outcome = HabitatSim.OUTCOME_ACTIVE
	ws.clock.paused = false
	endless_handoff_count += 1

	# If player groomed an IT Shadow (>= 40% Readiness), step smoothly into Generation N+1!
	if not ws.network.it_shadow.is_empty() and float(ws.network.it_shadow.get("readiness", 0.0)) >= 40.0:
		ws.network.execute_player_succession(ws, "campaign_handoff")
	else:
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"ops",
			"MULTI-GENERATIONAL ENDLESS MODE ACTIVE",
			"First Watch survived! All Legacy Vault protocols unlocked — guide SILO-09 across generations.",
			ws.resolve_room_tag("legacy_vault", ws.resolve_room_tag("it_core"))
		)
	return true


func _trigger_act_transition(ws: WorldState, act_num: int) -> void:
	var title := "ACT %d" % act_num
	var brief := "Pressure intensifies across the Silo."
	for a in _cfg.get("acts", []):
		if int(a.get("act", 0)) == act_num:
			title = str(a.get("name", title))
			brief = str(a.get("briefing", brief))
			break

	if act_num == 2:
		# Organic political friction: Council & Deep Labor diverge slightly
		ws.heads.adjust_head("deep_labor", -8.0, 5.0)
		ws.heads.adjust_head("security", -4.0, 6.0)
	elif act_num == 3:
		# Organic Great Strain: aging Deep machinery surges wear moderately
		for rid in ws.resolver.get_rooms_with_any_tag(["power_gen", "water_reservoir", "air_scrubber"]):
			if ws.habitat.machines.has(rid):
				ws.habitat.machines[rid]["wear"] = clampf(float(ws.habitat.machines[rid]["wear"]) + 14.0, 0.0, 92.0)

	ws.shadow_ops.push_alert(ws.clock.format_label(), "warn", title, brief, ws.resolve_room_tag("legacy_vault", ws.resolve_room_tag("it_core")))


func _choose_victory_ending(ws: WorldState) -> String:
	var h := ws.habitat
	var plays := ws.vault.completed_plays.size()
	var covert_footprint := plays + ws.network.informants.size() + ws.vault.get_buried_dossier_count()

	if h.it_suspicion <= 28.0 and h.habitat_integrity >= 62.0 and h.civil_unrest <= 38.0 and hard_overrides_used <= 3 and plays == 0 and covert_footprint <= 1:
		return ENDING_GLASS_SILO
	if h.it_suspicion < 48.0 and (plays >= 1 or covert_footprint >= 2) and hard_overrides_used <= 6:
		return ENDING_UNSEEN_HAND
	return ENDING_IRON_SPINE


func _finalize_ending(ws: WorldState, eid: String) -> void:
	ending_id = eid
	var edef: Dictionary = _cfg.get("endings", {}).get(eid, {})
	ending_stats = {
		"ending_id": eid,
		"title": str(edef.get("title", eid.to_upper())),
		"subtitle": str(edef.get("subtitle", "")),
		"summary": str(edef.get("summary", "")),
		"is_victory": ws.habitat.outcome == HabitatSim.OUTCOME_VICTORY,
		"cycles_survived": ws.clock.total_cycles,
		"generation": int(ws.heads.player_director.get("generation", 1)),
		"director_name": str(ws.heads.player_director.get("name", "Rowan Mercer")),
		"population": ws.dwellers.count,
		"habitat": int(round(ws.habitat.habitat_integrity)),
		"unrest": int(round(ws.habitat.civil_unrest)),
		"suspicion": int(round(ws.habitat.it_suspicion)),
		"plays_completed": ws.vault.completed_plays.size(),
		"informants": ws.network.informants.size(),
		"buried_secrets": ws.vault.get_buried_dossier_count(),
		"hard_overrides": hard_overrides_used,
		"protocols_decrypted": unlocked_protocols.size(),
		"births_total": births_total,
	}


func _is_layer_complete(layer_num: int) -> bool:
	if layer_num <= 0:
		return true
	var found := 0
	for p in _protocols:
		if int(p.get("layer", 1)) == layer_num:
			found += 1
			if not is_protocol_unlocked(str(p["id"])):
				return false
	return found > 0


func to_dict() -> Dictionary:
	return {
		"mode": mode,
		"difficulty_id": difficulty_id,
		"target_cycles": target_cycles,
		"unlock_all_protocols": unlock_all_protocols,
		"unlocked_protocols": unlocked_protocols.duplicate(true),
		"current_act": current_act,
		"ending_id": ending_id,
		"ending_stats": ending_stats.duplicate(true),
		"hard_overrides_used": hard_overrides_used,
		"births_total": births_total,
		"deaths_total": deaths_total,
		"endless_handoff_count": endless_handoff_count,
		"act_announced": _act_announced,
	}


func from_dict(d: Dictionary) -> void:
	mode = str(d.get("mode", MODE_CAMPAIGN))
	difficulty_id = str(d.get("difficulty_id", "director"))
	target_cycles = int(d.get("target_cycles", 30))
	unlock_all_protocols = bool(d.get("unlock_all_protocols", true))
	unlocked_protocols = d.get("unlocked_protocols", {}).duplicate(true)
	current_act = int(d.get("current_act", 1))
	ending_id = str(d.get("ending_id", ""))
	ending_stats = d.get("ending_stats", {}).duplicate(true)
	hard_overrides_used = int(d.get("hard_overrides_used", 0))
	births_total = int(d.get("births_total", 0))
	deaths_total = int(d.get("deaths_total", 0))
	endless_handoff_count = int(d.get("endless_handoff_count", 0))
	_act_announced = int(d.get("act_announced", current_act))
