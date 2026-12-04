extends SceneTree
## Headless SILO v2 Blueprint & Simulation CLI (ADR-031, ADR-035).
## Shares the exact BlueprintService, TopologyValidator, EquipmentCatalog, and WorldState used by SiloWorkbench.
##
## Usage:
##   godot --headless -s tools/blueprint_cli.gd -- validate --blueprint data/blueprints/testbed_subsector_06.json [--json]
##   godot --headless -s tools/blueprint_cli.gd -- mutate --blueprint <in> --ops-file <ops.json> --out <out> [--json]
##   godot --headless -s tools/blueprint_cli.gd -- simulate --blueprint <bp> [--scenario <sc>] [--seed 6001] [--ticks 100] [--cycles 0] [--json] [--summary-out <path>]
##   godot --headless -s tools/blueprint_cli.gd -- compare --scenario <sc> [--seed 6001] [--ticks 200] [--json] [--summary-out <path>]
##
## Exit codes: 0 = success, 2 = validation/mutation error, 1 = IO/usage error.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var raw_args := OS.get_cmdline_user_args()
	if raw_args.is_empty():
		_fail_usage("Missing subcommand (expected: validate | mutate | simulate | compare).", false)
		return

	var subcmd := raw_args[0].to_lower()
	var flags := _parse_flags(raw_args.slice(1))
	var as_json := bool(flags.get("json", false))

	match subcmd:
		"validate":
			_cmd_validate(flags, as_json)
		"mutate":
			_cmd_mutate(flags, as_json)
		"simulate":
			_cmd_simulate(flags, as_json)
		"compare":
			_cmd_compare(flags, as_json)
		_:
			_fail_usage("Unknown subcommand '%s' (expected: validate | mutate | simulate | compare)." % subcmd, as_json)


func _cmd_validate(flags: Dictionary, as_json: bool) -> void:
	var bp_path := _resolve_path(str(flags.get("blueprint", "data/blueprints/testbed_subsector_06.json")))
	var cat_path := _resolve_path(str(flags.get("catalog", "data/equipment_catalog.json")))
	var catalog := EquipmentCatalog.load_from_file(cat_path)
	var svc := BlueprintService.new(catalog)
	var lr := svc.load_from_file(bp_path)
	if not bool(lr.get("ok", false)):
		_emit_output({"ok": false, "error": str(lr.get("error", "load failed")), "blueprint": bp_path}, as_json)
		quit(1)
		return

	var val := svc.validate(true)
	var out := {
		"ok": bool(val["ok"]),
		"blueprint_id": str(svc.blueprint.get("blueprint_id", "")),
		"hash": svc.get_hash(),
		"error_count": int(val["error_count"]),
		"warning_count": int(val["warning_count"]),
		"diagnostics": val["diagnostics"],
	}
	_emit_output(out, as_json)
	quit(0 if bool(val["ok"]) else 2)


func _cmd_mutate(flags: Dictionary, as_json: bool) -> void:
	var bp_path := _resolve_path(str(flags.get("blueprint", "")))
	var ops_path := _resolve_path(str(flags.get("ops-file", "")))
	var out_path := _resolve_path(str(flags.get("out", bp_path)))
	if bp_path.is_empty() or ops_path.is_empty():
		_fail_usage("mutate requires --blueprint <path> and --ops-file <path>.", as_json)
		return

	var catalog := EquipmentCatalog.load_from_file(_resolve_path(str(flags.get("catalog", "data/equipment_catalog.json"))))
	var svc := BlueprintService.new(catalog)
	var lr := svc.load_from_file(bp_path)
	if not bool(lr.get("ok", false)):
		_emit_output({"ok": false, "error": str(lr.get("error", ""))}, as_json)
		quit(1)
		return

	var of := FileAccess.open(ops_path, FileAccess.READ)
	if of == null:
		_emit_output({"ok": false, "error": "Failed to open ops file: %s" % ops_path}, as_json)
		quit(1)
		return
	var parsed: Variant = JSON.parse_string(of.get_as_text())
	if not (parsed is Array):
		_emit_output({"ok": false, "error": "ops-file must contain a JSON Array."}, as_json)
		quit(1)
		return

	var mres := svc.apply_ops_batch(parsed as Array, true)
	if not bool(mres.get("ok", false)):
		_emit_output(mres, as_json)
		quit(2)
		return

	var sres := svc.save_to_file(out_path, true)
	_emit_output(sres, as_json)
	quit(0 if bool(sres.get("ok", false)) else 1)


