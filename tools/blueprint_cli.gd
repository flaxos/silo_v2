extends SceneTree
## Complete SILO v2 Blueprint, Scenario & Simulation CLI (ADR-031, ADR-035, ADR-043).
## Shares the exact BlueprintService, ScenarioSchema, TopologyValidator, EquipmentCatalog, and WorldState used by SiloWorkbench.
##
## Usage:
##   godot --headless -s tools/blueprint_cli.gd -- validate --blueprint <bp> | --scenario <sc> [--json]
##   godot --headless -s tools/blueprint_cli.gd -- mutate (--blueprint <in> | --new-blueprint <id> [--silo-name <n>] [--levels 6] [--wing-slots 1]) --ops-file <ops.json> --out <out> [--json]
##   godot --headless -s tools/blueprint_cli.gd -- simulate [--blueprint <bp>] [--scenario <sc>] [--seed 6001] [--role observer] [--ticks 100 | --cycles 2] [--json] [--summary-out <path>]
##   godot --headless -s tools/blueprint_cli.gd -- compare --scenario <sc> [--seed 6001] [--ticks 200 | --cycles 2] [--script-a <a.json> --script-b <b.json>] [--json] [--summary-out <path>]
##   [DISPLAY=:0.0] godot [--headless | --windowed --resolution 1600x900] -s tools/blueprint_cli.gd -- preview --blueprint <bp> [--scenario <sc>] [--lens power|air|data|normal] [--room <rid>] [--ticks 0] --out <png> [--json]
##
## Exit codes: 0 = success, 2 = validation/mutation error, 1 = IO/usage error.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var raw_args := OS.get_cmdline_user_args()
	if raw_args.is_empty():
		_fail_usage("Missing subcommand (expected: validate | mutate | simulate | compare | preview).", false)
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
		"preview":
			await _cmd_preview(flags, as_json)
		_:
			_fail_usage("Unknown subcommand '%s' (expected: validate | mutate | simulate | compare | preview)." % subcmd, as_json)


func _cmd_validate(flags: Dictionary, as_json: bool) -> void:
	var cat_path := _resolve_path(str(flags.get("catalog", "data/equipment_catalog.json")))
	var catalog := EquipmentCatalog.load_from_file(cat_path)
	var sc_arg := str(flags.get("scenario", ""))
	if not sc_arg.is_empty():
		var sc_path := _resolve_path(sc_arg)
		var lsc := ScenarioSchema.load_from_file(sc_path)
		if not bool(lsc.get("ok", false)):
			_emit_output({"ok": false, "error": str(lsc.get("error", "scenario load failed")), "scenario": sc_path}, as_json)
			quit(1)
			return
		var sc: Dictionary = lsc["scenario"]
		var sval := ScenarioSchema.validate_scenario(sc, catalog, true)
		var out := {
			"ok": bool(sval["ok"]),
			"scenario_id": str(sc.get("scenario_id", "")),
			"blueprint_id": str(sc.get("blueprint_id", "")),
			"error_count": int(sval["error_count"]),
			"warning_count": int(sval["warning_count"]),
			"diagnostics": sval["diagnostics"],
		}
		_emit_output(out, as_json)
		quit(0 if bool(sval["ok"]) else 2)
		return

	var bp_path := _resolve_path(str(flags.get("blueprint", "data/blueprints/testbed_subsector_06.json")))
	var svc := BlueprintService.new(catalog)
	var lr := svc.load_from_file(bp_path)
	if not bool(lr.get("ok", false)):
		_emit_output({"ok": false, "error": str(lr.get("error", "load failed")), "blueprint": bp_path}, as_json)
		quit(1)
		return

	var val := svc.validate(true)
	var out_bp := {
		"ok": bool(val["ok"]),
		"blueprint_id": str(svc.blueprint.get("blueprint_id", "")),
		"hash": svc.get_hash(),
		"error_count": int(val["error_count"]),
		"warning_count": int(val["warning_count"]),
		"diagnostics": val["diagnostics"],
	}
	_emit_output(out_bp, as_json)
	quit(0 if bool(val["ok"]) else 2)


