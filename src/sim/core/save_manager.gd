class_name SaveManager
extends RefCounted
## Atomic, Pre-Validated JSON Snapshot Save & Load Foundation for SILO v2 (Sprint 4).
## Preserves full DwellerStore arrays, 64-bit SeededRandom state (lossless lo/hi split),
## complete SimClock calendar, Rooms, Machines, Department Heads, IT Shadow, Informants,
## Agitators, Legacy Vault Dossiers/Relics/Chains, and Campaign/Endless progression.

const SAVE_VERSION := 2
const SAVES_DIR := "user://saves/"
const DEFAULT_SAVE_PATH := "user://saves/slot_1.json"
const IRONMAN_SAVE_PATH := "user://saves/ironman_active.json"
const AUTOSAVE_SLOTS := 3
const MAX_DWELLER_COUNT := 10000

const REQUIRED_SECTIONS: Array[String] = [
	"rng", "clock", "rooms", "dwellers", "habitat",
	"heads", "shadow_ops", "network", "vault", "campaign", "it_ops", "counter_esp", "dynasty",
]

const REQUIRED_DWELLER_ARRAYS: Array[String] = [
	"names", "ages", "stratum", "department", "is_porter", "shift_group",
	"home_room_idx", "canteen_room_idx", "work_room_idx",
	"current_room_idx", "target_room_idx", "travel_progress", "room_slot_x",
	"health", "morale", "grievance", "trust_in_it", "rumor_id",
	"badge_flags", "last_badge_room_idx", "last_badge_cycle",
	"tech_skill", "discretion", "ambition", "role_flags",
	"active_job_id", "carrying_item_code", "carrying_qty",
]

const ROOM_INDEX_ARRAYS: Array[String] = [
	"home_room_idx", "canteen_room_idx", "work_room_idx",
	"current_room_idx", "target_room_idx",
]

const REQUIRED_HABITAT_NUMS: Array[String] = [
	"power_output_mw", "power_demand_mw", "water_air_pct", "rations_pct",
	"spare_parts", "it_compute", "habitat_integrity", "civil_unrest", "it_suspicion",
]

static var last_error: String = ""


static func save_to_file(ws: WorldState, path: String = DEFAULT_SAVE_PATH) -> bool:
	## Atomically writes snapshot to path.tmp, verifies readability, rotates prior slot to path.bak,
	## and renames path.tmp -> path so the player's last good save is never corrupted mid-write.
	last_error = ""
	if ws == null or path.is_empty():
		last_error = "invalid_arguments"
		return false

	var payload := serialize_world(ws)
	var validation_err := validate_snapshot(ws, payload)
	if not validation_err.is_empty():
		last_error = "self_validation_failed:" + validation_err
		return false

	var encoded := JSON.stringify(payload)
	if encoded.is_empty():
		last_error = "json_encode_empty"
		return false

	var abs_target := ProjectSettings.globalize_path(path)
	var abs_dir := abs_target.get_base_dir()
	if not abs_dir.is_empty():
		var mk_err := DirAccess.make_dir_recursive_absolute(abs_dir)
		if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
			last_error = "mkdir_failed"
			return false

	var tmp_path := path + ".tmp"
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_bak := ProjectSettings.globalize_path(path + ".bak")

	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		last_error = "open_tmp_failed"
		return false
	f.store_string(encoded)
	f.flush()
	f.close()

	if not FileAccess.file_exists(tmp_path):
		last_error = "tmp_missing_after_write"
		return false

	var had_prev := FileAccess.file_exists(path)
	if had_prev:
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(abs_bak)
		var bak_err := DirAccess.rename_absolute(abs_target, abs_bak)
		if bak_err != OK:
			DirAccess.remove_absolute(abs_tmp)
			last_error = "backup_rotate_failed"
			return false

	var ren_err := DirAccess.rename_absolute(abs_tmp, abs_target)
	if ren_err != OK:
		if had_prev and FileAccess.file_exists(path + ".bak"):
			DirAccess.rename_absolute(abs_bak, abs_target)
		DirAccess.remove_absolute(abs_tmp)
		last_error = "atomic_rename_failed"
		return false

	return true