func _cmd_simulate(flags: Dictionary, as_json: bool) -> void:
	var scenario_path := _resolve_path(str(flags.get("scenario", "")))
	var bp_path := _resolve_path(str(flags.get("blueprint", "")))
	var scenario: Dictionary = {}
	if not scenario_path.is_empty():
		var sf := FileAccess.open(scenario_path, FileAccess.READ)
		if sf == null:
			_emit_output({"ok": false, "error": "Failed to open scenario: %s" % scenario_path}, as_json)
			quit(1)
			return
		var sp: Variant = JSON.parse_string(sf.get_as_text())
		if sp is Dictionary:
			scenario = sp as Dictionary
			if bp_path.is_empty():
				bp_path = _resolve_path(str(scenario.get("blueprint_path", "data/blueprints/testbed_subsector_06.json")))
	if bp_path.is_empty():
		bp_path = _resolve_path("data/blueprints/testbed_subsector_06.json")

	var catalog := EquipmentCatalog.load_from_file(_resolve_path(str(flags.get("catalog", "data/equipment_catalog.json"))))
	var svc := BlueprintService.new(catalog)
	var lr := svc.load_from_file(bp_path)
	if not bool(lr.get("ok", false)):
		_emit_output({"ok": false, "error": str(lr.get("error", ""))}, as_json)
		quit(1)
		return

	var val := svc.validate(true)
	if not bool(val["ok"]):
		_emit_output({"ok": false, "error": "Blueprint failed validation.", "validation": val}, as_json)
		quit(2)
		return

	var seed_val := int(flags.get("seed", scenario.get("default_seed", 6001)))
	var pop := int(flags.get("pop", scenario.get("population", 48)))
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")

	var ws := WorldState.new(seed_val)
	ws.load_blueprint(svc.blueprint, catalog, sim_cfg, bal_cfg, pop, true)

	for ov in scenario.get("initial_overrides", []):
		if ov is Dictionary:
			var p: Dictionary = (ov.get("payload", {}) as Dictionary).duplicate(true)
			p["authority"] = str(ov.get("authority", "scenario_init"))
			ws.enqueue_command(str(ov.get("cmd", "")), p)
	ws.step_fixed(0.0)

	var ticks := int(flags.get("ticks", 0))
	var cycles := float(flags.get("cycles", 0.0))
	if ticks <= 0:
		if cycles > 0.0:
			ticks = int(ceil((cycles * ws.clock.seconds_per_cycle) / WorldState.FIXED_STEP_SECONDS))
		else:
			ticks = 100

	for _t in range(ticks):
		ws.step_fixed(WorldState.FIXED_STEP_SECONDS)

	var room_summary: Dictionary = {}
	for rid in ws.room_order:
		room_summary[rid] = {
			"power_state": ws.get_room_power_state(rid),
			"air_quality_pct": snappedf(ws.atmosphere.get_room_air(rid), 0.1),
		}

	var out := {
		"ok": true,
		"blueprint_id": str(svc.blueprint.get("blueprint_id", "")),
		"seed": seed_val,
		"ticks": ticks,
		"sim_elapsed_s": snappedf(ws.clock.sim_elapsed_seconds, 0.1),
		"supply_mw": snappedf(ws.power_net.total_supply_mw, 0.2),
		"demand_mw": snappedf(ws.power_net.total_demand_mw, 0.2),
		"allocated_mw": snappedf(ws.power_net.total_allocated_mw, 0.2),
		"tripped_breakers": ws.power_net.tripped_breakers.duplicate(),
		"avg_air_quality_pct": snappedf(ws.atmosphere.avg_air_quality_pct, 0.1),
		"dwellers": ws.dwellers.count,
		"state_signature": ws.compute_state_signature(),
		"rooms": room_summary,
	}
	ws.dispose()

	var sum_out := str(flags.get("summary-out", ""))
	if not sum_out.is_empty():
		var wf := FileAccess.open(_resolve_path(sum_out), FileAccess.WRITE)
		if wf != null:
			wf.store_string(JSON.stringify(out, "  ", true, false) + "\n")
			wf.close()

	_emit_output(out, as_json)
	quit(0)


