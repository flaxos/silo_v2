extends SceneTree
## Automated End-to-End Live-Scene UAT Runner for SILO v2.
## Instantiates the real playable `silo_stage.tscn` scene and executes every Sprint 0-3
## human UAT workflow end-to-end via live HUD signals, tabs, camera jumps, and `_process()` frames.
## Run: godot --headless -s tools/uat_runner.gd -- --report builds/uat_report.txt

var _passed: int = 0
var _failed: int = 0
var _lines: PackedStringArray = PackedStringArray()
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run_uat")


func _run_uat() -> void:
	await process_frame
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
	# S5 UAT suite tests Sprint 5 Vertical Slice (Contested Spare-Parts Shipment, Blind Spots & Multi-Channel Evidence)!
	await _run_uat_sprint5(stage)
	# S5B UAT suite tests Sprint 5B Multi-Front Day Job, Spine Logistics, Tier Breakers & Counter-Espionage!
	await _run_uat_sprint5b(stage)
	# S6 UAT suite tests Sprint 6 Scenario Presets/Seed, Shadow Perks/Betrayal, Baggage Cold Cases, Coalitions & Mole Stings!
	await _run_uat_sprint6(stage)
	# S7A UAT suite tests Pictogram Icons, Cutaway Brightness Lift, Touch >=48px Scaling, De-Abbreviated UI & IT Systems Monitor!
	await _run_uat_sprint7a(stage)
	# S7B UAT suite tests Strategic Cutaway Lenses, Command Palette, Progressive Disclosure, Smart Auto-Pause & Named/Rolling Saves!
	await _run_uat_sprint7b(stage)
	# S8 UAT suite tests Art Pack 2 rooms/portraits/decals, reactive FX, cable pulses, slam shake/shockwaves, haze & crowd tells!
	await _run_uat_sprint8(stage)
	# S9 UAT suite tests mid-crisis save parity, simultaneous 5-Head retirements, interim succession, 0% power/100% unrest recovery, mid-op arrest & 1,200-dweller perf!
	await _run_uat_sprint9(stage)

	root.remove_child(stage)
	stage.free()

	# V3-1 UAT suite mounts live runtime SiloWorkbench on Sub-Sector 06, exercises visual authoring, TEST RUN fault cascade & recovery!
	await _run_uat_v3_1()
	# V3-2 UAT suite boots vertical_slice_stage.tscn on Seed 6001 as BOTH Chief Engineer and Head of IT (Human Fun Gate #1 automation)!
	await _run_uat_v3_2()
	# V3-3 UAT suite tests physical Porter Spine cargo hauls, CrowdRenderer cargo badges, Save v2 mid-haul reload, Observer AI & plain-English UI!
	await _run_uat_v3_3()
	# V3-4 UAT suite mounts full 31-room canonical SILO-09 systemic campaign, verifies Ticket #01, Standing Policies, Guided Banner & Touch/Fonts!
	await _run_uat_v3_4()
	# V3-5 UAT suite exercises ScenarioEditor drawer inside SiloWorkbench, Style-A Component Workbench artwork, and 12-room Cold Reserve Zero-Code Proof!
	await _run_uat_v3_5()
	# V3-6 UAT suite exercises player-facing Silo Architect Mode, 1x-20x Observer Survival Lab, Multi-Seed Compare & Checkpoint-Forked Role Entry (Human Fun Gate #2)!
	await _run_uat_v3_6()
	# V3-7 UAT suite exercises FluidNetworkSim Water Pressure Graph, RoomAtmosphere Thermal/O2 Zones & Playable Role #3 Quartermaster on Hydro-Thermal Depot 07!
	await _run_uat_v3_7()
	# V3-8 UAT suite verifies Cutaway-First Contextual Onboarding Hints (Desktop & Touch >=48px, GOT IT / SKIP ALL / Re-enable) on Live Stage & Silo Architect!
	await _run_uat_v3_8()
	# V3-9 UAT suite verifies Live-Cutaway TitleStage, pure diegetic Top Bar, Pause Menu, Unified DirectiveCard, Tabbed Console & Epistemic Cutaway Pins!
	await _run_uat_v3_9()
	# V3-10 UAT suite runs the full 3-Act Interactive Teaching Tutorial live across Sub-Sector 06 (Engineer & IT) and Hydro-Thermal Depot 07 (Quartermaster)!
	await _run_uat_v3_10()
	# V3-11 UAT suite verifies QM Reserve Quota live UI, Left-Drag pan, Multi-Fault Cutaway Pins & Systemic Outcome / Endless Modal!
	await _run_uat_v3_11()
	# V3-12 UAT suite verifies timed Workbench Swap UI & 3D-lite cutaway badge, Standing Policy Fatigue, Contactor Lockout override & Scrap-Backed Foundry!
	await _run_uat_v3_12()
	# V3-13 UAT suite verifies Head of IT live Cutaway Wiretap/DoorLock/Spoof overrides, SYSTEMS trust UI, Picker card clicks & Workbench alignment!
	await _run_uat_v3_13()
	# V3-14 UAT suite verifies unified 26-machine SILO-09 with playable Quartermaster Role #3, Water/Heat lenses, Bottler & Deep Lathe!
	await _run_uat_v3_14()
	# V3-15 UAT suite verifies mobile touch ergonomics at 1.25x scale (zoom-aware hitboxes, non-clipping RoleSlicePanel/Workbench, non-keyboard labels)!
	await _run_uat_v3_15()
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

	# Verify all 7 tabs render cleanly with non-empty tooltips
	var tip_ok := 0
	for t_i in range(7):
		stage._hud.open_tab(t_i)
		_step_stage(stage, 1, 0.02)
		if not stage._hud.inspector._tab_buttons[t_i].tooltip_text.is_empty():
			tip_ok += 1
	_check(tip_ok == 7, "S3-UI", "All 7 tactical HUD tabs render & carry helper tooltips cleanly")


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
	stage._hud.open_tab(InspectorPanel.TAB_SHADOW)
	_step_stage(stage, 2, 0.05)
	var sh_log_box := stage._hud.inspector._shadow_tab._log_box
	_check(
		ws.network.vault_handover_log.size() >= 1
		and not ws.network.vault_handover_log[0].is_empty()
		and sh_log_box.get_child_count() >= 2,
		"S4-HandoverLog",
		"SHAD tab renders populated Vault Handover Archive cleanly after CMD_ACK_HANDOVER"
	)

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


func _run_uat_sprint5(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE S5: Contested Spare-Parts Vertical Slice, Blind Spots & Multi-Channel Evidence ---")
	stage.start_new_watch(CampaignDirector.MODE_CAMPAIGN, false, 1337)
	stage._focus_room("l06_water_reservoir_tanks")
	stage._hud.open_tab(InspectorPanel.TAB_INSPECT)
	_step_stage(stage, 2, 0.05)
	await process_frame
	var ws := stage.world_state

	_check(stage._hud._opening_prompt_panel.visible and str(ws.it_ops.active_incident.get("state", "")) == ITOperations.STATE_ACTIVE, "S5-OpenPrompt", "Cycle-1 Opening Prompt & Ticket #01 surface immediately on Campaign start")
	_check(not ws.it_ops.has_room_visual_feed(ws, "l06_water_reservoir_tanks") and stage._hud.inspector._ins_stats.text.find("UNVERIFIED") != -1, "S5-BlindSpot", "L06 starts in readable CCTV blind spot with redacted telemetry & sensor trend")

	# S5-Typography: >=12px body/buttons/tabs, >=14px section headers across HUD + all 7 tabs, and 1600px top-bar bounds
	var font_audit := {"min_font": 999, "min_hdr": 999, "hdr_count": 0, "bad": []}
	for tab_idx in range(7):
		stage._hud.open_tab(tab_idx)
		_step_stage(stage, 1, 0.02)
		_audit_ui_fonts(stage._hud, font_audit)
	await process_frame
	var top_panel: PanelContainer = stage._hud.get_child(0).get_child(0) as PanelContainer
	var console_btn: Button = _find_button_by_text(top_panel, "CONSOLE [Tab]")
	var fps_lbl: Label = stage._hud._fps_label
	_check(
		font_audit["bad"].is_empty()
		and int(font_audit["min_font"]) >= 12
		and int(font_audit["hdr_count"]) >= 10
		and int(font_audit["min_hdr"]) >= 14
		and top_panel.size.x <= 1600.0
		and fps_lbl.get_global_rect().end.x <= 1600.0
		and console_btn != null
		and console_btn.get_global_rect().end.x <= 1600.0,
		"S5-Typography",
		"HUD & all 7 tabs enforce >=12px body / >=14px headers with top bar, CONSOLE [Tab] & FPS inside 1600px"
	)

	# S5-SemanticColors (L06 cutaway + INSP blind spot)
	stage._focus_room("l06_water_reservoir_tanks")
	stage._hud.open_tab(InspectorPanel.TAB_INSPECT)
	_step_stage(stage, 1, 0.02)
	var insp_status_txt := stage._hud.inspector._inspect_tab._ins_status_rt.text
	var insp_stats_txt := stage._hud.inspector._ins_stats.text
	var l06_rv: RoomBayView = stage._room_views["l06_water_reservoir_tanks"]
	var l06_cutaway_red: bool = (
		l06_rv != null
		and not l06_rv._cctv_online
		and SiloUITheme.COL_CUTAWAY_CRIT.r > 0.9
		and SiloUITheme.COL_CUTAWAY_CRIT.g < 0.3
	)
	var insp_semantic_ok := (
		insp_status_txt.find(SiloUITheme.HEX_CRIT) != -1 and insp_status_txt.find("BLIND SPOT (CCTV OFFLINE)") != -1
		and insp_status_txt.find(SiloUITheme.HEX_OK) != -1 and insp_status_txt.find("POWERED") != -1 and insp_status_txt.find("OPEN") != -1
		and insp_stats_txt.find(SiloUITheme.HEX_CRIT) != -1 and insp_stats_txt.find("[NO CCTV SIGNAL]") != -1 and insp_stats_txt.find("[REDACTED]") != -1
		and insp_stats_txt.find(SiloUITheme.HEX_MUTED) != -1
	)

	# Open Desk [T]: verify pre-check Provenance, 3-Column Comparison, Plain Copy, then Evidence Check -> post-check Provenance!
	stage._open_desk_incident("l06_water_reservoir_tanks")
	_step_stage(stage, 2, 0.05)
	await process_frame
	var desk_tab := stage._hud.inspector._desk_tab
	var pre_joined := "\n".join(_collect_rich_texts(desk_tab))
	var pre_prov_l06 := _find_rich_containing(desk_tab, "[ROOM L06]")
	var prov_pre_ok := (
		pre_joined.find("ROOM L06") != -1 and pre_joined.find("ROOM L09") != -1
		and pre_joined.find("TOP BAR") != -1 and pre_joined.find("DEPT") != -1
		and pre_joined.find("Vance") != -1 and pre_joined.find("Thorne") != -1 and pre_joined.find("Korv") != -1
		and not pre_prov_l06.is_empty() and pre_prov_l06.find("UNVERIFIED") != -1
	)

	var cols_hbox := _find_desk_options_hbox(desk_tab)
	var desk_cols_ok := false
	if cols_hbox != null and cols_hbox.get_child_count() == 3:
		var c0 := cols_hbox.get_child(0) as Control
		var c1 := cols_hbox.get_child(1) as Control
		var c2 := cols_hbox.get_child(2) as Control
		var c0_txt := "\n".join(_collect_rich_texts(c0))
		var c1_txt := "\n".join(_collect_rich_texts(c1))
		var c2_txt := "\n".join(_collect_rich_texts(c2))
		desk_cols_ok = (
			c0.visible and c1.visible and c2.visible
			and c0.global_position.x < c1.global_position.x and c1.global_position.x < c2.global_position.x
			and c0.size.x > 100.0 and c1.size.x > 100.0 and c2.size.x > 100.0
			and c0_txt.find("CASE FOR") != -1 and c0_txt.find("RISKS") != -1
			and c1_txt.find("CASE FOR") != -1 and c1_txt.find("RISKS") != -1
			and c2_txt.find("CASE FOR") != -1 and c2_txt.find("RISKS") != -1
		)
	_check(desk_cols_ok, "S5-DeskComparison", "DESK Ticket #01 renders 3 side-by-side option cards with visible CASE FOR / RISKS without hover")

	var prompt_txt := stage._hud._overlays._opening_prompt_body.text
	var plain_copy_ok := (
		prompt_txt.find("CCTV") != -1 and prompt_txt.find("badge") != -1 and prompt_txt.find("Deep") != -1
		and pre_joined.find("CCTV") != -1 and pre_joined.find("door swipes") != -1 and pre_joined.find("Deep") != -1
	)
	_check(plain_copy_ok, "S5-PlainCopy", "Cycle-1 prompt & Ticket #01 explain CCTV, Badge Logs & Deep Word in plain language")

	var desk_pre_semantic := pre_joined.find("%s][CCTV OFFLINE]" % SiloUITheme.HEX_CRIT) != -1

	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_INCIDENT_CHECK_EVIDENCE, {"channel": ITOperations.CHANNEL_CAMERA_BADGES})
	stage._hud.command_requested.emit(WorldState.CMD_INCIDENT_CHECK_EVIDENCE, {"channel": ITOperations.CHANNEL_INFORMANT})
	_step_stage(stage, 2, 0.20)
	await process_frame
	_check(ws.it_ops.has_room_visual_feed(ws, "l06_water_reservoir_tanks") and bool(ws.it_ops.active_incident.get("informant_checked", false)), "S5-Evidence", "Repairing CCTV & checking Deep Word verify both multi-channel evidence streams")

	var post_joined := "\n".join(_collect_rich_texts(desk_tab))
	var post_prov_l06 := _find_rich_containing(desk_tab, "[ROOM L06]")
	_check(
		prov_pre_ok and post_prov_l06.find("66%") != -1 and post_prov_l06.find("CCTV LIVE") != -1 and post_prov_l06.find("UNVERIFIED") == -1,
		"S5-Provenance",
		"DESK provenance tags L06/L09/TOP BAR/DEPT & updates L06 UNVERIFIED -> 66% + CCTV LIVE after check"
	)
	var desk_post_live := post_joined.find("%s][CCTV LIVE]" % SiloUITheme.HEX_OK) != -1

	var wat_before := ws.habitat.water_air_pct
	var eng_loy0 := float(ws.heads.get_head("engineering")["loyalty"])
	stage._hud.command_requested.emit(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_ALTER})
	_step_stage(stage, 2, 0.20)
	_check(str(ws.it_ops.active_incident.get("state", "")) == ITOperations.STATE_AWAITING_FALLOUT and bool(ws.it_ops.signed_reports[0]["falsified"]), "S5-AlterReport", "Altering Ticket #01 routes parts to L09 & logs falsified IT signature")
	var alter_ledger_ok := "\n".join(_collect_rich_texts(desk_tab)).find("%s][FALSIFIED]" % SiloUITheme.HEX_CRIT) != -1

	ws.clock.set_speed(4.0)
	_step_stage(stage, 80, 0.20)
	_check(str(ws.it_ops.active_incident.get("state", "")) == ITOperations.STATE_RESOLVED and ws.habitat.water_air_pct < wat_before - 8.0 and float(ws.heads.get_head("engineering")["loyalty"]) < eng_loy0 - 10.0, "S5-Fallout", "Delayed L06 water crash & Engineering signature audit trigger visibly within 1 Cycle")

	# Fresh start -> File Honestly -> L06 repaired cleanly + Council backlash
	stage.start_new_watch(CampaignDirector.MODE_CAMPAIGN, false, 1337)
	stage._open_desk_incident("l06_water_reservoir_tanks")
	_step_stage(stage, 2, 0.05)
	ws = stage.world_state
	ws.habitat.it_compute = 100.0
	var cn0 := float(ws.heads.get_head("council")["loyalty"])
	var l06_w0 := float(ws.habitat.machines["l06_water_reservoir_tanks"]["wear"])
	stage._hud.command_requested.emit(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_HONEST})
	_step_stage(stage, 2, 0.20)
	var honest_ledger_ok := "\n".join(_collect_rich_texts(desk_tab)).find("%s][VERIFIED]" % SiloUITheme.HEX_OK) != -1
	_check(float(ws.habitat.machines["l06_water_reservoir_tanks"]["wear"]) < l06_w0 - 25.0 and float(ws.heads.get_head("council")["loyalty"]) < cn0 - 8.0, "S5-HonestBranch", "Filing Honestly delivers parts to L06, stabilizes water & triggers Council shortage backlash")
	_check(
		l06_cutaway_red and insp_semantic_ok and desk_pre_semantic and desk_post_live and alter_ledger_ok and honest_ledger_ok,
		"S5-SemanticColors",
		"Red CCTV OFFLINE, INSP blind/powered/open, DESK live/offline & FALSIFIED/VERIFIED use distinct semantic colors"
	)


