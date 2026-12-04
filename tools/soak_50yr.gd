extends SceneTree
## Sprint 9 + V3-8 Standalone 50-Year (600 Watch Cycle) Multi-Role Automated Soak Runner.
## Covers BOTH:
##   1. 10-seed Legacy IT 50-Year Generational Soak (--mode legacy)
##   2. 10-seed Multi-Role Systemic 50-Year Soak across Chief Engineer, Head of IT,
##      Quartermaster & Zero-Player Autonomous Observer (--mode systemic)
## Usage:
##   godot --headless -s tools/soak_50yr.gd
##   godot --headless -s tools/soak_50yr.gd -- --mode systemic --cycles 600 --report builds/soak_v3_8_report.txt

const SC_SILO09 := "res://data/scenarios/silo_09_campaign.json"
const SC_COLD := "res://data/scenarios/cold_reserve_09.json"
const SC_HYDRO := "res://data/scenarios/hydro_thermal_07.json"

var _report_lines: Array[String] = []


func _init() -> void:
	call_deferred("_run_soak")


func _log(msg: String) -> void:
	print(msg)
	_report_lines.append(msg)


func _run_soak() -> void:
	var mode := "all"
	var target_cycles := 600
	var report_path := ""
	var args := OS.get_cmdline_user_args()
	var ai := 0
	while ai < args.size():
		var a := str(args[ai])
		if a == "--mode" and ai + 1 < args.size():
			mode = str(args[ai + 1]).to_lower()
			ai += 2
			continue
		if a == "--cycles" and ai + 1 < args.size():
			target_cycles = maxi(10, int(str(args[ai + 1])))
			ai += 2
			continue
		if a == "--report" and ai + 1 < args.size():
			report_path = str(args[ai + 1])
			ai += 2
			continue
		ai += 1

	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")
	var chains_cfg := _load_json("res://data/event_chains.json")
	var camp_cfg := _load_json("res://data/campaign_config.json")
	var inc_cfg := _load_json("res://data/it_incidents.json")

	_log("============================================================")
	_log("SILO v2 V3-8 :: 50-Year (%d Watch Cycle) Multi-Role Soak" % target_cycles)
	_log("Mode: %s" % mode.to_upper())
	_log("============================================================")

	var total_passed := 0
	var total_seeds := 0
	var t_all := Time.get_ticks_msec()

	if mode in ["all", "legacy"]:
		var leg_res := _run_legacy_matrix(target_cycles, sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, inc_cfg)
		total_passed += int(leg_res["passed"])
		total_seeds += int(leg_res["total"])

	if mode in ["all", "systemic"]:
		var sys_res := _run_systemic_matrix(target_cycles, sim_cfg, bal_cfg)
		total_passed += int(sys_res["passed"])
		total_seeds += int(sys_res["total"])

	var total_s := float(Time.get_ticks_msec() - t_all) / 1000.0
	_log("------------------------------------------------------------")
	_log("SOAK_50YR_SUMMARY: %d/%d seeds PASSED in %.1fs (mode=%s, cycles=%d)" % [total_passed, total_seeds, total_s, mode, target_cycles])

	if not report_path.is_empty():
		var abs_p := report_path if report_path.begins_with("/") else ProjectSettings.globalize_path("res://" + report_path)
		DirAccess.make_dir_recursive_absolute(abs_p.get_base_dir())
		var f := FileAccess.open(abs_p, FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(_report_lines) + "\n")
			f.close()
			print("REPORT_WRITTEN: %s" % abs_p)

	quit(0 if total_passed == total_seeds else 1)