static func load_from_file(ws: WorldState, path: String = DEFAULT_SAVE_PATH) -> bool:
	last_error = ""
	if ws == null or not FileAccess.file_exists(path):
		last_error = "file_not_found"
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		last_error = "open_read_failed"
		return false
	var raw_text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		last_error = "invalid_json_root"
		return false
	return deserialize_world(ws, parsed as Dictionary)


static func migrate_v1_to_v2(data: Dictionary) -> Dictionary:
	return SaveManagerV2.migrate_v1_to_v2(data)


static func validate_snapshot(ws: WorldState, raw_data: Dictionary) -> String:
	## Strictly validates a save dictionary BEFORE any live WorldState field is touched.
	## Automatically accepts & migrates v1 snapshots to v2 cleanly.
	var data := raw_data
	if not _is_num(data.get("save_version", null)):
		return "unsupported_save_version"
	var ver := int(data["save_version"])
	if ver == 1:
		data = SaveManagerV2.migrate_v1_to_v2(data)
	elif ver != SAVE_VERSION:
		return "unsupported_save_version"

	for sec in REQUIRED_SECTIONS:
		if not data.has(sec) or not (data[sec] is Dictionary):
			return "missing_section_" + sec

	# 1. RNG
	var rdata: Dictionary = data["rng"]
	for rk in ["initial_seed", "state_lo", "state_hi"]:
		if not _is_num(rdata.get(rk, null)):
			return "invalid_rng_" + rk

	# 2. Complete SimClock calendar
	var cdata: Dictionary = data["clock"]
	for ck in ["year", "cycle_in_year", "cycles_per_year", "seconds_per_cycle", "total_cycles", "phase", "sim_elapsed_seconds"]:
		if not _is_num(cdata.get(ck, null)):
			return "invalid_clock_" + ck
	var cpy := int(cdata["cycles_per_year"])
	var ciy := int(cdata["cycle_in_year"])
	if int(cdata["year"]) < 1 or cpy < 1 or ciy < 1 or ciy > cpy:
		return "invalid_clock_calendar_range"
	if float(cdata["seconds_per_cycle"]) < 1.0 or int(cdata["total_cycles"]) < 0:
		return "invalid_clock_bounds"
	var ph := float(cdata["phase"])
	if ph < 0.0 or ph >= 1.0 or float(cdata["sim_elapsed_seconds"]) < 0.0:
		return "invalid_clock_phase"

	var is_bp := bool(data.get("blueprint_mode", false))
	var sys_err := SaveManagerV2.validate_systemic(data)
	if not sys_err.is_empty():
		return sys_err

	# 3. Rooms coverage
	var rdict: Dictionary = data["rooms"]
	if is_bp:
		var bp_rooms: Array = (data["systemic"]["active_blueprint"] as Dictionary).get("rooms", [])
		for br in bp_rooms:
			if br is Dictionary:
				var brid := str((br as Dictionary).get("id", ""))
				if not brid.is_empty() and (not rdict.has(brid) or not (rdict[brid] is Dictionary)):
					return "missing_room_" + brid
	elif ws != null:
		for rid in ws.room_order:
			if not rdict.has(rid) or not (rdict[rid] is Dictionary):
				return "missing_room_" + rid

	# 4. DwellerStore arrays & room index bounds
	var dd: Dictionary = data["dwellers"]
	if not _is_num(dd.get("count", null)) or not _is_num(dd.get("porter_count", null)):
		return "invalid_dweller_counts"
	var cnt := int(dd["count"])
	var pcnt := int(dd["porter_count"])
	if cnt < 0 or cnt > MAX_DWELLER_COUNT or pcnt < 0 or pcnt > cnt:
		return "invalid_dweller_count_range"
	for ak in REQUIRED_DWELLER_ARRAYS:
		if not dd.has(ak) or not (dd[ak] is Array):
			return "missing_dweller_array_" + ak
		if (dd[ak] as Array).size() != cnt:
			return "mismatched_dweller_array_len_" + ak

	var num_rooms := ((data["systemic"]["active_blueprint"] as Dictionary).get("rooms", []) as Array).size() if is_bp else (ws.dwellers.room_ids.size() if ws != null else 0)
	if num_rooms > 0 and cnt > 0:
		for rk_arr in ROOM_INDEX_ARRAYS:
			var arr: Array = dd[rk_arr]
			for i in range(cnt):
				if not _is_num(arr[i]):
					return "non_numeric_room_idx_" + rk_arr
				var ridx := int(arr[i])
				if ridx < 0 or ridx >= num_rooms:
					return "room_idx_out_of_bounds_" + rk_arr

	# 5. HabitatSim
	var hd: Dictionary = data["habitat"]
	for hk in REQUIRED_HABITAT_NUMS:
		if not _is_num(hd.get(hk, null)):
			return "invalid_habitat_" + hk
	if not (hd.get("machines", null) is Dictionary):
		return "invalid_habitat_machines"

	# 6. DepartmentHeads (legacy campaign requires non-empty player_director; systemic blueprints optional)
	var hed: Dictionary = data["heads"]
	if not is_bp and (not (hed.get("player_director", null) is Dictionary) or (hed["player_director"] as Dictionary).is_empty()):
		return "invalid_player_director"
	if not (hed.get("heads", null) is Dictionary) or not (hed.get("head_order", null) is Array):
		return "invalid_department_heads"

	# 7. ShadowOps, Network, Vault, Campaign
	var sod: Dictionary = data["shadow_ops"]
	if not (sod.get("alerts", null) is Array):
		return "invalid_shadow_ops_alerts"

	var nd: Dictionary = data["network"]
	if not (nd.get("informants", null) is Dictionary) or not (nd.get("agitators", null) is Dictionary):
		return "invalid_network_maps"
	if not (nd.get("it_shadow", null) is Dictionary) or not (nd.get("vault_handover_log", null) is Array):
		return "invalid_network_shadow"

	var vd: Dictionary = data["vault"]
	if not (vd.get("wiretaps", null) is Dictionary) or not (vd.get("dossiers", null) is Array) or not (vd.get("relics", null) is Array):
		return "invalid_vault_collections"
	if not (vd.get("completed_plays", null) is Array) or not (vd.get("strike_rooms", null) is Dictionary) or not (vd.get("riot_rooms", null) is Dictionary):
		return "invalid_vault_crises"

	var camp: Dictionary = data["campaign"]
	var mode_str := str(camp.get("mode", ""))
	if mode_str != CampaignDirector.MODE_CAMPAIGN and mode_str != CampaignDirector.MODE_ENDLESS:
		return "invalid_campaign_mode"

	var itd: Dictionary = data["it_ops"]
	if not (itd.get("active_incident", null) is Dictionary) or not (itd.get("completed_incidents", null) is Array) or not (itd.get("signed_reports", null) is Array):
		return "invalid_it_ops"

	var ced: Dictionary = data["counter_esp"]
	if not (ced.get("active_probe", null) is Dictionary):
		return "invalid_counter_esp"

	var dyd: Dictionary = data["dynasty"]
	if not (dyd.get("buried_archive", null) is Array) or not (dyd.get("active_cold_case", null) is Dictionary) or not (dyd.get("active_coalition", null) is Dictionary):
		return "invalid_dynasty"

	return ""