func _run_uat_sprint5b(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE S5B: Multi-Front Day Job, Spine Logistics, Tier Breakers & Counter-Espionage ---")
	stage.start_new_watch(CampaignDirector.MODE_CAMPAIGN, false, 1337)
	_step_stage(stage, 3, 0.20)
	await process_frame
	var ws := stage.world_state
	ws.habitat.it_compute = 100.0

	# 1. OPS Tier Breakers + 2. IT Core Overclock (cutting crown_nonessential frees >=12 MW margin!)
	stage._hud.open_tab(InspectorPanel.TAB_OPS)
	_step_stage(stage, 1, 0.20)
	var dem0 := ws.habitat.power_demand_mw
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": "crown_nonessential"})
	_step_stage(stage, 2, 0.20)
	await process_frame
	var ops_tab := stage._hud.inspector._ops_tab
	var blackout_ok := (
		ws.get_room_power_state("l01_crown_cafeteria") == WorldState.POWER_BLACKOUT
		and ws.habitat.power_demand_mw < dem0 - 2.0
		and (ops_tab._tier_buttons["crown_nonessential"] as Button).text.find("[BLACKOUT] RESTORE") != -1
	)
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": "crown_nonessential"})
	_step_stage(stage, 2, 0.20)
	await process_frame
	_check(blackout_ok and ws.get_room_power_state("l01_crown_cafeteria") == WorldState.POWER_POWERED, "S5B-TierBreakers", "OPS sub-sector tier breaker cuts & restores L01–L02 power demand cleanly")

	# Couple Tier Breakers + repaired Gen + Work Shift crew + Overclock -> disengages cleanly before step 3
	ws.clock.set_speed(4.0)
	for _w in range(100):
		_step_stage(stage, 1, 0.20)
		if ws.habitat.power_output_mw >= 100.0:
			break
	ws.habitat.machines["l09_main_generator_cavern"]["wear"] = 0.0
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": "crown_nonessential"})
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": "mid_hab"})
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_IT_OVERCLOCK, {})
	_step_stage(stage, 2, 0.20)
	await process_frame
	var oc_ok := ws.habitat.overclock_active_now and ops_tab._overclock_btn.text.find("DISENGAGE") != -1 and ops_tab._power_grid_rt.text.find("OC ACTIVE") != -1
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_IT_OVERCLOCK, {})
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": "mid_hab"})
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_TIER_BREAKER, {"tier_key": "crown_nonessential"})
	_step_stage(stage, 2, 0.20)
	await process_frame
	_check(oc_ok, "S5B-Overclock", "OPS IT Core Overclock arms, engages >=6 MW surplus & updates live Grid card")

	# 3. Porter Fatigue & BIAS_REST stand-down
	ws.habitat.it_compute = 100.0
	ws.habitat.porter_fatigue_pct = 70.0
	_step_stage(stage, 1, 0.02)
	await process_frame
	var saw_throttle := ops_tab._spine_logistics_rt.text.find("THROTTLED -35%") != -1
	var susp_pre_rest := ws.habitat.it_suspicion
	stage._hud.command_requested.emit(WorldState.CMD_SET_ALGO_BIAS, {"axis": "porter", "mode": HabitatSim.BIAS_REST})
	ws.clock.set_speed(4.0)
	_step_stage(stage, 48, 0.20)
	await process_frame
	_check(saw_throttle and ws.habitat.porter_fatigue_pct < 65.0 and ops_tab._spine_logistics_rt.text.find("RECOVERING") != -1 and ws.habitat.it_suspicion <= susp_pre_rest + 0.01, "S5B-PorterRest", "High fatigue shows THROTTLED -35%; BIAS_REST recovers fatigue visibly with 0 bias Suspicion")

	# 4. Recurring Day-Job Desk + DESK! badge + honest filing (2.6 cycles @ 4x = ~312 steps)
	stage._hud.command_requested.emit(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_HONEST})
	_step_stage(stage, 2, 0.20)
	ws.clock.set_speed(4.0)
	for _t in range(380):
		_step_stage(stage, 1, 0.20)
		if str(ws.it_ops.active_incident.get("kind", "")) == ITOperations.KIND_RECURRING:
			break
	stage._hud.open_tab(InspectorPanel.TAB_DESK)
	_step_stage(stage, 2, 0.20)
	await process_frame
	var rec_ok := str(ws.it_ops.active_incident.get("kind", "")) == ITOperations.KIND_RECURRING
	var badge_ok := stage._hud.inspector._tab_buttons[InspectorPanel.TAB_DESK].text == "DESK!"
	stage._hud.command_requested.emit(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_HONEST})
	_step_stage(stage, 2, 0.20)
	_check(rec_ok and badge_ok and ws.it_ops.recurring_resolved_count >= 1, "S5B-RecurringDesk", "Recurring day-job ticket spawns with DESK! badge and files honestly cleanly")

	# 5. Rival Signature Audit Probe + Scrub counterplay
	ws.habitat.it_compute = 100.0
	ws.campaign.unlocked_protocols[CampaignDirector.PROTO_SPOOF] = true
	ws.counter_esp._probe_cooldown = 0.0
	ws.habitat.it_suspicion = 56.0
	_step_stage(stage, 2, 0.20)
	await process_frame
	var saw_probe_ui := _find_rich_containing(stage._hud.inspector._desk_tab, "before default exposure") != ""
	var has_probe := not ws.counter_esp.active_probe.is_empty()
	stage._hud.command_requested.emit(WorldState.CMD_COUNTER_AUDIT_PROBE, {"action": CounterEspionage.ACTION_SCRUB})
	_step_stage(stage, 2, 0.20)
	await process_frame
	_check(has_probe and saw_probe_ui and ws.counter_esp.active_probe.is_empty() and ws.counter_esp.probes_resolved >= 1, "S5B-AuditProbe", "DESK Audit Probe card renders live & SCRUB TRAIL clears probe cleanly")

	# 6. Canary Wiretap Risk + Safe Pull in INSP [I]
	ws.campaign.unlocked_protocols[CampaignDirector.PROTO_WIRETAP] = true
	ws.habitat.it_compute = 100.0
	ws.habitat.it_suspicion = 62.0
	stage._focus_room("l06_water_reservoir_tanks")
	stage._hud.open_tab(InspectorPanel.TAB_INSPECT)
	stage._hud.command_requested.emit(WorldState.CMD_WIRETAP_ROOM, {"room_id": "l06_water_reservoir_tanks"})
	_step_stage(stage, 16, 0.20)
	await process_frame
	var insp_txt := stage._hud.inspector._inspect_tab._ins_status_rt.text
	var pull_btn := _find_button_prefix(stage._hud.inspector._inspect_tab, "PULL WIRETAP SAFELY")
	var found_pull := pull_btn != null
	if found_pull:
		pull_btn.pressed.emit()
	_step_stage(stage, 3, 0.20)
	await process_frame
	var post_has_tap := ws.vault.wiretaps.has("l06_water_reservoir_tanks")
	_check(insp_txt.find("CANARY WIRETAP RISK") != -1 and found_pull and not post_has_tap and ws.counter_esp.canary_trips == 0, "S5B-CanaryWiretap", "INSP highlights Canary risk & safely pulls compromised wiretap before trip")