func _cmd_mutate(flags: Dictionary, as_json: bool) -> void:
	var new_bp_id := str(flags.get("new-blueprint", ""))
	var bp_path := _resolve_path(str(flags.get("blueprint", "")))
	var ops_path := _resolve_path(str(flags.get("ops-file", "")))
	var out_path := _resolve_path(str(flags.get("out", bp_path)))
	if (bp_path.is_empty() and new_bp_id.is_empty()) or ops_path.is_empty() or out_path.is_empty():
		_fail_usage("mutate requires (--blueprint <path> | --new-blueprint <id>), --ops-file <path>, and --out <path>.", as_json)
		return

	var catalog := EquipmentCatalog.load_from_file(_resolve_path(str(flags.get("catalog", "data/equipment_catalog.json"))))
	var svc := BlueprintService.new(catalog)
	if not new_bp_id.is_empty():
		var sname := str(flags.get("silo-name", new_bp_id.to_upper().replace("_", " ")))
		var lvls := int(flags.get("levels", 4))
		var slots := int(flags.get("wing-slots", 1))
		svc.create_blank_blueprint(new_bp_id, sname, lvls, slots, false)
	else:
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
	of.close()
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
	var role_raw := str(flags.get("role", "observer")).to_lower()
	var role_id := KnowledgeStore.ROLE_OBSERVER if (role_raw == "none" or role_raw == "observer") else role_raw
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var catalog := EquipmentCatalog.load_from_file(_resolve_path(str(flags.get("catalog", "data/equipment_catalog.json"))))

	var ws: WorldState
	var seed_val := int(flags.get("seed", -1))
	var bp_id := ""
	if not scenario_path.is_empty():
		var lsc := ScenarioSchema.load_from_file(scenario_path)
		if not bool(lsc.get("ok", false)):
			_emit_output({"ok": false, "error": str(lsc.get("error", "scenario load failed"))}, as_json)
			quit(1)
			return
		var sc: Dictionary = lsc["scenario"]
		var sval := ScenarioSchema.validate_scenario(sc, catalog, true)
		if not bool(sval["ok"]):
			_emit_output({"ok": false, "error": "Scenario failed validation.", "validation": sval}, as_json)
			quit(2)
			return
		if seed_val <= 0:
			seed_val = int(sc.get("default_seed", 6001))
		ws = WorldState.new(seed_val)
		var lres := ws.load_scenario(scenario_path, role_id, seed_val, sim_cfg, bal_cfg)
		if not bool(lres.get("ok", false)):
			ws.dispose()
			_emit_output({"ok": false, "error": str(lres.get("error", "scenario init failed"))}, as_json)
			quit(1)
			return
		bp_id = str(ws.active_blueprint.get("blueprint_id", ""))
	else:
		if bp_path.is_empty():
			bp_path = _resolve_path("data/blueprints/testbed_subsector_06.json")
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
		if seed_val <= 0:
			seed_val = 6001
		var pop := int(flags.get("pop", 48))
		ws = WorldState.new(seed_val)
		ws.load_blueprint(svc.blueprint, catalog, sim_cfg, bal_cfg, pop, false, role_id)
		bp_id = str(svc.blueprint.get("blueprint_id", ""))

	var ticks := _resolve_ticks(flags, ws, 100)
	for _t in range(ticks):
		ws.step_fixed(WorldState.FIXED_STEP_SECONDS)

	var room_summary: Dictionary = {}
	for rid in ws.room_order:
		room_summary[rid] = {
			"power_state": ws.get_room_power_state(rid),
			"air_quality_pct": snappedf(ws.atmosphere.get_room_air(rid), 0.1),
		}
	var cons := ws.logistics.verify_conservation(ws.dwellers)

	var out := {
		"ok": true,
		"blueprint_id": bp_id,
		"scenario_id": ws.active_scenario_id,
		"role": role_id,
		"seed": seed_val,
		"ticks": ticks,
		"sim_elapsed_s": snappedf(ws.clock.sim_elapsed_seconds, 0.1),
		"supply_mw": snappedf(ws.power_net.total_supply_mw, 0.2),
		"demand_mw": snappedf(ws.power_net.total_demand_mw, 0.2),
		"allocated_mw": snappedf(ws.power_net.total_allocated_mw, 0.2),
		"tripped_breakers": ws.power_net.tripped_breakers.duplicate(),
		"avg_air_quality_pct": snappedf(ws.atmosphere.avg_air_quality_pct, 0.1),
		"dwellers": ws.dwellers.count,
		"completed_hauls": ws.logistics.completed_hauls,
		"completed_repairs": ws.logistics.completed_repairs,
		"completed_inspections": ws.logistics.completed_inspections,
		"causal_events_count": ws.causal_log.events.size(),
		"item_conservation_ok": bool(cons["ok"]),
		"state_signature": ws.compute_state_signature(),
		"rooms": room_summary,
	}
	ws.dispose()
	_write_summary_if_requested(flags, out)
	_emit_output(out, as_json)
	quit(0)


