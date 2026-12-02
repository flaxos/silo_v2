extends RefCounted
## V3-3 (Phase P3) Physical Parts Logistics, Spine Hauls, Safe Interruption Recovery,
## SaveManager v2 Mid-Haul Bit-Exact Parity, v1->v2 Migration & Autonomous Observer Tests.

const SCENARIO_PATH := "res://data/scenarios/slice_subsector_06_fault.json"
const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"
const LAYOUT_PATH := "res://data/silo_layout.json"
const DEPT_PATH := "res://data/departments.json"
const CHAINS_PATH := "res://data/shadow_chains.json"
const CAMP_PATH := "res://data/campaign_config.json"
const INC_PATH := "res://data/it_incidents.json"


func run_tests(ctx) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)

	# 1. All 6 Procedural Item Pictogram Icons Exist on Disk
	for item_id: String in ["part_seal", "part_relay", "part_coil", "crate_rations", "kit_medical", "scrap_stock"]:
		var icon_path := "res://assets/icons/icon_item_%s.png" % item_id
		ctx.assert_true(FileAccess.file_exists(icon_path), "Procedural item icon exists: %s" % icon_path)

	# 2. Discrete Room Containers & Strict Local-Part Enforcement
	var ws := WorldState.new(6001)
	ws.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_ENG, 6001, sim_cfg, bal_cfg)
	ctx.assert_eq(ws.logistics.get_room_item_count("r_supply_bay", "part_seal"), 3, "Supply Bay starts with 3 discrete Impeller Seals")
	ctx.assert_eq(ws.logistics.get_room_item_count("r_scrubber_bay", "part_seal"), 0, "Air Scrubber Bay starts with 0 Impeller Seals on site")
	ctx.assert_true(bool(ws.logistics.verify_conservation(ws.dwellers)["ok"]), "Initial discrete inventory passes conservation check")

	# Attempt repair with require_local_part = true before Porter delivery -> MUST BE REJECTED!
	ws.enqueue_command(WorldState.CMD_SET_EQUIP_ISOLATED, {"eq_id": "eq_scrubber_01", "isolated": true})
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
		"eq_id": "eq_scrubber_01",
		"comp_id": "impeller_seal",
		"mode": "lockout",
		"require_local_part": true,
	})
	var early_res := ws.step_fixed(0.0)
	var early_cmds: Array = early_res["commands"]
	ctx.assert_true(not bool(early_cmds[1]["ok"]), "Repair with require_local_part=true rejected before part physically delivered")
	ctx.assert_eq(str(ws.last_repair_feedback.get("reason", "")), "part_not_in_room", "Rejection reports exact reason part_not_in_room")
	ctx.assert_eq(ws.logistics.get_room_item_count("r_supply_bay", "part_seal"), 3, "Rejected repair consumes zero Supply Bay stock")
	ctx.assert_true(ws.equipment.get_worst_component_health("eq_scrubber_01") < 20.0, "Rejected repair leaves scrubber seal fault active")

	# 3. Real Porter Spine Haul, Deduplication & Strict Mid-Haul Conservation
	ws.enqueue_command(WorldState.CMD_DISPATCH_HAUL_PART, {"item_id": "part_seal", "to_room_id": "r_scrubber_bay"})
	ws.enqueue_command(WorldState.CMD_DISPATCH_HAUL_PART, {"item_id": "part_seal", "to_room_id": "r_scrubber_bay"})
	ws.step_fixed(0.0)
	ctx.assert_eq(ws.logistics.get_active_jobs().size(), 1, "Duplicate haul requests deduplicate into exactly 1 active WorkJob")

	var saw_carrying := false
	var carrier_id := -1
	for _t in range(80): # up to 16 sim-s
		ws.step_fixed(0.20)
		for i in range(ws.dwellers.count):
			if ws.dwellers.carrying_qty[i] > 0 and ws.dwellers.carrying_item_code[i] == DwellerStore.item_id_to_code("part_seal"):
				saw_carrying = true
				carrier_id = i
				var cons_mid := ws.logistics.verify_conservation(ws.dwellers)
				ctx.assert_true(bool(cons_mid["ok"]), "Item conservation holds strictly while Porter carries part_seal mid-Spine")
				break
		if saw_carrying:
			break
	ctx.assert_true(saw_carrying and carrier_id >= 0, "Real Porter picked up part_seal into DwellerStore carrying columns")

	# Finish haul delivery into r_scrubber_bay
	for _t2 in range(60):
		ws.step_fixed(0.20)
		if ws.logistics.completed_hauls >= 1:
			break
	ctx.assert_eq(ws.logistics.completed_hauls, 1, "Porter delivered part_seal across the zero-lift Spine into Air Scrubber Bay")
	ctx.assert_eq(ws.logistics.get_room_item_count("r_supply_bay", "part_seal"), 2, "Supply Bay decremented strictly to 2 Seals")
	ctx.assert_eq(ws.logistics.get_room_item_count("r_scrubber_bay", "part_seal"), 1, "Air Scrubber Bay container now holds 1 Impeller Seal")
	ctx.assert_eq(int(ws.dwellers.carrying_qty[carrier_id]), 0, "Porter cleared carrying_qty after dropoff")
	ctx.assert_true(bool(ws.logistics.verify_conservation(ws.dwellers)["ok"]), "Conservation invariant holds after Spine dropoff")

	# Now repair with require_local_part = true SUCCEEDS and consumes local part!
	ws.enqueue_command(WorldState.CMD_REPAIR_EQUIP_COMPONENT, {
		"eq_id": "eq_scrubber_01",
		"comp_id": "impeller_seal",
		"mode": "lockout",
		"require_local_part": true,
	})
	var ok_res := ws.step_fixed(0.0)
	ctx.assert_true(bool((ok_res["commands"] as Array)[0]["ok"]), "Repair succeeds immediately once part_seal is physically on site")
	ctx.assert_eq(ws.logistics.get_room_item_count("r_scrubber_bay", "part_seal"), 0, "Local part_seal consumed from Air Scrubber Bay container")
	ctx.assert_eq(int(ws.logistics.consumed_in_repairs.get("part_seal", 0)), 1, "Consumed repair ledger incremented strictly to 1")
	ctx.assert_true(bool(ws.logistics.verify_conservation(ws.dwellers)["ok"]), "Conservation invariant (2 live + 1 consumed == 3 initial) holds after repair")

	# 4. Mid-Haul Badge Revocation & Locked Blast-Door Recovery (Zero Lost Parts!)
	var ws_int := WorldState.new(6001)
	ws_int.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_ENG, 6001, sim_cfg, bal_cfg)
	ws_int.enqueue_command(WorldState.CMD_DISPATCH_HAUL_PART, {"item_id": "part_seal", "to_room_id": "r_scrubber_bay"})
	ws_int.step_fixed(0.0)
	var haul_w := -1
	for _i in range(60):
		ws_int.step_fixed(0.20)
		for k in range(ws_int.dwellers.count):
			if ws_int.dwellers.carrying_qty[k] > 0:
				haul_w = k
				break
		if haul_w >= 0:
			break
	ctx.assert_true(haul_w >= 0, "Mid-haul carrier identified for badge-revocation interruption test")
	# IT revokes the carrying Porter's badge mid-haul!
	ws_int.enqueue_command(WorldState.CMD_TOGGLE_BADGE, {"dweller_id": haul_w}, {"role_id": KnowledgeStore.ROLE_IT, "authority": "role"})
	ws_int.step_fixed(0.20)
	ctx.assert_eq(int(ws_int.dwellers.carrying_qty[haul_w]), 0, "Badge-revoked Porter immediately drops carried part safely")
	ctx.assert_eq(int(ws_int.dwellers.active_job_id[haul_w]), -1, "Badge-revoked Porter released from active_job_id")
	ctx.assert_true(ws_int.logistics.interrupted_hauls >= 1, "LogisticsSim records interrupted haul cleanly")
	ctx.assert_true(bool(ws_int.logistics.verify_conservation(ws_int.dwellers)["ok"]), "Zero items lost or duplicated upon mid-haul badge revocation")
	# Another Porter picks up the dropped part and finishes delivery!
	for _i2 in range(100):
		ws_int.step_fixed(0.20)
		if ws_int.logistics.completed_hauls >= 1:
			break
	ctx.assert_eq(ws_int.logistics.completed_hauls, 1, "Replacement Porter recovers dropped part and completes Spine delivery")
	ctx.assert_true(bool(ws_int.logistics.verify_conservation(ws_int.dwellers)["ok"]), "Conservation holds through interruption & recovery")

	# Locked Blast-Door Timeout + Explicit Job Cancellation Safety
	var ws_blk := WorldState.new(6001)
	ws_blk.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_ENG, 6001, sim_cfg, bal_cfg)
	ws_blk.enqueue_command(WorldState.CMD_TOGGLE_DOOR_LOCK, {"room_id": "r_scrubber_bay"})
	ws_blk.enqueue_command(WorldState.CMD_DISPATCH_HAUL_PART, {"item_id": "part_seal", "to_room_id": "r_scrubber_bay"})
	for _b in range(120): # 24 sim-s -> Porter picks up, hits locked door, times out >12s, safely drops cargo
		ws_blk.step_fixed(0.20)
	ctx.assert_true(ws_blk.logistics.interrupted_hauls >= 1, "Locked blast door triggers >12s timeout & safe cargo drop")
	ctx.assert_true(bool(ws_blk.logistics.verify_conservation(ws_blk.dwellers)["ok"]), "Conservation holds cleanly across locked-door timeout")
	var jid_cancel := int(ws_blk.logistics.jobs[0]["id"])
	ws_blk.enqueue_command(WorldState.CMD_CANCEL_WORK_JOB, {"job_id": jid_cancel})
	ws_blk.step_fixed(0.0)
	ctx.assert_eq(str(ws_blk.logistics.get_job_by_id(jid_cancel)["state"]), LogisticsSim.ST_CANCELLED, "Explicit CMD_CANCEL_WORK_JOB cancels job cleanly")
	ctx.assert_true(bool(ws_blk.logistics.verify_conservation(ws_blk.dwellers)["ok"]), "Zero orphaned items/reservations after job cancellation")

	# 5. SaveManager v2 Mid-Haul Bit-Exact Save/Load Parity (100 Fixed Ticks!)
	var ws_a := WorldState.new(6001)
	ws_a.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_ENG, 6001, sim_cfg, bal_cfg)
	ws_a.enqueue_command(WorldState.CMD_DISPATCH_REPAIR_JOB, {"eq_id": "eq_scrubber_01", "comp_id": "impeller_seal", "mode": "lockout"})
	var mid_saved := false
	var save_path := "user://saves/test_v3_3_mid_haul.json"
	for _m in range(70):
		ws_a.step_fixed(0.20)
		var carrying_now := ws_a.logistics.get_carried_count("part_seal", ws_a.dwellers)
		if carrying_now >= 1:
			var ok_sv := SaveManager.save_to_file(ws_a, save_path)
			ctx.assert_true(ok_sv, "SaveManager v2 saves mid-haul systemic snapshot cleanly")
			mid_saved = true
			break
	ctx.assert_true(mid_saved, "Captured exact mid-haul snapshot while Porter was carrying part_seal on Spine")

	var ws_b := WorldState.new(9999) # Completely different initial seed to prove full restoration!
	var ok_ld := SaveManager.load_from_file(ws_b, save_path)
	ctx.assert_true(ok_ld, "SaveManager v2 loads systemic snapshot into fresh WorldState cleanly")
	ctx.assert_eq(ws_b.active_role_id, KnowledgeStore.ROLE_ENG, "Loaded v2 snapshot preserves active_role_id")
	ctx.assert_eq(ws_b.logistics.get_carried_count("part_seal", ws_b.dwellers), 1, "Loaded v2 snapshot restores mid-haul carried part_seal on Porter")
	ctx.assert_eq(ws_b.compute_state_signature(), ws_a.compute_state_signature(), "Immediate post-load v2 state signature is bit-identical")

	# Run BOTH uninterrupted ws_a and reloaded ws_b for 100 fixed ticks (20.0 sim-s) -> repair completes bit-identically!
	for _p in range(100):
		ws_a.step_fixed(0.20)
		ws_b.step_fixed(0.20)
	ctx.assert_eq(ws_b.compute_state_signature(), ws_a.compute_state_signature(), "Mid-haul Save v2 + 100 fixed ticks matches uninterrupted run bit-for-bit")
	ctx.assert_eq(ws_b.rng.get_state(), ws_a.rng.get_state(), "Mid-haul Save v2 + 100 fixed ticks preserves exact 64-bit RNG state")
	ctx.assert_eq(ws_b.logistics.completed_repairs, 1, "Reloaded mid-haul Porter & Tech complete physical scrubber repair cleanly")
	ctx.assert_true(bool(ws_b.logistics.verify_conservation(ws_b.dwellers)["ok"]), "Reloaded v2 snapshot maintains strict item conservation")

	# Tampered blueprint_hash rejection test
	var f_raw := FileAccess.open(save_path, FileAccess.READ)
	var snap_bad: Dictionary = JSON.parse_string(f_raw.get_as_text())
	f_raw.close()
	snap_bad["blueprint_hash"] = "0000000000000000000000000000000000000000000000000000000000000000"
	var sig_guard := ws_b.compute_state_signature()
	ctx.assert_true(not SaveManager.deserialize_world(ws_b, snap_bad), "Tampered blueprint_hash rejected cleanly by SaveManager v2")
	ctx.assert_eq(SaveManager.last_error, "blueprint_hash_mismatch", "Tampered hash reports exact error blueprint_hash_mismatch")
	ctx.assert_eq(ws_b.compute_state_signature(), sig_guard, "Rejected v2 snapshot leaves live WorldState completely untouched")
	SaveManager.delete_slot(save_path)

	# 6. Legacy Save v1 -> v2 Migration Compatibility
	var ws_leg := WorldState.new(4141)
	ws_leg.load_configs(
		sim_cfg, _load_json(LAYOUT_PATH), bal_cfg, _load_json(DEPT_PATH),
		_load_json(CHAINS_PATH), _load_json(CAMP_PATH),
		CampaignDirector.MODE_CAMPAIGN, false, _load_json(INC_PATH), "director", 500
	)
	for _lg in range(5):
		ws_leg.step_fixed(0.20)
	var v1_snap := SaveManager.serialize_world(ws_leg)
	v1_snap["save_version"] = 1
	v1_snap.erase("blueprint_mode")
	v1_snap.erase("systemic")
	(v1_snap["dwellers"] as Dictionary).erase("active_job_id")
	(v1_snap["dwellers"] as Dictionary).erase("carrying_item_code")
	(v1_snap["dwellers"] as Dictionary).erase("carrying_qty")

	var migrated := SaveManager.migrate_v1_to_v2(v1_snap)
	ctx.assert_eq(int(migrated["save_version"]), 2, "migrate_v1_to_v2 bumps save_version from 1 -> 2")
	ctx.assert_eq((migrated["dwellers"]["active_job_id"] as Array).size(), 500, "migrate_v1_to_v2 backfills active_job_id array to exact dweller count")
	var sig_leg := ws_leg.compute_state_signature()
	var ws_leg2 := WorldState.new(4141)
	ws_leg2.load_configs(
		sim_cfg, _load_json(LAYOUT_PATH), bal_cfg, _load_json(DEPT_PATH),
		_load_json(CHAINS_PATH), _load_json(CAMP_PATH),
		CampaignDirector.MODE_CAMPAIGN, false, _load_json(INC_PATH), "director", 500
	)
	ctx.assert_true(SaveManager.deserialize_world(ws_leg2, v1_snap), "Legacy v1 snapshot loads cleanly through SaveManager v2 auto-migration")
	ctx.assert_eq(ws_leg2.compute_state_signature(), sig_leg, "Migrated legacy v1 snapshot matches original SILO-09 signature bit-for-bit")

	# 7. Zero-Player Autonomous Observer Baseline (Both IT AI & Engineering AI!)
	var ws_obs := WorldState.new(6001)
	ws_obs.load_scenario(SCENARIO_PATH, KnowledgeStore.ROLE_OBSERVER, 6001, sim_cfg, bal_cfg)
	ctx.assert_true(ws_obs.dept_ai.dual_observer_mode, "Observer role activates dual autonomous IT + Engineering AI")
	for _ob in range(200): # 40.0 sim-s with ZERO player commands!
		ws_obs.step_fixed(0.20)
	ctx.assert_true(ws_obs.data_net.is_equipment_online("eq_relay_l03"), "Autonomous Observer IT AI restores Spine Data Relay")
	ctx.assert_true(ws_obs.logistics.completed_hauls >= 1, "Autonomous Observer Engineering AI dispatches real Porter Spine haul")
	ctx.assert_true(ws_obs.logistics.completed_repairs >= 1, "Autonomous Observer Engineering AI completes physical scrubber repair")
	ctx.assert_true(ws_obs.power_net.tripped_breakers.is_empty(), "Autonomous Observer resets tripped breaker cleanly")
	ctx.assert_true(ws_obs.atmosphere.get_room_air("r_hab_deck") >= 94.0, "Autonomous Observer recovers Habitation Deck air >= 94%% (got %.1f%%)" % ws_obs.atmosphere.get_room_air("r_hab_deck"))
	ctx.assert_true(bool(ws_obs.logistics.verify_conservation(ws_obs.dwellers)["ok"]), "Autonomous Observer maintains 100% discrete item conservation")

	ws.dispose()
	ws_int.dispose()
	ws_blk.dispose()
	ws_a.dispose()
	ws_b.dispose()
	ws_leg.dispose()
	ws_leg2.dispose()
	ws_obs.dispose()


static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}
