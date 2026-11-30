extends RefCounted
## Sprint 3 simulation verification suite:
## - 3 distinct multi-step Smoke & Mirrors plays (Scapegoat Cascade, Phantom Leak, Contraband Frame-Up)
## - Legacy Vault Blackmail Dossiers (Coerce, Leak, Bury)
## - Pre-Silo Contraband Relics (Plant, Barter, Suppress)
## - Topside Feed (Surface Lens) Dilemmas (Filter, Spin, Censor)
## - Strikes, Sector Riots & IT-Core Security Raid escalation (>85% Suspicion) + Blackmail Abort
## - Bit-exact determinism replay across Sprint 3 commands

func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")
	var chains_cfg := _load_json("res://data/event_chains.json")

	# 1. Play #1: The Scapegoat Cascade (Wiretap Council -> Uncover Dossier -> Leak -> Smoke Cover!)
	var ws := WorldState.new(301)
	ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg)
	ws.habitat.it_compute = 100.0
	ws.habitat.civil_unrest = 48.0

	ws.enqueue_command(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l01_council_gallery"})
	ws.step(0.05)
	ctx.assert_true(ws.vault.wiretaps.has("l01_council_gallery"), "Wiretap planted cleanly on Council Gallery")

	# Advance ~0.7 Cycles so wiretap uncovers a real Council secret
	for _i in range(14):
		ws.step(5.0)
	ctx.assert_true(ws.vault.get_active_dossier_count() >= 1, "Wiretap uncovered a Blackmail Dossier in Legacy Vault")
	var dos_id := int(ws.vault.dossiers[0]["id"])
	var unrest_before := ws.habitat.civil_unrest
	ws.habitat.it_compute = 100.0
	ws.enqueue_command(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": dos_id, "action": "leak"})
	ws.step(0.05)
	ctx.assert_true(ws.habitat.civil_unrest < unrest_before - 10.0, "Leaking Council dossier sharply deflects Civil Unrest")
	ctx.assert_true(ws.vault.smoke_cover_cycles > 2.0, "Leaking dossier activates Smoke Cover suspicion-decay window")
	ctx.assert_true(ws.vault.has_completed_play("scapegoat_cascade"), "Multi-step Play #1 (The Scapegoat Cascade) recorded cleanly")

	# Also test Burying a dossier in the Legacy Vault
	ws.habitat.it_compute = 100.0
	ws.enqueue_command(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l08_engineering_shop"})
	for _i in range(14):
		ws.step(5.0)
	var eng_dos_id := int(ws.vault.dossiers[0]["id"])
	var susp_pre_bury := ws.habitat.it_suspicion
	ws.enqueue_command(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": eng_dos_id, "action": "bury"})
	ws.step(0.05)
	ctx.assert_eq(ws.vault.get_buried_dossier_count(), 1, "Burying dossier archives it inside the Legacy Vault")
	ctx.assert_true(ws.habitat.it_suspicion < susp_pre_bury, "Burying secret reduces IT Suspicion cleanly")

	# 2. Play #2: The Phantom Leak (Room Strike -> Fake Hazard Evacuation -> Strike Broken + Combo!)
	var sws := WorldState.new(302)
	sws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg)
	# Spike grievance inside a populated room so a real Strike breaks out
	var strike_rid := ""
	for i in range(sws.dwellers.count):
		var cur_rid: String = sws.dwellers.room_ids[sws.dwellers.current_room_idx[i]]
		if cur_rid == "l08_engineering_shop":
			sws.dwellers.grievance[i] = 74.0
			strike_rid = cur_rid
	if strike_rid.is_empty():
		strike_rid = sws.dwellers.room_ids[sws.dwellers.current_room_idx[0]]
		for i in range(sws.dwellers.count):
			if sws.dwellers.room_ids[sws.dwellers.current_room_idx[i]] == strike_rid:
				sws.dwellers.grievance[i] = 74.0
	sws.step(1.0)
	ctx.assert_true(sws.vault.strike_rooms.has(strike_rid), "High room grievance organically triggers a room Work Stoppage / Strike")
	ctx.assert_eq(str(sws.get_room(strike_rid).get("crisis_state", "")), VaultAndCrises.CRISIS_STRIKE, "Room exposes CRISIS_STRIKE state for cutaway barricade rendering")

	sws.habitat.it_compute = 100.0
	sws.enqueue_command(WorldState.CMD_SPOOF_FAKE_HAZARD, {"room_id": strike_rid})
	sws.step(0.05)
	ctx.assert_true(not sws.vault.strike_rooms.has(strike_rid), "Fake Hazard Alarm breaks up active Strike without Security crackdown")
	ctx.assert_true(sws.vault.has_completed_play("phantom_leak"), "Multi-step Play #2 (The Phantom Leak) recorded cleanly")

	# 3. Play #3: Contraband Relics (Discovery -> Plant on Security -> Coerce Chief Graves!) + Barter/Suppress
	var rws := WorldState.new(303)
	rws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg)
	for _i in range(18):
		rws.step(5.0)
	ctx.assert_true(rws.vault.relics.size() >= 1, "Pre-Silo Contraband Relic organically surfaced in locker")
	var rel_id := int(rws.vault.relics[0]["id"])
	rws.habitat.it_compute = 100.0
	rws.enqueue_command(WorldState.CMD_RELIC_ACTION, {"relic_id": rel_id, "action": "plant", "target_dept": "security"})
	rws.step(0.05)
	ctx.assert_eq(rws.vault.get_active_dossier_count(), 1, "Planting Contraband Relic fabricates a Security Blackmail Dossier")
	var planted_did := int(rws.vault.dossiers[0]["id"])
	var sec_loy_0 := float(rws.heads.get_head("security")["loyalty"])
	rws.enqueue_command(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": planted_did, "action": "coerce"})
	rws.step(0.05)
	ctx.assert_true(float(rws.heads.get_head("security")["loyalty"]) > sec_loy_0 + 15.0, "Coercing Security Chief sharply boosts loyalty")
	ctx.assert_true(rws.vault.has_completed_play("contraband_frame"), "Multi-step Play #3 (The Contraband Frame-Up) recorded cleanly")

	# Wait for another relic to verify Barter (+Compute, -Unrest)
	for _i in range(55):
		rws.step(5.0)
	ctx.assert_true(rws.vault.relics.size() >= 1, "Second Contraband Relic surfaced cleanly")
	var rel2 := int(rws.vault.relics[0]["id"])
	rws.habitat.it_compute = 40.0
	rws.habitat.civil_unrest = 40.0
	rws.enqueue_command(WorldState.CMD_RELIC_ACTION, {"relic_id": rel2, "action": "barter"})
	rws.step(0.05)
	ctx.assert_true(rws.habitat.it_compute > 52.0 and rws.habitat.civil_unrest < 35.0, "Bartering Contraband Relic restores IT Compute and lowers Civil Unrest")

	# 4. Topside Feed (Surface Lens) Dilemma & Resolution (Spin / Filter / Censor)
	ctx.assert_true(not rws.vault.active_topside_dilemma.is_empty(), "Periodic Topside Feed anomaly dilemma triggered cleanly")
	var cn_loy_0 := float(rws.heads.get_head("council")["loyalty"])
	rws.habitat.it_compute = 100.0
	rws.enqueue_command(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "spin"})
	rws.step(0.05)
	ctx.assert_true(rws.vault.active_topside_dilemma.is_empty(), "Spinning Topside Feed resolves the active dilemma cleanly")
	ctx.assert_true(float(rws.heads.get_head("council")["loyalty"]) > cn_loy_0, "Spinning Topside Feed as toxic storm boosts Council Loyalty")

	# 5. IT-Core Security Audit / Raid Climax (> 85% IT Suspicion) + Blackmail Abort!
	var aws := WorldState.new(305)
	aws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg)
	aws.habitat.it_compute = 100.0
	# First wiretap Security HQ to hold a blackmail card in our Vault
	aws.enqueue_command(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l02_security_hq"})
	for _i in range(14):
		aws.step(5.0)
	var sec_dos_id := int(aws.vault.dossiers[0]["id"])

	# Push IT Suspicion past 85% -> triggers live Security Audit Raid!
	aws.habitat.it_suspicion = 89.0
	aws.step(2.0)
	ctx.assert_true(aws.vault.audit_active, "Breaching 85% IT Suspicion ignites live IT-Core Security Audit Raid")
	ctx.assert_eq(str(aws.get_room("l03_it_core").get("crisis_state", "")), VaultAndCrises.CRISIS_RAID, "IT Core enters CRISIS_RAID state during Security crackdown")
	ctx.assert_eq(aws.get_room_power_state("l03_it_core"), WorldState.POWER_EMERGENCY, "IT Core flashes crimson EMERGENCY strobes during Raid")

	# Regression: Sealing IT Core doors at 89% Suspicion (+11.5 -> 100%) MUST stall the Raid instead of instant-purging!
	aws.habitat.it_compute = 100.0
	aws.enqueue_command(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "l03_it_core"})
	aws.step(2.0)
	ctx.assert_eq(aws.habitat.outcome, HabitatSim.OUTCOME_ACTIVE, "Sealing IT Core doors during Raid at 89%->100% Suspicion does NOT instant-purge")
	ctx.assert_true(aws.vault.audit_active and aws.vault.audit_progress < 30.0, "Sealed IT Core doors stall Raid progression cleanly while player counters")

	# Coerce Security Chief Callum Graves from Legacy Vault -> ABORTS THE RAID!
	aws.habitat.it_compute = 100.0
	aws.enqueue_command(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": sec_dos_id, "action": "coerce"})
	aws.step(0.05)
	ctx.assert_true(not aws.vault.audit_active, "Coercing Security Chief aborts active IT-Core Security Raid!")
	ctx.assert_true(aws.habitat.it_suspicion < 82.0, "Aborting Raid via blackmail slashes IT Suspicion cleanly")

	# 6. Bit-exact Determinism Replay across Sprint 3 command schedule
	var d_a := WorldState.new(3333)
	var d_b := WorldState.new(3333)
	d_a.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg)
	d_b.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg)
	for step_i in range(45):
		if step_i == 4:
			d_a.enqueue_command(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l01_council_gallery"})
			d_b.enqueue_command(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l01_council_gallery"})
		elif step_i == 22 and not d_a.vault.dossiers.is_empty():
			var id_a := int(d_a.vault.dossiers[0]["id"])
			var id_b := int(d_b.vault.dossiers[0]["id"])
			d_a.enqueue_command(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": id_a, "action": "leak"})
			d_b.enqueue_command(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": id_b, "action": "leak"})
		elif step_i == 35 and not d_a.vault.active_topside_dilemma.is_empty():
			d_a.enqueue_command(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "filter"})
			d_b.enqueue_command(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "filter"})
		d_a.step(4.0)
		d_b.step(4.0)
	ctx.assert_eq(d_a.compute_state_signature(), d_b.compute_state_signature(), "Sprint 3 Wiretap/Vault/Topside schedule replays bit-exact")

	ws.dispose()
	sws.dispose()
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