static func serialize_world(ws: WorldState) -> Dictionary:
	var rng_st: int = ws.rng.get_state()
	var rng_lo: int = rng_st & 0xFFFFFFFF
	var rng_hi: int = (rng_st >> 32) & 0xFFFFFFFF

	var d := ws.dwellers
	var h := ws.habitat
	var n := ws.network
	var v := ws.vault
	var so := ws.shadow_ops

	var clock_dict := ws.clock.serialize()
	clock_dict["work_shift_end"] = ws.clock.work_shift_end
	clock_dict["evening_rush_end"] = ws.clock.evening_rush_end

	return {
		"save_version": SAVE_VERSION,
		"blueprint_mode": ws.blueprint_mode,
		"blueprint_id": str(ws.active_blueprint.get("blueprint_id", "")) if ws.blueprint_mode else "",
		"blueprint_hash": BlueprintSchema.compute_blueprint_hash(ws.active_blueprint) if ws.blueprint_mode else "",
		"active_scenario_id": ws.active_scenario_id,
		"active_role_id": ws.active_role_id,
		"dev_lab_enabled": ws.dev_lab_enabled,
		"eng_standing": ws.eng_standing,
		"silo_name": ws.silo_name,
		"scenario_seed": ws.scenario_seed,
		"difficulty_id": ws.difficulty_id,
		"population_target": ws.population_target,
		"ironman_mode": ws.ironman_mode,
		"autosave_enabled": ws.autosave_enabled,
		"tick_count": ws.tick_count,
		"sim_accumulator": ws.sim_accumulator,
		"rng": {
			"initial_seed": ws.rng.get_initial_seed(),
			"state_lo": rng_lo,
			"state_hi": rng_hi,
		},
		"clock": clock_dict,
		"rooms": ws.rooms.duplicate(true),
		"dwellers": {
			"count": d.count,
			"porter_count": d.porter_count,
			"wellbeing_parity": d._wellbeing_parity,
			"names": Array(d.names),
			"ages": Array(d.ages),
			"stratum": Array(d.stratum),
			"department": Array(d.department),
			"is_porter": Array(d.is_porter),
			"shift_group": Array(d.shift_group),
			"home_room_idx": Array(d.home_room_idx),
			"canteen_room_idx": Array(d.canteen_room_idx),
			"work_room_idx": Array(d.work_room_idx),
			"current_room_idx": Array(d.current_room_idx),
			"target_room_idx": Array(d.target_room_idx),
			"travel_progress": Array(d.travel_progress),
			"room_slot_x": Array(d.room_slot_x),
			"health": Array(d.health),
			"morale": Array(d.morale),
			"grievance": Array(d.grievance),
			"trust_in_it": Array(d.trust_in_it),
			"rumor_id": Array(d.rumor_id),
			"badge_flags": Array(d.badge_flags),
			"last_badge_room_idx": Array(d.last_badge_room_idx),
			"last_badge_cycle": Array(d.last_badge_cycle),
			"tech_skill": Array(d.tech_skill),
			"discretion": Array(d.discretion),
			"ambition": Array(d.ambition),
			"role_flags": Array(d.role_flags),
			"active_job_id": Array(d.active_job_id),
			"carrying_item_code": Array(d.carrying_item_code),
			"carrying_qty": Array(d.carrying_qty),
		},
		"habitat": {
			"power_output_mw": h.power_output_mw,
			"power_demand_mw": h.power_demand_mw,
			"water_air_pct": h.water_air_pct,
			"rations_pct": h.rations_pct,
			"spare_parts": h.spare_parts,
			"it_compute": h.it_compute,
			"habitat_integrity": h.habitat_integrity,
			"civil_unrest": h.civil_unrest,
			"it_suspicion": h.it_suspicion,
			"outcome": h.outcome,
			"ration_bias": h.ration_bias,
			"porter_bias": h.porter_bias,
			"maintenance_bias": h.maintenance_bias,
			"machines": h.machines.duplicate(true),
			"repair_accumulator": h._repair_accumulator,
			"warned_machines": h._warned_machines.duplicate(true),
			"spine_congestion_pct": h.spine_congestion_pct,
			"porter_fatigue_pct": h.porter_fatigue_pct,
			"tier_breakers_cut": h.tier_breakers_cut.duplicate(true),
			"it_overclock_enabled": h.it_overclock_enabled,
			"overclock_active_now": h.overclock_active_now,
			"last_compute_regen": h.last_compute_regen,
			"last_susp_delta": h.last_susp_delta,
		},
		"heads": {
			"player_director": ws.heads.player_director.duplicate(true),
			"heads": ws.heads.heads.duplicate(true),
			"head_order": ws.heads.head_order.duplicate(),
		},
		"shadow_ops": {
			"frame_cooldown_cycles": so.frame_cooldown_cycles,
			"active_frame_rumor": so.active_frame_rumor,
			"active_frame_timer": so.active_frame_timer,
			"alerts": so.alerts.duplicate(true),
			"alert_seq": so.alert_seq,
		},
		"network": {
			"it_shadow": n.it_shadow.duplicate(true),
			"informants": _int_dict_to_str_keys(n.informants),
			"agitators": _int_dict_to_str_keys(n.agitators),
			"vault_handover_log": n.vault_handover_log.duplicate(true),
			"pending_handover": n.pending_handover.duplicate(true),
			"emergence_cooldown": n._emergence_cooldown,
			"portrait_cursor": n._portrait_cursor,
			"last_aged_year": n._last_aged_year,
		},
		"vault": {
			"wiretaps": v.wiretaps.duplicate(true),
			"dossiers": v.dossiers.duplicate(true),
			"relics": v.relics.duplicate(true),
			"active_topside_dilemma": v.active_topside_dilemma.duplicate(true),
			"completed_plays": v.completed_plays.duplicate(true),
			"smoke_cover_cycles": v.smoke_cover_cycles,
			"strike_rooms": v.strike_rooms.duplicate(true),
			"riot_rooms": v.riot_rooms.duplicate(true),
			"audit_active": v.audit_active,
			"audit_progress": v.audit_progress,
			"next_id": v._next_id,
			"relic_timer": v._relic_timer,
			"topside_timer": v._topside_timer,
			"dilemma_cursor": v._dilemma_cursor,
			"secret_cursor": v._secret_cursor,
		},
		"campaign": ws.campaign.to_dict(),
		"it_ops": ws.it_ops.to_dict(),
		"counter_esp": ws.counter_esp.to_dict(),
		"dynasty": ws.dynasty.to_dict(),
		"telemetry": ws.telemetry.to_dict(),
		"auto_pause": ws.auto_pause.to_dict(),
		"systemic": SaveManagerV2.serialize_systemic(ws),
	}