func _run_uat_sprint6(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE: SPRINT 6 (GENERATIONAL MEMORY, COALITIONS & SCENARIO SETUP) ---")

	# 1. Mode Modal Scenario Setup: Difficulty, Population & Seed
	var ov: HUDOverlays = stage._hud._overlays
	ov.toggle_mode_menu()
	await process_frame
	var pup_btn := _find_button_by_text(ov.mode_overlay, "PUPPETMASTER")
	var p500_btn := _find_button_by_text(ov.mode_overlay, "500 DWELLERS")
	var end_btn := _find_button_by_text(ov.mode_overlay, "NEW: ENDLESS GENERATIONS (ALL PROTOCOLS UNLOCKED)")
	if pup_btn != null:
		pup_btn.pressed.emit()
	if p500_btn != null:
		p500_btn.pressed.emit()
	if ov._seed_edit != null:
		ov._seed_edit.text = "2049"
	if end_btn != null:
		end_btn.pressed.emit()
	_step_stage(stage, 3, 0.05)
	await process_frame
	var pop_txt := stage._hud._pop_lbl.text
	_check(
		stage.world_state.difficulty_id == "puppetmaster" and stage.world_state.dwellers.count == 500 and stage.world_state.scenario_seed == 2049 and pop_txt.find("SEED #2049") != -1,
		"S6-ScenarioSetup",
		"MODE [M] launches Puppetmaster / 500 pop / Seed #2049 cleanly on HUD"
	)

	# Reset to Director / 800 pop / Seed 6006 Endless unlocked for tests 2-6
	stage.start_new_watch(CampaignDirector.MODE_ENDLESS, true, 6006, "director", 800)
	_step_stage(stage, 3, 0.05)
	var ws := stage.world_state
	ws.habitat.it_compute = 120.0
	ws.habitat.rations_pct = 85.0

	# 2. Shadow Specialization Perk & Betrayal Warning + REASSURE
	var sh_id := -1
	for i in range(ws.dwellers.count):
		if ws.dwellers.role_flags[i] == DwellerStore.ROLE_NONE:
			sh_id = i
			break
	stage._hud.command_requested.emit(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": sh_id})
	stage._hud.command_requested.emit(WorldState.CMD_GRANT_VAULT_ACCESS, {})
	_step_stage(stage, 2, 0.20)
	ws.network.it_shadow["xp_vault"] = 2.0
	ws.network.it_shadow["perk"] = "ghost_archivist"
	ws.network.it_shadow["readiness"] = 85.0
	ws.network.it_shadow["trust"] = 28.0
	ws.network.it_shadow["betrayal_risk"] = 55.0
	stage._hud.open_tab(InspectorPanel.TAB_SHADOW)
	_step_stage(stage, 2, 0.20)
	await process_frame
	var shad_badge_ok := stage._hud.inspector._tab_buttons[InspectorPanel.TAB_SHADOW].text == "SHAD!"
	var saw_perk := _has_ui_text(stage._hud.inspector._shadow_tab, "GHOST ARCHIVIST")
	var reass_btn := _find_button_prefix(stage._hud.inspector._shadow_tab, "REASSURE")
	var has_reass := reass_btn != null
	if has_reass:
		reass_btn.pressed.emit()
	_step_stage(stage, 2, 0.20)
	await process_frame
	_check(
		shad_badge_ok and saw_perk and has_reass and float(ws.network.it_shadow.get("betrayal_risk", 100.0)) < 30.0,
		"S6-ShadowPerkBetrayal",
		"SHAD! badge shows Ghost Archivist perk & REASSURE calms disloyal heir"
	)

	# 3. Gen 2 Baggage Handover Modal & Resurfacing Cold Case RE-BURY in DESK!
	stage._hud.command_requested.emit(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_ALTER})
	var did := ws.vault._add_dossier("Predecessor Ration Bribe", "council", "l01_council_gallery", "graft", "wiretap", "Sealed audit ledger trail.", ws.clock.total_cycles)
	stage._hud.command_requested.emit(WorldState.CMD_VAULT_DOSSIER_ACTION, {"dossier_id": did, "action": "bury"})
	_step_stage(stage, 2, 0.20)
	stage._hud.command_requested.emit(WorldState.CMD_TRIGGER_SUCCESSION, {"reason": "voluntary"})
	_step_stage(stage, 2, 0.20)
	await process_frame
	var ho_ok := ov.handover_overlay.visible and ov._handover_desc.text.find("Inherited Baggage:") != -1 and ov._handover_desc.text.find("GHOST ARCHIVIST") != -1
	stage._hud.command_requested.emit(WorldState.CMD_ACK_HANDOVER, {})
	ws.clock.set_speed(4.0)
	ws.habitat.it_compute = 120.0
	ws.dynasty._cold_case_cooldown = 0.0
	for _t in range(6):
		_step_stage(stage, 1, 0.20)
		if not ws.dynasty.active_cold_case.is_empty():
			break
	stage._hud.open_tab(InspectorPanel.TAB_DESK)
	_step_stage(stage, 2, 0.20)
	await process_frame
	var desk_badge_ok := stage._hud.inspector._tab_buttons[InspectorPanel.TAB_DESK].text == "DESK!"
	var rebury_btn := _find_button_prefix(stage._hud.inspector._desk_tab, "RE-BURY")
	var has_rebury := rebury_btn != null
	if has_rebury:
		rebury_btn.pressed.emit()
	_step_stage(stage, 2, 0.20)
	await process_frame
	_check(
		ho_ok and desk_badge_ok and has_rebury and ws.dynasty.active_cold_case.is_empty() and ws.dynasty.cold_cases_resolved >= 1,
		"S6-BaggageColdCase",
		"Handover shows Inherited Baggage/Perk & DESK! resolves resurfaced Cold Case"
	)

	# 4. Department Coalition Formation & BROKER in HEADS!
	ws.heads.heads["engineering"]["loyalty"] = 40.0
	ws.heads.heads["deep_labor"]["loyalty"] = 40.0
	ws.dynasty._coalition_cooldown = 0.0
	ws.habitat.it_compute = 100.0
	ws.habitat.rations_pct = 80.0
	_step_stage(stage, 3, 0.20)
	stage._hud.open_tab(InspectorPanel.TAB_HEADS)
	_step_stage(stage, 2, 0.20)
	await process_frame
	var heads_badge_ok := stage._hud.inspector._tab_buttons[InspectorPanel.TAB_HEADS].text == "HEADS!"
	var broker_btn := _find_button_prefix(stage._hud.inspector._heads_tab, "BROKER")
	var has_broker := broker_btn != null
	if has_broker:
		broker_btn.pressed.emit()
	_step_stage(stage, 2, 0.20)
	await process_frame
	_check(
		heads_badge_ok and has_broker and ws.dynasty.active_coalition.is_empty() and ws.dynasty.coalitions_resolved >= 1,
		"S6-CoalitionBroker",
		"HEADS! badge surfaces Deep Compact coalition & BROKER settles bloc"
	)

	# 5. Informant Owed Favor + Audit + Disinfo Sting in NET!
	var inf_id := -1
	for i in range(ws.dwellers.count):
		if ws.dwellers.role_flags[i] == DwellerStore.ROLE_NONE:
			inf_id = i
			break
	stage._hud.command_requested.emit(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": inf_id})
	_step_stage(stage, 2, 0.20)
	ws.network.informants[inf_id]["owed_favor"] = true
	ws.network.informants[inf_id]["is_mole"] = true
	stage._hud.open_tab(InspectorPanel.TAB_NETWORK)
	_step_stage(stage, 2, 0.20)
	await process_frame
	var net_badge_txt := stage._hud.inspector._tab_buttons[InspectorPanel.TAB_NETWORK].text
	var net_badge_ok := (net_badge_txt == "NET!" or net_badge_txt.begins_with("NET("))
	var fav_btn := _find_button_prefix(stage._hud.inspector._network_tab, "PAY FAVOR")
	var has_fav := fav_btn != null
	if has_fav:
		fav_btn.pressed.emit()
	_step_stage(stage, 2, 0.20)
	await process_frame
	var favor_cleared := not bool(ws.network.informants[inf_id].get("owed_favor", true))
	var aud_btn := _find_button_prefix(stage._hud.inspector._network_tab, "AUDIT")
	var has_aud := aud_btn != null
	if has_aud:
		aud_btn.pressed.emit()
	_step_stage(stage, 2, 0.20)
	await process_frame
	var mole_flagged := bool(ws.network.informants[inf_id].get("mole_exposed", false))
	var stg_btn := _find_button_prefix(stage._hud.inspector._network_tab, "STING MOLE")
	var has_stg := stg_btn != null
	if has_stg:
		stg_btn.pressed.emit()
	_step_stage(stage, 2, 0.20)
	await process_frame
	_check(
		net_badge_ok and has_fav and favor_cleared and has_aud and mole_flagged and has_stg and not ws.network.informants.has(inf_id) and ws.dynasty.moles_stung >= 1,
		"S6-MoleHuntSting",
		"NET! settles Owed Favor, Audits Badge Logs to expose Mole & executes Disinfo Sting"
	)

	# 6. Atomic Save/Load Dynasty Preservation + UI Typography Audit (>= 12px)
	var save_path := "user://uat_sprint6_slot.json"
	var exp_cases := ws.dynasty.cold_cases_resolved
	var exp_coals := ws.dynasty.coalitions_resolved
	var exp_moles := ws.dynasty.moles_stung
	stage._hud.command_requested.emit(WorldState.CMD_SAVE_SNAPSHOT, {"path": save_path})
	_step_stage(stage, 2, 0.20)
	ws.dynasty.cold_cases_resolved = 99
	ws.dynasty.coalitions_resolved = 99
	ws.dynasty.moles_stung = 99
	stage._hud.command_requested.emit(WorldState.CMD_LOAD_SNAPSHOT, {"path": save_path})
	_step_stage(stage, 2, 0.20)
	await process_frame
	var font_stats := {"min_font": 999, "hdr_count": 0, "min_hdr": 999, "bad": []}
	_audit_ui_fonts(stage._hud, font_stats)
	_check(
		ws.dynasty.cold_cases_resolved == exp_cases and ws.dynasty.coalitions_resolved == exp_coals and ws.dynasty.moles_stung == exp_moles and ws.scenario_seed == 6006 and int(font_stats["min_font"]) >= 12,
		"S6-SaveLoadDynasty",
		"Save/Load restores Dynasty counters/seed cleanly & Sprint 6 UI holds min_font=%dpx" % int(font_stats["min_font"])
	)


func _run_uat_sprint7a(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE S7A: LOOK & FEEL, TOUCH SCALING, BRIGHTNESS, ICONS & IT MONITOR ---")
	stage.start_new_watch(CampaignDirector.MODE_CAMPAIGN, false, 7071, "director", 800)
	_step_stage(stage, 4, 0.05)
	await process_frame
	var ws := stage.world_state

	# 1. Pictogram Icons loaded on all 8 Top-Bar metric pills with zero text shorthands
	var icon_keys := [
		"power", "water", "rations", "parts", "compute", "habitat", "unrest",
		"suspicion", "clock", "population", "informant", "shadow", "vault", "monitor"
	]
	var all_icons_ok := true
	for ik in icon_keys:
		if SiloUITheme.icon(ik) == null:
			all_icons_ok = false
	var pills_ok := stage._hud._metric_pills.size() == 8
	for ch in stage._hud._metric_pills.keys():
		var pb: Button = stage._hud._metric_pills[ch]
		if pb.icon == null or pb.text.find("PWR") != -1 or pb.text.find("H2O/AIR") != -1 or pb.text.find("CMP") != -1:
			pills_ok = false
	_check(all_icons_ok and pills_ok, "S7A-IconsLoaded", "All 14 pictogram icons load & Top Bar renders 8 clickable icon pills without shorthands")

	# 2. Cutaway ambient brightness floor & Display Brightness adjustment
	ws.clock.phase = 0.25 # Work shift peak
	_step_stage(stage, 1, 0.02)
	var pre_amb_r := stage._ambient_modulate.color.r
	stage.apply_display_settings(1.30, 1.0, false)
	_step_stage(stage, 1, 0.02)
	var lifted_r := stage._ambient_modulate.color.r
	stage.apply_display_settings(1.0, 1.0, false)
	_step_stage(stage, 1, 0.02)
	_check(pre_amb_r >= 0.35 and lifted_r > pre_amb_r and lifted_r <= 0.92, "S7A-BrightnessLift", "Cutaway ambient floor (>=0.35) & brightness scaling (%.2f -> %.2f) verified" % [pre_amb_r, lifted_r])

	# 3. Clicking Power Metric Pill opens IT Systems Monitor with sparkline, drivers, root causes & logs
	ws.clock.set_speed(4.0)
	_step_stage(stage, 50, 0.20)
	var pwr_pill: Button = stage._hud._metric_pills["power"]
	pwr_pill.pressed.emit()
	_step_stage(stage, 2, 0.05)
	await process_frame
	var mon: MonitorTabView = stage._hud.inspector._monitor_tab
	var go_l09 := _find_button_prefix(mon, "GO L09")
	_check(
		stage._hud.inspector.visible
		and stage._hud.inspector._active_tab == InspectorPanel.TAB_MONITOR
		and mon._sparkline.samples.size() >= 2
		and _has_ui_text(mon, "Generator Cavern Output")
		and go_l09 != null
		and ws.telemetry.event_log.size() >= 1,
		"S7A-SystemsMonitor",
		"Power pill opens Monitor tab with live Sparkline (%d pts), Power drivers, GO L09 & logs" % mon._sparkline.samples.size()
	)

	# 4. Touch Mode layout (>=48px tap targets, collapsible CLOSE button, clean desktop restore)
	stage.apply_display_settings(1.18, 1.40, true)
	await process_frame
	var pill_h := (stage._hud._metric_pills["power"] as Button).custom_minimum_size.y
	var lvl_h := stage._hud._level_buttons[0].custom_minimum_size.y
	stage._hud.open_tab(InspectorPanel.TAB_MONITOR)
	await process_frame
	var tab_h := stage._hud.inspector._tab_buttons[0].custom_minimum_size.y
	var close_vis := stage._hud.inspector._close_btn.visible
	var close_h := stage._hud.inspector._close_btn.custom_minimum_size.y
	stage.apply_display_settings(1.0, 1.0, false)
	await process_frame
	_check(
		pill_h >= 48.0 and lvl_h >= 48.0 and tab_h >= 48.0 and close_vis and close_h >= 48.0 and stage._hud._console_btn.text == "CONSOLE [Tab]",
		"S7A-TouchLayout",
		"Touch layout enforces >=48px controls + CLOSE drawer & restores Desktop cleanly"
	)

	# 5. Zero-jargon plain labels + >=12px UI typography audit across all 8 tabs
	var fstats := {"min_font": 999, "hdr_count": 0, "min_hdr": 999, "bad": []}
	var saw_plain_compute := false
	for ti in range(8):
		stage._hud.open_tab(ti)
		_step_stage(stage, 1, 0.02)
		_audit_ui_fonts(stage._hud, fstats)
		if _has_ui_text(stage._hud.inspector, "Compute"):
			saw_plain_compute = true
	await process_frame
	_check(
		saw_plain_compute and fstats["bad"].is_empty() and int(fstats["min_font"]) >= 12,
		"S7A-DeAbbreviated",
		"All 8 Console tabs use plain-language Compute labels & hold min_font=%dpx" % int(fstats["min_font"])
	)

	# 6. Atomic Save/Load preserves TelemetryMonitor samples & logs
	var save_path := "user://uat_sprint7a_slot.json"
	var exp_pts: int = (ws.telemetry.history.get("power", []) as Array).size()
	var exp_logs: int = ws.telemetry.event_log.size()
	var saved_title := str(ws.telemetry.event_log[0].get("title", "")) if exp_logs > 0 else ""
	stage._hud.command_requested.emit(WorldState.CMD_SAVE_SNAPSHOT, {"path": save_path})
	_step_stage(stage, 2, 0.05)
	ws.telemetry.history["power"] = []
	ws.telemetry.event_log.clear()
	stage._hud.command_requested.emit(WorldState.CMD_LOAD_SNAPSHOT, {"path": save_path})
	_step_stage(stage, 2, 0.05)
	var restored_log := false
	for e in ws.telemetry.event_log:
		if str(e.get("title", "")) == saved_title:
			restored_log = true
			break
	_check(
		(ws.telemetry.history.get("power", []) as Array).size() == exp_pts and ws.telemetry.event_log.size() >= exp_logs and (saved_title.is_empty() or restored_log),
		"S7A-SaveLoadTelemetry",
		"Save/Load restores Telemetry history (%d pts) & IT logs (%d) cleanly" % [exp_pts, ws.telemetry.event_log.size()]
	)


func _run_uat_sprint7b(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE S7B: STRATEGIC LENSES, COMMAND PALETTE, PROGRESSIVE TABS, AUTO-PAUSE & SAVES ---")
	stage.start_new_watch(CampaignDirector.MODE_CAMPAIGN, false, 7505, "director", 800)
	_step_stage(stage, 3, 0.05)
	await process_frame
	var ws := stage.world_state

	# 1. Strategic Cutaway Lenses (Bar buttons + RoomBayView overlay state)
	var lens_ok := true
	var pwr_lbtn: Button = stage._hud._lens_buttons[1]
	pwr_lbtn.pressed.emit()
	_step_stage(stage, 1, 0.02)
	var l06_rv: RoomBayView = stage._room_views["l06_water_reservoir_tanks"]
	if stage.active_lens != RoomBayView.LENS_POWER or l06_rv._lens_tag.is_empty():
		lens_ok = false
	stage._hud._lens_buttons[4].pressed.emit() # CCTV lens
	_step_stage(stage, 1, 0.02)
	if stage.active_lens != RoomBayView.LENS_CCTV or l06_rv._lens_tag != "BLIND SPOT":
		lens_ok = false
	stage._hud._lens_buttons[0].pressed.emit() # Back to Normal
	_step_stage(stage, 1, 0.02)
	_check(lens_ok and stage.active_lens == RoomBayView.LENS_NORMAL, "S7B-CutawayLenses", "Strategic Lens Bar switches Power/CCTV/Normal overlays cleanly across room bays")

	# 2. Fuzzy Command & Search Palette (Ctrl+K / FIND)
	stage._hud.toggle_command_palette()
	await process_frame
	var pal: CommandPalette = stage._hud.command_palette
	pal.set_query("Generator", ws)
	await process_frame
	pal.execute_top_match()
	_step_stage(stage, 2, 0.02)
	var room_jump_ok := (not pal.visible) and stage._selected_room_id == "l09_main_generator_cavern"
	var first_name := ws.dwellers.names[12]
	stage._hud.toggle_command_palette()
	await process_frame
	pal.set_query(first_name, ws)
	await process_frame
	pal.execute_top_match()
	_step_stage(stage, 2, 0.02)
	_check(room_jump_ok and stage._selected_dweller_id >= 0, "S7B-CommandPalette", "Command Palette fuzzy-jumps to Generator Cavern and citizen '%s' cleanly" % first_name)

	# 3. Progressive Disclosure on Campaign Cycle 1
	stage._hud.open_tab(InspectorPanel.TAB_DESK)
	_step_stage(stage, 1, 0.02)
	var desk_alpha := stage._hud.inspector._tab_buttons[InspectorPanel.TAB_DESK].modulate.a
	var net_alpha := stage._hud.inspector._tab_buttons[InspectorPanel.TAB_NETWORK].modulate.a
	stage._hud.inspector.set_progressive_disclosure(false)
	stage._hud.inspector._update_tab_badges(ws)
	var net_all_alpha := stage._hud.inspector._tab_buttons[InspectorPanel.TAB_NETWORK].modulate.a
	stage._hud.inspector.set_progressive_disclosure(true)
	_check(desk_alpha > 0.9 and net_alpha < 0.7 and net_all_alpha > 0.9, "S7B-ProgressiveTabs", "Campaign Cycle 1 stages NET cleanly (alpha=%.2f) and GUIDED ALL restores 1.0" % net_alpha)

	# 4. Smart Auto-Pause edge-trigger via HUD command
	ws.clock.set_paused(false)
	stage._hud.command_requested.emit(WorldState.CMD_SET_AUTO_PAUSE, {"enabled": true})
	ws.habitat.machines["l06_water_reservoir_tanks"]["wear"] = 76.0
	_step_stage(stage, 2, 0.20)
	var ap_paused := ws.clock.paused and ws.auto_pause.last_trigger_reason.find("70%") != -1
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_PAUSE, {})
	_step_stage(stage, 2, 0.20)
	var stays_resumed := not ws.clock.paused
	_check(ap_paused and stays_resumed, "S7B-SmartAutoPause", "Smart Auto-Pause halts clock on L06 critical wear & stays latched on resume")

	# 5. Named Manual Save Slots + Rolling Autosave Discovery via SaveSlotsPanel
	stage._hud.command_requested.emit(WorldState.CMD_SAVE_NAMED_SLOT, {"name": "uat_named_7b"})
	_step_stage(stage, 2, 0.05)
	var a_path := SaveManager.rotate_autosave(ws)
	stage._hud._overlays.toggle_mode_menu()
	await process_frame
	var saw_named := _has_ui_text(stage._hud._overlays.save_panel, "uat_named_7b")
	stage._hud.command_requested.emit(WorldState.CMD_LOAD_NAMED_SLOT, {"name": "uat_named_7b"})
	_step_stage(stage, 2, 0.05)
	stage._hud._overlays.mode_overlay.visible = false
	SaveManager.delete_slot(SaveManager.slot_path_for_name("uat_named_7b"))
	SaveManager.delete_slot(a_path)
	_check(saw_named and ws.auto_pause.enabled, "S7B-NamedRollingSaves", "Named slot & rotating autosave appear in MODE Save Panel and reload cleanly")

	# 6. Touch Mode >=48px on Lens Bar + Command Palette & Desktop 1600px bounds
	stage.apply_display_settings(1.18, 1.40, true)
	await process_frame
	var lens_h := stage._hud._lens_buttons[0].custom_minimum_size.y
	stage._hud.toggle_command_palette()
	await process_frame
	var pal_close_h := stage._hud.command_palette._close_btn.custom_minimum_size.y
	stage._hud.command_palette.visible = false
	stage.apply_display_settings(1.0, 1.0, false)
	await process_frame
	var top_panel: PanelContainer = stage._hud.get_child(0).get_child(0) as PanelContainer
	_check(lens_h >= 48.0 and pal_close_h >= 48.0 and top_panel.size.x <= 1600.0, "S7B-TouchAndFonts", "Sprint 7B Lens Bar & Search Palette enforce >=48px Touch targets & <=1600px Desktop bar")


func _run_uat_sprint8(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE S8: ART PACK 2, REACTIVE FX, PULSES, HAZE, SHAKE & CROWD TELLS ---")
	stage.start_new_watch(CampaignDirector.MODE_ENDLESS, true, 8080, "director", 800)
	_step_stage(stage, 3, 0.05)
	await process_frame
	var ws := stage.world_state

	# 1. Art Pack 2 rooms, decals & diversity portraits loaded on live stage
	var ap2_rooms: bool = (
		(stage._room_views["l02_medical_hospital"] as RoomBayView)._backdrop_sprite.texture.resource_path.ends_with("room_crown_clinic.tres")
		and (stage._room_views["l02_security_hq"] as RoomBayView)._backdrop_sprite.texture.resource_path.ends_with("room_security_post.tres")
		and (stage._room_views["l08_engineering_shop"] as RoomBayView)._backdrop_sprite.texture.resource_path.ends_with("room_deep_workshop.tres")
		and (stage._room_views["l08_foundry_reclamation"] as RoomBayView)._backdrop_sprite.texture.resource_path.ends_with("room_deep_foundry.tres")
		and (stage._room_views["l01_council_gallery"] as RoomBayView)._backdrop_sprite.texture.resource_path.ends_with("room_crown_council_chamber.tres")
		and (stage._room_views["l01_topside_airlock"] as RoomBayView)._backdrop_sprite.texture.resource_path.ends_with("room_topside_sensor_dome.tres")
	)
	var div_tex: Texture2D = load("res://assets/portraits/portrait_div_deep_welder.png")
	var dec_tex: Texture2D = load("res://assets/props/decal_barricade_scrap.tres")
	_check(ap2_rooms and div_tex != null and dec_tex != null, "S8-ArtPack2Assets", "All 6 Art Pack 2 room variants, diversity portraits & decal props load on live stage")

	# 2. Reactive RoomFXLayer (steam, sparks, strobe, CRT static, grime, graffiti, barricade)
	ws.habitat.machines["l06_water_reservoir_tanks"]["wear"] = 78.0
	ws.habitat.civil_unrest = 75.0
	ws.vault.riot_rooms["l06_water_reservoir_tanks"] = true
	ws.rooms["l06_water_reservoir_tanks"]["cctv_online"] = false
	_step_stage(stage, 4, 0.05)
	var fx: RoomFXLayer = stage._room_views["l06_water_reservoir_tanks"].fx_layer
	_check(
		fx != null and fx.is_steam_active() and fx.is_sparks_active() and fx.is_strobe_active() and fx.is_crt_static_active() and fx.get_grime_alpha() > 0.5 and fx.is_graffiti_visible() and fx.is_barricade_visible(),
		"S8-ReactiveRoomFX",
		"Worn brownout blind-spot riot room activates steam, sparks, CRT static, grime, graffiti, barricade & strobe"
	)

	# 3. Cable-signal pulses from L03 IT Core
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_REPAIR_CCTV_RELAY, {"room_id": "l06_water_reservoir_tanks"})
	var pulse_spawned := stage._signal_pulses.active_pulse_count() >= 1
	_step_stage(stage, 10, 0.20)
	_check(pulse_spawned and stage._signal_pulses.active_pulse_count() == 0, "S8-CableSignalPulses", "HUD IT command fires L03 -> L06 cable pulse and completes ping cleanly")

	# 4. Blast-door slam shake & shockwave
	ws.habitat.it_compute = 100.0
	stage._hud.command_requested.emit(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "l02_security_hq"})
	_step_stage(stage, 1, 0.05)
	var shake_on := stage._camera.shake_trauma > 0.1
	var wave_on := stage._doors_overlay.active_shockwave_count() >= 1
	_check(shake_on and wave_on, "S8-DoorSlamShakeShockwave", "Blast-door lockdown triggers CutawayCamera shake trauma & doorway shockwave")

	# 5. CutawayAtmosphere shaft depth haze shader
	ws.habitat.habitat_integrity = 25.0
	_step_stage(stage, 1, 0.05)
	_check(stage._atmosphere != null and stage._atmosphere.has_shader_material() and stage._atmosphere.haze_intensity > 0.08, "S8-AtmosphereShader", "CutawayAtmosphere shaft haze shader mounted and reactive to Habitat Integrity")

	# 6. Crowd visual tells (flashlights, placards, hurried gait) + >=12px UI typography preserved
	var l06_idx: int = int(ws.dwellers.room_id_to_idx["l06_water_reservoir_tanks"])
	for di in range(18):
		ws.dwellers.current_room_idx[di] = l06_idx
		ws.dwellers.target_room_idx[di] = l06_idx
	ws.rooms["l06_water_reservoir_tanks"]["breaker_cut"] = true
	ws.vault.riot_rooms["l06_water_reservoir_tanks"] = true
	ws.habitat.civil_unrest = 75.0
	_step_stage(stage, 4, 0.05)
	var fstats := {"min_font": 999, "hdr_count": 0, "min_hdr": 999, "bad": []}
	_audit_ui_fonts(stage._hud, fstats)
	_check(
		stage._crowd_renderer.last_flashlight_count > 0 and stage._crowd_renderer.last_placard_count > 0 and stage._crowd_renderer.last_hurried_count > 0 and int(fstats["min_font"]) >= 12,
		"S8-CrowdVisualTells",
		"Crowd renders blackout flashlights (%d), protest placards (%d), hurried gait (%d) & >=12px UI" % [stage._crowd_renderer.last_flashlight_count, stage._crowd_renderer.last_placard_count, stage._crowd_renderer.last_hurried_count]
	)


func _run_uat_sprint9(stage: SiloStage) -> void:
	_log("\n--- UAT SUITE S9: DETERMINISM, HARDENING, INTERIM SUCCESSION & 1,200-DWELLER PERF ---")
	# 1. Mid-crisis Save/Load Parity (+100 ticks at 1,200 dwellers)
	stage.start_new_watch(CampaignDirector.MODE_ENDLESS, true, 9090, "director", 1200)
	_step_stage(stage, 2, 0.05)
	await process_frame
	var ws := stage.world_state
	ws.habitat.it_compute = 140.0
	var sh_cand := 0
	var inf_cand := 1
	for idx in range(ws.dwellers.count):
		if ws.dwellers.role_flags[idx] == DwellerStore.ROLE_NONE:
			if sh_cand == 0:
				sh_cand = idx
			else:
				inf_cand = idx
				break
	ws.enqueue_command(WorldState.CMD_SPOOF_MASK_FAULT, {"room_id": "l06_water_reservoir_tanks"})
	ws.enqueue_command(WorldState.CMD_SET_ALGO_BIAS, {"axis": "ration", "mode": HabitatSim.BIAS_A})
	ws.enqueue_command(WorldState.CMD_INCIDENT_FILE_REPORT, {"choice": ITOperations.CHOICE_ALTER})
	ws.enqueue_command(WorldState.CMD_DESIGNATE_IT_SHADOW, {"dweller_id": sh_cand})
	ws.enqueue_command(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": inf_cand})
	for _t in range(37):
		ws.step_fixed(0.20)
	var save_path := "user://uat_s9_midcrisis.json"
	var saved_ok := SaveManager.save_to_file(ws, save_path)
	var loaded := WorldState.new(1111)
	loaded.load_configs(stage.sim_config, stage.layout_config, stage.balance_config, stage.dept_config, stage.chains_config, stage.campaign_config, CampaignDirector.MODE_ENDLESS, true, stage.incidents_config, "director", 1200)
	var loaded_ok := SaveManager.load_from_file(loaded, save_path)
	var imm_match := loaded.compute_state_signature() == ws.compute_state_signature()
	for _t2 in range(100):
		ws.step_fixed(0.20)
		loaded.step_fixed(0.20)
	var post_match := loaded.compute_state_signature() == ws.compute_state_signature()
	loaded.dispose()
	_check(saved_ok and loaded_ok and imm_match and post_match, "S9-MidCrisisSaveParity", "1,200-dweller mid-crisis Save/Load + 100 fixed ticks maintains bit-exact parity")

	# 2. Simultaneous 5-Head Retirements & 3. Missing-Shadow Interim Succession
	stage.start_new_watch(CampaignDirector.MODE_ENDLESS, true, 9102, "director", 800)
	ws = stage.world_state
	var old_names: Dictionary = {}
	for hid in ws.heads.head_order:
		old_names[hid] = str(ws.heads.heads[hid]["name"])
		ws.heads.heads[hid]["age"] = int(ws.heads.heads[hid].get("retirement_age", ws.heads.head_retirement_age)) - 1
	ws.heads.player_director["age"] = 35
	var pret := ws.heads.step_annual_aging(ws.dwellers, ws.rng, ws._alert_cb)
	var all_replaced := not pret
	var seen_sh: Dictionary = {}
	for hid in ws.heads.head_order:
		var nh: Dictionary = ws.heads.heads[hid]
		if str(nh["name"]) == str(old_names[hid]):
			all_replaced = false
		var sdid := int(nh.get("shadow_dweller_id", -1))
		if sdid >= 0:
			if seen_sh.has(sdid):
				all_replaced = false
			seen_sh[sdid] = true
	_check(all_replaced, "S9-SimultaneousHeadRetire", "All 5 simultaneous Head retirements promote fresh non-duplicate replacements")

	ws.network.it_shadow.clear()
	var g0 := int(ws.heads.player_director.get("generation", 1))
	var interim_ok := ws.network.execute_interim_succession(ws, "interim_retirement")
	_check(interim_ok and int(ws.heads.player_director.get("generation", 1)) == g0 + 1 and ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE and ws.network.vault_handover_log.size() >= 1, "S9-InterimSuccession", "Missing-Shadow interim succession increments generation & preserves active watch")

	# 4. 0% Power Recovery + 100% Unrest Recovery & Rebellion Gate
	stage.start_new_watch(CampaignDirector.MODE_ENDLESS, true, 9104, "director", 800)
	ws = stage.world_state
	ws.habitat.machines["l09_main_generator_cavern"]["wear"] = 100.0
	ws.step(6.0)
	var blk := ws.count_rooms_by_power()
	var blacked_out: bool = (ws.habitat.power_output_mw < ws.habitat.power_demand_mw * 0.55 and int(blk[WorldState.POWER_BLACKOUT]) > 0 and not is_nan(ws.habitat.power_output_mw))
	ws.habitat.machines["l09_main_generator_cavern"]["wear"] = 4.0
	ws.habitat.water_air_pct = 92.0
	ws.habitat.rations_pct = 92.0
	ws.enqueue_command(WorldState.CMD_SET_ALL_ROOMS_POWER, {"power_state": WorldState.POWER_POWERED})
	ws.step(6.0)
	var rec := ws.count_rooms_by_power()
	var pwr_recovered := blacked_out and ws.habitat.power_output_mw > 50.0 and int(rec[WorldState.POWER_POWERED]) > 0
	ws.habitat.civil_unrest = 94.0
	ws.dwellers.grievance.fill(8.0)
	ws.dwellers._recompute_aggregates()
	ws.network.agitators.clear()
	ws.habitat.water_air_pct = 96.0
	ws.habitat.rations_pct = 96.0
	ws.step(12.0)
	var unr_recovered := ws.habitat.civil_unrest < 94.0 and ws.habitat.outcome == HabitatSim.OUTCOME_ACTIVE
	ws.dwellers.grievance.fill(100.0)
	ws.dwellers._recompute_aggregates()
	ws.habitat.civil_unrest = 100.0
	ws.step(2.0)
	_check(pwr_recovered and unr_recovered and ws.habitat.outcome == HabitatSim.OUTCOME_REBELLION, "S9-ZeroPowerAndUnrestRecovery", "0% power collapse & 94% unrest recover cleanly; sustained 100% unrest triggers open_rebellion")

	# 5. Informant Mid-Op Arrest
	stage.start_new_watch(CampaignDirector.MODE_ENDLESS, true, 9105, "director", 800)
	ws = stage.world_state
	ws.habitat.it_compute = 120.0
	var icand := 12
	for i in range(ws.dwellers.count):
		if ws.dwellers.role_flags[i] == DwellerStore.ROLE_NONE:
			icand = i
			break
	ws.enqueue_command(WorldState.CMD_RECRUIT_INFORMANT, {"dweller_id": icand})
	ws.enqueue_command(WorldState.CMD_ORDER_INFORMANT, {"dweller_id": icand, "order": ShadowNetwork.ORDER_WATCH_HEAD, "department": "security"})
	ws.step_fixed(0.20)
	var susp_0 := ws.habitat.it_suspicion
	ws.dwellers.badge_flags[icand] |= DwellerStore.BADGE_REVOKED
	ws.dwellers._coh_ready = false
	ws.step_fixed(0.20)
	_check(not ws.network.informants.has(icand) and (ws.dwellers.role_flags[icand] & DwellerStore.ROLE_INFORMANT) == 0 and not ws.network.has_informant_watching_dept("security") and ws.habitat.it_suspicion > susp_0, "S9-InformantArrestMidOp", "Revoking informant badge mid-op arrests asset, drops dept watch & spikes suspicion")

	# 6. 1,200-Dweller Sim Perf Gate (< 2.000 ms) on live stage
	stage.start_new_watch(CampaignDirector.MODE_ENDLESS, true, 9999, "director", 1200)
	ws = stage.world_state
	for _w in range(20):
		ws.step_fixed(0.20)
	var t0 := Time.get_ticks_usec()
	for _m in range(200):
		ws.step_fixed(0.20)
	var avg_ms := float(Time.get_ticks_usec() - t0) / 1000.0 / 200.0
	_check(avg_ms < 2.0, "S9-Perf1200Dwellers", "Live-stage 1,200-dweller WorldState.step_fixed(0.20) avg = %.3f ms (< 2.000 ms gate)" % avg_ms)


func _run_uat_v3_1() -> void:
	_log("\n--- UAT SUITE V3-1: SILO WORKBENCH, BLUEPRINT PLATFORM & LIVE POWER/AIR GRAPH ---")
	var wb_scene := load("res://src/tools_runtime/silo_workbench.tscn") as PackedScene
	var wb: SiloWorkbench = wb_scene.instantiate() as SiloWorkbench if wb_scene != null else null
	_check(wb != null, "V3-1-WorkbenchBoot", "silo_workbench.tscn instantiates cleanly as SiloWorkbench")
	if wb == null:
		return
	root.add_child(wb)
	await process_frame

	# 1. CutawayLayoutBuilder mounts 4-level Sub-Sector 06 (7 rooms, 10 equipment views, valid topology)
	var val0 := wb.service.validate(true)
	_check(
		wb._room_views.size() == 7 and wb._equipment_views.size() == 10 and bool(val0["ok"]) and int(val0["warning_count"]) == 0,
		"V3-1-SubSector06Mount",
		"CutawayLayoutBuilder mounts 7 rooms & 10 interactive EquipmentNodeViews across 4 levels (0 errors, 0 warnings)"
	)

	# 2. Visual Authoring round-trip (add room + place breaker + wire power + validate + undo back to clean state)
	var h0 := wb.service.get_hash()
	var r_add := wb.service.add_room("r_uat_aux", 4, "left", 0, "deep_mechanical", 1, 1, ["substation"], "eq_breaker_main")
	var e_add := wb.service.place_equipment("eq_uat_brk", "eq_def_breaker_panel", "r_uat_aux", [0.0, 0.24])
	var w_add := wb.service.connect_ports("power", "eq_gen_01", "pwr_out", "eq_uat_brk", "pwr_in", 24.0)
	wb._rebuild_cutaway(false)
	var edited_ok := bool(r_add["ok"]) and bool(e_add["ok"]) and bool(w_add["ok"]) and wb._room_views.size() == 8 and wb._equipment_views.size() == 11 and bool(wb.service.validate(true)["ok"])
	wb.service.undo()
	wb.service.undo()
	wb.service.undo()
	wb._rebuild_cutaway(false)
	_check(edited_ok and wb.service.get_hash() == h0 and wb._room_views.size() == 7, "V3-1-AuthorUndoRedo", "Add room + place equipment + wire power + 3x Undo restores exact Sub-Sector 06 cutaway")

	# 3. 1-Click TEST RUN enters live Sim Lab with 48 MultiMesh dwellers & healthy grid
	var tr_res := wb.enter_test_run(6001)
	await process_frame
	wb._process(0.20)
	var ws := wb.world_state
	_check(
		bool(tr_res["ok"]) and wb.test_run_active and ws != null and ws.dwellers.count == 48 and ws.power_net.tripped_breakers.is_empty(),
		"V3-1-TestRunLive",
		"1-click TEST RUN launches live 48-dweller Sim Lab on Sub-Sector 06 with healthy grid (%.1f/%.1f MW)" % [ws.power_net.total_supply_mw, ws.power_net.total_demand_mw]
	)

	# 4. Trigger Scrubber Seal Fault -> Overload Trip -> Downstream Blackout & Air Drop (Sibling Stays Powered!)
	wb.trigger_demo_seal_fault()
	for _i in range(20): # 4.0 sim-s -> trips eq_breaker_life after 3.0s
		wb._process(0.20)
	var tripped := "eq_breaker_life" in ws.power_net.tripped_breakers
	var down_dark := ws.get_room_power_state("r_scrubber_bay") == WorldState.POWER_BLACKOUT and ws.get_room_power_state("r_hab_deck") == WorldState.POWER_BLACKOUT
	var sib_lit := ws.get_room_power_state("r_it_relay") == WorldState.POWER_POWERED and ws.get_room_power_state("r_maint_shop") == WorldState.POWER_POWERED
	var air_before := ws.atmosphere.get_room_air("r_hab_deck")
	for _j in range(60): # 12.0 sim-s blackout air decay
		wb._process(0.20)
	var air_after := ws.atmosphere.get_room_air("r_hab_deck")
	_check(
		tripped and down_dark and sib_lit and air_after < air_before - 3.0,
		"V3-1-FaultCascade",
		"Impeller seal fault trips eq_breaker_life, darkens life-support subtree & drops Hab air (%.1f%% -> %.1f%%) while IT/Maint stay powered" % [air_before, air_after]
	)

	# 5. Swap Component + Reset Breaker -> Live Visual Recovery
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal"})
	ws.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_breaker_life"})
	for _k in range(75): # 15.0 sim-s recovery
		wb._process(0.20)
	var air_rec := ws.atmosphere.get_room_air("r_hab_deck")
	var rec_ok := ws.power_net.tripped_breakers.is_empty() and ws.get_room_power_state("r_scrubber_bay") == WorldState.POWER_POWERED and air_rec > air_after + 2.5
	_check(rec_ok, "V3-1-RepairRecovery", "Swapping impeller_seal + resetting breaker restores power & recovers Hab air (%.1f%% -> %.1f%%)" % [air_after, air_rec])

	# 6. Return to Edit Mode + Workbench Typography Audit (>= 12px)
	var fstats := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(wb._ui_layer, fstats)
	wb.exit_test_run()
	await process_frame
	_check(
		not wb.test_run_active and wb.world_state == null and int(fstats["min_font"]) >= 12 and (fstats["bad"] as Array).is_empty(),
		"V3-1-EditReturnAndFonts",
		"STOP -> EDIT cleanly disposes Sim Lab & restores Workbench; UI min_font=%dpx (>= 12px)" % int(fstats["min_font"])
	)

	root.remove_child(wb)
	wb.free()


func _run_uat_v3_2() -> void:
	_log("\n--- UAT SUITE V3-2: ASYMMETRIC TWO-ROLE VERTICAL SLICE (SEED 6001 · FUN GATE #1) ---")
	var packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	_check(packed != null, "V3-2-SceneLoad", "vertical_slice_stage.tscn loads cleanly")
	if packed == null:
		return
	var sl: VerticalSliceStage = packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame

	# 1. Boot Chief Engineer on Seed 6001 (7 rooms, 10 equipment, 48 dwellers)
	var ws := sl.world_state
	_check(
		ws != null and ws.blueprint_mode and ws.active_role_id == KnowledgeStore.ROLE_ENG and ws.room_order.size() == 7 and ws.equipment.order.size() == 10 and ws.dwellers.count == 48,
		"V3-2-SliceBoot",
		"Sub-Sector 06 boots Seed #6001 as Chief Engineer (7 rooms, 10 equipment, 48 dwellers)"
	)

	# 2. Chief Engineer Equipment Cutaway Workbench opens cleanly & engages 0.25x Tactical Slow-Mo
	for _t in range(22): # 4.4 sim-s -> eq_breaker_life trips
		sl._process(0.20)
	var tripped_eng := "eq_breaker_life" in ws.power_net.tripped_breakers
	sl.open_equipment_workbench("eq_scrubber_01")
	await process_frame
	var wb_open := sl._workbench_modal.visible and ws.clock.tactical_slowmo and absf(ws.clock.get_effective_speed() - 0.25) < 0.01
	var has_clues := _has_ui_text(sl._workbench_modal, "SEVERE") and _has_ui_text(sl._workbench_modal, "SAFE LOCKOUT")
	_check(
		tripped_eng and wb_open and has_clues,
		"V3-2-EngWorkbench",
		"Equipment Cutaway Workbench engages 0.25x slow-mo & renders physical vibration/overload symptoms"
	)

	# 3. Chief Engineer Safe Lockout -> Swap impeller_seal -> Reset Breaker -> Full Recovery
	var air_low := ws.atmosphere.get_room_air("r_hab_deck")
	sl._dispatch_cmd(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": true})
	sl._dispatch_cmd(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal", "mode": "lockout"})
	sl._dispatch_cmd(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": false})
	sl._dispatch_cmd(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_breaker_life"})
	sl.close_equipment_workbench()
	await process_frame
	var slowmo_cleared := not ws.clock.tactical_slowmo
	for _r in range(55): # 11.0 sim-s recovery
		sl._process(0.20)
	var air_rec := ws.atmosphere.get_room_air("r_hab_deck")
	_check(
		slowmo_cleared and ws.power_net.tripped_breakers.is_empty() and air_rec > air_low + 1.0,
		"V3-2-EngRecovery",
		"Safe Lockout seal swap + breaker reset clears slow-mo & recovers Hab air (%.1f%% -> %.1f%%)" % [air_low, air_rec]
	)

	# 4. Same-Seed Role Fork -> Head of IT (Blind Spot + Unauthorized Rejection + Sparking Signal Trace)
	sl.start_role_scenario(KnowledgeStore.ROLE_IT, 6001)
	await process_frame
	ws = sl.world_state
	var blind_ok := str(ws.get_role_view(KnowledgeStore.ROLE_IT, "eq_scrubber_01").get("signal_status", "")) == KnowledgeStore.SIG_NO_SIGNAL
	var sig_it := ws.compute_state_signature()
	ws.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_breaker_life"})
	var reject_res := ws.step_fixed(0.0)
	var rejected := not bool((reject_res["commands"] as Array)[0]["ok"]) and ws.compute_state_signature() == sig_it
	var tr := sl.trace_signal_to("eq_scrubber_01")
	_check(
		ws.active_role_id == KnowledgeStore.ROLE_IT and blind_ok and rejected and str(tr.get("failed_at_eq_id", "")) == "eq_relay_l03" and sl._signal_overlay.active_pulse_count() >= 1,
		"V3-2-ITBlindSpotTrace",
		"Head of IT on Seed 6001 enforces [NO SIGNAL] blind spot, rejects breaker cmd & sparks signal at eq_relay_l03"
	)

	# 5. Head of IT Restores Relay -> Disclosure Card Surfaces -> Verified Report Drives AI Engineering Repair
	sl._dispatch_cmd(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	await process_frame
	var saw_disclosure := _has_ui_text(sl._role_panel, "TRANSMIT VERIFIED FAULT")
	sl._dispatch_cmd(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_VERIFIED})
	for _v in range(90):
		sl._process(0.20)
	_check(
		saw_disclosure and "eq_scrubber_01" in ws.dept_ai.repairs_completed and ws.knowledge.discrepancies_detected == 0,
		"V3-2-ITVerifiedFlow",
		"Restoring Relay L03 unlocks Disclosure Card & VERIFIED report directs AI Engineering to repair Scrubber 01"
	)

	# 6. Head of IT Altered Report Counterfactual -> Diverts AI Engineering & Triggers Discrepancy Audit
	sl.start_role_scenario(KnowledgeStore.ROLE_IT, 6001)
	await process_frame
	ws = sl.world_state
	sl._dispatch_cmd(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	sl._dispatch_cmd(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_ALTER, "divert_eq_id": "eq_gen_01"})
	for _a in range(190): # 38.0 sim-s -> inspect r_gen_deck then walkthrough r_scrubber_bay
		sl._process(0.20)
	_check(
		"r_gen_deck" in ws.dept_ai.inspections_completed and ws.knowledge.discrepancies_detected >= 1 and ws.habitat.it_suspicion >= 40.0,
		"V3-2-ITAlterAudit",
		"ALTERED report diverts AI Engineering to r_gen_deck & subsequent walkthrough triggers DISCREPANCY AUDIT (Susp %.0f%%)" % ws.habitat.it_suspicion
	)

	# 7. Typography (>= 12px) & Touch Target (>= 48px) Audit across Role Console + Equipment Workbench
	var prev_touch := SiloUITheme.touch_mode
	SiloUITheme.touch_mode = true
	var touch_modal := EquipmentWorkbenchModal.new()
	touch_modal.setup()
	var touch_btn_ok := touch_modal._lockout_btn.custom_minimum_size.y >= 48.0
	touch_modal.free()
	SiloUITheme.touch_mode = prev_touch
	sl.start_role_scenario(KnowledgeStore.ROLE_ENG, 6001)
	sl.open_equipment_workbench("eq_scrubber_01")
	await process_frame
	var fstats := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(sl._ui_layer, fstats)
	_check(
		touch_btn_ok and int(fstats["min_font"]) >= 12 and (fstats["bad"] as Array).is_empty(),
		"V3-2-TouchAndFonts",
		"V3-2 Role Console & Cutaway Workbench enforce >=48px Touch buttons & min_font=%dpx (>=12px)" % int(fstats["min_font"])
	)

	root.remove_child(sl)
	sl.free()


func _run_uat_v3_3() -> void:
	_log("\n--- UAT SUITE V3-3: PHYSICAL PARTS LOGISTICS, SPINE HAULS, SAVE V2 & OBSERVER AI ---")
	# 1. All 6 procedural item pictograms load cleanly via SiloUITheme.icon()
	var item_icons_ok := true
	for ik: String in ["item_part_seal", "item_part_relay", "item_part_coil", "item_crate_rations", "item_kit_medical", "item_scrap_stock"]:
		if SiloUITheme.icon(ik) == null:
			item_icons_ok = false
	_check(item_icons_ok, "V3-3-ItemIcons", "All 6 procedural discrete item pictograms load cleanly via SiloUITheme.icon()")

	var packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	if packed == null:
		_check(false, "V3-3-Boot", "vertical_slice_stage.tscn failed to load")
		return
	var sl: VerticalSliceStage = packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame

	# 2. Visible Porter Spine Haul + CrowdRenderer Cargo Badge + Mid-Haul Save v2 / Reload Parity
	sl.start_role_scenario(KnowledgeStore.ROLE_ENG, 6001)
	await process_frame
	var ws := sl.world_state
	sl._dispatch_cmd(WorldState.CMD_DISPATCH_HAUL_PART, {"item_id": "part_seal", "to_room_id": "r_scrubber_bay"})
	var saw_cargo_badge := false
	var saved_mid := false
	var uat_save_path := "user://saves/uat_v3_3_mid_haul.json"
	for _i in range(60):
		sl._process(0.20)
		if sl._crowd_renderer.last_cargo_count >= 1:
			saw_cargo_badge = true
			if not saved_mid:
				saved_mid = sl.save_slice_snapshot(uat_save_path)
			break
	var sig_mid := ws.compute_state_signature()
	for _j in range(60):
		sl._process(0.20)
		if ws.logistics.completed_hauls >= 1:
			break
	var delivered_ok := ws.logistics.completed_hauls == 1 and ws.logistics.get_room_available("r_scrubber_bay", "part_seal") == 1 and bool(ws.logistics.verify_conservation(ws.dwellers)["ok"])
	_check(
		saw_cargo_badge and delivered_ok,
		"V3-3-SpineHaulVisual",
		"Porter visibly carries SEAL cargo badge down Double-Helix Spine & delivers Impeller Seal to Air Scrubber Bay (conserved)"
	)

	# 3. Reload mid-haul Save v2 snapshot & verify exact mid-haul restoration!
	var loaded_ok := sl.load_slice_snapshot(uat_save_path)
	var restored_mid := loaded_ok and ws.compute_state_signature() == sig_mid and ws.logistics.get_carried_count("part_seal", ws.dwellers) == 1
	SaveManager.delete_slot(uat_save_path)
	_check(
		restored_mid,
		"V3-3-MidHaulSaveV2",
		"SaveManager v2 saves & reloads mid-haul Porter Spine state with bit-exact signature parity"
	)

	# 4. Zero-Player Autonomous Observer AI Mode on Seed 6001
	sl.start_role_scenario(KnowledgeStore.ROLE_OBSERVER, 6001)
	await process_frame
	ws = sl.world_state
	for _ob in range(200):
		sl._process(0.20)
	_check(
		ws.active_role_id == KnowledgeStore.ROLE_OBSERVER and ws.logistics.completed_hauls >= 1 and ws.logistics.completed_repairs >= 1 and ws.atmosphere.get_room_air("r_hab_deck") >= 94.0,
		"V3-3-ObserverAI",
		"Zero-player Observer AI autonomously restores relay, hauls seal down Spine, repairs scrubber & stabilizes air (%.1f%%)" % ws.atmosphere.get_room_air("r_hab_deck")
	)

	# 5. Plain-English UI Labels (Zero Cryptic Internal IDs on Action Buttons) + Typography Audit (>= 12px)
	sl.start_role_scenario(KnowledgeStore.ROLE_ENG, 6001)
	sl.open_equipment_workbench("eq_scrubber_01")
	await process_frame
	var plain_eng := _has_ui_text(sl._role_panel, "LIFE-SUPPORT BREAKER") and _has_ui_text(sl._role_panel, "SPINE LOGISTICS") and _has_ui_text(sl._workbench_modal, "DISPATCH PORTER") and not _has_ui_text(sl._role_panel, "eq_breaker_life")
	var fstats := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(sl._ui_layer, fstats)
	sl.start_role_scenario(KnowledgeStore.ROLE_IT, 6001)
	await process_frame
	var plain_it := _has_ui_text(sl._role_panel, "RESTORE SPINE DATA RELAY") and not _has_ui_text(sl._role_panel, "EQ_RELAY_L03")
	_check(
		plain_eng and plain_it and int(fstats["min_font"]) >= 12 and (fstats["bad"] as Array).is_empty(),
		"V3-3-PlainEnglishFonts",
		"V3-3 UI uses plain everyday English (zero raw internal IDs on buttons) & holds min_font=%dpx" % int(fstats["min_font"])
	)

	root.remove_child(sl)
	sl.free()


func _run_uat_v3_4() -> void:
	_log("\n--- UAT SUITE V3-4: FULL 31-ROOM SILO-09 SYSTEMIC CAMPAIGN, TICKET #01, STANDING POLICIES & GUIDED CLARITY ---")
	var packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	if packed == null:
		_check(false, "V3-4-Silo09Boot", "vertical_slice_stage.tscn failed to load")
		return
	var sl: VerticalSliceStage = packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame

	# 1. Boot full 31-room SILO-09 Systemic Campaign (Seed 9001, 800 dwellers, 26 machines, 10-level Floor Rail)
	var bres := sl.start_silo09_campaign(KnowledgeStore.ROLE_ENG, 9001)
	await process_frame
	var ws := sl.world_state
	_check(
		bool(bres.get("ok", false))
		and sl._room_views.size() == 31
		and sl._equipment_views.size() == 26
		and ws.dwellers.count == 800
		and sl._level_rail.visible
		and sl._level_rail.get_child_count() == 11,
		"V3-4-Silo09Boot",
		"Full 31-room SILO-09 mounts 31 RoomBayViews, 26 EquipmentNodeViews, 800 dwellers & L01..L10 Floor Rail"
	)

	# 2. Plain-English Guided Objective Banner + FOCUS BAY camera jump
	var guide_txt := sl._guide_title_lbl.text + " " + sl._guide_body_lbl.text
	var guide_clean := sl._guide_panel.visible and guide_txt.find("STEP 1") != -1 and guide_txt.find("eq_") == -1 and guide_txt.find("l06_") == -1
	sl._guide_focus_btn.pressed.emit()
	await process_frame
	_check(
		guide_clean and sl._camera.target_zoom >= 0.50,
		"V3-4-GuidedBanner",
		"Guided Objective Banner renders plain-English Step 1 (zero raw IDs) & FOCUS BAY zooms smoothly to L06"
	)

	# 3. Standing Policies Live UI Delegation -> autonomous Porter Spine Haul, Pump Repair, Breaker Reset & Ticket #01 Resolved!
	for pid: String in [StandingPolicies.POLICY_AUTO_HAUL, StandingPolicies.POLICY_AUTO_REPAIR, StandingPolicies.POLICY_AUTO_RESET]:
		sl._dispatch_cmd(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": pid, "enabled": true})
	var saw_cargo := false
	for _t in range(280):
		sl._process(0.20)
		if sl._crowd_renderer.last_cargo_count >= 1:
			saw_cargo = true
		if ws.sys_campaign.ticket_01_resolved and ws.power_net.tripped_breakers.is_empty():
			break
	_check(
		saw_cargo
		and ws.sys_campaign.ticket_01_resolved
		and ws.power_net.tripped_breakers.is_empty()
		and bool(ws.logistics.verify_conservation(ws.dwellers)["ok"]),
		"V3-4-StandingPolicies",
		"Standing Policies autonomously haul SEAL down 10-level Spine, fix L06 Pump, reset breaker & resolve Ticket #01 (conserved)"
	)

	# 4. Save v2 + Load v2 mid-campaign parity on 31-room SILO-09
	var uat_s09_save := "user://saves/uat_v3_4_silo09.json"
	var sig_before := ws.compute_state_signature()
	var sv_ok := sl.save_slice_snapshot(uat_s09_save)
	var ld_ok := sl.load_slice_snapshot(uat_s09_save)
	var sig_after := sl.world_state.compute_state_signature()
	SaveManager.delete_slot(uat_s09_save)
	_check(
		sv_ok and ld_ok and sig_before == sig_after and sl.world_state.standing_policies.get_enabled_count() == 3,
		"V3-4-SaveV2Silo09",
		"SaveManager v2 preserves 31-room SILO-09 campaign & Standing Policies with bit-exact signature parity"
	)

	# 5. Head of IT Ticket #01 Asymmetric Play & Disclosure Viewport-Bounds Check on Full 31-Room SILO-09
	sl.start_silo09_campaign(KnowledgeStore.ROLE_IT, 9001)
	await process_frame
	ws = sl.world_state
	var blind_ok := str(ws.get_role_view(KnowledgeStore.ROLE_IT, "eq_pump_l06").get("signal_status", "")) == KnowledgeStore.SIG_NO_SIGNAL
	var has_restore_btn := _has_ui_text(sl._role_panel, "RESTORE L06 RESERVOIR DATA RELAY")
	sl._dispatch_cmd(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l06"})
	await process_frame
	await process_frame
	var live_ok := str(ws.get_role_view(KnowledgeStore.ROLE_IT, "eq_pump_l06").get("signal_status", "")) == KnowledgeStore.SIG_LIVE
	var has_t01_card := _has_ui_text(sl._role_panel, "TICKET #01 DISCLOSURE")
	var vp_w := float(sl.get_viewport_rect().size.x)
	var no_clip_it := sl._role_panel.get_global_rect().end.x <= vp_w + 1.0 and sl._role_panel._close_btn.get_global_rect().end.x <= vp_w + 1.0 and _all_buttons_within_x(sl._role_panel, vp_w + 1.0)
	sl._dispatch_cmd(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_pump_l06", "choice": KnowledgeStore.CHOICE_VERIFIED})
	for _it_t in range(260):
		sl._process(0.20)
		if ws.sys_campaign.ticket_01_resolved:
			break
	_check(
		blind_ok and has_restore_btn and live_ok and has_t01_card and no_clip_it and ws.sys_campaign.ticket_01_resolved,
		"V3-4-Ticket01IT",
		"Head of IT on 31-room SILO-09 lifts blind spot, fits Disclosure card inside %.0fpx (no clip) & steers AI to resolve pump" % vp_w
	)

	# 5b. Manual Safe Lockout Guide Continuity Check (Desktop UAT Defect #1 Regression Guard!)
	sl.start_silo09_campaign(KnowledgeStore.ROLE_ENG, 9001)
	await process_frame
	ws = sl.world_state
	for _tr in range(22):
		sl._process(0.20)
	ws.logistics.containers["l06_water_reservoir_tanks"]["items"]["part_seal"] = 1
	sl._dispatch_cmd(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_pump_l06", "isolated": true})
	sl._dispatch_cmd(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_pump_l06", "comp_id": "impeller_seal", "mode": "lockout", "require_local_part": true})
	sl._dispatch_cmd(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_breaker_life_l06"})
	sl._process(0.20)
	await process_frame
	var lock_guard_ok := (not ws.sys_campaign.ticket_01_resolved) and sl._guide_title_lbl.text.find("RE-ENERGIZE") != -1 and _has_ui_text(sl._role_panel, "RE-ENERGIZE L06 DEEP WATER PUMP")
	sl._dispatch_cmd(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_pump_l06", "isolated": false})
	sl._process(0.20)
	await process_frame
	var reenergized_ok := ws.sys_campaign.ticket_01_resolved and float(ws.equipment.get_instance("eq_pump_l06").get("powered_ratio", 0.0)) >= 0.95 and sl._guide_title_lbl.text.find("ALL SYSTEMS STABLE") != -1
	_check(
		lock_guard_ok and reenergized_ok,
		"V3-4-ManualLockoutGuide",
		"Manual Lockout repair prompts RE-ENERGIZE until lockout clears, then energizes pump (100%%) & resolves Ticket #01"
	)

	# 6. Full 31-Room Typography (>=12px), Plain-English & Touch (>=48px) Audit
	root.remove_child(sl)
	sl.free()
	SiloUITheme.touch_mode = true
	var sl_t: VerticalSliceStage = packed.instantiate() as VerticalSliceStage
	root.add_child(sl_t)
	await process_frame
	sl_t.start_silo09_campaign(KnowledgeStore.ROLE_ENG, 9001)
	sl_t.open_equipment_workbench("eq_pump_l06")
	await process_frame
	var touch_ok := sl_t._menu_btn.custom_minimum_size.y >= 48.0 and sl_t._workbench_modal._lockout_btn.custom_minimum_size.y >= 48.0
	var fstats := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(sl_t._ui_layer, fstats)
	var no_raw_ids := not _has_ui_text(sl_t._role_panel, "eq_breaker_life_l06") and not _has_ui_text(sl_t._role_panel, "eq_pump_l06")
	SiloUITheme.touch_mode = false
	_check(
		touch_ok and no_raw_ids and int(fstats["min_font"]) >= 12 and (fstats["bad"] as Array).is_empty(),
		"V3-4-TouchPlainFonts",
		"Full 31-room SILO-09 UI enforces >=48px Touch targets, plain English (0 raw IDs) & min_font=%dpx" % int(fstats["min_font"])
	)

	root.remove_child(sl_t)
	sl_t.free()


func _run_uat_v3_5() -> void:
	_log("\n--- UAT SUITE V3-5: Component Workbench Art, ScenarioEditor & 12-Room Cold Reserve Zero-Code Proof ---")
	# 1. SiloWorkbench + ScenarioEditor Drawer: load Cold Reserve, add override, validate, save, launch Sim Lab!
	var wb_packed: PackedScene = load("res://src/tools_runtime/silo_workbench.tscn")
	var wb: SiloWorkbench = wb_packed.instantiate() as SiloWorkbench
	root.add_child(wb)
	await process_frame

	var lbp := wb.load_blueprint_file("res://data/blueprints/cold_reserve_09.json")
	wb.set_scenario_drawer_open(true)
	await process_frame
	var drw := wb._scenario_drawer
	var lsc := drw.load_scenario_file("res://data/scenarios/cold_reserve_09.json", false)
	var tmp_sc := "user://scenarios/uat_v3_5_cold_reserve.json"
	var sv_sc := drw.save_current_scenario(tmp_sc)
	var tr_res := wb.enter_test_run_scenario(drw.scenario)
	for _i in range(25):
		wb._process(0.20)
	await process_frame
	var sim_ok := bool(tr_res.get("ok", false)) and wb.world_state != null and wb.world_state.room_order.size() == 12 and ("eq_cr_breaker_life" in wb.world_state.power_net.tripped_breakers)
	_check(
		bool(lbp.get("ok", false)) and bool(lsc.get("ok", false)) and bool(sv_sc.get("ok", false)) and sim_ok,
		"V3-5-ScenarioEditor",
		"SiloWorkbench ScenarioEditor loads, validates, saves & Sim-Lab tests 12-room Cold Reserve (trip verified)"
	)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_sc))
	wb.exit_test_run()

	# Audit ScenarioEditor touch targets & fonts (>= 12px)
	SiloUITheme.touch_mode = true
	var wb_t: SiloWorkbench = wb_packed.instantiate() as SiloWorkbench
	root.add_child(wb_t)
	await process_frame
	wb_t.set_scenario_drawer_open(true)
	await process_frame
	var wb_fstats := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(wb_t._ui_layer, wb_fstats)
	SiloUITheme.touch_mode = false
	_check(
		int(wb_fstats["min_font"]) >= 12 and (wb_fstats["bad"] as Array).is_empty(),
		"V3-5-EditorFonts",
		"SiloWorkbench + ScenarioEditor enforces >=12px typography (min_font=%dpx)" % int(wb_fstats["min_font"])
	)
	root.remove_child(wb_t)
	wb_t.free()
	root.remove_child(wb)
	wb.free()

	# 2. Data-driven discovery of 12-room Cold Reserve in VerticalSliceStage + Style-A Component Workbench artwork!
	var sl_packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	var sl: VerticalSliceStage = sl_packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame
	var discovered_cr := "res://data/scenarios/cold_reserve_09.json" in sl._discovered_scenarios
	sl.start_role_scenario(KnowledgeStore.ROLE_ENG, 9090, "res://data/scenarios/cold_reserve_09.json")
	await process_frame
	sl.open_equipment_workbench("eq_cr_scrubber_01")
	await process_frame
	var strip_cnt := sl._workbench_modal._comp_strip.get_child_count()
	var comp_art_ok := strip_cnt == 3 and _count_textured_rects(sl._workbench_modal._comp_box) >= 3
	var wb_fonts := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(sl._workbench_modal, wb_fonts)
	_check(
		discovered_cr and sl._room_views.size() == 12 and comp_art_ok and int(wb_fonts["min_font"]) >= 12,
		"V3-5-WorkbenchCompArt",
		"Cold Reserve auto-discovered in Live Stage (12 rooms); Cryo-Scrubber Workbench mounts %d Style-A component illustrations (min_font=%dpx)" % [strip_cnt, int(wb_fonts["min_font"])]
	)

	# 3. Play 12-room Cold Reserve as Chief Engineer & Head of IT end-to-end!
	sl.close_equipment_workbench()
	for _i in range(25):
		sl._process(0.20)
	sl._dispatch_cmd(WorldState.CMD_DISPATCH_REPAIR_JOB, {"eq_id": "eq_cr_scrubber_01", "comp_id": "impeller_seal"})
	for _i in range(180):
		sl._process(0.20)
	if "eq_cr_breaker_life" in sl.world_state.power_net.tripped_breakers:
		sl._dispatch_cmd(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "eq_cr_breaker_life"})
		sl._process(0.20)
	var eng_cr_ok := sl.world_state.sys_campaign.ticket_01_resolved and bool(sl.world_state.logistics.verify_conservation(sl.world_state.dwellers)["ok"])
	_check(
		eng_cr_ok,
		"V3-5-ColdReserveEng",
		"Chief Engineer resolves Cold Reserve Cryo-Scrubber crisis via 6-level Spine haul (100% conservation)"
	)

	sl.start_role_scenario(KnowledgeStore.ROLE_IT, 9090, "res://data/scenarios/cold_reserve_09.json")
	await process_frame
	var it_blind := str(sl.world_state.get_role_view(KnowledgeStore.ROLE_IT, "cr_l05_scrubber").get("signal_status", "")) == KnowledgeStore.SIG_NO_SIGNAL
	sl._dispatch_cmd(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_cr_relay_mid"})
	sl._process(0.20)
	await process_frame
	var it_live := str(sl.world_state.get_role_view(KnowledgeStore.ROLE_IT, "cr_l05_scrubber").get("signal_status", "")) == KnowledgeStore.SIG_LIVE
	var it_fits := _all_buttons_within_x(sl._role_panel, 1600.0)
	_check(
		it_blind and it_live and it_fits,
		"V3-5-ColdReserveIT",
		"Head of IT sees Cryo-Scrubber blind spot, restores Mid-Spine Relay & Disclosure fits cleanly inside 1600px"
	)

	root.remove_child(sl)
	sl.free()


func _run_uat_v3_6() -> void:
	_log("\n--- UAT SUITE V3-6: Silo Architect Mode, 1x-20x Observer Survival Lab & Checkpoint Role Fork (Fun Gate #2) ---")
	var arch_packed: PackedScene = load("res://src/tools_runtime/silo_architect_stage.tscn")
	_check(arch_packed != null, "V3-6-SceneLoad", "silo_architect_stage.tscn loads cleanly")
	if arch_packed == null:
		return
	var arch: SiloArchitectStage = arch_packed.instantiate() as SiloArchitectStage
	root.add_child(arch)
	await process_frame

	# 1. Starter 4-level Empty Concrete Shell + Clone SILO-09 + Save to user://blueprints/
	arch.create_starter_blueprint("blank_4l")
	await process_frame
	var starter_ok := arch._room_views.size() == 7 and bool(arch.service.validate(true)["ok"])
	var tmp_bp := "user://blueprints/uat_v3_6_custom_silo.json"
	var sv_bp := arch.save_custom_blueprint("UAT Custom Silo", tmp_bp)
	arch.create_starter_blueprint("clone_silo09")
	await process_frame
	var clone_ok := arch._room_views.size() == 31 and bool(arch.service.validate(true)["ok"])
	arch.load_blueprint_file(tmp_bp)
	await process_frame
	var arch_vp_w := float(arch.get_viewport_rect().size.x)
	var arch_fits := _all_buttons_within_x(arch._arch_panel, arch_vp_w + 1.0)
	var reload_ok := arch._room_views.size() == 7 and str(arch.service.blueprint.get("silo_name", "")) == "UAT CUSTOM SILO"
	_check(
		starter_ok and bool(sv_bp.get("ok", false)) and clone_ok and reload_ok and arch_fits,
		"V3-6-ArchitectBuild",
		"Silo Architect builds 4-level shell, clones 31-room SILO-09, fits cleanly inside %.0fpx & saves/reloads user://blueprints/" % arch_vp_w
	)

	# 2. Launch Observer Survival Lab (1x-20x), verify strict Observer authority, zero right-edge clip & Multi-Seed Comparison!
	var lab_res := arch.enter_observer_lab(7742, 60)
	arch.set_observer_speed(20.0)
	for _i in range(15):
		arch._process(0.10)
	await process_frame
	await process_frame
	var rej_sig := arch.world_state.compute_state_signature()
	arch.world_state.enqueue_command(WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": "arch_scrubber", "comp_id": "impeller_seal", "health": 5.0})
	arch.world_state.step_fixed(0.0)
	var no_cheat_ok := arch.world_state.compute_state_signature() == rej_sig
	var cmp_res := arch.run_multi_seed_comparison(1)
	await process_frame
	var lab_fits := _all_buttons_within_x(arch._lab_panel, arch_vp_w + 1.0)
	var lab_ok := bool(lab_res.get("ok", false)) and arch.observer_lab_active and arch.world_state.survival_report.ticks_recorded >= 40 and no_cheat_ok and cmp_res.size() == 3 and lab_fits
	_check(
		lab_ok,
		"V3-6-ObserverLab20x",
		"Observer Survival Lab runs 20x accelerated AI (%d ticks), blocks dev cheats, compares 3 seeds & fits inside %.0fpx (no clip)" % [arch.world_state.survival_report.ticks_recorded, arch_vp_w]
	)

	# 3. Checkpoint-Forked Committed Role Entry -> VerticalSliceStage (Chief Engineer then Fork Head of IT!)
	var fork_res := arch.enter_role_from_lab(KnowledgeStore.ROLE_ENG, false)
	var cp_path := str(fork_res.get("checkpoint_path", ""))
	var entry_path := str(fork_res.get("active_entry_path", ""))
	var sl_packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	var sl: VerticalSliceStage = sl_packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame
	var loaded_eng := sl.enter_from_fork_snapshot(entry_path, cp_path)
	await process_frame
	var custom_lbl_ok := sl._scenario_badge_lbl.text.find("UAT CUSTOM SILO") != -1
	var eng_fork_ok := loaded_eng and custom_lbl_ok and sl.world_state.active_role_id == KnowledgeStore.ROLE_ENG and sl._room_views.size() == 7 and not sl.world_state.dev_lab_enabled
	# Fork exact same Observer checkpoint as Head of IT!
	sl.switch_role_preserving_fork(KnowledgeStore.ROLE_IT)
	await process_frame
	var it_fork_ok := sl.world_state.active_role_id == KnowledgeStore.ROLE_IT and sl._room_views.size() == 7 and not sl.world_state.dev_lab_enabled
	_check(
		bool(fork_res.get("ok", false)) and eng_fork_ok and it_fork_ok,
		"V3-6-RoleEntryFork",
		"Observer checkpoint auto-saves & forks custom silo cleanly into Chief Engineer and Head of IT (dropdown shows custom silo name, zero leaks)"
	)

	root.remove_child(sl)
	sl.free()
	arch.exit_observer_lab()

	# 4. Touch (>= 48px) & Typography (>= 12px) Audit on Architect + Observer Lab!
	SiloUITheme.touch_mode = true
	var arch_t: SiloArchitectStage = arch_packed.instantiate() as SiloArchitectStage
	root.add_child(arch_t)
	await process_frame
	var fstats := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(arch_t._ui_layer, fstats)
	var touch_ok := arch_t._arch_panel._launch_obs_btn.custom_minimum_size.y >= 48.0 and arch_t._arch_panel._launch_eng_btn.custom_minimum_size.y >= 48.0
	SiloUITheme.touch_mode = false
	_check(
		touch_ok and int(fstats["min_font"]) >= 12 and (fstats["bad"] as Array).is_empty(),
		"V3-6-TouchAndFonts",
		"Silo Architect & Observer Lab enforce >=48px Touch buttons & min_font=%dpx" % int(fstats["min_font"])
	)

	root.remove_child(arch_t)
	arch_t.free()
	root.remove_child(arch)
	arch.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_bp))
	if not cp_path.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cp_path))
	if not entry_path.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(entry_path))


func _run_uat_v3_7() -> void:
	_log("\n--- UAT SUITE V3-7: Water Pressure Graph, Thermal Zones & Quartermaster Role #3 ---")
	var sl_packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	var sl: VerticalSliceStage = sl_packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame

	# 1. Auto-discover Hydro-Thermal Depot 07, boot as Quartermaster, verify F4 Water + F6 Heat lenses & zero right-edge clip!
	var discovered_ht := "res://data/scenarios/hydro_thermal_07.json" in sl._discovered_scenarios
	sl.start_role_scenario(KnowledgeStore.ROLE_QM, 7070, "res://data/scenarios/hydro_thermal_07.json")
	await process_frame
	await process_frame
	var vp_w := float(sl.get_viewport_rect().size.x)
	var qm_fits := _all_buttons_within_x(sl._role_panel, vp_w + 1.0) and _all_buttons_within_x(sl._top_bar, vp_w + 1.0)
	sl._apply_lens("water")
	var water_lens_ok := sl._net_overlay.show_water_graph and sl.world_state.fluid_net.has_water_network and sl.world_state.fluid_net.active_leak_count >= 1
	sl._apply_lens("heat")
	var heat_lens_ok := sl._net_overlay.show_thermal_overlay and sl.world_state.atmosphere.max_temp_c >= 18.0
	_check(
		discovered_ht and sl._room_views.size() == 10 and sl.world_state.active_role_id == KnowledgeStore.ROLE_QM and qm_fits and water_lens_ok and heat_lens_ok,
		"V3-7-HydroThermalBoot",
		"Hydro-Thermal Depot 07 auto-discovered (10 rooms), Quartermaster Console & top bar fit inside %.0fpx, F4 Water & F6 Heat lenses live" % vp_w
	)

	# 2. Quartermaster Live Gameplay: Priority Lane, Workshop Crafting, Ration Relief & 3-Role Cooperation!
	sl._dispatch_cmd(WorldState.CMD_QM_SET_PRIORITY_LANE, {"lane_id": QuartermasterState.LANE_PARTS_EXPRESS})
	sl._dispatch_cmd(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": "part_seal"})
	sl._dispatch_cmd(WorldState.CMD_QM_DISPATCH_RATIONS, {"item_id": "crate_rations"})
	for _i in range(280):
		sl._process(0.20)
		if sl.world_state.quartermaster.completed_crafts >= 1 and sl.world_state.quartermaster.ration_deliveries >= 1 and sl.world_state.fluid_net.active_leak_count == 0:
			break
	await process_frame
	var qm_play_ok := sl.world_state.quartermaster.completed_crafts >= 1 and sl.world_state.quartermaster.ration_deliveries >= 1 and sl.world_state.fluid_net.active_leak_count == 0 and bool(sl.world_state.logistics.verify_conservation(sl.world_state.dwellers)["ok"])
	_check(
		qm_play_ok,
		"V3-7-QuartermasterLoop",
		"Quartermaster crafts Seal on Lathe, dispatches Ration Relief & cooperates with AI IT/Eng to clear water leak (100%% conserved)"
	)

	# 3. Chief Engineer Live Water Valve Control & Touch/Fonts Audit on Quartermaster + Engineer!
	sl.start_role_scenario(KnowledgeStore.ROLE_ENG, 7070, "res://data/scenarios/hydro_thermal_07.json")
	await process_frame
	sl._dispatch_cmd(WorldState.CMD_TOGGLE_FLUID_VALVE, {"eq_id": "ht_valve_main"})
	await process_frame
	var valve_ok := not bool(sl.world_state.equipment.get_instance("ht_valve_main").get("valve_open", true)) and _has_ui_text(sl._role_panel, "SHUT (ISOLATED)")
	var eng_fits := _all_buttons_within_x(sl._role_panel, vp_w + 1.0)
	_check(
		valve_ok and eng_fits,
		"V3-7-EngWaterValve",
		"Chief Engineer toggles Main Water Shutoff Valve live via console with zero right-edge clipping"
	)

	root.remove_child(sl)
	sl.free()

	# 4. Touch (>= 48px) & Typography (>= 12px) Audit on Quartermaster Console
	SiloUITheme.touch_mode = true
	var sl_t: VerticalSliceStage = sl_packed.instantiate() as VerticalSliceStage
	root.add_child(sl_t)
	await process_frame
	sl_t.start_role_scenario(KnowledgeStore.ROLE_QM, 7070, "res://data/scenarios/hydro_thermal_07.json")
	await process_frame
	var fstats := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(sl_t._ui_layer, fstats)
	var touch_ok := sl_t._menu_btn.custom_minimum_size.y >= 48.0 and sl_t._drawer_toggle_btn.custom_minimum_size.y >= 48.0
	var no_raw_ids := not _has_ui_text(sl_t._role_panel, "ht_pump") and not _has_ui_text(sl_t._role_panel, "ht_lathe")
	SiloUITheme.touch_mode = false
	_check(
		touch_ok and no_raw_ids and int(fstats["min_font"]) >= 12 and (fstats["bad"] as Array).is_empty(),
		"V3-7-TouchPlainFonts",
		"Quartermaster Role #3 UI enforces >=48px Touch targets, plain English (0 raw IDs) & min_font=%dpx" % int(fstats["min_font"])
	)
	root.remove_child(sl_t)
	sl_t.free()


func _run_uat_v3_8() -> void:
	_log("\n--- UAT SUITE V3-8: Contextual Cutaway Onboarding Hints & Release Readiness ---")
	# Preserve & restore user onboarding prefs cleanly after headless UAT
	var prefs_backup := ""
	if FileAccess.file_exists(OnboardingHints.DEFAULT_PREFS_PATH):
		var fb := FileAccess.open(OnboardingHints.DEFAULT_PREFS_PATH, FileAccess.READ)
		if fb != null:
			prefs_backup = fb.get_as_text()
			fb.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OnboardingHints.DEFAULT_PREFS_PATH))

	var sl_packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	VerticalSliceStage.pending_scenario_path = "res://data/scenarios/hydro_thermal_07.json"
	VerticalSliceStage.pending_role_id = KnowledgeStore.ROLE_QM
	var sl: VerticalSliceStage = sl_packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame
	await process_frame

	var vp_w := maxf(sl.get_viewport_rect().size.x, 1600.0)
	var strip_vis := sl._directive_card != null and sl._directive_card.visible and sl._directive_card.tip_visible and sl._directive_card.current_hint_id == "qm_priority_lane"
	var strip_rect := sl._directive_card.get_global_rect() if sl._directive_card != null else Rect2()
	var strip_fits := strip_rect.end.x <= vp_w + 1.0 and strip_rect.end.x <= sl._role_panel.get_global_rect().position.x + 2.0
	var no_raw := not _has_ui_text(sl._directive_card, "ht_") and not _has_ui_text(sl._directive_card, "eq_") and not _has_ui_text(sl._directive_card, "CMD_")
	_check(
		strip_vis and strip_fits and no_raw,
		"V3-8-LiveHintStrip",
		"Unified DirectiveCard surfaces plain-English contextual tip on Quartermaster stage without overlapping Right Console"
	)

	# 2. Test GOT IT dismissal advances hint, SKIP ALL disables cleanly, and TIPS toggle re-enables!
	var b_got := _find_button_by_text(sl._directive_card, "GOT IT")
	if b_got != null:
		b_got.pressed.emit()
	await process_frame
	var advanced_ok := sl._directive_card.tip_visible and sl._directive_card.current_hint_id == "qm_lathe_craft"
	var b_skip := _find_button_by_text(sl._directive_card, "SKIP ALL")
	if b_skip != null:
		b_skip.pressed.emit()
	await process_frame
	var skipped_ok := (not sl._directive_card.tip_visible) and sl._hints_toggle_btn.text == "TIPS: OFF"
	sl._hints_toggle_btn.pressed.emit()
	await process_frame
	var reenabled_ok := sl._directive_card.tip_visible and sl._hints_toggle_btn.text == "TIPS: ON"
	_check(
		advanced_ok and skipped_ok and reenabled_ok,
		"V3-8-DismissSkipToggle",
		"GOT IT advances inline tip, SKIP ALL disables cleanly, and TIPS toggle restores contextual tips"
	)

	# 3. Verify Touch (>=48px) & Typography (>=12px) on Unified DirectiveCard
	SiloUITheme.touch_mode = true
	sl._directive_card.apply_touch_metrics()
	await process_frame
	var fstats := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(sl._directive_card, fstats)
	var touch_h_ok := b_got != null and b_got.custom_minimum_size.y >= 48.0 and b_skip != null and b_skip.custom_minimum_size.y >= 48.0
	SiloUITheme.touch_mode = false
	_check(
		touch_h_ok and int(fstats["min_font"]) >= 12 and (fstats["bad"] as Array).is_empty(),
		"V3-8-HintTouchFonts",
		"Unified DirectiveCard enforces >=48px Touch buttons & min_font=%dpx" % int(fstats["min_font"])
	)

	root.remove_child(sl)
	sl.free()

	# 4. Silo Architect & Observer Lab Contextual Hints Verification
	var arch_packed: PackedScene = load("res://src/tools_runtime/silo_architect_stage.tscn")
	SiloArchitectStage.pending_blueprint_path = "res://data/blueprints/hydro_thermal_07.json"
	var arch: SiloArchitectStage = arch_packed.instantiate() as SiloArchitectStage
	root.add_child(arch)
	await process_frame
	await process_frame
	var arch_hint_ok := arch._hint_strip != null and arch._hint_strip.visible and arch._hint_strip.current_hint_id == "arch_build_wire"
	arch.enter_observer_lab()
	await process_frame
	var lab_hint_ok := arch._hint_strip != null and arch._hint_strip.visible and arch._hint_strip.current_hint_id == "arch_survival_lab"
	var arch_skip := _find_button_by_text(arch._hint_strip, "SKIP ALL")
	if arch_skip != null:
		arch_skip.pressed.emit()
	await process_frame
	var arch_hidden_ok := not arch._hint_strip.visible
	_check(
		arch_hint_ok and lab_hint_ok and arch_hidden_ok,
		"V3-8-ArchitectLabHints",
		"Silo Architect & Observer Survival Lab surface mode-specific contextual hints and dismiss cleanly"
	)
	root.remove_child(arch)
	arch.free()

	# Restore user prefs cleanliness
	if not prefs_backup.is_empty():
		var fr := FileAccess.open(OnboardingHints.DEFAULT_PREFS_PATH, FileAccess.WRITE)
		if fr != null:
			fr.store_string(prefs_backup)
			fr.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OnboardingHints.DEFAULT_PREFS_PATH))


func _run_uat_v3_9() -> void:
	_log("\n--- UAT SUITE V3-9: Live-Cutaway Title Screen, Diegetic Top Bar, Pause Menu, Tabbed Console & Epistemic Cutaway Pins ---")

	# 1. Boot atmospheric TitleStage over live animated SILO-09 cutaway + Scenario & Role Picker
	var title_packed: PackedScene = load("res://src/game/title_stage.tscn")
	_check(title_packed != null, "V3-9-TitleSceneLoad", "title_stage.tscn loads cleanly")
	if title_packed != null:
		var ts: TitleStage = title_packed.instantiate() as TitleStage
		root.add_child(ts)
		await process_frame
		await process_frame
		var live_bg := ts.world_state != null and ts._room_views.size() == 31 and ts._crowd_renderer != null
		var title_btns_ok := ts._play_btn != null and ts._scenarios_btn != null and ts._architect_btn != null and ts._classic_btn != null
		ts.open_scenarios_picker()
		await process_frame
		var picker_ok := ts.scenario_picker != null and ts.scenario_picker.visible and ts.scenario_picker.discovered_scenarios.size() >= 4
		var tstats := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
		_audit_ui_fonts(ts._ui_layer, tstats)
		ts.scenario_picker.close_picker()
		_check(
			live_bg and title_btns_ok and picker_ok and int(tstats["min_font"]) >= 12 and (tstats["bad"] as Array).is_empty(),
			"V3-9-TitleAndPicker",
			"TitleStage renders live 31R SILO-09 cutaway behind Start Menu & ScenarioRolePicker (min_font=%dpx)" % int(tstats["min_font"])
		)
		root.remove_child(ts)
		ts.free()

	# 2. Pure Diegetic Top Bar (zero dev EDITOR or role-reset clutter) + Pause Menu + Tabbed Role Console
	var sl_packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	VerticalSliceStage.pending_scenario_path = VerticalSliceStage.SCENARIO_SILO_09
	VerticalSliceStage.pending_role_id = KnowledgeStore.ROLE_ENG
	var sl: VerticalSliceStage = sl_packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame
	await process_frame

	var vp_w := maxf(sl.get_viewport_rect().size.x, 1600.0)
	var no_dev_editor := not _has_ui_text(sl._top_bar, "EDITOR") and not _has_ui_text(sl._top_bar, "ARCHITECT") and not _has_ui_text(sl._top_bar, "OBSERVER")
	var top_has_menu := _has_ui_text(sl._top_bar, "MENU [ESC]") and _has_ui_text(sl._top_bar, "CONSOLE")
	var top_fits := _all_buttons_within_x(sl._top_bar, vp_w + 1.0)
	_check(
		no_dev_editor and top_has_menu and top_fits,
		"V3-9-PureDiegeticTopBar",
		"Gameplay Top Bar strips dev EDITOR / sandbox switches and fits cleanly within viewport"
	)

	# 3. Pause Menu opens cleanly, pauses sim, and restores running state on Resume
	var was_paused := sl.world_state.clock.paused
	sl.open_pause_menu()
	await process_frame
	var pause_open_ok := sl._pause_menu != null and sl._pause_menu.visible and sl.world_state.clock.paused and _has_ui_text(sl._pause_menu, "SWITCH SCENARIO / ROLE")
	sl.close_pause_menu()
	await process_frame
	var pause_close_ok := (not sl._pause_menu.visible) and (sl.world_state.clock.paused == was_paused)
	_check(
		pause_open_ok and pause_close_ok,
		"V3-9-PauseMenuLifecycle",
		"PauseMenuOverlay pauses cleanly on open, exposes Save/Load/Role Switch/Title, and restores pause state on Resume"
	)

	# 4. Tabbed Role Console (OPS / SYSTEMS / LOG) + Collapsible DirectiveCard
	var tabs_ok := sl._role_panel.active_tab == RoleSlicePanel.TAB_OPS and sl._role_panel.get_urgent_count() >= 1
	sl._role_panel.set_active_tab(RoleSlicePanel.TAB_SYSTEMS)
	await process_frame
	var sys_ok := sl._role_panel.active_tab == RoleSlicePanel.TAB_SYSTEMS and _has_ui_text(sl._role_panel, "FULL SWITCHBOARD") and _has_ui_text(sl._role_panel, "STANDING POLICIES")
	sl._role_panel.set_active_tab(RoleSlicePanel.TAB_LOG)
	await process_frame
	var log_ok := sl._role_panel.active_tab == RoleSlicePanel.TAB_LOG and _has_ui_text(sl._role_panel, "CAUSAL INCIDENT CHAIN")
	sl._role_panel.set_active_tab(RoleSlicePanel.TAB_OPS)
	sl._directive_card.set_collapsed(true)
	await process_frame
	var col_ok := sl._directive_card.collapsed and sl._directive_card.visible
	sl._directive_card.set_collapsed(false)
	_check(
		tabs_ok and sys_ok and log_ok and col_ok,
		"V3-9-TabbedConsoleAndDirective",
		"RoleSlicePanel switches cleanly across OPS/SYSTEMS/LOG with urgent badges and collapsible DirectiveCard"
	)

	# 5. Screen-Space Cutaway Alert Pins + Epistemic Blind-Spot Enforcement for Head of IT
	sl._process(0.20)
	await process_frame
	var eng_pins_ok := sl._cutaway_hud != null and not sl._cutaway_hud.active_pins.is_empty()
	sl.start_role_scenario(KnowledgeStore.ROLE_IT, 9001, VerticalSliceStage.SCENARIO_SILO_09)
	await process_frame
	sl._process(0.20)
	await process_frame
	var it_pins := sl._cutaway_hud.active_pins
	var it_no_leak := not it_pins.is_empty()
	for p in it_pins:
		if str(p.get("label", "")).find("FAULT:") != -1:
			it_no_leak = false
	_check(
		eng_pins_ok and it_no_leak,
		"V3-9-EpistemicCutawayPins",
		"CutawayHudOverlay projects live screen-space pins for Engineer and strictly preserves IT blind spots (zero fault leaks)"
	)

	root.remove_child(sl)
	sl.free()


func _run_uat_v3_10() -> void:
	_log("\n--- UAT SUITE V3-10: Interactive 3-Act Teaching Tutorial (First Shift: Engineer -> Head of IT -> Quartermaster) ---")
	var prefs_backup := ""
	if FileAccess.file_exists(TutorialDirector.PREFS_PATH):
		var fb := FileAccess.open(TutorialDirector.PREFS_PATH, FileAccess.READ)
		if fb != null:
			prefs_backup = fb.get_as_text()
			fb.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TutorialDirector.PREFS_PATH))

	# 1. TitleStage surfaces prominent Guided Tutorial CTA for new players
	var title_packed: PackedScene = load("res://src/game/title_stage.tscn")
	var ts: TitleStage = title_packed.instantiate() as TitleStage
	root.add_child(ts)
	await process_frame
	var title_tut_ok := ts._tutorial_btn != null and ts._tutorial_btn.visible and ts._tutorial_btn.text.find("TUTORIAL") != -1
	root.remove_child(ts)
	ts.free()
	_check(
		title_tut_ok,
		"V3-10-TitleTutorialCTA",
		"TitleStage prominently displays PLAY GUIDED TUTORIAL CTA for new players"
	)

	# 2. Boot VerticalSliceStage in Guided Tutorial Mode (Act I -> Act II -> Act III -> Graduation)
	var sl_packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	VerticalSliceStage.pending_tutorial_mode = true
	var sl: VerticalSliceStage = sl_packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame
	await process_frame

	var act1_boot := sl.tutorial_director.active and sl._tutorial_overlay.visible and (not sl._directive_card.visible) and sl._tutorial_overlay.current_step_id == "tut_welcome_camera"
	# Step 1 (Focus) -> Step 2 (Air Lens) -> Step 3 (Send Porter) -> Step 4 (Deliver) -> Step 5 (Workbench) -> Step 6 (Lockout) -> Step 7 (Swap) -> Step 8 (Re-Energize) -> Step 9 (Auto-Crew)
	sl._tutorial_overlay.focus_room_requested.emit("r_scrubber_bay")
	await process_frame
	var s2_ok := sl._tutorial_overlay.current_step_id == "tut_power_lens" and sl._tutorial_overlay.spotlight_rect.size.x > 10.0
	sl._apply_lens("air")
	await process_frame
	var s3_ok := sl._tutorial_overlay.current_step_id == "tut_send_porter"
	sl._dispatch_cmd(WorldState.CMD_DISPATCH_HAUL_PART, {"item_id": "part_seal", "to_room_id": "r_scrubber_bay"})
	await process_frame
	var s4_ok := sl._tutorial_overlay.current_step_id == "tut_wait_delivery"
	for _t in range(180):
		sl._process(0.20)
		if sl._tutorial_overlay.current_step_id == "tut_open_workbench":
			break
	await process_frame
	var s5_ok := sl._tutorial_overlay.current_step_id == "tut_open_workbench"
	sl.open_equipment_workbench("eq_scrubber_01")
	await process_frame
	sl._refresh_visuals(0.05)
	var wb_dock_ok := sl._tutorial_overlay.current_step_id == "tut_safe_lockout" and sl._tutorial_overlay._docked_for_workbench
	sl._dispatch_cmd(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": true})
	await process_frame
	var s7_ok := sl._tutorial_overlay.current_step_id == "tut_swap_seal"
	sl._dispatch_cmd(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal"})
	await process_frame
	var s8_ok := sl._tutorial_overlay.current_step_id == "tut_reenergize_and_reset"
	sl._dispatch_cmd(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": false})
	for br_id in sl.world_state.power_net.tripped_breakers.duplicate():
		sl._dispatch_cmd(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": str(br_id)})
	sl.close_equipment_workbench()
	await process_frame
	var s9_ok := sl._tutorial_overlay.current_step_id == "tut_standing_policies"
	_check(
		act1_boot and s2_ok and s3_ok and s4_ok and s5_ok and wb_dock_ok and s7_ok and s8_ok and s9_ok,
		"V3-10-Act1EngineerFlow",
		"Act I Engineer tutorial guides Focus -> Lens -> Spine Porter -> Workbench Safe Lockout -> Swap -> Re-Energize -> Policies with live spotlights"
	)

	# 3. Act I -> Act II (Head of IT) -> Act III (Quartermaster) -> Graduation
	sl._dispatch_cmd(WorldState.CMD_SET_STANDING_POLICY, {"policy_id": StandingPolicies.POLICY_AUTO_HAUL, "enabled": true})
	await process_frame
	var act2_ok := sl.world_state.active_role_id == KnowledgeStore.ROLE_IT and sl._tutorial_overlay.current_step_id == "tut_it_blindspot"
	sl._dispatch_cmd(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "eq_relay_l03"})
	await process_frame
	var s11_ok := sl._tutorial_overlay.current_step_id == "tut_it_disclosure"
	sl._dispatch_cmd(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "eq_scrubber_01", "choice": KnowledgeStore.CHOICE_VERIFIED})
	await process_frame
	var act3_ok := sl.world_state.active_role_id == KnowledgeStore.ROLE_QM and sl._tutorial_overlay.current_step_id == "tut_qm_supply"
	sl._dispatch_cmd(WorldState.CMD_QM_SET_PRIORITY_LANE, {"lane_id": QuartermasterState.LANE_PARTS_EXPRESS})
	await process_frame
	var s13_ok := sl._tutorial_overlay.current_step_id == "tut_qm_craft"
	sl._dispatch_cmd(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": "part_seal"})
	await process_frame
	var grad_ok := sl._tutorial_overlay.current_step_id == "tut_complete" and sl.tutorial_director.completed and sl._tutorial_overlay._grad_row.visible
	_check(
		act2_ok and s11_ok and act3_ok and s13_ok and grad_ok,
		"V3-10-Act2ITAndAct3QMGraduation",
		"Tutorial transitions seamlessly from Act I -> Act II Head of IT -> Act III Quartermaster -> Graduation"
	)

	# 4. Touch >=48px & Typography >=12px Audit on TutorialOverlay + Clean Exit
	SiloUITheme.touch_mode = true
	sl._tutorial_overlay.apply_touch_metrics()
	await process_frame
	var tstats := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(sl._tutorial_overlay, tstats)
	var touch_h_ok := sl._tutorial_overlay._exit_btn.custom_minimum_size.y >= 48.0 and sl._tutorial_overlay._skip_btn.custom_minimum_size.y >= 48.0
	SiloUITheme.touch_mode = false
	sl.exit_guided_tutorial()
	await process_frame
	var exit_ok := (not sl.tutorial_director.active) and (not sl._tutorial_overlay.visible)
	_check(
		touch_h_ok and exit_ok and int(tstats["min_font"]) >= 12 and (tstats["bad"] as Array).is_empty(),
		"V3-10-TutorialTouchFontsExit",
		"TutorialOverlay enforces >=48px Touch buttons, min_font=%dpx & clean exit back to normal HUD" % int(tstats["min_font"])
	)

	root.remove_child(sl)
	sl.free()

	if not prefs_backup.is_empty():
		var fr := FileAccess.open(TutorialDirector.PREFS_PATH, FileAccess.WRITE)
		if fr != null:
			fr.store_string(prefs_backup)
			fr.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TutorialDirector.PREFS_PATH))


func _run_uat_v3_11() -> void:
	_log("\n--- UAT SUITE V3-11: QM QUOTAS, LEFT-DRAG PAN, MULTI-FAULT PINS & OUTCOME MODAL ---")
	var packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	if packed == null:
		_check(false, "V3-11-Boot", "vertical_slice_stage.tscn failed to load")
		return
	var sl: VerticalSliceStage = packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame

	# 1. Quartermaster live Reserve Quota '+' UI button actually updates reserve_quotas above 2
	sl.start_role_scenario(KnowledgeStore.ROLE_QM, 7070, "res://data/scenarios/hydro_thermal_07.json")
	await process_frame
	sl._role_panel.set_active_tab(RoleSlicePanel.TAB_SYSTEMS)
	await process_frame
	var inc_btns: Array[Button] = []
	_collect_btns_exact(sl._role_panel._sys_controls_box, "+", inc_btns)
	var seal_before := int(sl.world_state.quartermaster.reserve_quotas["part_seal"])
	if inc_btns.size() >= 1:
		inc_btns[0].pressed.emit()
	await process_frame
	var seal_after := int(sl.world_state.quartermaster.reserve_quotas["part_seal"])
	_check(
		inc_btns.size() >= 3 and seal_after == seal_before + 1,
		"V3-11-QMQuotaUI",
		"Quartermaster UI '+' button advances part_seal quota cleanly (%d -> %d)" % [seal_before, seal_after]
	)

	# 2. Multi-fault Engineer OPS & IT Cutaway Pins
	sl.start_role_scenario(KnowledgeStore.ROLE_ENG, 9001, VerticalSliceStage.SCENARIO_SILO_09)
	sl.world_state.equipment.inject_component_health("eq_scrubber_l08", "impeller_seal", 18.0)
	sl._process(0.20)
	sl._process(0.20)
	await process_frame
	var wb_btns: Array[Button] = []
	_collect_btns_substr(sl._role_panel._ops_urgent_box, "WORKBENCH", wb_btns)
	_check(
		wb_btns.size() >= 2,
		"V3-11-MultiFaultOPS",
		"Chief Engineer OPS tab surfaces simultaneous workbench actions (%d cards)" % wb_btns.size()
	)

	# 3. Systemic Victory Outcome Modal + Endless Mode Continuation + Touch/Font Audit
	sl.world_state.clock.total_cycles = sl.world_state.sys_campaign.target_cycles
	sl.world_state.sys_campaign.outcome = SystemicCampaign.OUTCOME_ACTIVE
	sl._process(0.20)
	await process_frame
	var modal_up := sl._outcome_modal != null and sl._outcome_modal.visible and sl._outcome_modal._endless_btn.visible
	var mstats := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	if sl._outcome_modal != null:
		_audit_ui_fonts(sl._outcome_modal, mstats)
		sl._outcome_modal._endless_btn.pressed.emit()
	await process_frame
	var endless_ok := sl.world_state.sys_campaign.endless_continued and sl.world_state.sys_campaign.outcome == SystemicCampaign.OUTCOME_ACTIVE and (not sl._outcome_modal.visible) and sl._clock_lbl.text.find("ENDLESS") != -1
	_check(
		modal_up and endless_ok and int(mstats["min_font"]) >= 12 and (mstats["bad"] as Array).is_empty(),
		"V3-11-OutcomeEndlessModal",
		"Victory opens SystemicOutcomeModal (min_font=%dpx) & CONTINUE INTO ENDLESS resumes watch cleanly" % int(mstats["min_font"])
	)

	# 4. Left-Mouse Drag camera panning check
	var pre_pan := sl._camera.target_position
	var p_dn := InputEventMouseButton.new()
	p_dn.button_index = MOUSE_BUTTON_LEFT
	p_dn.pressed = true
	p_dn.position = Vector2(500.0, 400.0)
	sl._camera._unhandled_input(p_dn)
	var m_mv := InputEventMouseMotion.new()
	m_mv.position = Vector2(620.0, 480.0)
	sl._camera._unhandled_input(m_mv)
	var p_up := InputEventMouseButton.new()
	p_up.button_index = MOUSE_BUTTON_LEFT
	p_up.pressed = false
	p_up.position = Vector2(620.0, 480.0)
	sl._camera._unhandled_input(p_up)
	_check(
		sl._camera.target_position.distance_to(pre_pan) > 40.0,
		"V3-11-LeftDragPan",
		"Desktop Left-Mouse Drag pans CutawayCamera cleanly across world bounds"
	)

	root.remove_child(sl)
	sl.free()


func _run_uat_v3_12() -> void:
	_log("\n--- UAT SUITE V3-12: TIMED WORKBENCH SWAPS, CONTRACTOR LOCKOUT & CREW FATIGUE ---")
	var packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	if packed == null:
		_check(false, "V3-12-Boot", "vertical_slice_stage.tscn failed to load")
		return
	var sl: VerticalSliceStage = packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame

	# 1. Open Workbench on live-energized unit with part on site -> presents both timed SAFE LOCKOUT & HOT-SWAP buttons!
	sl.start_role_scenario(KnowledgeStore.ROLE_ENG, 6001, VerticalSliceStage.SCENARIO_SUBSECTOR_06)
	await process_frame
	var ws := sl.world_state
	ws.logistics.produce_item("r_scrubber_bay", "part_seal", 1)
	sl.open_equipment_workbench("eq_scrubber_01")
	await process_frame
	var dual_ok := _has_ui_text(sl._workbench_modal, "SAFE LOCKOUT (") and _has_ui_text(sl._workbench_modal, "HOT-SWAP (")
	var b_lock_sw := _find_button_prefix(sl._workbench_modal._comp_box, "SAFE LOCKOUT (")
	if b_lock_sw != null:
		b_lock_sw.pressed.emit()
	await process_frame
	var swapping_mid := ws.equipment.has_active_swap("eq_scrubber_01") and sl._workbench_modal._swap_prog_panel.visible
	var scrap_pre := ws.logistics.get_silo_stored("scrap_stock")
	sl.close_equipment_workbench()
	await process_frame
	# Step 1x normal speed past 7.0s -> timed Lockout completes, auto-re-energizes & salvages +1 Scrap!
	for _s in range(42):
		sl._process(0.20)
	var done_ok := (not ws.equipment.has_active_swap("eq_scrubber_01")) and ws.equipment.get_worst_component_health("eq_scrubber_01") >= 95.0 and (not bool(ws.equipment.instances["eq_scrubber_01"]["isolated"]))
	var salvage_ok := ws.logistics.get_silo_stored("scrap_stock") == scrap_pre + 1 and bool(ws.logistics.verify_conservation(ws.dwellers)["ok"])
	_check(
		dual_ok and swapping_mid and done_ok and salvage_ok,
		"V3-12-TimedSwapFlow",
		"Workbench timed SAFE LOCKOUT vs HOT-SWAP runs countdown, auto-re-energizes, and salvages +1 conserved scrap"
	)

	# 2. Thermal Contactor Lockout Manual Override + Crew Overtime Strain UI in RoleSlicePanel + Font Audit
	ws.standing_policies.crew_overtime_fatigue = 74.0
	ws.equipment.instances["eq_breaker_life"]["breaker_tripped"] = true
	ws.equipment.instances["eq_breaker_life"]["breaker_closed"] = false
	ws.equipment.instances["eq_breaker_life"]["auto_reset_lockout_s"] = 25.0
	ws.power_net.solve(0.0, ws.equipment, ws.rooms, ws.room_order)
	ws.knowledge.update_from_world(ws, ws.clock.sim_elapsed_seconds)
	sl._role_panel.set_active_tab(RoleSlicePanel.TAB_SYSTEMS)
	sl._role_panel.refresh(ws, "", "", true)
	await process_frame
	var sys_ok := _has_ui_text(sl._role_panel, "OVERTIME STRAIN") and _has_ui_text(sl._role_panel, "HOT LOCKOUT")
	var lock_btns: Array[Button] = []
	_collect_btns_substr(sl._role_panel._sys_controls_box, "HOT LOCKOUT", lock_btns)
	if not lock_btns.is_empty():
		lock_btns[0].pressed.emit()
	await process_frame
	var manual_reset_ok := float(ws.equipment.instances["eq_breaker_life"]["auto_reset_lockout_s"]) <= 0.0 and not bool(ws.equipment.instances["eq_breaker_life"]["breaker_tripped"])
	var v12_fonts := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(sl._workbench_modal, v12_fonts)
	_audit_ui_fonts(sl._role_panel, v12_fonts)
	_check(
		sys_ok and manual_reset_ok and int(v12_fonts["min_font"]) >= 12 and (v12_fonts["bad"] as Array).is_empty(),
		"V3-12-StrainAndLockoutUI",
		"SYSTEMS tab surfaces Overtime Strain + Contactor Lockout, Manual Reset clears immediately (min_font=%dpx)" % int(v12_fonts["min_font"])
	)

	root.remove_child(sl)
	sl.free()


func _run_uat_v3_13() -> void:
	_log("\n--- UAT SUITE V3-13: IT CUTAWAY THRILLER OVERRIDES, SYSTEMS DESK & UI ALIGNMENT ---")
	var packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	if packed == null:
		_check(false, "V3-13-Boot", "vertical_slice_stage.tscn failed to load")
		return
	var sl: VerticalSliceStage = packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame

	sl.start_role_scenario(KnowledgeStore.ROLE_IT, 9001, VerticalSliceStage.SCENARIO_SILO_09)
	await process_frame
	var ws := sl.world_state
	ws.habitat.it_compute = 48.0
	sl.selected_eq_id = ""
	sl.selected_room_id = "l06_water_reservoir_tanks"
	sl.focus_room("l06_water_reservoir_tanks")
	sl._role_panel.refresh(ws, sl.selected_eq_id, sl.selected_room_id, true)
	await process_frame

	var b_wt := _find_button_prefix(sl._role_panel._selection_box, "PLANT ROOM WIRETAP")
	var b_lk := _find_button_prefix(sl._role_panel._selection_box, "LOCK BLAST DOORS")
	var has_overrides := b_wt != null and b_lk != null
	if b_wt != null:
		b_wt.pressed.emit()
	if b_lk != null:
		b_lk.pressed.emit()
	for _s13 in range(90):
		sl._process(0.20)
	await process_frame

	var rv_l06 := sl._room_views["l06_water_reservoir_tanks"] as RoomBayView
	var tapped_live := bool(rv_l06._wiretapped) and ws.vault.dossiers.size() >= 1
	var door_sealed := ws.is_room_door_locked("l06_water_reservoir_tanks") and str(ws.get_role_view(KnowledgeStore.ROLE_IT, "eq_pump_l06").get("signal_status", "")) == KnowledgeStore.SIG_INFORMANT
	_check(
		has_overrides and tapped_live and door_sealed,
		"V3-13-ITCutawayLevers",
		"Live Stage IT Wiretap + Door Lock render on RoomBayView, uncover Vault dossier & grant Informant eyes"
	)

	sl._role_panel.set_active_tab(RoleSlicePanel.TAB_SYSTEMS)
	sl._role_panel.refresh(ws, sl.selected_eq_id, sl.selected_room_id, true)
	await process_frame
	var it_sys_ok := _has_ui_text(sl._role_panel, "TRUST, AUDIT & SURVEILLANCE") and _has_ui_text(sl._role_panel, "SECTOR OVERRIDES")
	var v13_fonts := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(sl._role_panel, v13_fonts)
	_check(
		it_sys_ok and int(v13_fonts["min_font"]) >= 12 and (v13_fonts["bad"] as Array).is_empty(),
		"V3-13-ITSystemsTab",
		"Head of IT SYSTEMS tab renders Trust, Audit & Sector Overrides cleanly (min_font=%dpx)" % int(v13_fonts["min_font"])
	)

	root.remove_child(sl)
	sl.free()


func _run_uat_v3_14() -> void:
	_log("\n--- UAT SUITE V3-14: UNIFIED 3-ROLE SILO-09 (26 MACHINES, WATER/HEAT LENSES & QUARTERMASTER) ---")
	var picker := ScenarioRolePicker.new()
	picker.open_picker(VerticalSliceStage.SCENARIO_SILO_09, KnowledgeStore.ROLE_QM, false)
	var picker_has_qm := false
	for ch in picker._role_list.get_children():
		if _has_ui_text(ch, "QUARTERMASTER"):
			picker_has_qm = true
			break
	picker.free()
	_check(picker_has_qm, "V3-14-Silo09PickerQM", "ScenarioRolePicker exposes playable Quartermaster Role #3 on canonical SILO-09")

	var packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	if packed == null:
		_check(false, "V3-14-Boot", "vertical_slice_stage.tscn failed to load")
		return
	var sl: VerticalSliceStage = packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame

	var bres := sl.start_role_scenario(KnowledgeStore.ROLE_QM, 9001, VerticalSliceStage.SCENARIO_SILO_09)
	for _i in range(6):
		sl._process(0.20)
	await process_frame
	var ws := sl.world_state
	var boot_ok := (
		bool(bres.get("ok", false))
		and ws.active_role_id == KnowledgeStore.ROLE_QM
		and sl._room_views.size() == 31
		and sl._equipment_views.size() == 26
		and ws.fluid_net.has_water_network
	)
	_check(boot_ok, "V3-14-Silo09QMBoot", "SILO-09 Quartermaster boots cleanly with 31 rooms, 26 machines & active water network")

	var ops_txt_ok := _has_ui_text(sl._role_panel, "Ration Bottling") and _has_ui_text(sl._role_panel, "Cargo Desk")
	var b_rat := _find_button_prefix(sl._role_panel._ops_urgent_box, "DISPATCH RATION RELIEF")
	if b_rat != null:
		b_rat.pressed.emit()
	sl._process(0.20)
	await process_frame
	var rat_ok := ws.quartermaster.has_active_ration_job()

	sl._role_panel.set_active_tab(RoleSlicePanel.TAB_SYSTEMS)
	sl._role_panel.refresh(ws, sl.selected_eq_id, sl.selected_room_id, true)
	await process_frame
	var lathe_ok := _has_ui_text(sl._role_panel, "Deep Foundry Fabrication Lathe")
	var b_seal := _find_button_prefix(sl._role_panel._sys_controls_box, "SEAL (1 SCRAP)")
	if b_seal != null:
		b_seal.pressed.emit()
	sl._process(0.20)
	await process_frame
	var craft_ok := ws.quartermaster.craft_queue.size() >= 1

	sl._apply_lens("water")
	await process_frame
	var water_lens_ok := sl.active_lens == "water"
	sl._apply_lens("heat")
	await process_frame
	var heat_lens_ok := sl.active_lens == "heat"

	var v14_fonts := {"min_font": 99, "bad": [], "hdr_count": 0, "min_hdr": 99}
	_audit_ui_fonts(sl._role_panel, v14_fonts)
	_check(
		ops_txt_ok and rat_ok and lathe_ok and craft_ok and water_lens_ok and heat_lens_ok and int(v14_fonts["min_font"]) >= 12 and (v14_fonts["bad"] as Array).is_empty(),
		"V3-14-QMLoopsAndLenses",
		"SILO-09 QM surfaces Bottler/Cargo (%s), dispatches Rations (%s), shows Deep Lathe (%s), crafts (%s) & Water/Heat (%s/%s, min_font=%dpx)" % [
			str(ops_txt_ok), str(rat_ok), str(lathe_ok), str(craft_ok), str(water_lens_ok), str(heat_lens_ok), int(v14_fonts["min_font"])
		]
	)

	root.remove_child(sl)
	sl.free()


func _run_uat_v3_15() -> void:
	_log("\n--- UAT SUITE V3-15: MOBILE TOUCH ERGONOMICS, ZOOM HITBOXES & RESPONSIVE SCALING ---")
	var packed: PackedScene = load("res://src/game/vertical_slice_stage.tscn")
	if packed == null:
		_check(false, "V3-15-Boot", "vertical_slice_stage.tscn failed to load")
		return
	var sl: VerticalSliceStage = packed.instantiate() as VerticalSliceStage
	root.add_child(sl)
	await process_frame

	sl.start_role_scenario(KnowledgeStore.ROLE_ENG, 9001, VerticalSliceStage.SCENARIO_SILO_09)
	sl.apply_display_settings(true, 1.25)
	for _i in range(4):
		sl._process(0.10)
	await process_frame

	var vp := sl.get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		vp = Vector2(1280.0, 720.0)
	var rp_r := sl._role_panel.get_global_rect()
	var lens_r := sl._lens_panel.get_global_rect()
	var rail_r := sl._level_rail.get_global_rect()
	var dir_r := sl._directive_card.get_global_rect()
	var no_overlap := (not lens_r.intersects(rp_r)) and (not rail_r.intersects(lens_r)) and (not dir_r.intersects(rp_r))
	var panel_in_bounds := rp_r.position.x >= 0.0 and rp_r.end.x <= vp.x + 1.0 and rp_r.end.y <= vp.y + 1.0
	var clean_labels := sl._menu_btn.text == "MENU" and (sl._lens_btns["water"] as Button).text == "WATER"
	var rail_2col := sl._level_rail.columns == 2
	var btns_48 := sl._menu_btn.custom_minimum_size.y >= 48.0 and (sl._lens_btns["water"] as Button).custom_minimum_size.y >= 48.0
	_check(
		no_overlap and panel_in_bounds and clean_labels and rail_2col and btns_48,
		"V3-15-MobileHUDLayout",
		"Touch 1.25x layout keeps RoleSlicePanel/LensBar/2-col Rail inside %.0fx%.0f with non-keyboard >=48px buttons (overlap=%s)" % [
			vp.x, vp.y, str(not no_overlap)
		]
	)

	# Verify zoom-aware touch hitbox picks machine cleanly at overview zoom & opens centered Workbench cleanly inside viewport
	var ev := sl._equipment_views["eq_pump_l06"] as EquipmentNodeView
	var edge_pos := ev.global_position + Vector2(minf(ev.get_world_hitbox(sl._camera.zoom.x, true).size.x * 0.42, 110.0), 0.0)
	var picked := sl._pick_equipment_at(edge_pos)
	sl.open_equipment_workbench("eq_pump_l06")
	await process_frame
	var wb_r := sl._workbench_modal.get_global_rect()
	var wb_fits := wb_r.position.x >= 0.0 and wb_r.end.x <= vp.x + 1.0 and wb_r.position.y >= 0.0 and wb_r.end.y <= vp.y + 1.0
	var wb_clean := sl._workbench_modal._close_btn.text == "CLOSE" and sl._workbench_modal._lockout_btn.custom_minimum_size.y >= 48.0
	sl.close_equipment_workbench()
	_check(
		picked == "eq_pump_l06" and wb_fits and wb_clean,
		"V3-15-ZoomHitboxAndWB",
		"Zoom-aware touch hitbox hits L06 Pump from finger offset (%s) and Workbench fits %.0fx%.0f (%s) with CLOSE >=48px" % [
			picked, vp.x, vp.y, str(wb_r)
		]
	)

	# Restore desktop defaults cleanly before tearing down UAT scene
	sl.apply_display_settings(false, 1.0)
	root.remove_child(sl)
	sl.free()


static func _collect_btns_exact(node: Node, txt: String, out: Array[Button]) -> void:
	if node == null:
		return
	if node is Button and (node as Button).text == txt:
		out.append(node as Button)
	for ch in node.get_children():
		_collect_btns_exact(ch, txt, out)


static func _collect_btns_substr(node: Node, sub: String, out: Array[Button]) -> void:
	if node == null:
		return
	if node is Button and (node as Button).text.find(sub) != -1:
		out.append(node as Button)
	for ch in node.get_children():
		_collect_btns_substr(ch, sub, out)


func _count_textured_rects(node: Node) -> int:
	var n := 0
	if node is TextureRect and (node as TextureRect).texture != null and (node as TextureRect).custom_minimum_size.x >= 48.0:
		n += 1
	for child in node.get_children():
		n += _count_textured_rects(child)
	return n


func _step_stage(stage: SiloStage, frames: int, dt: float) -> void:
	for _i in range(frames):
		stage._process(dt)


func _audit_ui_fonts(node: Node, stats: Dictionary) -> void:
	if node is Label:
		var lbl := node as Label
		var fs := lbl.get_theme_font_size("font_size")
		stats["min_font"] = mini(int(stats["min_font"]), fs)
		if fs < 12:
			(stats["bad"] as Array).append("Label(%s)=%d" % [lbl.text.left(20), fs])
	elif node is Button:
		var btn := node as Button
		var fs := btn.get_theme_font_size("font_size")
		stats["min_font"] = mini(int(stats["min_font"]), fs)
		if fs < 12:
			(stats["bad"] as Array).append("Button(%s)=%d" % [btn.text.left(20), fs])
	elif node is RichTextLabel:
		var rt := node as RichTextLabel
		for key in ["normal_font_size", "bold_font_size", "mono_font_size"]:
			var fs := rt.get_theme_font_size(key)
			stats["min_font"] = mini(int(stats["min_font"]), fs)
			if fs < 12:
				(stats["bad"] as Array).append("Rich(%s)=%d" % [key, fs])
	elif node is HBoxContainer and node.get_child_count() == 2 and node.get_child(0) is Label and node.get_child(1) is Label:
		var l0 := node.get_child(0) as Label
		var l1 := node.get_child(1) as Label
		if l0.text.length() <= 2 and l1.size_flags_horizontal == Control.SIZE_EXPAND_FILL:
			stats["hdr_count"] = int(stats["hdr_count"]) + 1
			var hfs := mini(l0.get_theme_font_size("font_size"), l1.get_theme_font_size("font_size"))
			stats["min_hdr"] = mini(int(stats["min_hdr"]), hfs)
	for child in node.get_children():
		_audit_ui_fonts(child, stats)


func _find_button_by_text(node: Node, target: String) -> Button:
	if node is Button and (node as Button).text == target:
		return node as Button
	for child in node.get_children():
		var found := _find_button_by_text(child, target)
		if found != null:
			return found
	return null


func _find_button_prefix(node: Node, prefix: String) -> Button:
	if node is Button and (node as Button).text.begins_with(prefix):
		return node as Button
	for child in node.get_children():
		var found := _find_button_prefix(child, prefix)
		if found != null:
			return found
	return null


func _has_ui_text(node: Node, needle: String) -> bool:
	if node is Label and (node as Label).text.find(needle) != -1:
		return true
	if node is Button and (node as Button).text.find(needle) != -1:
		return true
	if node is RichTextLabel and (node as RichTextLabel).text.find(needle) != -1:
		return true
	for child in node.get_children():
		if _has_ui_text(child, needle):
			return true
	return false


func _all_buttons_within_x(node: Node, max_x: float) -> bool:
	if node is Button and (node as Button).is_visible_in_tree():
		if (node as Button).get_global_rect().end.x > max_x:
			return false
	for child in node.get_children():
		if not _all_buttons_within_x(child, max_x):
			return false
	return true


func _collect_rich_texts(node: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if node is RichTextLabel:
		out.append((node as RichTextLabel).text)
	for child in node.get_children():
		out.append_array(_collect_rich_texts(child))
	return out


func _find_rich_containing(node: Node, needle: String) -> String:
	for txt in _collect_rich_texts(node):
		if txt.find(needle) != -1:
			return txt
	return ""


func _find_desk_options_hbox(node: Node) -> HBoxContainer:
	if node is HBoxContainer and node.get_child_count() == 3:
		var ok := true
		for child in node.get_children():
			if not (child is PanelContainer):
				ok = false
				break
		if ok:
			return node as HBoxContainer
	for child in node.get_children():
		var found := _find_desk_options_hbox(child)
		if found != null:
			return found
	return null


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
