extends SceneTree
## Sprint 9 Standalone 50-Year (600 Watch Cycle) 10-Seed Automated Soak Runner.
## Usage: godot --headless -s tools/soak_50yr.gd


func _init() -> void:
	call_deferred("_run_soak")


func _run_soak() -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")
	var chains_cfg := _load_json("res://data/event_chains.json")
	var camp_cfg := _load_json("res://data/campaign_config.json")
	var inc_cfg := _load_json("res://data/it_incidents.json")

	var matrix: Array[Dictionary] = [
		{"seed": 9001, "pop": 800,  "diff": "archivist",    "groom": true},
		{"seed": 9002, "pop": 1200, "diff": "archivist",    "groom": false},
		{"seed": 9003, "pop": 800,  "diff": "director",     "groom": true},
		{"seed": 9004, "pop": 1200, "diff": "director",     "groom": true},
		{"seed": 9005, "pop": 800,  "diff": "director",     "groom": false},
		{"seed": 9006, "pop": 1200, "diff": "director",     "groom": false},
		{"seed": 9007, "pop": 800,  "diff": "puppetmaster", "groom": true},
		{"seed": 9008, "pop": 1200, "diff": "puppetmaster", "groom": true},
		{"seed": 9009, "pop": 800,  "diff": "puppetmaster", "groom": false},
		{"seed": 9010, "pop": 1200, "diff": "director",     "groom": true},
	]

	print("============================================================")
	print("SILO v2 Sprint 9 :: 10-Seed 50-Year (600 Watch Cycle) Soak")
	print("============================================================")

	var passed := 0
	var t_all := Time.get_ticks_msec()

	for entry in matrix:
		var seed_val := int(entry["seed"])
		var pop := int(entry["pop"])
		var diff := str(entry["diff"])
		var groom := bool(entry["groom"])

		var ws := WorldState.new(seed_val)
		ws.load_configs(
			sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg,
			CampaignDirector.MODE_ENDLESS, true, inc_cfg, diff, pop
		)
		ws.auto_pause.enabled = false

		var step_idx := 0
		var nan_seen := false
		var bounds_ok := true
		var t_seed := Time.get_ticks_msec()

		while ws.clock.total_cycles < 600 and ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and step_idx < 11200:
			if step_idx % 4 == 0:
				_drive_caretaker(ws, groom, step_idx / 2)
			ws.step(6.0)
			ws.clock.set_paused(false)
			step_idx += 1
			if _has_nan(ws):
				nan_seen = true
				break
			if ws.network.vault_handover_log.size() > ShadowNetwork.MAX_HANDOVER_LOG \
			or ws.it_ops.completed_incidents.size() > ITOperations.MAX_COMPLETED_INCIDENTS \
			or ws.it_ops.signed_reports.size() > ITOperations.MAX_SIGNED_REPORTS \
			or ws.dynasty.buried_archive.size() > DynastyPolitics.MAX_BURIED_ARCHIVE \
			or ws.vault.dossiers.size() > VaultAndCrises.MAX_DOSSIERS \
			or ws.vault.completed_plays.size() > VaultAndCrises.MAX_COMPLETED_PLAYS:
				bounds_ok = false
				break

		var elapsed_s := float(Time.get_ticks_msec() - t_seed) / 1000.0
		var gen := int(ws.heads.player_director.get("generation", 1))
		var seed_ok := (ws.clock.total_cycles >= 600 and ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and not nan_seen and bounds_ok and gen >= 2)
		if seed_ok:
			passed += 1
		var status := "PASS" if seed_ok else "FAIL"
		print("[%s] seed=%d pop=%d diff=%s groom=%s | cyc=%d gen=%d unrest=%.1f%% susp=%.1f%% outcome=%s | caps=%d/%d/%d/%d/%d/%d | %.1fs" % [
			status, seed_val, pop, diff, str(groom),
			ws.clock.total_cycles, gen, ws.habitat.civil_unrest, ws.habitat.it_suspicion, ws.habitat.outcome,
			ws.network.vault_handover_log.size(),
			ws.it_ops.completed_incidents.size(),
			ws.it_ops.signed_reports.size(),
			ws.dynasty.buried_archive.size(),
			ws.vault.dossiers.size(),
			ws.vault.completed_plays.size(),
			elapsed_s,
		])
		ws.dispose()

	var total_s := float(Time.get_ticks_msec() - t_all) / 1000.0
	print("------------------------------------------------------------")
	print("SOAK_50YR_SUMMARY: %d/%d seeds PASSED in %.1fs" % [passed, matrix.size(), total_s])
	quit(0 if passed == matrix.size() else 1)