static func deserialize_world(ws: WorldState, raw_data: Dictionary) -> bool:
	last_error = ""
	var data := SaveManagerV2.migrate_v1_to_v2(raw_data) if int(raw_data.get("save_version", 0)) == 1 else raw_data
	var err := validate_snapshot(ws, data)
	if not err.is_empty():
		last_error = err
		return false

	ws.silo_name = str(data.get("silo_name", ws.silo_name))
	ws.scenario_seed = int(data.get("scenario_seed", ws.rng.get_initial_seed()))
	ws.difficulty_id = str(data.get("difficulty_id", "director"))
	ws.population_target = int(data.get("population_target", ws.dwellers.count))
	ws.ironman_mode = bool(data.get("ironman_mode", false))
	ws.autosave_enabled = bool(data.get("autosave_enabled", false))
	ws.tick_count = int(data.get("tick_count", 0))
	ws.sim_accumulator = maxf(0.0, float(data.get("sim_accumulator", 0.0)))

	# 1. Exact 64-bit SeededRandom restoration
	var rdata: Dictionary = data["rng"]
	ws.rng.set_seed(int(rdata["initial_seed"]))
	var lo: int = int(rdata["state_lo"]) & 0xFFFFFFFF
	var hi: int = int(rdata["state_hi"]) & 0xFFFFFFFF
	ws.rng.set_state((hi << 32) | lo)

	# 2. Complete SimClock calendar restoration
	var cdata: Dictionary = data["clock"]
	ws.clock.deserialize(cdata)
	if _is_num(cdata.get("work_shift_end", null)):
		ws.clock.work_shift_end = float(cdata["work_shift_end"])
	if _is_num(cdata.get("evening_rush_end", null)):
		ws.clock.evening_rush_end = float(cdata["evening_rush_end"])

	# 3. Rooms
	var rdict: Dictionary = data["rooms"]
	if bool(data.get("blueprint_mode", false)):
		ws.rooms.clear()
		for rid_k in rdict.keys():
			ws.rooms[str(rid_k)] = (rdict[rid_k] as Dictionary).duplicate(true)
	else:
		for rid in ws.room_order:
			ws.rooms[rid] = (rdict[rid] as Dictionary).duplicate(true)

	# 4. DwellerStore flat arrays (lengths already verified == cnt)
	var dd: Dictionary = data["dwellers"]
	var d := ws.dwellers
	var cnt := int(dd["count"])
	d.count = cnt
	d.porter_count = int(dd["porter_count"])
	d._wellbeing_parity = int(dd.get("wellbeing_parity", 0)) & 3
	d._allocate_arrays(cnt)
	d.names = _to_packed_str(dd["names"])
	d.ages = _to_packed_i32(dd["ages"])
	d.stratum = _to_packed_i32(dd["stratum"])
	d.department = _to_packed_i32(dd["department"])
	d.is_porter = _to_packed_u8(dd["is_porter"])
	d.shift_group = _to_packed_u8(dd["shift_group"])
	d.home_room_idx = _to_packed_i32(dd["home_room_idx"])
	d.canteen_room_idx = _to_packed_i32(dd["canteen_room_idx"])
	d.work_room_idx = _to_packed_i32(dd["work_room_idx"])
	d.current_room_idx = _to_packed_i32(dd["current_room_idx"])
	d.target_room_idx = _to_packed_i32(dd["target_room_idx"])
	d.travel_progress = _to_packed_f32(dd["travel_progress"])
	d.room_slot_x = _to_packed_f32(dd["room_slot_x"])
	d.health = _to_packed_f32(dd["health"])
	d.morale = _to_packed_f32(dd["morale"])
	d.grievance = _to_packed_f32(dd["grievance"])
	d.trust_in_it = _to_packed_f32(dd["trust_in_it"])
	d.rumor_id = _to_packed_i32(dd["rumor_id"])
	d.badge_flags = _to_packed_i32(dd["badge_flags"])
	d.last_badge_room_idx = _to_packed_i32(dd["last_badge_room_idx"])
	d.last_badge_cycle = _to_packed_i32(dd["last_badge_cycle"])
	d.tech_skill = _to_packed_u8(dd["tech_skill"])
	d.discretion = _to_packed_u8(dd["discretion"])
	d.ambition = _to_packed_u8(dd["ambition"])
	d.role_flags = _to_packed_u8(dd["role_flags"])
	d.active_job_id = _to_packed_i32(dd["active_job_id"])
	d.carrying_item_code = _to_packed_u8(dd["carrying_item_code"])
	d.carrying_qty = _to_packed_u8(dd["carrying_qty"])
	if not bool(data.get("blueprint_mode", false)):
		d._recompute_aggregates()

	# 5. HabitatSim
	var hd: Dictionary = data["habitat"]
	var h := ws.habitat
	h.power_output_mw = float(hd["power_output_mw"])
	h.power_demand_mw = float(hd["power_demand_mw"])
	h.water_air_pct = float(hd["water_air_pct"])
	h.rations_pct = float(hd["rations_pct"])
	h.spare_parts = float(hd["spare_parts"])
	h.it_compute = float(hd["it_compute"])
	h.habitat_integrity = float(hd["habitat_integrity"])
	h.civil_unrest = float(hd["civil_unrest"])
	h.it_suspicion = float(hd["it_suspicion"])
	h.outcome = str(hd.get("outcome", HabitatSim.OUTCOME_ACTIVE))
	h.ration_bias = int(hd.get("ration_bias", 0))
	h.porter_bias = int(hd.get("porter_bias", 0))
	h.maintenance_bias = int(hd.get("maintenance_bias", 0))
	h.machines = (hd["machines"] as Dictionary).duplicate(true)
	h._repair_accumulator = float(hd.get("repair_accumulator", 0.0))
	h._warned_machines = (hd.get("warned_machines", {}) as Dictionary).duplicate(true)
	h.spine_congestion_pct = float(hd.get("spine_congestion_pct", 0.0))
	h.porter_fatigue_pct = float(hd.get("porter_fatigue_pct", 0.0))
	h.tier_breakers_cut = (hd.get("tier_breakers_cut", {}) as Dictionary).duplicate(true)
	h.it_overclock_enabled = bool(hd.get("it_overclock_enabled", false))
	h.overclock_active_now = bool(hd.get("overclock_active_now", false))
	h.last_compute_regen = float(hd.get("last_compute_regen", h.last_compute_regen))
	h.last_susp_delta = float(hd.get("last_susp_delta", h.last_susp_delta))

	# 6. DepartmentHeads
	var hed: Dictionary = data["heads"]
	ws.heads.player_director = (hed["player_director"] as Dictionary).duplicate(true)
	ws.heads.heads = (hed["heads"] as Dictionary).duplicate(true)
	ws.heads.head_order.clear()
	for hid in hed["head_order"]:
		ws.heads.head_order.append(str(hid))

	# 7. ShadowOps
	var sod: Dictionary = data["shadow_ops"]
	ws.shadow_ops.frame_cooldown_cycles = float(sod.get("frame_cooldown_cycles", 0.0))
	ws.shadow_ops.active_frame_rumor = int(sod.get("active_frame_rumor", 0))
	ws.shadow_ops.active_frame_timer = float(sod.get("active_frame_timer", 0.0))
	ws.shadow_ops.alert_seq = int(sod.get("alert_seq", 0))
	ws.shadow_ops.alerts.clear()
	for a in sod["alerts"]:
		if a is Dictionary:
			ws.shadow_ops.alerts.append((a as Dictionary).duplicate(true))

	# 8. ShadowNetwork
	var nd: Dictionary = data["network"]
	ws.network.it_shadow = (nd["it_shadow"] as Dictionary).duplicate(true)
	ws.network.informants = _str_dict_to_int_keys(nd["informants"])
	ws.network.agitators = _str_dict_to_int_keys(nd["agitators"])
	ws.network.vault_handover_log.clear()
	for log_e in nd["vault_handover_log"]:
		if log_e is Dictionary:
			ws.network.vault_handover_log.append((log_e as Dictionary).duplicate(true))
	ws.network.pending_handover = (nd.get("pending_handover", {}) as Dictionary).duplicate(true)
	ws.network._emergence_cooldown = float(nd.get("emergence_cooldown", 0.0))
	ws.network._portrait_cursor = int(nd.get("portrait_cursor", 0))
	ws.network._last_aged_year = int(nd.get("last_aged_year", 0))

	# 9. VaultAndCrises
	var vd: Dictionary = data["vault"]
	var v := ws.vault
	v.wiretaps = (vd["wiretaps"] as Dictionary).duplicate(true)
	v.dossiers.clear()
	for ds in vd["dossiers"]:
		if ds is Dictionary:
			v.dossiers.append((ds as Dictionary).duplicate(true))
	v.relics.clear()
	for rl in vd["relics"]:
		if rl is Dictionary:
			v.relics.append((rl as Dictionary).duplicate(true))
	v.active_topside_dilemma = (vd.get("active_topside_dilemma", {}) as Dictionary).duplicate(true)
	v.completed_plays.clear()
	for cp in vd["completed_plays"]:
		if cp is Dictionary:
			v.completed_plays.append((cp as Dictionary).duplicate(true))
	v.smoke_cover_cycles = float(vd.get("smoke_cover_cycles", 0.0))
	v.strike_rooms = (vd["strike_rooms"] as Dictionary).duplicate(true)
	v.riot_rooms = (vd["riot_rooms"] as Dictionary).duplicate(true)
	v.audit_active = bool(vd.get("audit_active", false))
	v.audit_progress = float(vd.get("audit_progress", 0.0))
	v._next_id = int(vd.get("next_id", 1))
	v._relic_timer = float(vd.get("relic_timer", 0.65))
	v._topside_timer = float(vd.get("topside_timer", 0.95))
	v._dilemma_cursor = int(vd.get("dilemma_cursor", 0))
	v._secret_cursor = int(vd.get("secret_cursor", 0))

	# 10. CampaignDirector, 11. ITOperations, 12. CounterEspionage & 13. DynastyPolitics
	ws.campaign.from_dict(data["campaign"])
	ws.it_ops.from_dict(data["it_ops"])
	ws.counter_esp.from_dict(data["counter_esp"])
	ws.dynasty.from_dict(data["dynasty"])
	if data.has("telemetry") and data["telemetry"] is Dictionary:
		ws.telemetry.from_dict(data["telemetry"])
	if data.has("auto_pause") and data["auto_pause"] is Dictionary:
		ws.auto_pause.from_dict(data["auto_pause"])
	SaveManagerV2.deserialize_systemic(ws, data)
	if not ws.blueprint_mode:
		ws.telemetry.refresh_diagnostics(ws)
	return true