func _cmd_compare(flags: Dictionary, as_json: bool) -> void:
	## Runs deterministic counterfactual trajectories on the same seed:
	## - If --script-a and --script-b are provided, compares those two JSON action scripts.
	## - Otherwise runs the canonical 3-way counterfactual (observer_baseline, it_verified, it_altered).
	var scenario_path := _resolve_path(str(flags.get("scenario", "data/scenarios/slice_subsector_06_fault.json")))
	var seed_val := int(flags.get("seed", 6001))
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")

	var script_a_path := _resolve_path(str(flags.get("script-a", "")))
	var script_b_path := _resolve_path(str(flags.get("script-b", "")))
	if not script_a_path.is_empty() or not script_b_path.is_empty():
		if script_a_path.is_empty() or script_b_path.is_empty():
			_fail_usage("compare with scripts requires both --script-a <path> and --script-b <path>.", as_json)
			return
		var sa := _load_action_script(script_a_path)
		var sb := _load_action_script(script_b_path)
		if not bool(sa.get("ok", false)) or not bool(sb.get("ok", false)):
			_emit_output({"ok": false, "error": "Failed to load comparison scripts.", "a": sa, "b": sb}, as_json)
			quit(1)
			return
		var res_a := _run_scripted_trajectory(scenario_path, seed_val, flags, sa, sim_cfg, bal_cfg)
		var res_b := _run_scripted_trajectory(scenario_path, seed_val, flags, sb, sim_cfg, bal_cfg)
		if not bool(res_a.get("ok", false)) or not bool(res_b.get("ok", false)):
			_emit_output({"ok": false, "error": "Scripted compare run failed.", "script_a": res_a, "script_b": res_b}, as_json)
			quit(1)
			return
		var out_s := {
			"ok": true,
			"mode": "scripted",
			"scenario": scenario_path,
			"seed": seed_val,
			"ticks": int(res_a["ticks"]),
			"counterfactual_diverged": str(res_a["state_signature"]) != str(res_b["state_signature"]),
			"runs": {"script_a": res_a, "script_b": res_b},
		}
		_write_summary_if_requested(flags, out_s)
		_emit_output(out_s, as_json)
		quit(0)
		return

	var runs: Dictionary = {}
	var ticks_used := 200
	for run_key: String in ["observer_baseline", "it_verified", "it_altered"]:
		var role := KnowledgeStore.ROLE_OBSERVER if run_key == "observer_baseline" else KnowledgeStore.ROLE_IT
		var ws := WorldState.new(seed_val)
		var lres := ws.load_scenario(scenario_path, role, seed_val, sim_cfg, bal_cfg)
		if not bool(lres.get("ok", false)):
			ws.dispose()
			_emit_output({"ok": false, "error": str(lres.get("error", "load_failed"))}, as_json)
			quit(1)
			return
		ticks_used = maxi(40, _resolve_ticks(flags, ws, 200))
		var target_eq := ws.get_primary_fault_target()
		var relay_eq := ws.get_primary_relay_target()
		var divert_eq := ws.get_primary_divert_target()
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
		for _t in range(ticks_used):
			ws.step_fixed(WorldState.FIXED_STEP_SECONDS)
		runs[run_key] = _collect_run_metrics(ws, role, ticks_used)
		ws.dispose()

	var sig_ver := str((runs["it_verified"] as Dictionary)["state_signature"])
	var sig_alt := str((runs["it_altered"] as Dictionary)["state_signature"])
	var out := {
		"ok": true,
		"mode": "default_counterfactual",
		"scenario": scenario_path,
		"seed": seed_val,
		"ticks": ticks_used,
		"counterfactual_diverged": sig_ver != sig_alt,
		"runs": runs,
	}
	_write_summary_if_requested(flags, out)
	_emit_output(out, as_json)
	quit(0)


