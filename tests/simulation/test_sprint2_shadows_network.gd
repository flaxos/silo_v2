extends RefCounted
## Sprint 2 simulation verification suite:
## - IT Shadow candidate filtering from real 800-dweller DwellerStore, designation, training, Vault access
## - Full Player Succession Handover (voluntary + emergency purge escape -> Generation 2 director!)
## - Rival Department Head Shadow shortlists, Aptitude Record Rigging & Rival Head Retirement Succession
## - Covert Informant recruitment (ration/favor/leverage), counter-rumor whispers, Head tailing (-40% rig discount)
## - Organic Emergent Agitator & Whistleblower promotion + Discredit / Co-opt / Badge-Revoke counterplay
## - Bit-exact deterministic replay across Sprint 2 command schedule

const SPRINT2_PORTRAITS: Array[String] = [
	"res://assets/portraits/portrait_crowd_agitator_deep.png",
	"res://assets/portraits/portrait_crowd_informant_porter.png",
	"res://assets/portraits/portrait_crowd_whistleblower.png",
	"res://assets/portraits/portrait_crowd_agitator_hydro.png",
	"res://assets/portraits/portrait_crowd_shadow_security.png",
	"res://assets/portraits/portrait_crowd_shadow_council.png",
	"res://assets/portraits/portrait_crowd_shadow_medical.png",
	"res://assets/portraits/portrait_crowd_shadow_engineering.png",
	"res://assets/portraits/portrait_crowd_informant_splicer.png",
]


