class_name SaveManagerV2
extends RefCounted
## V3-3 SaveManager v2 helper: v1 -> v2 migration + full systemic blueprint snapshot
## serialization, pre-validation, and bit-exact mid-haul restoration (ADR-032, ADR-034).


static func migrate_v1_to_v2(raw: Dictionary) -> Dictionary:
	## Non-destructively upgrades a legacy v1 save snapshot to SaveManager SAVE_VERSION = 2.
	var data := raw.duplicate(true)
	if int(data.get("save_version", 0)) != 1:
		return data
	data["save_version"] = 2
	data["blueprint_mode"] = false
	data["blueprint_id"] = ""
	data["blueprint_hash"] = ""
	data["active_scenario_id"] = ""
	data["active_role_id"] = KnowledgeStore.ROLE_IT
	data["dev_lab_enabled"] = false
	data["eng_standing"] = 75.0
	if data.has("dwellers") and data["dwellers"] is Dictionary:
		var dd: Dictionary = data["dwellers"]
		var cnt := maxi(0, int(dd.get("count", 0)))
		if not dd.has("active_job_id"):
			var aj: Array = []
			aj.resize(cnt)
			aj.fill(-1)
			dd["active_job_id"] = aj
		if not dd.has("carrying_item_code"):
			var ci: Array = []
			ci.resize(cnt)
			ci.fill(0)
			dd["carrying_item_code"] = ci
		if not dd.has("carrying_qty"):
			var cq: Array = []
			cq.resize(cnt)
			cq.fill(0)
			dd["carrying_qty"] = cq
	if not data.has("systemic"):
		data["systemic"] = {}
	return data


static func serialize_systemic(ws: WorldState) -> Dictionary:
	if ws == null or not ws.blueprint_mode:
		return {}
	return {
		"active_blueprint": ws.active_blueprint.duplicate(true),
		"equipment": ws.equipment.to_dict(),
		"fluid_net": ws.fluid_net.to_dict(),
		"atmosphere": ws.atmosphere.to_dict(),
		"logistics": ws.logistics.to_dict(),
		"quartermaster": ws.quartermaster.to_dict(),
		"causal_log": ws.causal_log.to_dict(),
		"knowledge": ws.knowledge.to_dict(),
		"dept_ai": ws.dept_ai.to_dict(),
		"standing_policies": ws.standing_policies.to_dict(),
		"sys_campaign": ws.sys_campaign.to_dict(),
		"survival_report": ws.survival_report.to_dict(),
		"last_repair_feedback": ws.last_repair_feedback.duplicate(true),
		"command_queue": ws.command_bus.export_queue(),
	}


static func validate_systemic(data: Dictionary) -> String:
	if not bool(data.get("blueprint_mode", false)):
		return ""
	if not data.has("systemic") or not (data["systemic"] is Dictionary):
		return "missing_systemic_section"
	var sys: Dictionary = data["systemic"]
	for req in ["active_blueprint", "equipment", "atmosphere", "logistics", "causal_log", "knowledge", "dept_ai"]:
		if not sys.has(req) or not (sys[req] is Dictionary):
			return "missing_systemic_" + req
	var bp: Dictionary = sys["active_blueprint"]
	if bp.is_empty() or not (bp.get("rooms", null) is Array):
		return "invalid_systemic_blueprint"
	var expected_hash := str(data.get("blueprint_hash", ""))
	if not expected_hash.is_empty():
		var actual_hash := BlueprintSchema.compute_blueprint_hash(bp)
		if actual_hash != expected_hash:
			return "blueprint_hash_mismatch"
	var lg: Dictionary = sys["logistics"]
	if not (lg.get("containers", null) is Dictionary) or not (lg.get("jobs", null) is Array):
		return "invalid_systemic_logistics"
	return ""


