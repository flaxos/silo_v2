extends RefCounted
## Sprint 4 simulation verification suite:
## - Campaign 3-Act Escalation (Cycles 0-9 -> 10-19 -> 20-29) & wear/unrest scaling
## - Legacy Vault Protocol Decryption Tree (locked in Campaign Mode, -35% IT Shadow Vault discount, unlocked in Endless/UAT)
## - All 5 Distinct Campaign Endings (The Unseen Hand, The Glass Silo, Iron Spine, Purged From the Vault, Dark Silo)
## - Seamless Cycle 30 Victory -> Multi-Generational Endless Handoff + Annual Generational Population Replacement
## - Bit-Exact Mid-Crisis JSON Snapshot Save/Load Roundtrip (64-bit RNG state + 800 dwellers + Vault + Campaign)

func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json("res://data/sim_config.json")
	var layout_cfg := _load_json("res://data/silo_layout.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var dept_cfg := _load_json("res://data/departments.json")
	var chains_cfg := _load_json("res://data/event_chains.json")
	var camp_cfg := _load_json("res://data/campaign_config.json")

	# 1. Campaign Mode Legacy Vault Protocol Locking & Decryption Tree (-35% Shadow Vault Discount)
	var ws := WorldState.new(401)
	ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false)
	ws.habitat.it_compute = 100.0
	ctx.assert_true(not ws.campaign.unlock_all_protocols, "First Watch Campaign starts with Vault protocol discovery locked")
	ctx.assert_true(not ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF), "Telemetry Spoofing starts locked in Campaign Mode")

	# Locked command must cleanly reject until decrypted
	ws.enqueue_command(WorldState.CMD_SPOOF_MASK_FAULT, {"room_id": "l06_water_reservoir_tanks"})
	ws.step(0.05)
	ctx.assert_true(float(ws.get_room("l06_water_reservoir_tanks").get("spoof_mask_cycles", 0.0)) <= 0.0, "Locked Telemetry Spoof cannot fire before Vault decryption")

	# Designate IT Shadow + grant Vault access -> activates 35% Shadow Vault decryption discount!
	var pick := int(ws.dwellers.find_shadow_candidates("tech", 1)[0]["id"])
	ws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": pick})
	ws.enqueue_command(WorldState.CMD_GRANT_VAULT_ACCESS, {})
	ws.step(0.05)
	ws.habitat.it_compute = 100.0
	var cmp_before := ws.habitat.it_compute
	ws.enqueue_command(WorldState.CMD_DECRYPT_PROTOCOL, {"protocol_id": CampaignDirector.PROTO_SPOOF})
	ws.step(0.05)
	var spent := cmp_before - ws.habitat.it_compute
	ctx.assert_true(ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF), "Decrypting Telemetry Spoofing unlocks protocol cleanly")
	ctx.assert_true(spent < 12.0, "IT Shadow Vault Study applies 35%% decryption Compute discount (actual=%.2f)" % spent)

	# Now Telemetry Spoof succeeds cleanly!
	ws.enqueue_command(WorldState.CMD_SPOOF_MASK_FAULT, {"room_id": "l06_water_reservoir_tanks"})
	ws.step(0.05)
	ctx.assert_true(float(ws.get_room("l06_water_reservoir_tanks").get("spoof_mask_cycles", 0.0)) > 2.0, "Unlocked Telemetry Spoof executes cleanly")

	# Layer 2 requires Act II OR all Layer 1 complete -> completing Layer 1 unlocks Layer 2 decryption early!
	ws.habitat.it_compute = 100.0
	ws.enqueue_command(WorldState.CMD_DECRYPT_PROTOCOL, {"protocol_id": CampaignDirector.PROTO_WIRETAP})
	ws.step(0.05)
	ws.enqueue_command(WorldState.CMD_DECRYPT_PROTOCOL, {"protocol_id": CampaignDirector.PROTO_INFORMANTS})
	ws.step(0.05)
	ctx.assert_true(ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_INFORMANTS), "Completing Layer 1 unlocks Layer 2 Informant Network decryption")

	# 2. 3-Act Escalation & 5 Distinct Campaign Endings
	# 2a) THE GLASS SILO (Low Suspicion, High Habitat, Low Unrest, minimal overrides/plays)
	var gws := WorldState.new(402)
	gws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false)
	gws.clock.total_cycles = 10
	gws.step(0.05)
	ctx.assert_eq(gws.campaign.current_act, 2, "Reaching Cycle 10 advances Campaign into Act II")
	gws.clock.total_cycles = 20
	gws.step(0.05)
	ctx.assert_eq(gws.campaign.current_act, 3, "Reaching Cycle 20 advances Campaign into Act III")
	ctx.assert_true(gws.campaign.get_wear_multiplier(gws) > 1.3, "Act III raises infrastructure wear multiplier cleanly")
	gws.habitat.habitat_integrity = 84.0
	gws.habitat.civil_unrest = 20.0
	gws.habitat.it_suspicion = 14.0
	gws.clock.total_cycles = 30
	gws.step(0.05)
	ctx.assert_eq(gws.habitat.outcome, HabitatSim.OUTCOME_VICTORY, "Surviving 30 Cycles triggers Campaign Victory")
	ctx.assert_eq(gws.campaign.ending_id, CampaignDirector.ENDING_GLASS_SILO, "Clean low-suspicion survival yields THE GLASS SILO ending")

	# 2b) THE UNSEEN HAND (Shadow Puppetmaster: low suspicion + Smoke & Mirrors plays)
	var uws := WorldState.new(403)
	uws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, true)
	uws.vault.completed_plays.append({"id": "scapegoat_cascade", "name": "The Scapegoat Cascade", "detail": "test", "cycle": "C10"})
	uws.vault.completed_plays.append({"id": "phantom_leak", "name": "The Phantom Leak", "detail": "test", "cycle": "C18"})
	uws.habitat.it_suspicion = 32.0
	uws.clock.total_cycles = 30
	uws.step(0.05)
	ctx.assert_eq(uws.campaign.ending_id, CampaignDirector.ENDING_UNSEEN_HAND, "Low-suspicion shadow plays yield THE UNSEEN HAND ending")

	# Seamless Continue Into Multi-Generational Endless Mode (with groomed Shadow -> Gen 2!)
	var sh_pick := int(uws.dwellers.find_shadow_candidates("discretion", 1)[0]["id"])
	uws.habitat.it_compute = 100.0
	uws.network.designate_it_shadow(uws, sh_pick)
	uws.network.it_shadow["readiness"] = 64.0
	uws.enqueue_command(WorldState.CMD_CONTINUE_ENDLESS, {})
	uws.step(0.05)
	ctx.assert_eq(uws.campaign.mode, CampaignDirector.MODE_ENDLESS, "Continue Into Endless switches mode cleanly to Endless")
	ctx.assert_eq(uws.habitat.outcome, HabitatSim.OUTCOME_ACTIVE, "Continue Into Endless resumes active simulation")
	ctx.assert_eq(int(uws.heads.player_director.get("generation", 0)), 2, "Groomed Shadow automatically steps into Generation 2 on Endless handoff")

	# 2c) IRON SPINE (High Suspicion / Heavy Overrides Victory)
	var iws := WorldState.new(404)
	iws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, true)
	iws.campaign.hard_overrides_used = 9
	iws.habitat.it_suspicion = 68.0
	iws.clock.total_cycles = 30
	iws.step(0.05)
	ctx.assert_eq(iws.campaign.ending_id, CampaignDirector.ENDING_IRON_SPINE, "Heavy overrides / high suspicion survival yields IRON SPINE ending")

	# 2d) PURGED FROM THE VAULT & DARK SILO Defeat Endings + Emergency Purge Recovery -> Cycle 30 Victory!
	var dws := WorldState.new(405)
	dws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, true)
	var emg_sh := int(dws.dwellers.find_shadow_candidates("discretion", 1)[0]["id"])
	dws.habitat.it_compute = 100.0
	dws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": emg_sh})
	dws.enqueue_command(WorldState.CMD_GRANT_VAULT_ACCESS, {})
	dws.step(0.05)
	dws.network.it_shadow["readiness"] = 68.0
	dws.habitat.it_suspicion = 92.0
	dws.habitat.outcome = HabitatSim.OUTCOME_PURGED
	dws.step(0.05)
	ctx.assert_eq(dws.campaign.ending_id, CampaignDirector.ENDING_PURGED, "OUTCOME_PURGED populates PURGED FROM THE VAULT post-mortem")

	# Reproduce emergency succession handover from Purge -> must clear ending_id and allow Cycle 30 Victory!
	dws.enqueue_command(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "purge_escape"})
	dws.step(0.05)
	ctx.assert_eq(dws.habitat.outcome, HabitatSim.OUTCOME_ACTIVE, "Emergency purge succession resumes active campaign cleanly")
	ctx.assert_eq(dws.campaign.ending_id, "", "Emergency purge succession clears stale purged_from_vault ending_id")
	ctx.assert_eq(int(dws.heads.player_director.get("generation", 0)), 2, "Emergency purge succession promotes Shadow to Generation 2")
	dws.habitat.habitat_integrity = 86.0
	dws.habitat.civil_unrest = 18.0
	dws.habitat.it_suspicion = 20.0
	dws.clock.total_cycles = 30
	dws.step(0.05)
	ctx.assert_eq(dws.habitat.outcome, HabitatSim.OUTCOME_VICTORY, "Campaign reaches Cycle 30 Victory cleanly after emergency purge succession")
	ctx.assert_true(dws.campaign.ending_id in [CampaignDirector.ENDING_GLASS_SILO, CampaignDirector.ENDING_UNSEEN_HAND, CampaignDirector.ENDING_IRON_SPINE], "Post-recovery victory awards a valid victory ending (%s)" % dws.campaign.ending_id)

	var cws := WorldState.new(4051)
	cws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, true)
	cws.habitat.outcome = HabitatSim.OUTCOME_COLLAPSE
	cws.step(0.05)
	ctx.assert_eq(cws.campaign.ending_id, CampaignDirector.ENDING_DARK_SILO, "OUTCOME_COLLAPSE populates DARK SILO post-mortem")

	# 3. Generational Population Aging & Replacement Stability (2 Silo Years = 24 Cycles)
	var ews := WorldState.new(406)
	ews.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true)
	# Age a few regular unflagged dwellers to 71 so Year 1 rollover triggers clean replacement
	var elders_seeded := 0
	for i in range(ews.dwellers.count):
		if ews.dwellers.role_flags[i] == DwellerStore.ROLE_NONE:
			ews.dwellers.ages[i] = 71
			elders_seeded += 1
			if elders_seeded >= 8:
				break
	ews.clock.total_cycles = 12
	ews.step(1.0)
	ctx.assert_eq(ews.dwellers.count, 800, "Population count remains strictly stable at 800 across generational replacement")
	ctx.assert_true(ews.campaign.births_total >= 8, "Retiring elders are replaced cleanly by young citizens (%d births)" % ews.campaign.births_total)

	# 4. Atomic Save/Load Across Silo Year Boundary (YR 143, CYCLE 02) + Damaged Save Rejection!
	var save_path := "user://saves/test_sprint4_roundtrip.json"
	var abs_save := ProjectSettings.globalize_path(save_path)
	DirAccess.remove_absolute(abs_save)
	DirAccess.remove_absolute(abs_save + ".bak")
	DirAccess.remove_absolute(abs_save + ".tmp")

	var orig := WorldState.new(4444)
	orig.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false)
	orig.habitat.it_compute = 100.0
	var s_pick := int(orig.dwellers.find_shadow_candidates("balanced", 1)[0]["id"])
	orig.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": s_pick})
	orig.enqueue_command(WorldState.CMD_DECRYPT_PROTOCOL, {"protocol_id": CampaignDirector.PROTO_WIRETAP})
	orig.step(0.05)
	orig.enqueue_command(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l01_council_gallery"})
	# Advance cleanly across Year 142 -> Year 143, Cycle 02!
	orig.clock.advance_sim_seconds(13.0 * orig.clock.seconds_per_cycle)
	for _k in range(12):
		orig.step_fixed(0.20)
	ctx.assert_eq(orig.clock.year, 143, "Clock crosses Silo year boundary cleanly into Year 143")
	ctx.assert_eq(orig.clock.cycle_in_year, 2, "Clock advances cleanly into Cycle 02 of Year 143")

	var saved_ok := SaveManager.save_to_file(orig, save_path)
	ctx.assert_true(saved_ok, "SaveManager atomically writes complete WorldState JSON snapshot cleanly")
	ctx.assert_true(not FileAccess.file_exists(save_path + ".tmp"), "Atomic save leaves no stray .tmp file behind")

	# Second save rotates prior valid snapshot into .bak cleanly
	var saved_ok_2 := SaveManager.save_to_file(orig, save_path)
	ctx.assert_true(saved_ok_2 and FileAccess.file_exists(save_path + ".bak"), "Second atomic save rotates prior snapshot to .bak safely")

	var loaded := WorldState.new(9999) # Intentionally different initial seed!
	loaded.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_ENDLESS, true)
	var loaded_ok := SaveManager.load_from_file(loaded, save_path)
	ctx.assert_true(loaded_ok, "SaveManager loads WorldState JSON snapshot cleanly")
	ctx.assert_eq(loaded.clock.year, 143, "Loaded snapshot restores exact Silo Year (143)")
	ctx.assert_eq(loaded.clock.cycle_in_year, 2, "Loaded snapshot restores exact Cycle-in-Year (2)")
	ctx.assert_eq(loaded.compute_state_signature(), orig.compute_state_signature(), "Immediate post-load state signature (incl. calendar) matches original bit-exact")

	# Advance BOTH original and loaded 25 more fixed ticks to prove 64-bit RNG & full state stay 100% locked!
	for _k in range(25):
		orig.step_fixed(0.20)
		loaded.step_fixed(0.20)
	ctx.assert_eq(loaded.compute_state_signature(), orig.compute_state_signature(), "Original and Loaded worlds remain bit-exact 25 ticks after mid-crisis reload!")

	# Reject damaged / incomplete Version-1 saves WITHOUT mutating live world or throwing OOB errors!
	var sig_before_bad := loaded.compute_state_signature()
	var bad_partial := {"save_version": 1, "dwellers": {"count": 800, "porter_count": 88}}
	var bad_ok := SaveManager.deserialize_world(loaded, bad_partial)
	ctx.assert_true(not bad_ok and not SaveManager.last_error.is_empty(), "Incomplete version-1 snapshot is cleanly rejected (%s)" % SaveManager.last_error)
	ctx.assert_eq(loaded.compute_state_signature(), sig_before_bad, "Rejected damaged save leaves live WorldState signature 100%% untouched")
	ctx.assert_eq(loaded.dwellers.names.size(), 800, "Rejected damaged save preserves intact 800-element DwellerStore arrays")

	var bad_len := SaveManager.serialize_world(loaded)
	(bad_len["dwellers"]["grievance"] as Array).resize(10)
	ctx.assert_true(not SaveManager.deserialize_world(loaded, bad_len), "Snapshot with truncated dweller array length is cleanly rejected")
	ctx.assert_eq(loaded.dwellers.grievance.size(), 800, "Truncated-array rejection leaves live DwellerStore grievance array intact")

	# Cleanup scratch save files
	DirAccess.remove_absolute(abs_save)
	DirAccess.remove_absolute(abs_save + ".bak")
	DirAccess.remove_absolute(abs_save + ".tmp")

	# 5. Fixed-Timestep Determinism Across Frame Rates (30 FPS vs 60 FPS) & Speeds (1x vs 4x)!
	var f30 := WorldState.new(5555)
	var f60 := WorldState.new(5555)
	var f4x := WorldState.new(5555)
	f30.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false)
	f60.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false)
	f4x.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false)
	f30.clock.set_speed(1.0)
	f60.clock.set_speed(1.0)
	f4x.clock.set_speed(4.0)
	for _i in range(120): # 4.0s at 30 FPS
		f30.step_fixed(1.0 / 30.0)
	for _i in range(240): # 4.0s at 60 FPS
		f60.step_fixed(1.0 / 60.0)
	for _i in range(60): # 1.0s at 60 FPS * 4x = 4.0s sim time
		f4x.step_fixed(1.0 / 60.0)
	ctx.assert_eq(f30.rng.get_state(), f60.rng.get_state(), "30 FPS and 60 FPS fixed-step runs produce identical 64-bit RNG state")
	ctx.assert_eq(f30.compute_state_signature(), f60.compute_state_signature(), "30 FPS and 60 FPS fixed-step runs produce identical state signatures")
	ctx.assert_eq(f4x.rng.get_state(), f60.rng.get_state(), "4x speed and 1x speed fixed-step runs produce identical 64-bit RNG state")
	ctx.assert_eq(f4x.compute_state_signature(), f60.compute_state_signature(), "4x speed and 1x speed fixed-step runs produce identical state signatures")

	# 6. Fresh-Start Multi-Seed Campaign Benchmark (Passive Decay vs. Ordinary-Command Victory!)
	var passive_res := _run_campaign_benchmark(1337, false, sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg)
	ctx.assert_true(int(passive_res["cycles"]) >= 10, "Passive Seed 1337 survives Act I without premature Cycle-1 collapse (ended C%d)" % int(passive_res["cycles"]))
	ctx.assert_eq(str(passive_res["ending"]), CampaignDirector.ENDING_DARK_SILO, "Passive Seed 1337 organically collapses in Act II-III without IT intervention")

	var active_res := _run_campaign_benchmark(1337, true, sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg)
	ctx.assert_eq(str(active_res["outcome"]), HabitatSim.OUTCOME_VICTORY, "Fresh-start Seed 1337 reaches Cycle 30 Victory using strictly ordinary CommandBus actions")
	ctx.assert_eq(str(active_res["ending"]), CampaignDirector.ENDING_UNSEEN_HAND, "Fresh-start Shadow strategy earns THE UNSEEN HAND cleanly without test state injection")

	ws.dispose()
	gws.dispose()
	uws.dispose()
	iws.dispose()
	dws.dispose()
	cws.dispose()
	ews.dispose()
	orig.dispose()
	loaded.dispose()
	f30.dispose()
	f60.dispose()
	f4x.dispose()


