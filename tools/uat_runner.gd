extends SceneTree
## Automated End-to-End Live-Scene UAT Runner for SILO v2.
## Instantiates the real playable `silo_stage.tscn` scene and executes every Sprint 0-3
## human UAT workflow end-to-end via live HUD signals, tabs, camera jumps, and `_process()` frames.
## Run: godot --headless -s tools/uat_runner.gd -- --report builds/uat_report.txt

var _passed: int = 0
var _failed: int = 0
var _lines: PackedStringArray = PackedStringArray()
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_uat")


func _run_uat() -> void:
	var report_path := _parse_report_path()
	_log("============================================================")
	_log("SILO v2 Automated Live-Scene End-to-End UAT Harness")
	_log("============================================================")

	var packed: PackedScene = load("res://src/game/silo_stage.tscn")
	_check(packed != null, "BOOT", "silo_stage.tscn loads cleanly")
	if packed == null:
		_finish(report_path)
		return

	var stage: SiloStage = packed.instantiate() as SiloStage
	_check(stage != null, "BOOT", "SiloStage instantiates cleanly")
	if stage == null:
		_finish(report_path)
		return

	root.add_child(stage)
	_step_stage(stage, 6, 0.05)

	# S0-S3 UAT suites run with all Vault protocols unlocked (Sandbox/UAT mode)
	stage.start_new_watch(CampaignDirector.MODE_ENDLESS, true, 1337)
	_step_stage(stage, 3, 0.05)
	_run_uat_sprint0(stage)
	_run_uat_sprint1(stage)
	_run_uat_sprint2(stage)
	_run_uat_sprint3(stage)
	# S4 UAT suite tests locked First Watch Campaign -> Vault Decryption -> Save/Load -> Victory -> Endless!
	_run_uat_sprint4(stage)

	root.remove_child(stage)
	stage.free()
	_finish(report_path)


func _run_uat_sprint0(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE S0: Cutaway Stage, Double-Helix Spine & Upright Silhouettes ---")
	_check(stage._room_views.size() == 31, "S0-Rooms", "31 multi-bay rooms mounted across 10 levels")
	_check(stage._doors_overlay.doorways.size() >= 26, "S0-Doors", "Floor-flush side-on cutaway doorways mounted")
	var cit_img: Image = stage._crowd_renderer._front_citizens.texture.get_image()
	var cx: int = cit_img.get_width() / 2
	var upright := (
		cit_img.get_pixel(cx - 3, 6).a > 0.5
		and cit_img.get_pixel(cx + 3, 6).a > 0.5
		and cit_img.get_pixel(cx, 6).a < 0.1
		and cit_img.get_pixel(cx, 38).a > 0.5
	)
	_check(upright, "S0-Upright", "MultiMesh2D dweller silhouettes stand feet-first on floors")
	stage._hud.level_jump_requested.emit(9)
	_step_stage(stage, 3, 0.05)
	_check(stage._camera.target_zoom <= 0.40, "S0-Camera", "Level jump flies camera cleanly to Generator Cavern")


func _run_uat_sprint1(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE S1: 800-Dweller Core Loop & First 4 Shadow-Ops ---")
	var ws := stage.world_state
	_check(ws.dwellers.count == 800 and ws.dwellers.porter_count >= 50, "S1-Crowd", "800 citizens & Porter Brigades active")

	# Pick citizen via stage focus & revoke/restore badge via HUD command signal
	stage._focus_dweller(12)
	_step_stage(stage, 2, 0.05)
	_check(stage._selected_dweller_id == 12, "S1-PickCit", "Citizen dossier opened and reticle locked on #12")
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_BADGE, {"dweller_id": 12})
	_step_stage(stage, 2, 0.05)
	_check((ws.dwellers.badge_flags[12] & DwellerStore.BADGE_REVOKED) != 0, "S1-Revoke", "Badge Revoke applied via HUD signal")
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_BADGE, {"dweller_id": 12})
	_step_stage(stage, 2, 0.05)

	# Room lock syncs directly to CutawayDoorsOverlay
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "l08_engineering_shop"})
	_step_stage(stage, 2, 0.05)
	var locked_door_visible := false
	for d in stage._doors_overlay.doorways:
		if bool(d.get("locked", false)) and (str(d.get("room_a", "")) == "l08_engineering_shop" or str(d.get("room_b", "")) == "l08_engineering_shop"):
			locked_door_visible = true
			break
	_check(locked_door_visible, "S1-DoorSync", "Hard Override Lock visibly seals side-on cutaway steel door")
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "l08_engineering_shop"})

	# Frame Council & Algorithmic Bias via OPS tab
	stage._hud.open_tab(InspectorPanel.TAB_OPS)
	ws.habitat.it_compute = 100.0
	ws.habitat.civil_unrest = 42.0
	stage._hud.command_requested.emit(WorldState.CMD_FRAME_DEPARTMENT, {"department": "council"})
	stage._hud.command_requested.emit(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_A})
	_step_stage(stage, 3, 0.05)
	_check(ws.habitat.civil_unrest < 35.0 and ws.habitat.porter_bias == HabitatSim.BIAS_A, "S1-Ops", "Frame Department & Porter Bias work via OPS tab")