func _cmd_compare(flags: Dictionary, as_json: bool) -> void:
	## Runs 3 deterministic counterfactual trajectories on the same seed:
	## (1) observer_baseline (no player — autonomous IT + Engineering AI),
	## (2) it_verified (IT repairs relay & transmits verified fault),
	## (3) it_altered (IT repairs relay & diverts Engineering to generator -> Discrepancy Audit).
	var scenario_path := _resolve_path(str(flags.get("scenario", "data/scenarios/slice_subsector_06_fault.json")))
	var seed_val := int(flags.get("seed", 6001))
	var ticks := maxi(40, int(flags.get("ticks", 200)))
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")

	var runs: Dictionary = {}
	for run_key: String in ["observer_baseline", "it_verified", "it_altered"]:
		var role := KnowledgeStore.ROLE_OBSERVER if run_key == "observer_baseline" else KnowledgeStore.ROLE_IT
		var ws := WorldState.new(seed_val)
		var lres := ws.load_scenario(scenario_path, role, seed_val, sim_cfg, bal_cfg)
		if not bool(lres.get("ok", false)):
			ws.dispose()
			_emit_output({"ok": false, "error": str(lres.get("error", "load_failed"))}, as_json)
			quit(1)
			return
		var target_eq := ws.get_primary_fault_target()
		var relay_eq := ws.get_primary_relay_target()
		var divert_eq := ws.get_primary_divert_target()
		var hab_room := ws.resolve_room_tag("hab_deep", ws.resolve_room_tag("housing"))
		if run_key == "it_verified":
			if not relay_eq.is_empty():
				ws.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": relay_eq})
			if not target_eq.is_empty():
				ws.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": target_eq, "choice": KnowledgeStore.CHOICE_VERIFIED})
		elif run_key == "it_altered":
			if not relay_eq.is_empty():
				ws.enqueue_command(WorldState.CMD_REPAIR_DATA_RELAY, {"eq_id": relay_eq})
			if not target_eq.is_empty():
				ws.enqueue_command(WorldState.CMD_FILE_IT_DISCLOSURE, {"eq_id": target_eq, "choice": KnowledgeStore.CHOICE_ALTER, "divert_eq_id": divert_eq})
		for _t in range(ticks):
			ws.step_fixed(WorldState.FIXED_STEP_SECONDS)
		var cons := ws.logistics.verify_conservation(ws.dwellers)
		runs[run_key] = {
			"role": role,
			"sim_elapsed_s": snappedf(ws.clock.sim_elapsed_seconds, 0.1),
			"avg_air_quality_pct": snappedf(ws.atmosphere.avg_air_quality_pct, 0.1),
			"hab_air_pct": snappedf(ws.atmosphere.get_room_air(hab_room), 0.1),
			"tripped_breakers": ws.power_net.tripped_breakers.duplicate(),
			"completed_hauls": ws.logistics.completed_hauls,
			"completed_repairs": ws.logistics.completed_repairs,
			"completed_inspections": ws.logistics.completed_inspections,
			"discrepancies_detected": ws.knowledge.discrepancies_detected,
			"it_suspicion": snappedf(ws.habitat.it_suspicion, 0.1),
			"item_conservation_ok": bool(cons["ok"]),
			"state_signature": ws.compute_state_signature(),
		}
		ws.dispose()

	var sig_ver := str((runs["it_verified"] as Dictionary)["state_signature"])
	var sig_alt := str((runs["it_altered"] as Dictionary)["state_signature"])
	var out := {
		"ok": true,
		"scenario": scenario_path,
		"seed": seed_val,
		"ticks": ticks,
		"counterfactual_diverged": sig_ver != sig_alt,
		"runs": runs,
	}
	var sum_out := str(flags.get("summary-out", ""))
	if not sum_out.is_empty():
		var wf := FileAccess.open(_resolve_path(sum_out), FileAccess.WRITE)
		if wf != null:
			wf.store_string(JSON.stringify(out, "  ", true, false) + "\n")
			wf.close()
	_emit_output(out, as_json)
	quit(0)


func _parse_flags(args: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	var i := 0
	while i < args.size():
		var a := args[i]
		if a.begins_with("--"):
			var k := a.substr(2)
			if i + 1 < args.size() and not args[i + 1].begins_with("--"):
				out[k] = args[i + 1]
				i += 2
			else:
				out[k] = true
				i += 1
		else:
			i += 1
	return out


func _resolve_path(p: String) -> String:
	if p.is_empty():
		return ""
	if p.begins_with("res://") or p.begins_with("user://") or p.begins_with("/"):
		return p
	return "res://" + p


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p: Variant = JSON.parse_string(f.get_as_text())
	return p if p is Dictionary else {}


func _emit_output(data: Dictionary, as_json: bool) -> void:
	if as_json:
		print(JSON.stringify(data, "  ", true, false))
		return
	if bool(data.get("ok", false)):
		print("[OK] %s" % JSON.stringify(data))
	else:
		print("[FAIL] %s" % JSON.stringify(data))


func _fail_usage(msg: String, as_json: bool) -> void:
	_emit_output({"ok": false, "error": msg}, as_json)
	quit(1)