func _run_campaign_benchmark(
	seed_val: int,
	active_strategy: bool,
	sim_cfg: Dictionary,
	layout_cfg: Dictionary,
	bal_cfg: Dictionary,
	dept_cfg: Dictionary,
	chains_cfg: Dictionary,
	camp_cfg: Dictionary
) -> Dictionary:
	var ws := WorldState.new(seed_val)
	ws.load_configs(sim_cfg, layout_cfg, bal_cfg, dept_cfg, chains_cfg, camp_cfg, CampaignDirector.MODE_CAMPAIGN, false)
	ws.clock.set_speed(4.0)
	var ticks := 0
	while ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and ws.clock.total_cycles < 30 and ticks < 4000:
		if active_strategy and ticks % 8 == 0:
			_drive_ordinary_player_commands(ws)
		ws.step_fixed(0.25)
		ticks += 1
	var out := {
		"cycles": ws.clock.total_cycles,
		"outcome": ws.habitat.outcome,
		"ending": ws.campaign.ending_id,
	}
	ws.dispose()
	return out


func _drive_ordinary_player_commands(ws: WorldState) -> void:
	var cmp := ws.habitat.it_compute
	if ws.clock.total_cycles >= 10 and ws.habitat.porter_bias != HabitatSim.BIAS_A and cmp >= 12.0:
		ws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_A})
		return
	if ws.network.it_shadow.is_empty() and cmp >= 16.0:
		var cands := ws.dwellers.find_shadow_candidates("discretion", 1)
		if not cands.is_empty():
			ws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": int(cands[0]["id"])})
			return
	if not ws.network.it_shadow.is_empty() and not bool(ws.network.it_shadow.get("vault_access", false)) and cmp >= 18.0:
		ws.enqueue_command(WorldState.CMD_GRANT_VAULT_ACCESS, {})
		return
	if not ws.network.it_shadow.is_empty() and ws.habitat.it_suspicion > 30.0 and str(ws.network.it_shadow.get("task", "")) != ShadowNetwork.TASK_FIELD:
		ws.enqueue_command(WorldState.CMD_SET_SHADOW_TASK, {"task": ShadowNetwork.TASK_FIELD})
		return
	for pid in [
		CampaignDirector.PROTO_WIRETAP,
		CampaignDirector.PROTO_SPOOF,
		CampaignDirector.PROTO_INFORMANTS,
		CampaignDirector.PROTO_RIGGING,
		CampaignDirector.PROTO_BLACKMAIL,
	]:
		if not ws.campaign.is_protocol_unlocked(pid) and ws.campaign.can_decrypt_protocol(ws, pid):
			ws.enqueue_command(WorldState.CMD_DECRYPT_PROTOCOL, {"protocol_id": pid})
			return
	if not ws.vault.active_topside_dilemma.is_empty():
		if ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_RIGGING) and cmp >= 18.0:
			ws.enqueue_command(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "spin"})
			return
		elif cmp >= 14.0:
			ws.enqueue_command(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "filter"})
			return
	if not ws.network.agitators.is_empty() and cmp >= 20.0:
		var ag_id: int = int(ws.network.agitators.keys()[0])
		ws.enqueue_command(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": ag_id, "action": "coopt"})
		return
	if ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF) and cmp >= 24.0:
		for rid in ws.vault.strike_rooms.keys():
			ws.enqueue_command(WorldState.CMD_SPOOF_FAKE_HAZARD, {"room_id": str(rid)})
			return
	# Execute one genuine Wiretap -> Leak Scapegoat Cascade play through ordinary commands!
	if ws.vault.completed_plays.is_empty():
		if ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_WIRETAP) and ws.vault.wiretaps.is_empty() and ws.vault.get_active_dossier_count() == 0 and cmp >= 20.0 and ws.habitat.it_suspicion < 35.0:
			ws.enqueue_command(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l01_council_gallery"})
			return
		if ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_BLACKMAIL) and ws.vault.get_active_dossier_count() > 0 and cmp >= 16.0:
			for d in ws.vault.dossiers:
				if str(d.get("status", "")) == "active":
					ws.enqueue_command(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": int(d["id"]), "action": "leak"})
					return
	if not ws.vault.relics.is_empty():
		var rid_rel := int(ws.vault.relics[0]["id"])
		if ws.habitat.it_suspicion >= 26.0 and cmp >= 8.0:
			ws.enqueue_command(WorldState.CMD_RELIC_ACTION, {"relic_id": rid_rel, "action": "suppress"})
			return
		elif ws.habitat.civil_unrest >= 26.0:
			ws.enqueue_command(WorldState.CMD_RELIC_ACTION, {"relic_id": rid_rel, "action": "barter"})
			return


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}