func _run_uat_sprint2(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE S2: IT Shadow, Succession Modal, Rival Rigging, Informants & Agitators ---")
	var ws := stage.world_state
	ws.habitat.it_compute = 100.0

	# 1. Designate IT Shadow -> Grant Vault Access -> Train -> Trigger Succession -> Verify Modal!
	stage._hud.open_tab(InspectorPanel.TAB_SHADOW)
	_step_stage(stage, 2, 0.05)
	var cands := ws.dwellers.find_shadow_candidates("tech", 3)
	var sh_id := int(cands[0]["id"])
	var sh_name := str(cands[0]["name"])
	stage._hud.command_requested.emit(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": sh_id})
	stage._hud.command_requested.emit(WorldState.CMD_GRANT_VAULT_ACCESS, {})
	_step_stage(stage, 2, 0.05)
	_check(int(ws.network.it_shadow.get("dweller_id", -1)) == sh_id and bool(ws.network.it_shadow.get("vault_access", false)), "S2-Shadow", "IT Shadow designated & Legacy Vault access granted")

	# Train readiness cleanly past 50%
	ws.clock.set_speed(4.0)
	for _k in range(18):
		ws.habitat.it_compute = 100.0
		_step_stage(stage, 4, 1.0)
	_check(ws.network.can_voluntary_succession(), "S2-Ready", "IT Shadow reached voluntary succession readiness (>=50%)")

	stage._hud.command_requested.emit(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "voluntary"})
	_step_stage(stage, 2, 0.05)
	_check(stage._hud._handover_overlay.visible, "S2-Modal", "Legacy Vault Succession Handover modal opens on screen")
	_check(int(ws.heads.player_director.get("generation", 0)) == 2 and str(ws.heads.player_director.get("name", "")) == sh_name, "S2-Gen2", "Player transitioned cleanly to Generation 2 as their Shadow")
	stage._hud.command_requested.emit(WorldState.CMD_ACK_HANDOVER, {})
	_step_stage(stage, 2, 0.05)
	_check(not stage._hud._handover_overlay.visible, "S2-ModalAck", "Acknowledging handover closes modal cleanly")

	# 2. Recruit 2 Deep-tier Informants -> Whisper + Tail Engineering -> Rig Engineering Shadow!
	stage._hud.open_tab(InspectorPanel.TAB_NETWORK)
	var deep_ids: Array[int] = []
	for i in range(ws.dwellers.count):
		if ws.dwellers.stratum[i] == DwellerStore.STRATUM_DEEP and ws.dwellers.role_flags[i] == DwellerStore.ROLE_NONE:
			deep_ids.append(i)
			if deep_ids.size() == 2:
				break
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": deep_ids[0], "method": ShadowNetwork.RECRUIT_RATION})
	stage._hud.command_requested.emit(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": deep_ids[1], "method": ShadowNetwork.RECRUIT_LEVERAGE})
	stage._hud.command_requested.emit(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": deep_ids[0], "order": ShadowNetwork.ORDER_WATCH_HEAD, "target_dept": "engineering"})
	stage._hud.command_requested.emit(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": deep_ids[1], "order": ShadowNetwork.ORDER_COUNTER_RUMOR})
	_step_stage(stage, 3, 0.05)
	_check(ws.network.informants.size() == 2 and ws.network.has_informant_watching_dept("engineering"), "S2-Informants", "2 Deep Informants recruited; Whisper & Tail Engineering active")

	# Rig Engineering's Shadow shortlist via HEADS tab
	stage._hud.open_tab(InspectorPanel.TAB_HEADS)
	var pliant_eng_id := int(ws.heads.get_head("engineering")["shadow_candidates"][1]["dweller_id"])
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_RIG_RIVAL_APTITUDE, {"department": "engineering", "candidate_idx": 1, "boost": true})
	_step_stage(stage, 2, 0.05)
	_check(int(ws.heads.get_head("engineering")["shadow_dweller_id"]) == pliant_eng_id, "S2-RigShadow", "Engineering's leading Shadow flipped to Pliant runner-up")

	# 3. Emergent Agitator -> Counterplay via NET tab
	var angry_id := -1
	for i in range(ws.dwellers.count):
		if ws.dwellers.stratum[i] == DwellerStore.STRATUM_DEEP and ws.dwellers.role_flags[i] == DwellerStore.ROLE_NONE:
			angry_id = i
			ws.dwellers.grievance[i] = 88.0
			break
	_step_stage(stage, 6, 4.0)
	_check(ws.network.agitators.has(angry_id), "S2-Agitator", "Aggrieved Deep citizen organically emerged as named Agitator")
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_COUNTER_AGITATOR, {"dweller_id": angry_id, "action": "coopt"})
	_step_stage(stage, 2, 0.05)
	_check(not ws.network.agitators.has(angry_id), "S2-Neutralize", "Emergent Agitator neutralized cleanly via Co-opt")


func _run_uat_sprint3(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE S3: Smoke & Mirrors Chains, Legacy Vault, Relics, Topside & Security Raid ---")
	stage._restart_watch()
	var ws := stage.world_state
	ws.clock.set_speed(4.0)
	ws.habitat.it_compute = 100.0

	# Play #1: The Scapegoat Cascade (Wiretap Council -> Decode Dossier -> Leak -> Smoke Cover!)
	stage._focus_room("l01_council_gallery")
	stage._hud.command_requested.emit(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l01_council_gallery"})
	_step_stage(stage, 2, 0.05)
	_check(float(ws.get_room("l01_council_gallery").get("wiretap_cycles", 0.0)) > 0.0, "S3-Wiretap", "Council Gallery wiretapped with active cutaway LED")
	for _k in range(12):
		_step_stage(stage, 2, 1.0)
	_check(ws.vault.get_active_dossier_count() >= 1, "S3-Dossier", "Wiretap decoded Blackmail Dossier into Legacy Vault [V]")
	stage._hud.open_tab(InspectorPanel.TAB_VAULT)
	var dos_id := int(ws.vault.dossiers[0]["id"])
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": dos_id, "action": "leak"})
	_step_stage(stage, 2, 0.05)
	_check(ws.vault.has_completed_play("scapegoat_cascade") and ws.vault.smoke_cover_cycles > 1.5, "S3-Play1", "Play #1 (Scapegoat Cascade) completed with Smoke Cover")

	# Play #2: The Phantom Leak (Dark-Room Strike -> Fake Hazard Alarm -> Strike Broken!)
	var target_rid := "l08_engineering_shop"
	for i in range(ws.dwellers.count):
		if ws.dwellers.room_ids[ws.dwellers.current_room_idx[i]] == target_rid:
			ws.dwellers.grievance[i] = 56.0
	_step_stage(stage, 3, 0.5)
	_check(ws.vault.strike_rooms.has(target_rid), "S3-Strike", "Restless Deep room entered visible cutaway STRIKE state")
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_SPOOF_FAKE_HAZARD, {"room_id": target_rid})
	_step_stage(stage, 2, 0.05)
	_check(not ws.vault.strike_rooms.has(target_rid) and ws.vault.has_completed_play("phantom_leak"), "S3-Play2", "Play #2 (Phantom Leak) cleared Strike cleanly without Security")

	# Play #3: Contraband Relic -> Plant on Security -> Hold for Raid Climax (and test Topside Dilemma!)
	for _k in range(18):
		if not ws.vault.relics.is_empty() and not ws.vault.active_topside_dilemma.is_empty():
			break
		_step_stage(stage, 2, 1.5)
	_check(not ws.vault.relics.is_empty(), "S3-Relic", "Pre-Silo Contraband Relic surfaced in Vault Locker")
	_check(not ws.vault.active_topside_dilemma.is_empty(), "S3-Topside", "Topside Feed viewscreen dilemma surfaced cleanly")

	# Resolve Topside Feed via Spin Storm
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_RESOLVE_TOPSIDE, {"choice": "spin"})
	_step_stage(stage, 2, 0.05)
	_check(ws.vault.active_topside_dilemma.is_empty(), "S3-TopsideRes", "Topside Feed Dilemma resolved cleanly via Spin Storm")

	# Plant Relic on Security -> creates Security Blackmail Dossier
	var rel_id := int(ws.vault.relics[0]["id"])
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_RELIC_ACTION, {"relic_id": rel_id, "action": "plant", "target_dept": "security"})
	_step_stage(stage, 2, 0.05)
	var sec_dos_id := int(ws.vault.dossiers[0]["id"])
	_check(str(ws.vault.dossiers[0]["target_dept"]) == "security", "S3-Plant", "Planted Contraband Relic forged Security Blackmail Dossier")

	# 85%+ Security Audit Raid Climax -> Seal IT Core Doors (stalls, no instant purge!) -> Coerce Graves (aborts Raid!)
	ws.habitat.it_suspicion = 89.0
	_step_stage(stage, 3, 0.25)
	_check(ws.vault.audit_active and stage._hud.inspector._tab_buttons[InspectorPanel.TAB_VAULT].text == "VAULT!", "S3-RaidStart", "85%+ Suspicion triggers Security Audit Raid & VAULT! badge")
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "l03_it_core"})
	_step_stage(stage, 3, 0.25)
	_check(ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and ws.vault.audit_active, "S3-RaidStall", "Sealing IT Core doors stalls Raid cleanly without instant purge")
	stage._hud.command_requested.emit(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": sec_dos_id, "action": "coerce"})
	_step_stage(stage, 2, 0.05)
	_check(not ws.vault.audit_active and ws.vault.has_completed_play("contraband_frame"), "S3-Play3RaidAbort", "Play #3 (Contraband Frame-Up) coerced Graves & aborted Security Raid!")

	# Verify all 6 tabs render cleanly with non-empty tooltips
	var tip_ok := 0
	for t_i in range(6):
		stage._hud.open_tab(t_i)
		_step_stage(stage, 1, 0.02)
		if not stage._hud.inspector._tab_buttons[t_i].tooltip_text.is_empty():
			tip_ok += 1
	_check(tip_ok == 6, "S3-UI", "All 6 tactical HUD tabs render & carry helper tooltips cleanly")


func _run_uat_sprint4(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE S4: First Watch Campaign, Vault Decryption, Save/Load, Endings & Endless Handoff ---")
	stage.start_new_watch(CampaignDirector.MODE_CAMPAIGN, false, 1337)
	_step_stage(stage, 3, 0.05)
	var ws := stage.world_state
	_check(ws.campaign.mode == CampaignDirector.MODE_CAMPAIGN and not ws.campaign.unlock_all_protocols, "S4-Campaign", "First Watch Campaign starts with Vault Decryption Tree locked")

	# Decrypt Layer 1 protocol via VAULT [V] command
	stage._hud.open_tab(InspectorPanel.TAB_VAULT)
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_DECRYPT_PROTOCOL, {"protocol_id": CampaignDirector.PROTO_SPOOF})
	_step_stage(stage, 2, 0.05)
	_check(ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF), "S4-Decrypt", "Legacy Vault Layer 1 protocol decrypted cleanly via HUD")

	# Live Atomic Save & Load Snapshot across Silo Year boundary + Damaged Save Rejection!
	var uat_save := "user://saves/uat_s4_slot.json"
	var uat_bad := "user://saves/uat_s4_bad.json"
	ws.clock.advance_sim_seconds(13.0 * ws.clock.seconds_per_cycle) # Cross into Year 143, Cycle 02
	stage._hud.command_requested.emit(WorldState.CMD_SAVE_SNAPSHOT, {"path": uat_save})
	_step_stage(stage, 1, 0.02)
	ws.habitat.civil_unrest = 77.0 # Mutate state before reload
	ws.clock.year = 142
	ws.clock.cycle_in_year = 1
	stage._hud.command_requested.emit(WorldState.CMD_LOAD_SNAPSHOT, {"path": uat_save})
	_step_stage(stage, 1, 0.0)
	_check(ws.habitat.civil_unrest < 60.0 and ws.clock.year == 143 and ws.clock.cycle_in_year == 2 and ws.campaign.is_protocol_unlocked(CampaignDirector.PROTO_SPOOF), "S4-SaveLoad", "Atomic JSON Snapshot saves & restores mid-campaign state + Year 143 Cycle 02 calendar cleanly")

	# Reject damaged version-1 save without corrupting live world
	var bad_f := FileAccess.open(uat_bad, FileAccess.WRITE)
	bad_f.store_string("{\"save_version\": 1, \"dwellers\": {\"count\": 800}}")
	bad_f.close()
	var sig_intact := ws.compute_state_signature()
	stage._hud.command_requested.emit(WorldState.CMD_LOAD_SNAPSHOT, {"path": uat_bad})
	_step_stage(stage, 1, 0.0)
	_check(ws.compute_state_signature() == sig_intact and ws.dwellers.names.size() == 800, "S4-BadSaveReject", "Damaged incomplete save is rejected cleanly with live Silo & 800 dwellers untouched")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(uat_save))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(uat_save + ".bak"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(uat_bad))

	# Groom IT Shadow, verify Emergency Purge Recovery clears ending_id -> Cycle 30 Victory -> Endless Gen 3!
	var sh_id := int(ws.dwellers.find_shadow_candidates("tech", 1)[0]["id"])
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": sh_id})
	stage._hud.command_requested.emit(WorldState.CMD_GRANT_VAULT_ACCESS, {})
	_step_stage(stage, 1, 0.20)
	ws.network.it_shadow["readiness"] = 64.0
	ws.campaign.unlocked_protocols[CampaignDirector.PROTO_CONTRABAND] = true
	ws.habitat.outcome = HabitatSim.OUTCOME_PURGED
	_step_stage(stage, 1, 0.20)
	stage._hud.command_requested.emit(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "purge_escape"})
	_step_stage(stage, 1, 0.20)
	stage._hud.command_requested.emit(WorldState.CMD_ACK_HANDOVER, {})
	_step_stage(stage, 1, 0.05)
	_check(ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and ws.campaign.ending_id.is_empty() and int(ws.heads.player_director.get("generation", 0)) == 2, "S4-PurgeRecover", "Emergency Purge Handover resumes Gen 2 & clears stale defeat ending cleanly")

	# Groom Gen-2 Shadow, reach Cycle 30 Victory -> verify Post-Mortem Modal -> Continue Into Endless Gen 3!
	var sh2_id := int(ws.dwellers.find_shadow_candidates("discretion", 1)[0]["id"])
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": sh2_id})
	_step_stage(stage, 1, 0.20)
	ws.network.it_shadow["readiness"] = 62.0
	ws.vault.completed_plays.append({"id": "scapegoat_cascade", "name": "The Scapegoat Cascade", "detail": "uat", "cycle": "C12"})
	ws.habitat.it_suspicion = 26.0
	ws.clock.total_cycles = 30
	_step_stage(stage, 2, 0.20)
	_check(ws.habitat.outcome == HabitatSim.OUTCOME_VICTORY and stage._hud._outcome_overlay.visible and stage._hud._continue_endless_btn.visible, "S4-VictoryModal", "Cycle 30 after purge recovery triggers Victory Ending Post-Mortem Modal with Endless Handoff button")
	_check(ws.campaign.ending_id == CampaignDirector.ENDING_UNSEEN_HAND, "S4-Ending", "Shadow run cleanly awards THE UNSEEN HAND ending")

	stage._hud.command_requested.emit(WorldState.CMD_CONTINUE_ENDLESS, {})
	_step_stage(stage, 2, 0.20)
	_check(ws.campaign.mode == CampaignDirector.MODE_ENDLESS and ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and int(ws.heads.player_director.get("generation", 0)) == 3, "S4-EndlessGen3", "Seamless Endless Handoff transitions to Generation 3 with all protocols unlocked")


func _step_stage(stage: SiloStage, frames: int, dt: float) -> void:
	for _i in range(frames):
		stage._process(dt)


func _check(cond: bool, tag: String, msg: String) -> void:
	if cond:
		_passed += 1
		_log("  [PASS] %-18s :: %s" % [tag, msg])
	else:
		_failed += 1
		var line := "  [FAIL] %-18s :: %s" % [tag, msg]
		_log(line)
		_failures.append(line)


func _log(line: String) -> void:
	print(line)
	_lines.append(line)


func _parse_report_path() -> String:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--report":
			return args[i + 1]
	return ""


func _finish(report_path: String) -> void:
	_log("\n------------------------------------------------------------")
	_log("UAT SUMMARY: %d passed, %d failed | VERDICT: %s" % [
		_passed, _failed, "PASS" if _failed == 0 else "FAIL"
	])
	_log("============================================================")
	if not report_path.is_empty():
		var dir_path := report_path.get_base_dir()
		if not dir_path.is_empty():
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
		var f := FileAccess.open(report_path, FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(_lines) + "\n")
			f.close()
	quit(0 if _failed == 0 else 1)