func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")

	# 1. All 9 compiled Sprint 2 crowd/agitator/rival portraits exist & load cleanly
	var loaded_ok := 0
	for p in SPRINT2_PORTRAITS:
		if ResourceLoader.exists(p):
			var tex := load(p)
			if tex is Texture2D:
				loaded_ok += 1
	ctx.assert_eq(loaded_ok, 9, "All 9 Sprint 2 Style-A dossier portraits load cleanly")

	# 2. IT Shadow Candidate Browser, Designation, Vault Access, Training & Succession Handover
	var ws := WorldState.new(404)
	ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg)
	ws.habitat.it_compute = 100.0
	ws.habitat.it_suspicion = 58.0

	var tech_cands := ws.dwellers.find_shadow_candidates("tech", 6)
	ctx.assert_eq(tech_cands.size(), 6, "Shadow Candidate Browser returns top 6 real citizens")
	ctx.assert_true(int(tech_cands[0]["tech_skill"]) >= int(tech_cands[5]["tech_skill"]), "Tech filter ranks higher-skill candidates first")

	var pick_id := int(tech_cands[0]["id"])
	var pick_name := str(tech_cands[0]["name"])
	ws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": pick_id})
	ws.step(0.05)
	ctx.assert_eq(int(ws.network.it_shadow.get("dweller_id", -1)), pick_id, "Designated citizen becomes active IT Shadow")
	ctx.assert_true(ws.dwellers.has_role_flag(pick_id, DwellerStore.ROLE_IT_SHADOW), "IT Shadow role flag set in DwellerStore")
	ctx.assert_eq(ws.dwellers.room_ids[ws.dwellers.work_room_idx[pick_id]], "l03_it_core", "IT Shadow reassigned physically to IT Core")

	# Grant Legacy Vault access & train readiness past voluntary handover threshold (>= 50%)
	ws.enqueue_command(WorldState.CMD_GRANT_VAULT_ACCESS, {})
	ws.step(0.05)
	ctx.assert_true(bool(ws.network.it_shadow.get("vault_access", false)), "Legacy Vault access granted to IT Shadow")
	ctx.assert_eq(str(ws.network.it_shadow.get("task", "")), ShadowNetwork.TASK_VAULT, "Granting Vault access activates Vault training task")

	for _i in range(40):
		ws.habitat.it_compute = 100.0
		ws.step(5.0)
	ctx.assert_true(ws.network.can_voluntary_succession(), "Trained IT Shadow reaches voluntary succession readiness (>= 50%)")

	var susp_before_succ := ws.habitat.it_suspicion
	ws.enqueue_command(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "voluntary"})
	ws.step(0.05)
	ctx.assert_eq(int(ws.heads.player_director.get("generation", 0)), 2, "Player Succession advances IT Director to Generation 2")
	ctx.assert_eq(str(ws.heads.player_director.get("name", "")), pick_name, "Player literally becomes their groomed IT Shadow")
	ctx.assert_true(ws.network.it_shadow.is_empty(), "IT Shadow slot opens for Generation 2 successor selection")
	ctx.assert_true(ws.habitat.it_suspicion < susp_before_succ, "Fresh Shadow leadership lowers IT Suspicion cleanly")
	ctx.assert_true(not ws.network.pending_handover.is_empty(), "Succession queues Legacy Vault Handover modal payload")
	ws.enqueue_command(WorldState.CMD_ACK_HANDOVER, {})
	ws.step(0.05)
	ctx.assert_true(ws.network.pending_handover.is_empty(), "Acknowledging handover clears pending modal cleanly")

	# 3. Rival Department Head Shadows, Aptitude Rigging & Informant Watch Discount
	var rws := WorldState.new(505)
	rws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg)
	rws.habitat.it_compute = 100.0

	var eng := rws.heads.get_head("engineering")
	var eng_cands: Array = eng.get("shadow_candidates", [])
	ctx.assert_eq(eng_cands.size(), 2, "Engineering Head has a 2-candidate real Shadow shortlist")
	var initial_eng_shadow := int(eng.get("shadow_dweller_id", -1))
	var pliant_id := int(eng_cands[1]["dweller_id"])
	ctx.assert_true(initial_eng_shadow == int(eng_cands[0]["dweller_id"]), "Hardliner frontrunner leads Engineering shortlist initially")

	# Recruit a Deep-tier Informant and assign them to tail Engineering Head (-40% rig cost!)
	var deep_cit_id := -1
	for i in range(rws.dwellers.count):
		if rws.dwellers.stratum[i] == DwellerStore.STRATUM_DEEP and rws.dwellers.role_flags[i] == DwellerStore.ROLE_NONE:
			deep_cit_id = i
			break
	ctx.assert_true(deep_cit_id >= 0, "Found regular Deep-tier citizen for Informant recruitment")
	rws.enqueue_command(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": deep_cit_id, "method": ShadowNetwork.RECRUIT_RATION})
	rws.enqueue_command(WorldState.CMD_ORDER_INFORMANT, {
		"dweller_id": deep_cit_id,
		"order": ShadowNetwork.ORDER_WATCH_HEAD,
		"target_dept": "engineering",
	})
	rws.step(0.05)
	ctx.assert_true(rws.network.informants.has(deep_cit_id), "Recruited Deep citizen joins Informant Network")
	ctx.assert_true(rws.network.has_informant_watching_dept("engineering"), "Informant actively tailing Engineering Head")

	var cmp_before_rig := rws.habitat.it_compute
	rws.enqueue_command(WorldState.CMD_RIG_RIVAL_APTITUDE, {"department": "engineering", "candidate_idx": 1, "boost": true})
	rws.step(0.05)
	var rig_spent := cmp_before_rig - rws.habitat.it_compute
	ctx.assert_true(rig_spent < 12.0, "Informant tailing discount cuts Engineering aptitude rigging cost below 12 CMP (actual=%.2f)" % rig_spent)
	ctx.assert_eq(int(rws.heads.get_head("engineering")["shadow_dweller_id"]), pliant_id, "Rigging aptitude ledger flipped Engineering Head's Shadow to pliant runner-up")

	# Verify Rival Head Retirement promotes the rigged pliant Shadow!
	var pliant_name := str(eng_cands[1]["name"])
	var dummy_cb := func(_s: String, _t: String, _d: String, _r: String) -> void: pass
	rws.heads.promote_rival_shadow("engineering", rws.dwellers, rws.rng, dummy_cb)
	ctx.assert_eq(str(rws.heads.get_head("engineering")["name"]), pliant_name, "Rival retirement promotes IT's rigged pliant Shadow into Chief Engineer seat")

	# Test Informant covert counter-rumor whisper
	rws.habitat.it_compute = 100.0
	rws.habitat.civil_unrest = 50.0
	rws.enqueue_command(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": deep_cit_id, "order": ShadowNetwork.ORDER_COUNTER_RUMOR})
	rws.step(0.05)
	ctx.assert_true(rws.habitat.civil_unrest < 48.0, "Informant counter-rumor whisper lowers Civil Unrest covertly")

	# 4. Organic Emergent Agitator & Whistleblower Promotion + Counterplay
	var aws := WorldState.new(606)
	aws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg)
	aws.habitat.it_compute = 100.0
	# Spike real grievance on one Deep citizen -> should organically emerge as named Agitator!
	var angry_idx := -1
	for i in range(aws.dwellers.count):
		if aws.dwellers.stratum[i] == DwellerStore.STRATUM_DEEP and aws.dwellers.role_flags[i] == DwellerStore.ROLE_NONE:
			angry_idx = i
			aws.dwellers.grievance[i] = 86.0
			break
	aws.step(30.0)
	ctx.assert_true(aws.network.agitators.has(angry_idx), "High-grievance dweller organically promoted into named Emergent Agitator")
	ctx.assert_true(aws.dwellers.has_role_flag(angry_idx, DwellerStore.ROLE_AGITATOR), "Emergent Agitator role flag set in DwellerStore")

	# Co-opt neutralizes the Agitator cleanly
	aws.habitat.it_compute = 100.0
	aws.enqueue_command(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": angry_idx, "action": "coopt"})
	aws.step(0.05)
	ctx.assert_true(not aws.network.agitators.has(angry_idx), "Co-opting neutralizes Emergent Agitator cleanly")
	ctx.assert_true(not aws.dwellers.has_role_flag(angry_idx, DwellerStore.ROLE_AGITATOR), "Neutralizing Agitator clears DwellerStore role flag")

	# 4b. Whistleblower emergence from high IT Suspicion + Discredit counterplay
	var wb_idx := -1
	for i in range(aws.dwellers.count):
		if aws.dwellers.role_flags[i] == DwellerStore.ROLE_NONE and (aws.dwellers.badge_flags[i] & DwellerStore.BADGE_REVOKED) == 0:
			wb_idx = i
			aws.dwellers.trust_in_it[i] = 15.0
			break
	aws.habitat.it_suspicion = 62.0
	for _k in range(10):
		aws.dwellers.trust_in_it[wb_idx] = 15.0
		aws.step(10.0) # Clear emergence cooldown smoothly & promote lowest-trust citizen as Whistleblower
	ctx.assert_true(aws.network.agitators.has(wb_idx), "Low-trust dweller under high IT Suspicion emerges as named Whistleblower")
	ctx.assert_eq(str(aws.network.agitators.get(wb_idx, {}).get("kind", "")), "whistleblower", "Emergent flashpoint classified accurately as whistleblower")
	aws.habitat.it_compute = 100.0
	aws.enqueue_command(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": wb_idx, "action": "discredit"})
	aws.enqueue_command(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": wb_idx, "action": "discredit"})
	aws.step(0.05)
	ctx.assert_true(not aws.network.agitators.has(wb_idx), "Repeated Discredit neutralizes Whistleblower cleanly")

	# 4c. Emergency Vault Handover rescues an IT Purge when trained Vault-cleared Shadow exists
	var pws := WorldState.new(808)
	pws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg)
	pws.habitat.it_compute = 100.0
	var p_pick := int(pws.dwellers.find_shadow_candidates("discretion", 1)[0]["id"])
	pws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": p_pick})
	pws.enqueue_command(WorldState.CMD_GRANT_VAULT_ACCESS, {})
	pws.step(0.05)
	pws.network.it_shadow["readiness"] = 72.0
	pws.habitat.it_suspicion = 100.0
	pws.habitat.outcome = HabitatSim.OUTCOME_PURGED
	ctx.assert_true(pws.network.can_emergency_purge_succession(), "Vault-cleared Shadow >= 60% readiness unlocks emergency purge succession")
	pws.enqueue_command(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "purge_escape"})
	pws.step(0.05)
	ctx.assert_eq(pws.habitat.outcome, HabitatSim.OUTCOME_ACTIVE, "Emergency Vault Handover restores active watch cleanly")
	ctx.assert_eq(int(pws.heads.player_director.get("generation", 0)), 2, "Emergency Vault Handover advances director to Generation 2")
	pws.dispose()

	# 5. Bit-exact Determinism Replay across Sprint 2 commands
	var d_a := WorldState.new(7777)
	var d_b := WorldState.new(7777)
	d_a.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg)
	d_b.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg)
	var c0_id := int(d_a.dwellers.find_shadow_candidates("balanced", 1)[0]["id"])
	var inf_id := int(d_a.dwellers.find_shadow_candidates("discretion", 2)[1]["id"])
	for step_i in range(60):
		if step_i == 5:
			d_a.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": c0_id})
			d_b.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": c0_id})
		elif step_i == 15:
			d_a.enqueue_command(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": inf_id, "method": ShadowNetwork.RECRUIT_FAVOR})
			d_b.enqueue_command(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": inf_id, "method": ShadowNetwork.RECRUIT_FAVOR})
		elif step_i == 30:
			d_a.enqueue_command(WorldState.CMD_RIG_RIVAL_APTITUDE, {"department": "council", "candidate_idx": 1, "boost": true})
			d_b.enqueue_command(WorldState.CMD_RIG_RIVAL_APTITUDE, {"department": "council", "candidate_idx": 1, "boost": true})
		d_a.step(2.0)
		d_b.step(2.0)
	ctx.assert_eq(d_a.compute_state_signature(), d_b.compute_state_signature(), "Sprint 2 Shadow/Informant/Rigging command schedule replays bit-exact")

	ws.dispose()
	rws.dispose()
	aws.dispose()
	d_a.dispose()
	d_b.dispose()


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}