func _cmd_preview(flags: Dictionary, as_json: bool) -> void:
	var out_path := str(flags.get("out", ""))
	if out_path.is_empty():
		_fail_usage("preview requires --out <png_path>.", as_json)
		return
	var scenario_path := _resolve_path(str(flags.get("scenario", "")))
	var bp_path := _resolve_path(str(flags.get("blueprint", "")))
	var lens := str(flags.get("lens", "power")).to_lower()
	var focus_room := str(flags.get("room", ""))
	var width := int(flags.get("width", 1600))
	var height := int(flags.get("height", 900))
	var ticks := int(flags.get("ticks", 0))
	var role_id := str(flags.get("role", "dev_lab")).to_lower()
	var seed_val := int(flags.get("seed", 6001))

	var catalog := EquipmentCatalog.load_from_file(_resolve_path(str(flags.get("catalog", "data/equipment_catalog.json"))))
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")

	var ws: WorldState = null
	var bp: Dictionary = {}
	if not scenario_path.is_empty():
		ws = WorldState.new(seed_val)
		var lres := ws.load_scenario(scenario_path, role_id if role_id != "dev_lab" else KnowledgeStore.ROLE_OBSERVER, seed_val, sim_cfg, bal_cfg)
		if not bool(lres.get("ok", false)):
			ws.dispose()
			_emit_output({"ok": false, "error": str(lres.get("error", "scenario load failed"))}, as_json)
			quit(1)
			return
		bp = ws.active_blueprint
		for _t in range(ticks):
			ws.step_fixed(WorldState.FIXED_STEP_SECONDS)
	else:
		if bp_path.is_empty():
			bp_path = _resolve_path("data/blueprints/testbed_subsector_06.json")
		var svc := BlueprintService.new(catalog)
		var lr := svc.load_from_file(bp_path)
		if not bool(lr.get("ok", false)):
			_emit_output({"ok": false, "error": str(lr.get("error", "blueprint load failed"))}, as_json)
			quit(1)
			return
		bp = svc.blueprint
		if ticks > 0:
			ws = WorldState.new(seed_val)
			ws.load_blueprint(bp, catalog, sim_cfg, bal_cfg, int(flags.get("pop", 48)), true)
			for _t in range(ticks):
				ws.step_fixed(WorldState.FIXED_STEP_SECONDS)

	if DisplayServer.get_name() == "headless":
		var res := BlueprintPreviewRenderer.render_headless_schematic(bp, catalog, ws, lens, focus_room, width, height, out_path)
		if ws != null:
			ws.dispose()
		_emit_output(res, as_json)
		quit(0 if bool(res.get("ok", false)) else 1)
		return

	# Live Vulkan / GPU Cutaway Preview capture!
	var stage := Node2D.new()
	stage.name = "PreviewStage"
	root.add_child(stage)

	var ambient := CanvasModulate.new()
	ambient.color = Color(0.58, 0.62, 0.68, 1.0)
	stage.add_child(ambient)

	var cutaway := Node2D.new()
	stage.add_child(cutaway)
	var light_tex := CutawayLayoutBuilder.create_radial_light_texture()
	var add_mat := CutawayLayoutBuilder.create_unshaded_add_material()
	var built := CutawayLayoutBuilder.build_cutaway(cutaway, bp, catalog, light_tex, add_mat)
	var room_views: Dictionary = built["room_views"]
	var room_rect_map: Dictionary = built["room_rect_map"]
	var eq_views: Dictionary = built["equipment_views"]
	var outer_rect: Rect2 = built["outer_rect"]

	var net_ov := NetworkGraphOverlay.new()
	stage.add_child(net_ov)
	var spine_w := float((bp.get("grid", {}) as Dictionary).get("spine_width", 768.0))
	net_ov.bind_scene(eq_views, room_rect_map, spine_w)
	net_ov.view_role_id = role_id
	net_ov.show_power_graph = (lens == "power")
	net_ov.show_data_graph = (lens == "data")
	net_ov.show_air_overlay = (lens in ["air", "power", "data"])
	if ws != null:
		for rid in room_views.keys():
			var rv: RoomBayView = room_views[rid]
			rv.update_lighting(ws.get_room_power_state(rid), 1.0, VaultAndCrises.CRISIS_NONE, false, true, false, 0.0, 0.0, ws.is_room_door_locked(rid))
		for iid in eq_views.keys():
			(eq_views[iid] as EquipmentNodeView).update_from_sim(ws.equipment.get_instance(iid), 1.0)
		net_ov.update_from_world(ws, 1.0)
		var crowd := CrowdRenderer.new()
		cutaway.add_child(crowd)
		crowd.setup(ws.room_order, room_rect_map, ws.rooms, built["spine_view"], maxi(ws.dwellers.count, 48))
		crowd.update_crowd(ws.dwellers, 1.0, ws.rooms, 0.0)
	else:
		net_ov.set_blueprint_edges(bp)

	var cam := Camera2D.new()
	stage.add_child(cam)
	cam.make_current()
	var vp_size := Vector2(root.size)
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		vp_size = Vector2(float(width), float(height))
	var target_rect := outer_rect
	if not focus_room.is_empty() and room_rect_map.has(focus_room):
		target_rect = (room_rect_map[focus_room] as Rect2).grow(220.0)
	var zoom_v := clampf(minf(vp_size.x / maxf(target_rect.size.x, 1.0), vp_size.y / maxf(target_rect.size.y, 1.0)) * 0.94, 0.12, 1.2)
	cam.position = target_rect.get_center()
	cam.zoom = Vector2(zoom_v, zoom_v)

	for _f in range(5):
		await process_frame

	var cap := root.get_texture().get_image()
	var abs_out := ProjectSettings.globalize_path(out_path)
	DirAccess.make_dir_recursive_absolute(abs_out.get_base_dir())
	var err := cap.save_png(abs_out)
	if ws != null:
		ws.dispose()
	stage.queue_free()
	var out_gpu := {
		"ok": err == OK,
		"render_mode": "gpu_cutaway",
		"out": out_path,
		"width": cap.get_width(),
		"height": cap.get_height(),
		"blueprint_id": str(bp.get("blueprint_id", "")),
		"lens": lens,
		"rooms": room_views.size(),
		"equipment": eq_views.size(),
	}
	_emit_output(out_gpu, as_json)
	quit(0 if err == OK else 1)


