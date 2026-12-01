extends RefCounted
## Sprint 5 Vertical Slice Verification Suite ("The Contested Spare-Parts Shipment"):
## - Mediated CCTV Blind Spots (offline L06 redaction, Informant human-eyes override, CCTV relay repair)
## - Three Defensible Choices (File Honestly w/ & w/o Deep Word buffering, Alter Report -> delayed fallout, Hold & Expire)
## - Departmental Behavioral Shifts (Engineering, Council, Deep Labor directives + loyalty/suspicion)
## - Permanent Signed IT Reports Audit Ledger & Atomic Save/Load Roundtrip
## - First Watch 30-Cycle Campaign Compatibility with incidents_cfg loaded

func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")
	var chains_cfg := _load_json("res://data/event_chains.json")
	var camp_cfg := _load_json("res://data/campaign_config.json")
	var inc_cfg := _load_json("res://data/it_incidents.json")

	# 1. Mediated Blind Spots: Offline CCTV + Informant Human-Eyes Override + CCTV Relay Repair
	var bws := WorldState.new(501)
	bws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	ctx.assert_eq(str(bws.it_ops.active_incident.get("state", "")), ITOperations.STATE_ACTIVE, "Ticket #01 Contested Shipment opens immediately on Cycle 1")
	ctx.assert_true(not bool(bws.get_room("l06_water_reservoir_tanks").get("cctv_online", true)), "L06 Water Reservoir begins in CCTV blind spot")
	ctx.assert_true(not bws.it_ops.has_room_visual_feed(bws, "l06_water_reservoir_tanks"), "Offline L06 starts without visual feed")
	ctx.assert_true(bws.it_ops.has_room_visual_feed(bws, "l09_main_generator_cavern"), "Rooms with working CCTV retain visual feed cleanly")

	# Station an Informant inside L06 -> grants human-eyes feed override without repairing CCTV!
	var inf_idx := -1
	var l06_idx := int(bws.dwellers.room_id_to_idx["l06_water_reservoir_tanks"])
	for i in range(bws.dwellers.count):
		if bws.dwellers.role_flags[i] == DwellerStore.ROLE_NONE:
			inf_idx = i
			bws.dwellers.set_role_flag(i, DwellerStore.ROLE_INFORMANT, true)
			bws.network.informants[i] = {"dweller_id": i, "name": bws.dwellers.names[i], "order": ShadowNetwork.ORDER_WATCH, "target_dept": "", "cooldown_cycles": 0.0}
			bws.dwellers.current_room_idx[i] = l06_idx
			break
	ctx.assert_true(inf_idx >= 0 and bws.it_ops.has_room_visual_feed(bws, "l06_water_reservoir_tanks"), "Informant physically inside blind room provides live human-eyes visibility")
	bws.network.informants.erase(inf_idx)
	bws.dwellers.set_role_flag(inf_idx, DwellerStore.ROLE_INFORMANT, false)
	ctx.assert_true(not bws.it_ops.has_room_visual_feed(bws, "l06_water_reservoir_tanks"), "Removing Informant restores CCTV blind-spot state")

	# Repair CCTV relay via CMD_REPAIR_CCTV_RELAY -> restores feed & marks Channel 2 checked!
	bws.habitat.it_compute = 100.0
	bws.enqueue_command(WorldState.CMD_REPAIR_CCTV_RELAY, {"room_id": "l06_water_reservoir_tanks"})
	bws.step_fixed(0.20)
	ctx.assert_true(bool(bws.get_room("l06_water_reservoir_tanks").get("cctv_online", false)), "CMD_REPAIR_CCTV_RELAY brings L06 CCTV relay online")
	ctx.assert_true(bool(bws.it_ops.active_incident.get("camera_badge_checked", false)), "Repairing L06 CCTV simultaneously checks Channel 2 Camera & Badge evidence")

	# 2. Branch A: Check Deep Informant Channel -> File Honestly (Parts -> L06, buffered Deep shock, Council irritation)
	var wear_before := float(bws.habitat.machines["l06_water_reservoir_tanks"]["wear"])
	var eng_loy0 := float(bws.heads.get_head("engineering")["loyalty"])
	var cn_loy0 := float(bws.heads.get_head("council")["loyalty"])
	bws.enqueue_command(WorldState.CMD_INCIDENT_CHECK_EVIDENCE, {"channel": ITOperations.CHANNEL_INFORMANT})
	bws.step_fixed(0.20)
	ctx.assert_true(bool(bws.it_ops.active_incident.get("informant_checked", false)), "Channel 3 Deep Informant brief checks cleanly")
	bws.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_HONEST})
	bws.step_fixed(0.20)
	ctx.assert_eq(str(bws.it_ops.active_incident.get("state", "")), ITOperations.STATE_RESOLVED, "Honest filing resolves Ticket #01 cleanly")
	ctx.assert_true(float(bws.habitat.machines["l06_water_reservoir_tanks"]["wear"]) < wear_before - 25.0, "Honest filing routes Spare Parts to L06 Water Reservoir (-34%% wear)")
	ctx.assert_true(float(bws.heads.get_head("engineering")["loyalty"]) > eng_loy0 + 8.0, "Engineering trusts IT after verified honest diagnostic")
	ctx.assert_true(float(bws.heads.get_head("council")["loyalty"]) < cn_loy0 - 8.0, "Council is angered by unbuffered shortage disclosure (real trade-off beyond Compute)")
	ctx.assert_eq(bws.it_ops.signed_reports.size(), 1, "Honest filing appends verified entry to signed_reports ledger")
	ctx.assert_true(not bool(bws.it_ops.signed_reports[0]["falsified"]), "Honest filing is tagged non-falsified")

	# 3. Branch B: Alter Report -> Immediate Council Calm + L09 Parts -> Delayed L06 Water Crash & Audited Signature!
	var aws := WorldState.new(502)
	aws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	var gen_wear0 := float(aws.habitat.machines["l09_main_generator_cavern"]["wear"])
	var a_cn0 := float(aws.heads.get_head("council")["loyalty"])
	var a_eng0 := float(aws.heads.get_head("engineering")["loyalty"])
	aws.habitat.it_compute = 100.0
	aws.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_ALTER})
	aws.step_fixed(0.20)
	ctx.assert_eq(str(aws.it_ops.active_incident.get("state", "")), ITOperations.STATE_AWAITING_FALLOUT, "Altered report enters AWAITING_FALLOUT state cleanly")
	ctx.assert_true(float(aws.habitat.machines["l09_main_generator_cavern"]["wear"]) < gen_wear0 - 18.0, "Altered report diverts contested parts to L09 Main Generator")
	ctx.assert_true(float(aws.heads.get_head("council")["loyalty"]) > a_cn0 + 8.0, "Altered report immediately calms Council (+Loyalty)")
	ctx.assert_true(bool(aws.it_ops.signed_reports[0]["falsified"]), "Altered filing logs permanent falsified IT signature in signed_reports")

	# Mid-fallout Atomic Save/Load preservation check
	var s5_path := "user://saves/test_sprint5_inc.json"
	ctx.assert_true(SaveManager.save_to_file(aws, s5_path), "SaveManager saves mid-incident AWAITING_FALLOUT state cleanly")
	var aws_copy := WorldState.new(999)
	aws_copy.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true, inc_cfg)
	ctx.assert_true(SaveManager.load_from_file(aws_copy, s5_path), "SaveManager loads mid-incident state cleanly")
	ctx.assert_eq(aws_copy.compute_state_signature(), aws.compute_state_signature(), "Mid-incident Save/Load preserves full state & signature bit-exact")

	# Advance 0.70 Cycles so delayed fallout hits BOTH aws and aws_copy identically!
	var wat_pre := aws.habitat.water_air_pct
	aws.clock.set_speed(4.0)
	aws_copy.clock.set_speed(4.0)
	for _t in range(90):
		aws.step_fixed(0.20)
		aws_copy.step_fixed(0.20)
	ctx.assert_eq(aws_copy.compute_state_signature(), aws.compute_state_signature(), "Save/Load remains bit-exact through delayed incident fallout")
	ctx.assert_eq(str(aws.it_ops.active_incident.get("state", "")), ITOperations.STATE_RESOLVED, "Delayed L06 fallout finalizes incident resolution cleanly")
	ctx.assert_true(aws.habitat.water_air_pct < wat_pre - 9.0, "Altered report triggers real delayed L06 water drop")
	ctx.assert_true(float(aws.heads.get_head("engineering")["loyalty"]) < a_eng0 - 10.0, "Engineering discovers falsified IT report and loses trust")
	ctx.assert_true(not str(aws.it_ops.active_incident.get("outcome_summary", {}).get("vault_hook", "")).is_empty(), "Fallout surfaces problem-first Legacy Vault hook")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s5_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s5_path + ".bak"))

	# 4. Branch C: Hold & Extend Window -> Expire Past Deadline (Engineering + Council Double Backlash)
	var ews := WorldState.new(503)
	ews.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	var e_eng0 := float(ews.heads.get_head("engineering")["loyalty"])
	var e_cn0 := float(ews.heads.get_head("council")["loyalty"])
	ews.enqueue_command(WorldState.CMD_INCIDENT_HOLD, {"extend": true})
	ews.step_fixed(0.20)
	ctx.assert_true(bool(ews.it_ops.active_incident.get("extended", false)), "Holding shipment extends deadline by +0.55 Cycles cleanly")
	ews.clock.set_speed(4.0)
	for _t in range(360):
		ews.step_fixed(0.20)
		if str(ews.it_ops.active_incident.get("state", "")) == ITOperations.STATE_RESOLVED:
			break
	ctx.assert_eq(str(ews.it_ops.active_incident.get("choice", "")), ITOperations.CHOICE_EXPIRED, "Holding past extended cutoff expires shipment cleanly")
	ctx.assert_true(float(ews.heads.get_head("engineering")["loyalty"]) < e_eng0 - 5.0 and float(ews.heads.get_head("council")["loyalty"]) < e_cn0 - 5.0, "Expired hold triggers both Engineering and Council trust drop")

	# 5. Sprint 4 Campaign 30-Cycle Compatibility With incidents_cfg Active
	var cws := WorldState.new(1337)
	cws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false, inc_cfg)
	cws.clock.set_speed(4.0)
	cws.enqueue_command(WorldState.CMD_INCIDENT_CHECK_EVIDENCE, {"channel": ITOperations.CHANNEL_CAMERA_BADGES})
	cws.enqueue_command(WorldState.CMD_INCIDENT_CHECK_EVIDENCE, {"channel": ITOperations.CHANNEL_INFORMANT})
	cws.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_HONEST})
	var ticks := 0
	while cws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and cws.clock.total_cycles < 30 and ticks < 4000:
		if ticks % 8 == 0:
			_drive_ordinary_player(cws)
		cws.step_fixed(0.25)
		ticks += 1
	ctx.assert_eq(cws.habitat.outcome, HabitatSim.OUTCOME_VICTORY, "Campaign stays cleanly winnable to Cycle 30 when opening Ticket #01 & active play run with incidents_cfg")

	bws.dispose()
	aws.dispose()
	aws_copy.dispose()
	ews.dispose()
	cws.dispose()


func _drive_ordinary_player(ws: WorldState) -> void:
	var cmp := ws.habitat.it_compute
	if ws.clock.total_cycles >= 10 and ws.habitat.porter_bias != HabitatSim.BIAS_A and cmp >= 12.0:
		ws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_A})
		return
	if not ws.vault.active_topside_dilemma.is_empty() and cmp >= 14.0:
		ws.enqueue_command(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "filter"})
		return
	if not ws.network.agitators.is_empty() and cmp >= 20.0:
		var ag_id: int = int(ws.network.agitators.keys()[0])
		ws.enqueue_command(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": ag_id, "action": "coopt"})
		return
	if not ws.vault.relics.is_empty() and cmp >= 8.0:
		ws.enqueue_command(WorldState.CMD_RELIC_ACTION, {"relic_id": int(ws.vault.relics[0]["id"]), "action": "barter" if ws.habitat.civil_unrest >= 25.0 else "suppress"})
		return


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}