static func deserialize_systemic(ws: WorldState, data: Dictionary) -> void:
	if ws == null:
		return
	ws.blueprint_mode = bool(data.get("blueprint_mode", false))
	ws.active_role_id = str(data.get("active_role_id", KnowledgeStore.ROLE_IT))
	ws.active_scenario_id = str(data.get("active_scenario_id", ""))
	ws.dev_lab_enabled = bool(data.get("dev_lab_enabled", false))
	ws.eng_standing = float(data.get("eng_standing", 75.0))

	if not ws.blueprint_mode:
		ws.command_bus.enforce_authority = false
		ws.command_bus.default_role_id = ws.active_role_id
		ws.command_bus.default_authority = "role"
		return

	var sys: Dictionary = data.get("systemic", {})
	ws.live_sim_enabled = true
	ws.active_blueprint = BlueprintSchema.normalize_blueprint(sys.get("active_blueprint", {}))
	ws.catalog = ws.catalog if ws.catalog != null else EquipmentCatalog.load_from_file()
	ws.resolver.bind(ws.active_blueprint)
	ws.command_bus.enforce_authority = true
	ws.command_bus.default_role_id = ws.active_role_id
	ws.command_bus.default_authority = "dev_lab" if ws.dev_lab_enabled else "role"

	# Restore room_order & rooms cleanly from saved rooms matching active_blueprint!
	ws.room_order.clear()
	for rid in ws.resolver.room_order:
		ws.room_order.append(rid)
	var n_rooms := ws.room_order.size()
	ws._room_locked_buf.resize(n_rooms)
	ws._room_hazard_buf.resize(n_rooms)
	ws._room_power_buf.resize(n_rooms)
	ws.dwellers.room_ids = PackedStringArray(ws.room_order)
	ws.dwellers.room_levels.resize(n_rooms)
	ws.dwellers.room_id_to_idx.clear()
	for i in range(n_rooms):
		ws.dwellers.room_id_to_idx[ws.room_order[i]] = i
		ws.dwellers.room_levels[i] = int(ws.rooms.get(ws.room_order[i], {}).get("level", 1))
	ws.dwellers.rebuild_systemic_porter_pools(ws.rooms)
	ws.dwellers._recompute_aggregates()

	ws.equipment.configure(ws.active_blueprint, ws.catalog)
	ws.equipment.from_dict(sys["equipment"])
	ws.power_net.configure(ws.active_blueprint)
	ws.power_net.solve(0.0, ws.equipment, ws.rooms, ws.room_order)
	ws.fluid_net.configure(ws.active_blueprint, ws.room_order, ws.rooms)
	if sys.has("fluid_net") and sys["fluid_net"] is Dictionary:
		ws.fluid_net.from_dict(sys["fluid_net"])
	ws.fluid_net.solve(0.0, ws.equipment, ws.rooms, ws.room_order)
	ws.atmosphere.configure(ws.resolver, ws.rooms)
	ws.atmosphere.from_dict(sys["atmosphere"])
	ws.data_net.configure(ws.active_blueprint)
	ws.data_net.solve(ws.equipment, ws.rooms, ws.room_order)
	ws.logistics.configure(ws.active_blueprint, ws.room_order)
	ws.logistics.from_dict(sys["logistics"])
	if sys.has("quartermaster") and sys["quartermaster"] is Dictionary:
		ws.quartermaster.from_dict(sys["quartermaster"])
	else:
		ws.quartermaster.reset()
	ws.systemic_inventory = ws.logistics.get_inventory_summary()
	ws.causal_log.from_dict(sys["causal_log"])
	ws.knowledge.from_dict(sys["knowledge"])
	ws.dept_ai.from_dict(sys["dept_ai"])
	if sys.has("standing_policies") and sys["standing_policies"] is Dictionary:
		ws.standing_policies.from_dict(sys["standing_policies"])
	else:
		ws.standing_policies.reset()
	if sys.has("sys_campaign") and sys["sys_campaign"] is Dictionary:
		ws.sys_campaign.from_dict(sys["sys_campaign"])
	else:
		ws.sys_campaign.reset()
	if sys.has("survival_report") and sys["survival_report"] is Dictionary:
		ws.survival_report.from_dict(sys["survival_report"])
	else:
		ws.survival_report.reset()
	ws.last_repair_feedback = (sys.get("last_repair_feedback", {}) as Dictionary).duplicate(true)
	if sys.has("command_queue"):
		ws.command_bus.import_queue(sys["command_queue"])
	else:
		ws.command_bus.clear()
	ws._sync_systemic_rollups()
	ws._fill_room_buffers()