func _run_legacy_matrix(
	target_cycles: int,
	sim_cfg: Dictionary,
	layout_cfg: Dictionary,
	bal_cfg: Dictionary,
	dept_cfg: Dictionary,
	chains_cfg: Dictionary,
	camp_cfg: Dictionary,
	inc_cfg: Dictionary
) -> Dictionary:
	_log("\n--- LEGACY IT 10-SEED %d-CYCLE GENERATIONAL SOAK ---" % target_cycles)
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
	var passed := 0
	var max_steps := int(ceil(float(target_cycles) * 19.0)) + 200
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

		while ws.clock.total_cycles < target_cycles and ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and step_idx < max_steps:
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
		var min_gen := 2 if target_cycles >= 300 else 1
		var seed_ok := (ws.clock.total_cycles >= target_cycles and ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and not nan_seen and bounds_ok and gen >= min_gen)
		if seed_ok:
			passed += 1
		var status := "PASS" if seed_ok else "FAIL"
		_log("[%s] LEGACY seed=%d pop=%d diff=%s groom=%s | cyc=%d gen=%d unrest=%.1f%% susp=%.1f%% outcome=%s | caps=%d/%d/%d/%d/%d/%d | %.1fs" % [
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
	return {"passed": passed, "total": matrix.size()}


func _run_systemic_matrix(
	target_cycles: int,
	sim_cfg: Dictionary,
	bal_cfg: Dictionary
) -> Dictionary:
	_log("\n--- MULTI-ROLE SYSTEMIC 10-SEED %d-CYCLE SOAK (ENG / IT / QM / OBSERVER) ---" % target_cycles)
	var matrix: Array[Dictionary] = [
		{"seed": 8001, "role": KnowledgeStore.ROLE_ENG,      "sc": SC_SILO09, "tag": "SILO-09-31R"},
		{"seed": 8002, "role": KnowledgeStore.ROLE_ENG,      "sc": SC_COLD,   "tag": "COLD-RES-12R"},
		{"seed": 8003, "role": KnowledgeStore.ROLE_ENG,      "sc": SC_HYDRO,  "tag": "HYDRO-TH-10R"},
		{"seed": 8004, "role": KnowledgeStore.ROLE_IT,       "sc": SC_SILO09, "tag": "SILO-09-31R"},
		{"seed": 8005, "role": KnowledgeStore.ROLE_IT,       "sc": SC_COLD,   "tag": "COLD-RES-12R"},
		{"seed": 8006, "role": KnowledgeStore.ROLE_IT,       "sc": SC_HYDRO,  "tag": "HYDRO-TH-10R"},
		{"seed": 8007, "role": KnowledgeStore.ROLE_QM,       "sc": SC_HYDRO,  "tag": "HYDRO-TH-10R"},
		{"seed": 8008, "role": KnowledgeStore.ROLE_QM,       "sc": SC_SILO09, "tag": "SILO-09-31R"},
		{"seed": 8009, "role": KnowledgeStore.ROLE_OBSERVER, "sc": SC_SILO09, "tag": "SILO-09-31R"},
		{"seed": 8010, "role": KnowledgeStore.ROLE_OBSERVER, "sc": SC_HYDRO,  "tag": "HYDRO-TH-10R"},
	]
	var passed := 0
	var step_dt := 2.0
	var max_steps := int(ceil(float(target_cycles) * (96.0 / step_dt))) + 800
	for entry in matrix:
		var seed_val := int(entry["seed"])
		var role_id := str(entry["role"])
		var sc_path := str(entry["sc"])
		var tag := str(entry["tag"])

		var ws := WorldState.new(seed_val)
		var lres := ws.load_scenario(sc_path, role_id, seed_val, sim_cfg, bal_cfg)
		if not bool(lres.get("ok", false)):
			_log("[FAIL] SYSTEMIC seed=%d role=%s (%s) :: load_scenario failed: %s" % [seed_val, role_id, tag, str(lres.get("error", ""))])
			ws.dispose()
			continue
		ws.sys_campaign.enable_endless_soak()
		ws.auto_pause.enabled = false

		# Enable Chief Engineer opt-in Standing Policies for multi-decade Engineering caretaker soak
		if role_id == KnowledgeStore.ROLE_ENG:
			ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_HAUL, "enabled": true})
			ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_REPAIR, "enabled": true})
			ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_RESET, "enabled": true})
		elif role_id == KnowledgeStore.ROLE_QM:
			ws.enqueue_command(WorldState.CMD_QM_SET_PRIORITY_LANE, {"lane_id": QuartermasterState.LANE_PARTS_EXPRESS})

		var step_idx := 0
		var nan_seen := false
		var bounds_ok := true
		var conserved_ok := true
		var fluid_pwr_ok := true
		var t_seed := Time.get_ticks_msec()

		while ws.clock.total_cycles < target_cycles and ws.sys_campaign.outcome == SystemicCampaign.OUTCOME_ACTIVE and step_idx < max_steps:
			if step_idx % 4 == 0:
				_drive_systemic_role(ws, role_id, step_idx)
			ws.step(step_dt)
			ws.clock.set_paused(false)
			step_idx += 1

			if _has_systemic_nan(ws):
				nan_seen = true
				break
			if ws.power_net.total_allocated_mw > ws.power_net.total_supply_mw + 0.01:
				fluid_pwr_ok = false
				break
			if ws.fluid_net.has_water_network and ws.fluid_net.total_allocated_lpm > ws.fluid_net.total_supply_lpm + 0.01:
				fluid_pwr_ok = false
				break
			if step_idx % 20 == 0:
				if not bool(ws.logistics.verify_conservation(ws.dwellers)["ok"]):
					conserved_ok = false
					break
				if ws.causal_log.events.size() > CausalEventLog.MAX_EVENTS \
				or ws.knowledge.signed_reports.size() > KnowledgeStore.MAX_SIGNED_REPORTS \
				or ws.logistics.jobs.size() > LogisticsSim.MAX_JOB_HISTORY + 16 \
				or ws.quartermaster.craft_queue.size() > QuartermasterState.MAX_CRAFT_QUEUE \
				or ws.dept_ai._acted_report_ids.size() > DeptAIController.MAX_AI_MEMORY:
					bounds_ok = false
					break

		if not bool(ws.logistics.verify_conservation(ws.dwellers)["ok"]):
			conserved_ok = false
		var elapsed_s := float(Time.get_ticks_msec() - t_seed) / 1000.0
		var seed_ok := (
			ws.clock.total_cycles >= target_cycles
			and ws.sys_campaign.outcome == SystemicCampaign.OUTCOME_ACTIVE
			and not nan_seen
			and bounds_ok
			and conserved_ok
			and fluid_pwr_ok
			and ws.atmosphere.avg_air_quality_pct >= 50.0
		)
		if seed_ok:
			passed += 1
		var status := "PASS" if seed_ok else "FAIL"
		_log("[%s] SYSTEMIC seed=%d role=%-13s bp=%-12s | cyc=%d air=%.1f%% h2o=%.0f%% peakT=%.1fC | hauls=%d rep=%d craft=%d | caps=%d/%d/%d/%d | cons=%s | %.1fs" % [
			status, seed_val, role_id, tag,
			ws.clock.total_cycles,
			ws.atmosphere.avg_air_quality_pct,
			ws.fluid_net.avg_water_pressure_pct,
			ws.atmosphere.max_temp_c,
			ws.logistics.completed_hauls,
			ws.logistics.completed_repairs,
			ws.quartermaster.completed_crafts,
			ws.causal_log.events.size(),
			ws.knowledge.signed_reports.size(),
			ws.logistics.jobs.size(),
			ws.dept_ai._acted_report_ids.size(),
			"OK" if conserved_ok else "FAIL",
			elapsed_s,
		])
		ws.dispose()
	return {"passed": passed, "total": matrix.size()}