func _drive_caretaker(ws: WorldState, groom: bool, step_idx: int) -> void:
	if not ws.network.pending_handover.is_empty():
		ws.enqueue_command(WorldState.CMD_ACK_HANDOVER, {})

	var cmp := ws.habitat.it_compute

	# 1. Immediate Crisis Containment (prioritized ahead of optional Compute-spending chores)
	if ws.vault.audit_active:
		var coerced := false
		if cmp >= 14.0:
			for d_entry in ws.vault.dossiers:
				if str(d_entry.get("status", "")) == "active":
					ws.enqueue_command(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": int(d_entry["id"]), "action": "coerce"})
					cmp -= 14.0
					coerced = true
					break
		if not coerced and not ws.network.it_shadow.is_empty() and float(ws.network.it_shadow.get("readiness", 0.0)) >= 45.0:
			ws.enqueue_command(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "purge_escape"})
	if not ws.vault.riot_rooms.is_empty() and cmp >= 22.0:
		for crisis_rid in ws.vault.riot_rooms.keys():
			var cr := str(crisis_rid)
			if not ws.habitat.machines.has(cr) and ws.rooms.has(cr) and float(ws.rooms[cr].get("fake_hazard_cycles", 0.0)) <= 0.15:
				ws.enqueue_command(WorldState.CMD_SPOOF_FAKE_HAZARD, {"room_id": cr})
				cmp -= 22.0
				break
	if not ws.network.agitators.is_empty() and cmp >= 20.0:
		var ag_id := int(ws.network.agitators.keys()[0])
		var ag_act := "coopt" if ws.habitat.rations_pct >= 28.0 else "discredit"
		ws.enqueue_command(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": ag_id, "action": ag_act})
		cmp -= 20.0

	var inf_keys := ws.network.informants.keys()
	for ik in inf_keys:
		var inf: Dictionary = ws.network.informants[ik]
		if bool(inf.get("mole_exposed", false)) and cmp >= 14.0:
			ws.enqueue_command(WorldState.CMD_STING_MOLE, {"dweller_id": int(ik)})
			cmp -= 14.0
			break
	if not inf_keys.is_empty() and cmp >= 12.0:
		if ws.habitat.civil_unrest >= 42.0 and inf_keys.size() >= 2 and ws.habitat.it_suspicion < 50.0:
			var r_id := int(inf_keys[inf_keys.size() - 1])
			var r_inf: Dictionary = ws.network.informants[r_id]
			if float(r_inf.get("cooldown_cycles", 0.0)) <= 0.0:
				ws.enqueue_command(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": r_id, "order": ShadowNetwork.ORDER_COUNTER_RUMOR})
				cmp -= 12.0
		elif ws.habitat.civil_unrest < 30.0:
			for ik in inf_keys:
				if str(ws.network.informants[ik].get("order", "")) != ShadowNetwork.ORDER_WATCH:
					ws.enqueue_command(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": int(ik), "order": ShadowNetwork.ORDER_WATCH})
					cmp -= 12.0
					break
	if ws.habitat.civil_unrest >= 50.0 and cmp >= 8.0 and not ws.vault.relics.is_empty():
		ws.enqueue_command(WorldState.CMD_RELIC_ACTION, {"relic_id": int(ws.vault.relics[0]["id"]), "action": "barter"})
		cmp -= 8.0
	if ws.habitat.civil_unrest >= 50.0 and cmp >= 10.0 and ws.vault.get_active_dossier_count() >= 3:
		var did_barter := int(ws.vault.dossiers[0].get("id", 0))
		ws.enqueue_command(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": did_barter, "action": "barter"})
		cmp -= 10.0

	# 2. Maintain Shadow & Succession readiness + incidents, coalitions, cold cases, probes, topside
	if groom and ws.network.it_shadow.is_empty() and cmp >= 20.0:
		var cand := _pick_young_shadow_candidate(ws, (step_idx / 2) % 14)
		ws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": cand})
		cmp -= 20.0
	elif groom and not ws.network.it_shadow.is_empty():
		if not bool(ws.network.it_shadow.get("vault_access", false)) and cmp >= 16.0:
			ws.enqueue_command(WorldState.CMD_GRANT_VAULT_ACCESS, {})
			cmp -= 16.0
		if str(ws.network.it_shadow.get("task", ShadowNetwork.TASK_IDLE)) != ShadowNetwork.TASK_FIELD and cmp >= 12.0:
			ws.enqueue_command(WorldState.CMD_SET_SHADOW_TASK, {"task": ShadowNetwork.TASK_FIELD})
			cmp -= 12.0
	if not ws.network.it_shadow.is_empty() and (float(ws.network.it_shadow.get("trust", 80.0)) < 52.0 or float(ws.network.it_shadow.get("betrayal_risk", 0.0)) >= 25.0) and cmp >= 12.0:
		ws.enqueue_command(WorldState.CMD_MANAGE_SHADOW_LOYALTY, {"action": DynastyPolitics.SHAD_REASSURE})
		cmp -= 12.0

	if str(ws.it_ops.active_incident.get("state", "")) == ITOperations.STATE_ACTIVE and cmp >= 12.0:
		var choice := ITOperations.CHOICE_ALTER if (ws.habitat.it_suspicion < 16.0 and (step_idx / 2) % 12 == 0) else ITOperations.CHOICE_HONEST
		ws.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": choice})
		cmp -= 12.0
	var calm_or_rich := (ws.vault.riot_rooms.is_empty() and ws.network.agitators.is_empty()) or cmp >= 36.0
	if not ws.dynasty.active_coalition.is_empty() and cmp >= 16.0 and calm_or_rich and ws.habitat.rations_pct >= 12.0:
		ws.enqueue_command(WorldState.CMD_RESOLVE_COALITION, {"action": DynastyPolitics.COAL_BROKER})
		cmp -= 16.0
	if not ws.dynasty.active_cold_case.is_empty():
		var cc_act := DynastyPolitics.CASE_DISOWN if (ws.habitat.it_suspicion >= 45.0 or ws.habitat.civil_unrest < 45.0) else DynastyPolitics.CASE_OWN
		ws.enqueue_command(WorldState.CMD_RESOLVE_COLD_CASE, {"action": cc_act})
	if not ws.counter_esp.active_probe.is_empty():
		var pr_act := CounterEspionage.ACTION_DEFLECT if (ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_WIRETAP) and cmp >= 14.0) else (CounterEspionage.ACTION_SCRUB if cmp >= 16.0 else CounterEspionage.ACTION_ADMIT)
		ws.enqueue_command(WorldState.CMD_COUNTER_AUDIT_PROBE, {"action": pr_act})
		if pr_act == CounterEspionage.ACTION_DEFLECT:
			cmp -= 14.0
		elif pr_act == CounterEspionage.ACTION_SCRUB:
			cmp -= 16.0
	if not ws.vault.active_topside_dilemma.is_empty() and cmp >= 14.0 and calm_or_rich:
		ws.enqueue_command(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "filter"})
		cmp -= 14.0

	# 3. Optional background chores gated to preserve crisis Compute reserve (at most 1 per tick)
	if ws.vault.riot_rooms.is_empty() and ws.network.agitators.is_empty() and cmp >= 42.0:
		var did_opt := false
		for ik in inf_keys:
			if bool(ws.network.informants[ik].get("owed_favor", false)) and ws.habitat.rations_pct >= 12.0:
				ws.enqueue_command(WorldState.CMD_FULFILL_INFORMANT_FAVOR, {"dweller_id": int(ik)})
				did_opt = true
				break
		if not did_opt and not inf_keys.is_empty():
			for ik in inf_keys:
				if not bool(ws.network.informants[ik].get("mole_checked", false)):
					ws.enqueue_command(WorldState.CMD_AUDIT_INFORMANT, {"dweller_id": int(ik)})
					did_opt = true
					break
			if not did_opt and (ws.habitat.it_suspicion >= 28.0 and (step_idx / 2) % 6 == 0):
				var rot_ik := int(inf_keys[(step_idx / 2) % inf_keys.size()])
				ws.enqueue_command(WorldState.CMD_AUDIT_INFORMANT, {"dweller_id": rot_ik})
				did_opt = true
		if not did_opt and ws.network.informants.size() < 2 and cmp >= 56.0 and ws.habitat.it_suspicion < 65.0:
			var icand := _pick_non_role_dweller(ws, 20 + (step_idx % 24))
			ws.enqueue_command(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": icand})
			did_opt = true
		if not did_opt and not ws.vault.relics.is_empty() and ws.habitat.civil_unrest < 50.0:
			ws.enqueue_command(WorldState.CMD_RELIC_ACTION, {"relic_id": int(ws.vault.relics[0]["id"]), "action": "suppress"})
			did_opt = true
		if not did_opt and ws.vault.get_active_dossier_count() >= 3 and ws.habitat.civil_unrest < 50.0 and (ws.vault.get_active_dossier_count() >= 5 or ws.habitat.it_suspicion >= 45.0):
			var did := int(ws.vault.dossiers[0].get("id", 0))
			ws.enqueue_command(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": did, "action": "bury"})

	if ws.habitat.porter_fatigue_pct >= 72.0 and ws.habitat.porter_bias != HabitatSim.BIAS_REST:
		ws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_REST})
		return
	if ws.habitat.porter_bias == HabitatSim.BIAS_REST and ws.habitat.porter_fatigue_pct > 28.0:
		return
	var max_wear := 0.0
	for mk in ws.habitat.machines.keys():
		max_wear = maxf(max_wear, float(ws.habitat.machines[mk].get("wear", 0.0)))
	if max_wear >= 44.0 and ws.habitat.porter_bias != HabitatSim.BIAS_A and ws.habitat.it_compute >= 14.0:
		ws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_A})
	elif ws.habitat.rations_pct < 70.0 and max_wear < 44.0 and ws.habitat.porter_bias != HabitatSim.BIAS_B and ws.habitat.it_compute >= 24.0:
		ws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_B})
	elif ws.habitat.porter_bias != HabitatSim.BIAS_BALANCED and max_wear < 28.0 and ws.habitat.rations_pct >= 78.0:
		ws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_BALANCED})
	var gen_wear := float(ws.habitat.machines.get("l09_main_generator_cavern", {}).get("wear", 0.0))
	if gen_wear >= 46.0 and ws.habitat.maintenance_bias != HabitatSim.BIAS_A and ws.habitat.it_compute >= 28.0:
		ws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "maintenance", "mode": HabitatSim.BIAS_A})
	elif gen_wear < 28.0 and ws.habitat.maintenance_bias != HabitatSim.BIAS_BALANCED:
		ws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "maintenance", "mode": HabitatSim.BIAS_BALANCED})