static func sanitize_slot_name(raw: String) -> String:
	var out := ""
	var low := raw.strip_edges().to_lower()
	for i in range(low.length()):
		var ch := low[i]
		var code := ch.unicode_at(0)
		var ok := (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or ch == "_" or ch == "-"
		if ok:
			out += ch
		elif ch == " " and not out.ends_with("_"):
			out += "_"
		if out.length() >= 32:
			break
	out = out.strip_edges().trim_prefix("_").trim_suffix("_")
	return out if not out.is_empty() else "watch_slot"


static func slot_path_for_name(slot_name: String) -> String:
	return SAVES_DIR + sanitize_slot_name(slot_name) + ".json"


static func rotate_autosave(ws: WorldState) -> String:
	if ws == null:
		return ""
	var target := IRONMAN_SAVE_PATH if ws.ironman_mode else (SAVES_DIR + "autosave_%d.json" % ((ws.clock.total_cycles % AUTOSAVE_SLOTS) + 1))
	if save_to_file(ws, target):
		return target
	return ""


static func delete_slot(path: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK


static func list_save_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var abs_dir := ProjectSettings.globalize_path(SAVES_DIR)
	var dir := DirAccess.open(abs_dir)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var fpath := SAVES_DIR + fname
			var f := FileAccess.open(fpath, FileAccess.READ)
			if f != null:
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				f.close()
				if parsed is Dictionary:
					var d := parsed as Dictionary
					var cdata: Dictionary = d.get("clock", {})
					var camp: Dictionary = d.get("campaign", {})
					out.append({
						"name": fname.trim_suffix(".json"),
						"path": fpath,
						"cycle_label": "Y%d·C%02d" % [int(cdata.get("year", 142)), int(cdata.get("cycle_in_year", 1))],
						"mode": str(camp.get("mode", "campaign")),
						"difficulty": str(d.get("difficulty_id", "director")),
						"ironman": bool(d.get("ironman_mode", false)),
						"is_autosave": fname.begins_with("autosave_"),
						"modified_unix": int(FileAccess.get_modified_time(fpath)),
					})
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("modified_unix", 0)) > int(b.get("modified_unix", 0))
	)
	return out


static func _is_num(val: Variant) -> bool:
	return val is int or val is float


static func _int_dict_to_str_keys(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in src.keys():
		out[str(k)] = (src[k] as Dictionary).duplicate(true) if src[k] is Dictionary else src[k]
	return out


static func _str_dict_to_int_keys(src: Variant) -> Dictionary:
	var out: Dictionary = {}
	if src is Dictionary:
		for k in (src as Dictionary).keys():
			var val: Variant = src[k]
			out[int(str(k))] = (val as Dictionary).duplicate(true) if val is Dictionary else val
	return out


static func _to_packed_str(arr: Array) -> PackedStringArray:
	var out := PackedStringArray()
	out.resize(arr.size())
	for i in range(arr.size()):
		out[i] = str(arr[i])
	return out


static func _to_packed_i32(arr: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(arr.size())
	for i in range(arr.size()):
		out[i] = int(arr[i])
	return out


static func _to_packed_u8(arr: Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(arr.size())
	for i in range(arr.size()):
		out[i] = clampi(int(arr[i]), 0, 255)
	return out


static func _to_packed_f32(arr: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(arr.size())
	for i in range(arr.size()):
		out[i] = float(arr[i])
	return out