func _drive_systemic_role(ws: WorldState, role_id: String, step_idx: int) -> void:
	if role_id == KnowledgeStore.ROLE_OBSERVER:
		return # Zero player input! 100% autonomous AI cooperation!

	if role_id == KnowledgeStore.ROLE_IT:
		var off_relays := ws.data_net.get_offline_relays(ws.equipment)
		if not off_relays.is_empty() and ws.habitat.it_compute >= SystemicOps.RELAY_REPAIR_COMPUTE_COST:
			ws.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": off_relays[0]})
			return
		if ws.habitat.it_compute >= SystemicOps.RELAY_REPAIR_COMPUTE_COST:
			for iid in ws.equipment.order:
				var inst_it: Dictionary = ws.equipment.instances[iid]
				if str(inst_it.get("data_role", "none")) in ["root", "bus", "leaf"] and float(inst_it.get("powered_ratio", 0.0)) >= 0.45 and ws.equipment.get_worst_component_health(iid) < 48.0:
					ws.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": iid})
					return
		var primary_eq := ws.get_primary_fault_target()
		if not primary_eq.is_empty() and not ws.knowledge.has_filed_report_for(primary_eq):
			var view := ws.get_role_view(KnowledgeStore.ROLE_IT, primary_eq)
			if str(view.get("signal_status", "")) in [KnowledgeStore.SIG_LIVE, KnowledgeStore.SIG_INFORMANT]:
				ws.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {
					"eq_id": primary_eq,
					"choice": KnowledgeStore.CHOICE_VERIFIED,
				})
		return

	if role_id == KnowledgeStore.ROLE_QM:
		# Craft depleted parts from Reclaimed Scrap on powered lathe & periodically dispatch Ration Relief
		if ws.quartermaster.craft_queue.is_empty() and ws.logistics.get_silo_available("scrap_stock") >= 1:
			for part_id in ["part_seal", "part_relay"]:
				if ws.logistics.get_silo_stored(part_id) < int(ws.quartermaster.reserve_quotas.get(part_id, 2)):
					ws.enqueue_command(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": part_id})
					return
		if (step_idx % 80 == 0) and ws.logistics.get_silo_available("crate_rations") >= 2:
			ws.enqueue_command(WorldState.CMD_QM_DISPATCH_RATIONS, {"item_id": "crate_rations"})
		return

	# ROLE_ENG caretaker relies primarily on Standing Policies; also re-opens shut valves when leak-free
	if role_id == KnowledgeStore.ROLE_ENG and ws.fluid_net.has_water_network and ws.fluid_net.active_leak_count == 0:
		for iid in ws.equipment.order:
			var inst: Dictionary = ws.equipment.instances[iid]
			if str(inst.get("water_role", "none")) == "valve" and not bool(inst.get("valve_open", true)):
				ws.enqueue_command(WorldState.CMD_TOGGLE_FLUID_VALVE, {"eq_id": iid})
				return


func _has_systemic_nan(ws: WorldState) -> bool:
	if _has_nan(ws):
		return true
	return is_nan(ws.atmosphere.avg_air_quality_pct) or is_nan(ws.atmosphere.avg_temp_c) \
		or is_nan(ws.atmosphere.max_temp_c) or is_nan(ws.atmosphere.avg_o2_pct) or is_nan(ws.atmosphere.max_co2_ppm) \
		or is_nan(ws.fluid_net.avg_water_pressure_pct) or is_nan(ws.fluid_net.avg_water_purity_pct) \
		or is_nan(ws.power_net.total_supply_mw) or is_nan(ws.power_net.total_demand_mw) \
		or is_nan(ws.eng_standing) or is_nan(ws.quartermaster.qm_standing)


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
