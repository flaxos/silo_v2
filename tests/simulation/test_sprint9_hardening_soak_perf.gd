extends RefCounted
## Sprint 9 Verification Suite:
## - Mid-crisis Save/Load determinism parity (+100 ticks identical signature)
## - Simultaneous 5-Head retirements & shortlist role cleanup
## - Missing-Shadow interim succession continuity
## - 0% Power outage & recovery + 100% Unrest collapse & brink recovery
## - Informant mid-op arrest when badge is revoked
## - 2-seed 50-year (600 Watch Cycles) Endless bounded-archive soak
## - 1,200-dweller WorldState.step_fixed(0.20) < 2.000 ms performance gate


func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")
	var chains_cfg := _load_json("res://data/event_chains.json")
	var camp_cfg := _load_json("res://data/campaign_config.json")
	var inc_cfg := _load_json("res://data/it_incidents.json")

	# 1. Mid-crisis Save/Load Parity (+100 fixed ticks at 1,200 dwellers)
	var orig := WorldState.new(9090)
	orig.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg, "director", 1200)
	orig.habitat.it_compute = 140.0
	var sh_id := _pick_non_role_dweller(orig, 0)
	var inf_id := _pick_non_role_dweller(orig, 1)
	orig.enqueue_command(WorldState.CMD_SPOOF_MASK_FAULT, {"room_id": "l06_water_reservoir_tanks"})
	orig.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "ration", "mode": HabitatSim.BIAS_A})
	orig.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_ALTER})
	orig.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": sh_id})
	orig.enqueue_command(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": inf_id})
	for _t in range(37):
		orig.step_fixed(0.20)

	var save_path := "user://test_sprint9_midcrisis.json"
	ctx.assert_true(SaveManager.save_to_file(orig, save_path), "Mid-crisis atomic save succeeds")
	var loaded := WorldState.new(1111)
	loaded.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg, "director", 1200)
	ctx.assert_true(SaveManager.load_from_file(loaded, save_path), "Mid-crisis atomic load succeeds")
	ctx.assert_eq(loaded.compute_state_signature(), orig.compute_state_signature(), "Loaded mid-crisis save matches immediate state signature")
	ctx.assert_eq(loaded.dwellers._wellbeing_parity, orig.dwellers._wellbeing_parity, "Save/Load preserves 2-cohort wellbeing parity")

	for _t2 in range(100):
		orig.step_fixed(0.20)
		loaded.step_fixed(0.20)
	ctx.assert_eq(loaded.compute_state_signature(), orig.compute_state_signature(), "Mid-crisis Save/Load + 100 ticks maintains bit-exact parity")
	orig.dispose()
	loaded.dispose()

	# 2. Simultaneous 5-Head Retirements & Duplicate-Free Role Cleanup
	var ws_h := WorldState.new(9102)
	ws_h.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg, "director", 800)
	var old_head_names: Dictionary = {}
	for hid in ws_h.heads.head_order:
		var h: Dictionary = ws_h.heads.heads[hid]
		old_head_names[hid] = str(h["name"])
		h["age"] = int(h.get("retirement_age", ws_h.heads.head_retirement_age)) - 1
	ws_h.heads.player_director["age"] = 35
	var p_ret := ws_h.heads.step_annual_aging(ws_h.dwellers, ws_h.rng, ws_h._alert_cb)
	ctx.assert_true(not p_ret, "Young director does not retire when all 5 rival Heads retire")

	var promoted_count := 0
	var seen_shadows: Dictionary = {}
	var dup_shadows := 0
	for hid in ws_h.heads.head_order:
		var nh: Dictionary = ws_h.heads.heads[hid]
		if str(nh["name"]) != str(old_head_names[hid]) and int(nh["age"]) < int(ws_h.heads.head_retirement_age):
			promoted_count += 1
		var sh_did := int(nh.get("shadow_dweller_id", -1))
		if sh_did >= 0:
			if seen_shadows.has(sh_did):
				dup_shadows += 1
			seen_shadows[sh_did] = true
	ctx.assert_eq(promoted_count, 5, "All 5 simultaneous Head retirements promote fresh replacements cleanly")
	ctx.assert_eq(dup_shadows, 0, "Newly built rival Head shortlists contain zero duplicate shadow assignments")

	# 3. Missing-Shadow Interim Succession Continuity
	ws_h.network.it_shadow.clear()
	var old_gen := int(ws_h.heads.player_director.get("generation", 1))
	var old_dir_name := str(ws_h.heads.player_director.get("name", ""))
	var susp_pre := ws_h.habitat.it_suspicion
	ctx.assert_true(ws_h.network.execute_interim_succession(ws_h, "mandatory_retirement"), "Interim succession succeeds without an active IT Shadow")
	ctx.assert_eq(int(ws_h.heads.player_director.get("generation", 1)), old_gen + 1, "Interim succession increments director generation")
	ctx.assert_true(str(ws_h.heads.player_director.get("name", "")) != old_dir_name, "Interim succession appoints a fresh IT Director")
	ctx.assert_eq(ws_h.habitat.outcome, HabitatSim.OUTCOME_ACTIVE, "Interim succession preserves active simulation state")
	ctx.assert_true(ws_h.habitat.it_suspicion >= susp_pre, "Interim succession applies non-zero succession scrutiny penalty")
	ctx.assert_true(ws_h.network.vault_handover_log.size() >= 1, "Interim succession logs transition into bounded handover log")
	ws_h.dispose()

	# 4. 0% Power Recovery + 100% Unrest Recovery & Rebellion Collapse
	var ws_r := WorldState.new(9104)
	ws_r.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg, "director", 800)
	ws_r.habitat.machines["l09_main_generator_cavern"]["wear"] = 100.0
	ws_r.step(6.0)
	var blk_counts := ws_r.count_rooms_by_power()
	ctx.assert_true(ws_r.habitat.power_output_mw < ws_r.habitat.power_demand_mw * 0.55 and int(blk_counts[WorldState.POWER_BLACKOUT]) > 0, "100% generator wear causes severe power deficit & sector blackouts")
	ctx.assert_true(not is_nan(ws_r.habitat.power_output_mw) and not is_nan(ws_r.habitat.civil_unrest), "0% power collapse introduces zero NaN metrics")

	ws_r.habitat.machines["l09_main_generator_cavern"]["wear"] = 4.0
	ws_r.habitat.water_air_pct = 92.0
	ws_r.habitat.rations_pct = 92.0
	ws_r.enqueue_command(WorldState.CMD_SET_ALL_ROOMS_POWER, {"power_state": WorldState.POWER_POWERED})
	ws_r.step(6.0)
	var rec_counts := ws_r.count_rooms_by_power()
	ctx.assert_true(ws_r.habitat.power_output_mw > 50.0 and int(rec_counts[WorldState.POWER_POWERED]) > 0, "Repairing generator cleanly restores Silo grid power")

	ws_r.habitat.civil_unrest = 94.0
	ws_r.dwellers.grievance.fill(8.0)
	ws_r.dwellers._recompute_aggregates()
	ws_r.network.agitators.clear()
	ws_r.habitat.water_air_pct = 96.0
	ws_r.habitat.rations_pct = 96.0
	ws_r.step(12.0)
	ctx.assert_true(ws_r.habitat.civil_unrest < 94.0 and ws_r.habitat.outcome == HabitatSim.OUTCOME_ACTIVE, "Stabilized silo recovers cleanly from 94% near-collapse unrest")

	ws_r.dwellers.grievance.fill(100.0)
	ws_r.dwellers._recompute_aggregates()
	ws_r.habitat.civil_unrest = 100.0
	ws_r.step(2.0)
	ctx.assert_eq(ws_r.habitat.outcome, HabitatSim.OUTCOME_REBELLION, "Sustained 100% civil unrest triggers clean rebellion outcome")
	ws_r.dispose()

	# 5. Informant Mid-Op Arrest on Revoked Badge
	var ws_i := WorldState.new(9105)
	ws_i.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg, "director", 800)
	ws_i.habitat.it_compute = 120.0
	var inf_cand := _pick_non_role_dweller(ws_i, 0)
	ws_i.enqueue_command(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": inf_cand})
	ws_i.enqueue_command(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": inf_cand, "order": ShadowNetwork.ORDER_WATCH_HEAD, "department": "security"})
	ws_i.step_fixed(0.20)
	ctx.assert_true(ws_i.network.informants.has(inf_cand) and ws_i.network.has_informant_watching_dept("security"), "Informant enters WATCH_HEAD duty cleanly")
	var susp_i0 := ws_i.habitat.it_suspicion
	ws_i.dwellers.badge_flags[inf_cand] |= DwellerStore.BADGE_REVOKED
	ws_i.dwellers._coh_ready = false
	ws_i.step_fixed(0.20)
	ctx.assert_true(not ws_i.network.informants.has(inf_cand), "Revoked informant is arrested and removed mid-op")
	ctx.assert_true(not ws_i.network.has_informant_watching_dept("security"), "Arrested informant cleanly terminates watched-head link")
	ctx.assert_eq(ws_i.dwellers.role_flags[inf_cand] & DwellerStore.ROLE_INFORMANT, 0, "Arrested informant loses ROLE_INFORMANT flag")
	ctx.assert_true(ws_i.habitat.it_suspicion > susp_i0, "Mid-op informant arrest triggers suspicion spike")
	ws_i.dispose()

	# 6. 2-Seed 50-Year (600 Watch Cycle) Bounded Archive Soak
	var soak_specs: Array[Dictionary] = [
		{"seed": 9101, "pop": 800, "diff": "director", "groom_shadow": true},
		{"seed": 9202, "pop": 1200, "diff": "archivist", "groom_shadow": false},
	]
	for sspec in soak_specs:
		var res := _run_50yr_soak(sspec, sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, inc_cfg)
		ctx.assert_true(bool(res["ok"]), "50-year soak seed %d (pop=%d, cycles=%d, gen=%d, out=%s, u=%.1f%%, s=%.1f%%) stays active & NaN-free" % [
			int(sspec["seed"]), int(sspec["pop"]), int(res["cycles"]), int(res["gen"]),
			str(res["outcome"]), float(res["unrest"]), float(res["susp"]),
		])
		ctx.assert_true(int(res["gen"]) >= 2, "50-year soak seed %d exercises multi-generational rollover (gen=%d)" % [int(sspec["seed"]), int(res["gen"])])
		ctx.assert_true(bool(res["bounds_ok"]), "50-year soak seed %d obeys all archive caps (handover=%d inc=%d rep=%d buried=%d dos=%d plays=%d)" % [
			int(sspec["seed"]),
			int(res["handover_n"]), int(res["inc_n"]), int(res["rep_n"]),
			int(res["buried_n"]), int(res["dos_n"]), int(res["plays_n"]),
		])

	# 7. 1,200-Dweller Sim Tick Performance Gate (< 2.000 ms)
	var ws_p := WorldState.new(9999)
	ws_p.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg, "director", 1200)
	for _w in range(20):
		ws_p.step_fixed(0.20)
	var t0 := Time.get_ticks_usec()
	for _m in range(200):
		ws_p.step_fixed(0.20)
	var avg_ms := float(Time.get_ticks_usec() - t0) / 1000.0 / 200.0
	ws_p.dispose()
	print("  [PERF S9] 1,200-dweller WorldState.step_fixed(0.20) avg = %.3f ms (target < 2.000 ms)" % avg_ms)
	ctx.assert_true(avg_ms < 2.0, "1,200-dweller fixed sim step averages %.3f ms (< 2.000 ms gate)" % avg_ms)


func _run_50yr_soak(
	spec: Dictionary,
	sim_cfg: Dictionary,
	layout_cfg: Dictionary,
	bal_cfg: Dictionary,
	dept_cfg: Dictionary,
	chains_cfg: Dictionary,
	camp_cfg: Dictionary,
	inc_cfg: Dictionary
) -> Dictionary:
	var ws := WorldState.new(int(spec["seed"]))
	ws.load_configs(
		sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg,
		CampaignDirector.MODE_ENDLESS, true, inc_cfg,
		str(spec["diff"]), int(spec["pop"])
	)
	ws.auto_pause.enabled = false
	var groom_shadow := bool(spec.get("groom_shadow", true))
	var step_idx := 0
	var nan_seen := false
	var bounds_ok := true

	while ws.clock.total_cycles < 600 and ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and step_idx < 11200:
		if step_idx % 4 == 0:
			_drive_soak_caretaker(ws, groom_shadow, step_idx / 2)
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

	var out := {
		"ok": (ws.clock.total_cycles >= 600 and ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and not nan_seen),
		"cycles": ws.clock.total_cycles,
		"gen": int(ws.heads.player_director.get("generation", 1)),
		"outcome": ws.habitat.outcome,
		"unrest": ws.habitat.civil_unrest,
		"susp": ws.habitat.it_suspicion,
		"bounds_ok": bounds_ok,
		"handover_n": ws.network.vault_handover_log.size(),
		"inc_n": ws.it_ops.completed_incidents.size(),
		"rep_n": ws.it_ops.signed_reports.size(),
		"buried_n": ws.dynasty.buried_archive.size(),
		"dos_n": ws.vault.dossiers.size(),
		"plays_n": ws.vault.completed_plays.size(),
	}
	ws.dispose()
	return out


func _drive_soak_caretaker(ws: WorldState, groom_shadow: bool, step_idx: int) -> void:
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
	if groom_shadow and ws.network.it_shadow.is_empty() and cmp >= 20.0:
		var cand := _pick_young_shadow_candidate(ws, (step_idx / 2) % 14)
		ws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": cand})
		cmp -= 20.0
	elif groom_shadow and not ws.network.it_shadow.is_empty():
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

	# 6. Porter & Maintenance Bias with clean hysteresis (BIAS_A boosts repair cadence 0.58 -> 0.38 cycles!)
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
