extends RefCounted
## V3-7 (Phase P6A) Verification Suite:
## - FluidNetworkSim (water pressure graph, cistern buffer discharge/refill, filtration purity, leaks, shutoff valves, conservation)
## - RoomAtmosphereSim room-zone Heat (temp_c) & O2/CO2 exchange + hermetic blast-door thermal sealing (O(R+D), zero CFD)
## - Playable Role #3 Quartermaster (Supply & Logistics): strict CommandBus authority, epistemic separation,
##   Porter Spine route squads & priority lanes, Workshop part crafting (powered lathe + exact conservation),
##   Ration Relief dispatches, 3-role AI cooperation, Observer fork & SaveManager v2 bit-exact round-trip!

const SIM_CFG_PATH := "res://data/sim_config.json"
const BAL_CFG_PATH := "res://data/balance_config.json"
const HYDRO_BP_PATH := "res://data/blueprints/hydro_thermal_07.json"
const HYDRO_SC_PATH := "res://data/scenarios/hydro_thermal_07.json"


func run_tests(ctx: Variant) -> void:
	var sim_cfg := _load_json(SIM_CFG_PATH)
	var bal_cfg := _load_json(BAL_CFG_PATH)
	var catalog := EquipmentCatalog.load_from_file()

	# 1. Catalog & Hydro-Thermal Depot 07 Blueprint / Scenario Validation
	ctx.assert_true(catalog.def_order.size() >= 20, "EquipmentCatalog loads >=20 definitions including V3-7 water/thermal/QM equipment")
	for req_def in [
		"eq_def_water_cistern", "eq_def_water_valve", "eq_def_water_filter",
		"eq_def_coolant_chiller", "eq_def_heat_exchanger", "eq_def_steam_manifold",
		"eq_def_parts_lathe", "eq_def_cargo_dispatch", "eq_def_ration_station",
	]:
		ctx.assert_true(catalog.has_def(req_def), "Catalog registers V3-7 def '%s'" % req_def)

	var svc := BlueprintService.new(catalog)
	var load_bp := svc.load_from_file(HYDRO_BP_PATH)
	ctx.assert_true(bool(load_bp.get("ok", false)), "Hydro-Thermal Depot 07 blueprint loads cleanly")
	var val_bp := svc.validate(true)
	ctx.assert_true(bool(val_bp["ok"]) and int(val_bp["error_count"]) == 0 and int(val_bp["warning_count"]) == 0, "Hydro-Thermal Depot 07 validates with 0 errors and 0 warnings")
	ctx.assert_true(not bool(svc.blueprint.get("rules", {}).get("allow_lifts", true)), "Hydro-Thermal Depot 07 preserves canonical zero-lift Spine")
	var sc_raw := _load_json(HYDRO_SC_PATH)
	var val_sc := ScenarioSchema.validate_scenario(sc_raw, catalog, true)
	ctx.assert_true(bool(val_sc["ok"]) and int(val_sc["error_count"]) == 0, "Hydro-Thermal Depot 07 scenario validates cleanly with default_role=quartermaster")

	# Port type compatibility & water wiring in BlueprintService
	var bad_wire := svc.connect_ports("water", "ht_gen", "pwr_out", "ht_cistern", "water_in")
	ctx.assert_true(not bool(bad_wire.get("ok", true)), "BlueprintService rejects incompatible power -> water port connection")
	var compat_w := catalog.are_ports_compatible("eq_def_water_pump", "water_out", "eq_def_water_valve", "water_in", "water")
	ctx.assert_true(bool(compat_w.get("ok", false)), "EquipmentCatalog confirms water_out -> water_in compatibility")

	# 2. FluidNetworkSim: Water Leak, Cistern Buffer Discharge/Refill, Valve Isolation, Filtration Purity & Conservation
	var ws_f := WorldState.new(7070)
	var sc_res := ws_f.load_scenario(HYDRO_SC_PATH, KnowledgeStore.ROLE_ENG, 7070, sim_cfg, bal_cfg)
	ctx.assert_true(bool(sc_res.get("ok", false)), "Hydro-Thermal Depot 07 loads into WorldState as Chief Engineer")
	ctx.assert_eq(ws_f.room_order.size(), 10, "Hydro-Thermal Depot 07 mounts 10 rooms")
	ctx.assert_eq(ws_f.fluid_net.edges.size(), 6, "Hydro-Thermal Depot 07 mounts 6 water pipe edges")
	ctx.assert_true(ws_f.fluid_net.has_water_network, "FluidNetworkSim activates when water pipes are present")
	ctx.assert_true(ws_f.fluid_net.total_allocated_lpm <= ws_f.fluid_net.total_supply_lpm + 0.001, "FluidNetworkSim enforces strict L/min supply conservation")
	ctx.assert_true(ws_f.fluid_net.active_leak_count >= 1 and bool(ws_f.fluid_net.room_water_leak.get("ht_l04_pump", false)), "Failed impeller_seal on ht_pump causes real physical water leak in Deep Pump Bay")
	ctx.assert_true(ws_f.fluid_net.total_leak_lpm >= FluidNetworkSim.FAILED_SEAL_LEAK_LPM - 0.1, "Water leak adds real L/min loss to pipe island")
	ctx.assert_true(float(ws_f.equipment.get_instance("ht_ration_station").get("water_purity_pct", 0.0)) >= 95.0, "Healthy Dual-Stage Water Filter purifies downstream potable water to >=95%")

	# Shutting Main Water Valve isolates pump; Reserve Cistern discharges buffer to keep downstream pressure alive!
	var cis_l0 := float(ws_f.equipment.get_instance("ht_cistern").get("cistern_stored_l", 0.0))
	ws_f.enqueue_command(WorldState.CMD_TOGGLE_FLUID_VALVE, {"eq_id": "ht_valve_main"})
	for _i in range(25):
		ws_f.step_fixed(0.20)
	var cis_l1 := float(ws_f.equipment.get_instance("ht_cistern").get("cistern_stored_l", 0.0))
	var ration_p := float(ws_f.equipment.get_instance("ht_ration_station").get("water_ratio", 0.0))
	ctx.assert_true(not bool(ws_f.equipment.get_instance("ht_valve_main").get("valve_open", true)), "CMD_TOGGLE_FLUID_VALVE shuts Main Water Shutoff Valve")
	ctx.assert_true(cis_l1 < cis_l0 and ration_p >= 0.85, "Reserve Water Cistern discharges buffer (%.1fL -> %.1fL) to keep downstream pressure live while valve is shut" % [cis_l0, cis_l1])

	# Degrade filter cartridge -> downstream purity drops cleanly!
	ws_f.equipment.inject_component_health("ht_filter", "impeller_seal", 5.0)
	ws_f.fluid_net.solve(0.0, ws_f.equipment, ws_f.rooms, ws_f.room_order)
	ctx.assert_true(float(ws_f.equipment.get_instance("ht_ration_station").get("water_purity_pct", 100.0)) < 65.0, "Failed filtration membrane drops downstream water purity below 65%")

	# Repair pump & filter, reopen valve -> zero leaks, full purity, cistern refills!
	ws_f.equipment.repair_component("ht_pump", "impeller_seal")
	ws_f.equipment.repair_component("ht_filter", "impeller_seal")
	ws_f.enqueue_command(WorldState.CMD_TOGGLE_FLUID_VALVE, {"eq_id": "ht_valve_main"})
	for bid in ws_f.power_net.tripped_breakers.duplicate():
		ws_f.enqueue_command(WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": bid})
	for _i in range(25):
		ws_f.step_fixed(0.20)
	var cis_l2 := float(ws_f.equipment.get_instance("ht_cistern").get("cistern_stored_l", 0.0))
	ctx.assert_eq(ws_f.fluid_net.active_leak_count, 0, "Repairing pump impeller seal stops all active water leaks")
	ctx.assert_true(cis_l2 > cis_l1, "Re-opening valve with healthy pump refills Reserve Cistern (%.1fL -> %.1fL)" % [cis_l1, cis_l2])
	ctx.assert_true(float(ws_f.equipment.get_instance("ht_ration_station").get("water_purity_pct", 0.0)) >= 95.0, "Repaired filter restores >=95% water purity")
	ws_f.dispose()

	# 3. RoomAtmosphereSim: Room-Zone Heat (temp_c), O2/CO2 & Hermetic Blast-Door Thermal Isolation
	var ws_cool := WorldState.new(7071)
	ws_cool.load_scenario(HYDRO_SC_PATH, KnowledgeStore.ROLE_ENG, 7071, sim_cfg, bal_cfg)
	ws_cool.equipment.repair_component("ht_pump", "impeller_seal")
	ws_cool.power_net.solve(0.0, ws_cool.equipment, ws_cool.rooms, ws_cool.room_order)
	ws_cool.fluid_net.solve(0.0, ws_cool.equipment, ws_cool.rooms, ws_cool.room_order)

	var ws_hot := WorldState.new(7071)
	ws_hot.load_scenario(HYDRO_SC_PATH, KnowledgeStore.ROLE_ENG, 7071, sim_cfg, bal_cfg)
	ws_hot.equipment.repair_component("ht_pump", "impeller_seal")
	ws_hot.equipment.set_isolated("ht_exchanger", true) # Turn off Turbine Heat Exchanger!
	ws_hot.rooms["ht_l05_gen"]["door_locked"] = true # Seal hot turbine room hermetically!
	ws_hot.power_net.solve(0.0, ws_hot.equipment, ws_hot.rooms, ws_hot.room_order)
	ws_hot.fluid_net.solve(0.0, ws_hot.equipment, ws_hot.rooms, ws_hot.room_order)

	for _t in range(120):
		ws_cool.step_fixed(0.20)
		ws_hot.step_fixed(0.20)

	var t_cooled := ws_cool.atmosphere.get_room_temp("ht_l05_gen")
	var t_uncooled := ws_hot.atmosphere.get_room_temp("ht_l05_gen")
	var t_hab_sealed := ws_hot.atmosphere.get_room_temp("ht_l01_hab")
	ctx.assert_true(t_uncooled > t_cooled + 4.0, "Isolating Heat Exchanger causes turbine bay to overheat (%.1fC vs %.1fC cooled)" % [t_uncooled, t_cooled])
	ctx.assert_true(t_hab_sealed < t_uncooled - 5.0, "Locked blast door hermetically isolates turbine heat from Crown Habitation (%.1fC vs %.1fC)" % [t_hab_sealed, t_uncooled])
	ctx.assert_true(ws_cool.atmosphere.avg_o2_pct >= 19.5 and ws_cool.atmosphere.avg_o2_pct <= 21.5, "Active scrubbers maintain breathable O2 (%.2f%%)" % ws_cool.atmosphere.avg_o2_pct)
	ctx.assert_true(ws_cool.atmosphere.max_co2_ppm < 1500.0, "Active scrubbers keep CO2 well below warning threshold (%.0f ppm)" % ws_cool.atmosphere.max_co2_ppm)
	ws_cool.dispose()
	ws_hot.dispose()

	# 4. Role #3 Quartermaster: Strict CommandBus Authority Matrix (Zero Delta on Reject!) & Epistemic Boundary
	var ws_qm := WorldState.new(7070)
	ws_qm.load_scenario(HYDRO_SC_PATH, KnowledgeStore.ROLE_QM, 7070, sim_cfg, bal_cfg)
	ctx.assert_eq(ws_qm.active_role_id, KnowledgeStore.ROLE_QM, "Hydro-Thermal Depot 07 boots directly into Quartermaster Role #3")

	# Verify Quartermaster cannot flip breakers, toggle water valves, repair components, repair IT relays, wiretap, or inject cheats
	var sig0 := ws_qm.compute_state_signature()
	for bad_cmd in [
		[WorldState.CMD_TOGGLE_EQUIP_BREAKER, {"eq_id": "ht_brk_life"}],
		[WorldState.CMD_TOGGLE_FLUID_VALVE, {"eq_id": "ht_valve_main"}],
		[WorldState.CMD_REPAIR_EQUIP_COMPONENT, {"eq_id": "ht_pump", "comp_id": "impeller_seal"}],
		[WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": "ht_relay_mid"}],
		[WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": "ht_pump", "choice": KnowledgeStore.CHOICE_VERIFIED}],
		[WorldState.CMD_WIRETAP_ROOM, {"room_id": "ht_l04_pump"}],
		[WorldState.CMD_INJECT_COMP_WEAR, {"eq_id": "ht_pump", "comp_id": "impeller_seal", "health": 1.0}],
	]:
		ws_qm.enqueue_command(str(bad_cmd[0]), bad_cmd[1])
	var rej_res := ws_qm.step_fixed(0.0)
	var all_unauth := true
	for r in rej_res["commands"]:
		if bool(r.get("ok", true)) or str(r.get("error", "")) != "unauthorized_role":
			all_unauth = false
	ctx.assert_true(all_unauth, "CommandBus rejects all 7 out-of-authority Engineering/IT/Dev commands for Quartermaster")
	ctx.assert_eq(ws_qm.compute_state_signature(), sig0, "Rejected Quartermaster commands produce ZERO state signature delta")

	# Verify Engineering & IT are rejected on Quartermaster-only commands (zero delta!)
	for other_role in [KnowledgeStore.ROLE_ENG, KnowledgeStore.ROLE_IT]:
		var ws_o := WorldState.new(7070)
		ws_o.load_scenario(HYDRO_SC_PATH, other_role, 7070, sim_cfg, bal_cfg)
		var osig := ws_o.compute_state_signature()
		ws_o.enqueue_command(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": "part_seal"})
		ws_o.enqueue_command(WorldState.CMD_QM_SET_PRIORITY_LANE, {"lane_id": QuartermasterState.LANE_PARTS_EXPRESS})
		ws_o.enqueue_command(WorldState.CMD_QM_ASSIGN_SQUAD, {"squad_id": QuartermasterState.SQUAD_DEEP, "delta": 1})
		ws_o.enqueue_command(WorldState.CMD_QM_DISPATCH_RATIONS, {"item_id": "crate_rations"})
		var ores := ws_o.step_fixed(0.0)
		var o_blocked := true
		for r in ores["commands"]:
			if bool(r.get("ok", true)) or str(r.get("error", "")) != "unauthorized_role":
				o_blocked = false
		ctx.assert_true(o_blocked and ws_o.compute_state_signature() == osig, "Role '%s' is rejected on Quartermaster crafting/squad/ration commands with zero state delta" % other_role)
		ws_o.dispose()

	# Verify IT cannot toggle water valves either!
	var ws_it_v := WorldState.new(7070)
	ws_it_v.load_scenario(HYDRO_SC_PATH, KnowledgeStore.ROLE_IT, 7070, sim_cfg, bal_cfg)
	var iv_sig := ws_it_v.compute_state_signature()
	ws_it_v.enqueue_command(WorldState.CMD_TOGGLE_FLUID_VALVE, {"eq_id": "ht_valve_main"})
	var iv_res := ws_it_v.step_fixed(0.0)
	ctx.assert_true(not bool(iv_res["commands"][0]["ok"]) and str(iv_res["commands"][0]["error"]) == "unauthorized_role" and ws_it_v.compute_state_signature() == iv_sig, "Head of IT is blocked from toggling water valves with zero delta")
	# Also verify IT blind spot over ht_l04_pump hides water pressure & temp!
	var it_blind_rm := ws_it_v.get_role_view(KnowledgeStore.ROLE_IT, "ht_l04_pump")
	ctx.assert_eq(str(it_blind_rm.get("signal_status", "")), KnowledgeStore.SIG_NO_SIGNAL, "Head of IT blind spot still hides Deep Pump Bay behind offline ht_relay_mid")
	ctx.assert_true(not (it_blind_rm.has("water_pressure_pct") or it_blind_rm.has("temp_c")), "IT blind spot leaks neither room water pressure nor room temperature")
	ws_it_v.dispose()

	# Verify Quartermaster epistemic boundary (sees own lathe live, does NOT see exact uninspected Engineering component wear)
	var qm_pump_v := ws_qm.get_role_view(KnowledgeStore.ROLE_QM, "ht_pump")
	var qm_lathe_v := ws_qm.get_role_view(KnowledgeStore.ROLE_QM, "ht_lathe")
	ctx.assert_eq(float(qm_pump_v.get("worst_health_est", 0.0)), -1.0, "Quartermaster does not leak exact internal component wear on Engineering pump")
	ctx.assert_eq(str(qm_lathe_v.get("signal_status", "")), KnowledgeStore.SIG_LIVE, "Quartermaster sees live status on own Workshop Fabrication Lathe")

	# 5. Quartermaster Core Loop: Quotas, Porter Squads, Priority Lanes, Workshop Crafting (Exact Conservation!) & Ration Relief
	ws_qm.enqueue_command(WorldState.CMD_QM_SET_RESERVE_QUOTA, {"item_id": "part_seal", "qty": 4})
	ws_qm.enqueue_command(WorldState.CMD_QM_SET_PRIORITY_LANE, {"lane_id": QuartermasterState.LANE_PARTS_EXPRESS})
	ws_qm.enqueue_command(WorldState.CMD_QM_ASSIGN_SQUAD, {"squad_id": QuartermasterState.SQUAD_DEEP, "delta": 2})
	ws_qm.step_fixed(0.0)
	ctx.assert_eq(int(ws_qm.quartermaster.reserve_quotas["part_seal"]), 4, "Quartermaster updates warehouse reserve quota cleanly")
	ctx.assert_eq(ws_qm.quartermaster.priority_lane, QuartermasterState.LANE_PARTS_EXPRESS, "Quartermaster switches Spine priority lane to Parts Express")
	ctx.assert_true(ws_qm.quartermaster.get_haul_speed_multiplier("part_seal") >= 1.45, "Parts Express + Deep Squad boosts spare-parts Spine haul speed (>=1.45x)")

	# Craft 1x part_seal from scrap_stock on powered Parts Fabrication Lathe!
	var scrap_pre := ws_qm.logistics.get_silo_stored("scrap_stock")
	var seals_pre := ws_qm.logistics.get_silo_stored("part_seal")
	ws_qm.enqueue_command(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": "part_seal"})
	ws_qm.step_fixed(0.0)
	ctx.assert_eq(ws_qm.quartermaster.craft_queue.size(), 1, "CMD_QM_CRAFT_ITEM queues physical seal fabrication on powered lathe")
	ctx.assert_eq(ws_qm.logistics.get_silo_stored("scrap_stock"), scrap_pre - 1, "Crafting immediately consumes 1x scrap_stock from warehouse")
	ctx.assert_true(bool(ws_qm.logistics.verify_conservation(ws_qm.dwellers)["ok"]), "Strict item conservation holds mid-craft")

	# Cut power to lathe (via isolated test) -> crafting pauses cleanly without progressing!
	ws_qm.equipment.set_isolated("ht_lathe", true)
	ws_qm.step_fixed(0.20)
	ws_qm.step_fixed(0.20)
	ctx.assert_true(bool(ws_qm.quartermaster.craft_queue[0]["paused_no_power"]), "Workshop crafting pauses cleanly when Fabrication Lathe loses power")
	ws_qm.equipment.set_isolated("ht_lathe", false)

	# Run 50 fixed steps (10 sim-s > 8.0s craft duration) -> crafted seal completes!
	for _c in range(50):
		ws_qm.step_fixed(0.20)
	ctx.assert_eq(ws_qm.quartermaster.completed_crafts, 1, "Powered Fabrication Lathe finishes crafting 1x Impeller Seal")
	ctx.assert_true(ws_qm.logistics.get_total_item_count("part_seal", ws_qm.dwellers) + int(ws_qm.logistics.consumed_in_repairs.get("part_seal", 0)) == seals_pre + 1, "Crafted seal adds +1 exact conserved seal to Silo economy")
	ctx.assert_true(bool(ws_qm.logistics.verify_conservation(ws_qm.dwellers)["ok"]), "Strict discrete item conservation holds after Workshop crafting")

	# Dispatch Ration Relief + let 3-role AI cooperation resolve the leaking pump!
	ws_qm.habitat.rations_pct = 70.0
	ws_qm.enqueue_command(WorldState.CMD_QM_DISPATCH_RATIONS, {"item_id": "crate_rations"})
	for _coop in range(280):
		ws_qm.step_fixed(0.20)
		if ws_qm.quartermaster.ration_deliveries >= 1 and ws_qm.fluid_net.active_leak_count == 0:
			break
	ctx.assert_true(ws_qm.quartermaster.ration_deliveries >= 1, "Quartermaster Ration Relief Porter physically delivers crate_rations")
	ctx.assert_eq(ws_qm.fluid_net.active_leak_count, 0, "With Quartermaster supplying seals, AI IT + AI Engineering cooperate to fix leaking pump (0 active leaks)")
	ctx.assert_true(bool(ws_qm.logistics.verify_conservation(ws_qm.dwellers)["ok"]), "100% discrete conservation holds across crafting + hauls + repairs + ration relief")
	ws_qm.dispose()

	# 6. SaveManager v2 Bit-Exact Round-Trip (Fluid + Thermal + Mid-Craft Quartermaster!) + Observer Fork into QM
	var ws_s1 := WorldState.new(7075)
	ws_s1.load_scenario(HYDRO_SC_PATH, KnowledgeStore.ROLE_OBSERVER, 7075, sim_cfg, bal_cfg)
	for _i in range(30):
		ws_s1.step_fixed(0.20)
	var fork_cp := "user://saves/test_v3_7_obs_fork.json"
	var fres := ws_s1.enter_role_from_observer(KnowledgeStore.ROLE_QM, fork_cp)
	ctx.assert_true(bool(fres.get("ok", false)) and ws_s1.active_role_id == KnowledgeStore.ROLE_QM and not ws_s1.dev_lab_enabled, "Observer Survival Lab forks cleanly into Quartermaster Role #3")
	ws_s1.enqueue_command(WorldState.CMD_QM_SET_PRIORITY_LANE, {"lane_id": QuartermasterState.LANE_PARTS_EXPRESS})
	ws_s1.enqueue_command(WorldState.CMD_QM_CRAFT_ITEM, {"output_item": "part_seal"})
	for _i in range(12):
		ws_s1.step_fixed(0.20)

	var save_p := "user://saves/test_v3_7_roundtrip.json"
	ctx.assert_true(SaveManager.save_to_file(ws_s1, save_p), "SaveManager v2 saves Fluid + Thermal + mid-craft Quartermaster state")
	var ws_s2 := WorldState.new(1111)
	ctx.assert_true(SaveManager.load_from_file(ws_s2, save_p), "SaveManager v2 loads V3-7 snapshot cleanly")
	ctx.assert_eq(ws_s2.compute_state_signature(), ws_s1.compute_state_signature(), "Loaded V3-7 snapshot matches immediate state signature bit-for-bit")
	for _r in range(80):
		ws_s1.step_fixed(0.20)
		ws_s2.step_fixed(0.20)
	ctx.assert_eq(ws_s2.compute_state_signature(), ws_s1.compute_state_signature(), "SaveManager v2 mid-craft + fluid + thermal reload maintains 80-tick bit-exact determinism")
	SaveManager.delete_slot(save_p)
	SaveManager.delete_slot(fork_cp)
	ws_s1.dispose()
	ws_s2.dispose()


static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}
