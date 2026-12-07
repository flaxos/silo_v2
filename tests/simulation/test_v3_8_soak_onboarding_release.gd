extends RefCounted
## V3-8 (Phase P6B) Verification Suite:
## - Cutaway-First Contextual OnboardingHints (role-grounded triggers, plain-English copy, skip/reset, prefs persistence)
## - Multi-Role Systemic Longevity & Bounded Archives (Engineer, IT, Quartermaster, Observer across 40 cycles;
##   zero NaNs, 100% item conservation, scarcity-first Foundry manufacturing, RoomAtmosphereSim sub-stepping)
## - Multi-Platform Release Readiness (export_presets.cfg Android/Linux/Windows + all 4 shipped blueprints!)

const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"
const SC_SILO09 := "res://data/scenarios/silo_09_campaign.json"
const SC_COLD := "res://data/scenarios/cold_reserve_09.json"
const SC_HYDRO := "res://data/scenarios/hydro_thermal_07.json"
const EXPORT_PRESETS_PATH := "res://export_presets.cfg"
const PROJECT_GODOT_PATH := "res://project.godot"


func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var catalog := EquipmentCatalog.load_from_file()

	# 1. OnboardingHints Plain-English Zero-Raw-ID Catalog Audit
	var all_hints := OnboardingHints.get_all_hints()
	ctx.assert_true(all_hints.size() >= 12, "OnboardingHints registers >=12 role-grounded contextual hints (%d)" % all_hints.size())
	var raw_id_found := false
	for h in all_hints:
		var blob := "%s %s %s" % [str(h.get("tag", "")), str(h.get("title", "")), str(h.get("body", ""))]
		for bad_tok in ["eq_", "ht_", "cr_", "l06_", "l09_", "r_", "CMD_", "ROLE_"]:
			if blob.find(bad_tok) != -1:
				raw_id_found = true
	ctx.assert_true(not raw_id_found, "All contextual onboarding hints use plain everyday English with zero raw internal IDs")

	# 2. OnboardingHints Live World-State Triggers, Dismiss, Skip-All & Persistence
	var hints := OnboardingHints.new()
	var ws_eng := WorldState.new(7070)
	ws_eng.load_scenario(SC_HYDRO, KnowledgeStore.ROLE_ENG, 7070, sim_cfg, bal_cfg)
	# Water leak + faulted pump active right at start -> eng_water_valve should surface first!
	var h1 := hints.evaluate_live(ws_eng)
	ctx.assert_eq(str(h1.get("id", "")), "eng_water_valve", "Chief Engineer with active water leak receives Water Pressure Leak hint first")
	hints.dismiss("eng_water_valve")
	var h2 := hints.evaluate_live(ws_eng)
	ctx.assert_eq(str(h2.get("id", "")), "eng_porter_haul", "Dismissing Water Leak hint advances to Spine Logistics Porter hint")

	# Isolate repaired pump -> eng_lockout_unlock triggers cleanly!
	ws_eng.equipment.repair_component("ht_pump", "impeller_seal")
	ws_eng.equipment.set_isolated("ht_pump", true)
	var h3 := hints.evaluate_live(ws_eng)
	ctx.assert_eq(str(h3.get("id", "")), "eng_lockout_unlock", "Healthy locked-out machine triggers Re-Energize Safe Lockout hint")
	ws_eng.dispose()

	# Head of IT triggers: blind spot -> disclosure -> signal trace
	var ws_it := WorldState.new(7070)
	ws_it.load_scenario(SC_HYDRO, KnowledgeStore.ROLE_IT, 7070, sim_cfg, bal_cfg)
	ctx.assert_eq(str(hints.evaluate_live(ws_it).get("id", "")), "it_blind_spot", "Head of IT behind dead relay receives Blind Spot hint first")
	ws_it.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "ht_relay_mid"})
	ws_it.step_fixed(0.0)
	ctx.assert_eq(str(hints.evaluate_live(ws_it).get("id", "")), "it_disclosure_tradeoff", "Restoring data relay advances IT hint to Disclosure Trade-Off")
	ws_it.dispose()

	# Quartermaster & Observer & Silo Architect triggers
	var ws_qm := WorldState.new(7070)
	ws_qm.load_scenario(SC_HYDRO, KnowledgeStore.ROLE_QM, 7070, sim_cfg, bal_cfg)
	ctx.assert_eq(str(hints.evaluate_live(ws_qm).get("id", "")), "qm_priority_lane", "Quartermaster receives Porter Squads / Priority Lane hint first")
	hints.dismiss("qm_priority_lane")
	ctx.assert_eq(str(hints.evaluate_live(ws_qm).get("id", "")), "qm_lathe_craft", "Dismissing lane hint advances Quartermaster to Fabrication Lathe hint")
	ws_qm.dispose()

	ctx.assert_eq(str(hints.evaluate_architect(false).get("id", "")), "arch_build_wire", "Silo Architect edit mode surfaces build & wire hint")
	ctx.assert_eq(str(hints.evaluate_architect(true).get("id", "")), "arch_survival_lab", "Observer Survival Lab surfaces 10x-20x stress-test & role fork hint")

	# Skip all + prefs round-trip + reset
	hints.skip_all()
	ctx.assert_true(hints.evaluate_architect(false).is_empty(), "skip_all() immediately silences all contextual hints")
	var prefs_path := "user://test_v3_8_onboarding_prefs.json"
	ctx.assert_true(hints.save_prefs(prefs_path), "OnboardingHints saves preferences cleanly")
	var hints2 := OnboardingHints.new()
	ctx.assert_true(hints2.load_prefs(prefs_path), "OnboardingHints loads saved preferences cleanly")
	ctx.assert_true(not hints2.enabled and hints2.is_dismissed("eng_water_valve") and hints2.is_dismissed("qm_priority_lane"), "Loaded prefs preserve disabled flag and dismissed hint IDs")
	hints2.reset_progress()
	ctx.assert_true(hints2.enabled and not hints2.is_dismissed("eng_water_valve"), "reset_progress() re-enables onboarding cleanly")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs_path))

	# 3. Multi-Role Systemic Longevity, Bounded Archives & Conservation Soak (40 Cycles Across All 4 Roles!)
	var soak_cases := [
		["eng_cold", KnowledgeStore.ROLE_ENG, SC_COLD, 8101],
		["it_cold", KnowledgeStore.ROLE_IT, SC_COLD, 8102],
		["qm_hydro", KnowledgeStore.ROLE_QM, SC_HYDRO, 8103],
		["obs_silo09", KnowledgeStore.ROLE_OBSERVER, SC_SILO09, 8104],
	]
	for scase in soak_cases:
		var cname := str(scase[0])
		var role_id := str(scase[1])
		var sc_path := str(scase[2])
		var seed_v := int(scase[3])
		var ws := WorldState.new(seed_v)
		var lres := ws.load_scenario(sc_path, role_id, seed_v, sim_cfg, bal_cfg)
		ctx.assert_true(bool(lres.get("ok", false)), "Soak case '%s' loads cleanly" % cname)
		ws.sys_campaign.enable_endless_soak()
		if role_id == KnowledgeStore.ROLE_ENG:
			ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_HAUL, "enabled": true})
			ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_REPAIR, "enabled": true})
			ws.enqueue_command(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_RESET, "enabled": true})
		elif role_id == KnowledgeStore.ROLE_QM:
			ws.enqueue_command(WorldState.CMD_QM_SET_PRIORITY_LANE, {"lane_id": QuartermasterState.LANE_PARTS_EXPRESS})

		var step_i := 0
		var nan_hit := false
		while ws.clock.total_cycles < 40 and ws.sys_campaign.outcome == SystemicCampaign.OUTCOME_ACTIVE and step_i < 2400:
			if step_i % 4 == 0:
				if role_id == KnowledgeStore.ROLE_IT:
					var off_r := ws.data_net.get_offline_relays(ws.equipment)
					if not off_r.is_empty() and ws.habitat.it_compute >= SystemicOps.RELAY_REPAIR_COMPUTE_COST:
						ws.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": off_r[0]})
					var peq := ws.get_primary_fault_target()
					if not peq.is_empty() and not ws.knowledge.has_filed_report_for(peq):
						var pv := ws.get_role_view(KnowledgeStore.ROLE_IT, peq)
						if str(pv.get("signal_status", "")) in [KnowledgeStore.SIG_LIVE, KnowledgeStore.SIG_INFORMANT]:
							ws.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": peq, "choice": KnowledgeStore.CHOICE_VERIFIED})
				elif role_id == KnowledgeStore.ROLE_QM:
					if ws.quartermaster.craft_queue.is_empty() and ws.logistics.get_silo_available("scrap_stock") >= 1:
						for pid in ["part_seal", "part_relay"]:
							if ws.logistics.get_silo_stored(pid) < 2:
								ws.enqueue_command(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": pid})
								break
			ws.step(2.0)
			step_i += 1
			if is_nan(ws.atmosphere.avg_air_quality_pct) or is_nan(ws.atmosphere.max_temp_c) or is_nan(ws.fluid_net.avg_water_pressure_pct):
				nan_hit = true
				break

		var cons_ok := bool(ws.logistics.verify_conservation(ws.dwellers)["ok"])
		var caps_ok := (
			ws.causal_log.events.size() <= CausalEventLog.MAX_EVENTS
			and ws.knowledge.signed_reports.size() <= KnowledgeStore.MAX_SIGNED_REPORTS
			and ws.logistics.jobs.size() <= LogisticsSim.MAX_JOB_HISTORY + 16
			and ws.quartermaster.craft_queue.size() <= QuartermasterState.MAX_CRAFT_QUEUE
			and ws.dept_ai._acted_report_ids.size() <= DeptAIController.MAX_AI_MEMORY
			and ws.last_signal_traces.size() <= 32
		)
		ctx.assert_true(ws.clock.total_cycles >= 40 and ws.sys_campaign.outcome == SystemicCampaign.OUTCOME_ACTIVE and not nan_hit, "Soak '%s' survives 40 cycles cleanly with zero NaNs (air=%.1f%%)" % [cname, ws.atmosphere.avg_air_quality_pct])
		ctx.assert_true(ws.atmosphere.avg_air_quality_pct >= 85.0, "Soak '%s' sustains breathable >=85%% air (%.1f%%)" % [cname, ws.atmosphere.avg_air_quality_pct])
		ctx.assert_true(cons_ok and caps_ok, "Soak '%s' maintains 100%% discrete item conservation and strictly bounded archives" % cname)
		ctx.assert_true(ws.power_net.total_allocated_mw <= ws.power_net.total_supply_mw + 0.01, "Soak '%s' enforces power MW conservation" % cname)
		if ws.fluid_net.has_water_network:
			ctx.assert_true(ws.fluid_net.total_allocated_lpm <= ws.fluid_net.total_supply_lpm + 0.01, "Soak '%s' enforces water L/min conservation" % cname)
		ws.dispose()

	# 4. Multi-Platform Release Readiness & Shipped Blueprint Audit
	var exp_txt := _read_text(EXPORT_PRESETS_PATH)
	var proj_txt := _read_text(PROJECT_GODOT_PATH)
	var proj_ver := ""
	for line in proj_txt.split("\n"):
		if line.begins_with('config/version="'):
			proj_ver = line.trim_prefix('config/version="').trim_suffix('"').strip_edges()
			break
	var ver_parts := proj_ver.split("-")[0].split(".")
	var ver_ok := ver_parts.size() >= 2 and (int(ver_parts[0]) > 0 or int(ver_parts[1]) >= 17)
	ctx.assert_true(ver_ok, "project.godot version is >= 0.17.0 (%s)" % proj_ver)
	ctx.assert_true(exp_txt.find('name="Android"') != -1 and exp_txt.find('name="Linux"') != -1 and exp_txt.find('name="Windows Desktop"') != -1, "export_presets.cfg configures Android, Linux, and Windows Desktop release targets")
	ctx.assert_true(exp_txt.find('version/name="%s"' % proj_ver) != -1 and exp_txt.find('application/product_version="%s"' % proj_ver) != -1, "export_presets.cfg Android & Windows versions match project.godot (%s)" % proj_ver)
	ctx.assert_eq(exp_txt.count('include_filter="data/*.json,data/blueprints/*.json,data/scenarios/*.json"'), 3, "All 3 export presets bundle data/, blueprints/, and scenarios/ JSON files")

	var svc := BlueprintService.new(catalog)
	for bp_path in [
		"res://data/blueprints/silo_09_canonical.json",
		"res://data/blueprints/testbed_subsector_06.json",
		"res://data/blueprints/cold_reserve_09.json",
		"res://data/blueprints/hydro_thermal_07.json",
	]:
		var lr := svc.load_from_file(bp_path)
		var vr := svc.validate(true)
		var no_lifts := not bool(svc.blueprint.get("rules", {}).get("allow_lifts", true))
		ctx.assert_true(bool(lr.get("ok", false)) and bool(vr["ok"]) and int(vr["error_count"]) == 0 and int(vr["warning_count"]) == 0 and no_lifts, "Shipped blueprint '%s' validates 0/0 with zero-lift canonical Spine" % bp_path.get_file())


static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}


static func _read_text(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var t := f.get_as_text()
	f.close()
	return t