func _load_action_script(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Failed to open action script: %s" % path}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Array:
		return {"ok": true, "role": KnowledgeStore.ROLE_IT, "actions": parsed as Array}
	if parsed is Dictionary:
		var d := parsed as Dictionary
		return {"ok": true, "role": str(d.get("role", KnowledgeStore.ROLE_IT)), "actions": d.get("actions", [])}
	return {"ok": false, "error": "Action script must be a JSON Array or Object."}


func _run_scripted_trajectory(scenario_path: String, seed_val: int, flags: Dictionary, script_cfg: Dictionary, sim_cfg: Dictionary, bal_cfg: Dictionary) -> Dictionary:
	var role := str(script_cfg.get("role", KnowledgeStore.ROLE_IT))
	var ws := WorldState.new(seed_val)
	var lres := ws.load_scenario(scenario_path, role, seed_val, sim_cfg, bal_cfg)
	if not bool(lres.get("ok", false)):
		ws.dispose()
		return {"ok": false, "error": str(lres.get("error", "load_failed"))}
	var ticks := maxi(40, _resolve_ticks(flags, ws, 200))
	var actions_by_tick: Dictionary = {}
	for act_raw in script_cfg.get("actions", []):
		if not (act_raw is Dictionary):
			continue
		var act := act_raw as Dictionary
		var t_idx := maxi(0, int(act.get("tick", 0)))
		if not actions_by_tick.has(t_idx):
			actions_by_tick[t_idx] = []
		(actions_by_tick[t_idx] as Array).append(act)

	var applied := 0
	for t in range(ticks):
		if actions_by_tick.has(t):
			for act in actions_by_tick[t]:
				var cmd := str(act.get("cmd", ""))
				var pl: Dictionary = (act.get("payload", {}) as Dictionary).duplicate(true)
				if not cmd.is_empty():
					ws.enqueue_command(cmd, pl)
					applied += 1
		ws.step_fixed(WorldState.FIXED_STEP_SECONDS)

	var metrics := _collect_run_metrics(ws, role, ticks)
	metrics["ok"] = true
	metrics["actions_applied"] = applied
	ws.dispose()
	return metrics


func _collect_run_metrics(ws: WorldState, role: String, ticks: int) -> Dictionary:
	var hab_room := ws.resolve_room_tag("hab_deep", ws.resolve_room_tag("housing"))
	var cons := ws.logistics.verify_conservation(ws.dwellers)
	return {
		"role": role,
		"ticks": ticks,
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


func _resolve_ticks(flags: Dictionary, ws: WorldState, default_ticks: int) -> int:
	var ticks := int(flags.get("ticks", 0))
	var cycles := float(flags.get("cycles", 0.0))
	if ticks > 0:
		return ticks
	if cycles > 0.0:
		return int(ceil((cycles * ws.clock.seconds_per_cycle) / WorldState.FIXED_STEP_SECONDS))
	return default_ticks


func _write_summary_if_requested(flags: Dictionary, out: Dictionary) -> void:
	var sum_out := str(flags.get("summary-out", ""))
	if sum_out.is_empty():
		return
	var target := _resolve_path(sum_out)
	var abs_p := ProjectSettings.globalize_path(target)
	DirAccess.make_dir_recursive_absolute(abs_p.get_base_dir())
	var wf := FileAccess.open(target, FileAccess.WRITE)
	if wf != null:
		wf.store_string(JSON.stringify(out, "  ", true, false) + "\n")
		wf.close()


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
	f.close()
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