func _has_nan(ws: WorldState) -> bool:
	var h := ws.habitat
	var d := ws.dwellers
	return is_nan(h.power_output_mw) or is_nan(h.water_air_pct) or is_nan(h.rations_pct) \
		or is_nan(h.civil_unrest) or is_nan(h.it_suspicion) or is_nan(h.it_compute) \
		or is_nan(d.avg_health) or is_nan(d.avg_morale) or is_nan(d.avg_grievance) or is_nan(d.avg_trust_in_it)


func _pick_young_shadow_candidate(ws: WorldState, skip: int) -> int:
	var cands := ws.dwellers.find_shadow_candidates("balanced", 6)
	if not cands.is_empty():
		var best_id := int(cands[0]["id"])
		var best_age := int(cands[0]["age"])
		for c in cands:
			var ca := int(c["age"])
			if ca < best_age:
				best_age = ca
				best_id = int(c["id"])
		return best_id
	return _pick_non_role_dweller(ws, skip)


func _pick_non_role_dweller(ws: WorldState, skip: int) -> int:
	var seen := 0
	for i in range(ws.dwellers.count):
		if ws.dwellers.role_flags[i] != DwellerStore.ROLE_NONE:
			continue
		if seen == skip:
			return i
		seen += 1
	return 10 + skip


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())
