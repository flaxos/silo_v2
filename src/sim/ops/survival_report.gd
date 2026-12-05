class_name SurvivalReport
extends RefCounted
## Autonomous Observer Survival Laboratory Telemetry & Bottleneck Report Card (ADR-038, ADR-044).
## Tracks uptime, peak load, lowest air, breaker trips, stockouts, repairs, collapse cause,
## plain-English architectural hints, and deterministic multi-seed comparisons (SceneTree-free!).

var ticks_recorded: int = 0
var blackout_ticks: int = 0
var peak_load_mw: float = 0.0
var peak_load_pct: float = 0.0
var lowest_air_pct: float = 100.0
var worst_air_room_id: String = ""
var worst_air_room_name: String = ""
var lowest_water_pct: float = 100.0
var peak_temp_c: float = 21.0
var hottest_room_id: String = ""
var hottest_room_name: String = ""
var breaker_trips_total: int = 0
var breaker_trip_counts: Dictionary = {} # eq_id -> int
var part_stockouts_total: int = 0
var collapsed: bool = false
var collapse_cycle: int = 0
var collapse_cause: String = ""
var collapse_chain: Array[String] = []
var _low_air_collapse_s: float = 0.0
var _last_trip_event_count: int = 0


func reset() -> void:
	ticks_recorded = 0
	blackout_ticks = 0
	peak_load_mw = 0.0
	peak_load_pct = 0.0
	lowest_air_pct = 100.0
	worst_air_room_id = ""
	worst_air_room_name = ""
	lowest_water_pct = 100.0
	peak_temp_c = 21.0
	hottest_room_id = ""
	hottest_room_name = ""
	breaker_trips_total = 0
	breaker_trip_counts.clear()
	part_stockouts_total = 0
	collapsed = false
	collapse_cycle = 0
	collapse_cause = ""
	collapse_chain.clear()
	_low_air_collapse_s = 0.0
	_last_trip_event_count = 0


func sample(ws: WorldState, sim_dt: float) -> void:
	if ws == null or not ws.blueprint_mode or sim_dt <= 0.0:
		return
	ticks_recorded += 1

	var any_blackout := false
	for rid in ws.room_order:
		if ws.get_room_power_state(rid) == WorldState.POWER_BLACKOUT:
			any_blackout = true
		var air := ws.atmosphere.get_room_air(rid)
		if air < lowest_air_pct:
			lowest_air_pct = air
			worst_air_room_id = rid
			worst_air_room_name = str(ws.rooms.get(rid, {}).get("name", rid))
		var tc := ws.atmosphere.get_room_temp(rid)
		if tc > peak_temp_c:
			peak_temp_c = tc
			hottest_room_id = rid
			hottest_room_name = str(ws.rooms.get(rid, {}).get("name", rid))
		if ws.fluid_net.has_water_network:
			var wp := ws.fluid_net.get_room_pressure(rid)
			if wp < lowest_water_pct:
				lowest_water_pct = wp
	if any_blackout:
		blackout_ticks += 1

	var dem := ws.power_net.total_demand_mw
	var sup := maxf(ws.power_net.total_supply_mw, 0.01)
	if dem > peak_load_mw:
		peak_load_mw = dem
	var lpct := (dem / sup) * 100.0
	if lpct > peak_load_pct:
		peak_load_pct = lpct

	for trip in ws.power_net.last_trip_events:
		var bid := str(trip.get("eq_id", ""))
		if not bid.is_empty():
			breaker_trips_total += 1
			breaker_trip_counts[bid] = int(breaker_trip_counts.get(bid, 0)) + 1

	# Count active repair jobs blocked by zero stock across silo
	if ticks_recorded % 10 == 0:
		for part_id in ["part_seal", "part_relay", "part_coil"]:
			if ws.logistics.get_silo_available(part_id) == 0:
				part_stockouts_total += 1

	# Detect catastrophic survival collapse (sustained silo-wide air < 25% or total blackout > 30s)
	if not collapsed:
		if ws.atmosphere.avg_air_quality_pct < 25.0 or ws.power_net.total_supply_mw <= 0.1:
			_low_air_collapse_s += sim_dt
		else:
			_low_air_collapse_s = maxf(0.0, _low_air_collapse_s - sim_dt * 0.5)
		if _low_air_collapse_s >= 28.0:
			collapsed = true
			collapse_cycle = ws.clock.total_cycles + 1
			collapse_cause = "Life-support air fell below survivable limits in %s (%.0f%%)." % [
				worst_air_room_name if not worst_air_room_name.is_empty() else "Silo",
				lowest_air_pct,
			]
			collapse_chain.clear()
			var evs := ws.causal_log.get_recent(6)
			for ev in evs:
				collapse_chain.append("%s: %s" % [str(ev.get("id", "")), str(ev.get("title", ""))])


func get_uptime_pct() -> float:
	if ticks_recorded <= 0:
		return 100.0
	return clampf(float(ticks_recorded - blackout_ticks) / float(ticks_recorded) * 100.0, 0.0, 100.0)


func compute_grade(ws: WorldState) -> String:
	if collapsed or (ws != null and ws.sys_campaign.enabled and ws.sys_campaign.outcome in [SystemicCampaign.OUTCOME_COLLAPSE, SystemicCampaign.OUTCOME_PURGED, SystemicCampaign.OUTCOME_DISMISSED]):
		return "F"
	var up := get_uptime_pct()
	var score := 100.0
	score -= (100.0 - up) * 0.8
	if lowest_air_pct < 85.0:
		score -= (85.0 - lowest_air_pct) * 0.7
	score -= float(breaker_trips_total) * 5.0
	if ws != null and ws.power_net.total_demand_mw > ws.power_net.total_supply_mw:
		score -= 15.0
	if score >= 92.0:
		return "S"
	if score >= 82.0:
		return "A"
	if score >= 70.0:
		return "B"
	if score >= 55.0:
		return "C"
	return "D"


func get_most_tripped_breaker() -> Dictionary:
	var best_id := ""
	var best_n := 0
	for bid in breaker_trip_counts.keys():
		var n := int(breaker_trip_counts[bid])
		if n > best_n:
			best_n = n
			best_id = str(bid)
	return {"eq_id": best_id, "count": best_n}


func build_bottleneck_hints(ws: WorldState) -> Array[Dictionary]:
	## Returns plain-English architectural feedback with focus room/entity targets (zero raw IDs in copy!).
	var hints: Array[Dictionary] = []
	if ws == null:
		return hints
	var top_brk := get_most_tripped_breaker()
	if int(top_brk["count"]) > 0:
		var bid := str(top_brk["eq_id"])
		var binst := ws.equipment.get_instance(bid)
		var bname := str(binst.get("name", "Switchboard Breaker"))
		hints.append({
			"severity": "crit",
			"room_id": str(binst.get("room_id", "")),
			"eq_id": bid,
			"text": "%s tripped %d time(s) — split its downstream load or raise its trip rating in Architect Mode." % [bname, int(top_brk["count"])],
		})
	if lowest_air_pct < 72.0 and not worst_air_room_id.is_empty():
		hints.append({
			"severity": "warn" if lowest_air_pct >= 45.0 else "crit",
			"room_id": worst_air_room_id,
			"eq_id": "",
			"text": "Lowest air quality dipped to %.0f%% in %s — add an auxiliary scrubber or reinforce its power branch." % [lowest_air_pct, worst_air_room_name],
		})
	if peak_load_pct > 92.0:
		hints.append({
			"severity": "warn",
			"room_id": "",
			"eq_id": "",
			"text": "Peak grid demand reached %.0f%% of generator capacity (%.1f MW) — add a reserve generator or capacitor bank." % [peak_load_pct, peak_load_mw],
		})
	if lowest_water_pct < 65.0 and ws.fluid_net.has_water_network:
		hints.append({
			"severity": "warn" if lowest_water_pct >= 35.0 else "crit",
			"room_id": "",
			"eq_id": "",
			"text": "Water pressure dropped to %.0f%% — add a Reserve Cistern buffer or verify pump power and filtration." % lowest_water_pct,
		})
	if peak_temp_c >= RoomAtmosphereSim.HEAT_WARN_C and not hottest_room_id.is_empty():
		hints.append({
			"severity": "warn" if peak_temp_c < RoomAtmosphereSim.HEAT_CRIT_C else "crit",
			"room_id": hottest_room_id,
			"eq_id": "",
			"text": "Peak bay temperature hit %.1f°C in %s — install a Coolant Chiller or Heat Exchanger." % [peak_temp_c, hottest_room_name],
		})
	if part_stockouts_total > 0:
		var wh := ws.get_primary_warehouse_room()
		hints.append({
			"severity": "warn",
			"room_id": wh,
			"eq_id": "",
			"text": "Spare-parts stock ran dry during upkeep — raise starting Seals/Relays/Coils or keep the Foundry powered.",
		})
	if hints.is_empty():
		hints.append({
			"severity": "ok",
			"room_id": "",
			"eq_id": "",
			"text": "Architecture holding steady — power margins, airflow, and spare-parts logistics are well balanced.",
		})
	return hints


func get_summary(ws: WorldState) -> Dictionary:
	return {
		"grade": compute_grade(ws),
		"cycles_survived": ws.clock.total_cycles if ws != null else 0,
		"years_survived": snappedf(float(ws.clock.total_cycles) / float(maxi(ws.clock.cycles_per_year, 1)), 0.1) if ws != null else 0.0,
		"uptime_pct": snappedf(get_uptime_pct(), 0.1),
		"peak_load_mw": snappedf(peak_load_mw, 0.1),
		"peak_load_pct": snappedf(peak_load_pct, 0.1),
		"lowest_air_pct": snappedf(lowest_air_pct, 0.1),
		"worst_air_room_id": worst_air_room_id,
		"worst_air_room_name": worst_air_room_name,
		"lowest_water_pct": snappedf(lowest_water_pct, 0.1),
		"peak_temp_c": snappedf(peak_temp_c, 0.1),
		"hottest_room_name": hottest_room_name,
		"breaker_trips": breaker_trips_total,
		"completed_hauls": ws.logistics.completed_hauls if ws != null else 0,
		"completed_repairs": ws.logistics.completed_repairs if ws != null else 0,
		"part_stockouts": part_stockouts_total,
		"collapsed": collapsed,
		"collapse_cause": collapse_cause,
		"collapse_chain": collapse_chain.duplicate(),
		"hints": build_bottleneck_hints(ws),
	}


static func compare_seeds(
	blueprint: Dictionary,
	catalog: EquipmentCatalog,
	seeds: Array[int],
	cycles_to_run: int,
	population: int,
	sim_cfg: Dictionary,
	bal_cfg: Dictionary
) -> Array[Dictionary]:
	## Runs deterministic headless Observer AI trials across multiple seeds on the exact authored blueprint!
	var results: Array[Dictionary] = []
	var sec_per_cycle := float(sim_cfg.get("seconds_per_cycle", 96.0))
	var ticks := maxi(40, int(ceil((float(maxi(cycles_to_run, 1)) * sec_per_cycle) / WorldState.FIXED_STEP_SECONDS)))
	for s in seeds:
		var ws := WorldState.new(s)
		ws.load_blueprint(blueprint, catalog, sim_cfg, bal_cfg, population, false, KnowledgeStore.ROLE_OBSERVER)
		for _t in range(ticks):
			ws.step_fixed(WorldState.FIXED_STEP_SECONDS)
			if ws.survival_report.collapsed:
				break
		var summ := ws.survival_report.get_summary(ws)
		summ["seed"] = s
		summ["ticks"] = ticks
		summ["state_signature"] = ws.compute_state_signature()
		summ["item_conservation_ok"] = bool(ws.logistics.verify_conservation(ws.dwellers)["ok"])
		results.append(summ)
		ws.dispose()
	return results


func to_dict() -> Dictionary:
	return {
		"ticks_recorded": ticks_recorded,
		"blackout_ticks": blackout_ticks,
		"peak_load_mw": peak_load_mw,
		"peak_load_pct": peak_load_pct,
		"lowest_air_pct": lowest_air_pct,
		"worst_air_room_id": worst_air_room_id,
		"worst_air_room_name": worst_air_room_name,
		"lowest_water_pct": lowest_water_pct,
		"peak_temp_c": peak_temp_c,
		"hottest_room_id": hottest_room_id,
		"hottest_room_name": hottest_room_name,
		"breaker_trips_total": breaker_trips_total,
		"breaker_trip_counts": breaker_trip_counts.duplicate(true),
		"part_stockouts_total": part_stockouts_total,
		"collapsed": collapsed,
		"collapse_cycle": collapse_cycle,
		"collapse_cause": collapse_cause,
		"collapse_chain": collapse_chain.duplicate(),
		"low_air_collapse_s": _low_air_collapse_s,
	}


func from_dict(data: Dictionary) -> void:
	reset()
	if data.is_empty():
		return
	ticks_recorded = int(data.get("ticks_recorded", 0))
	blackout_ticks = int(data.get("blackout_ticks", 0))
	peak_load_mw = float(data.get("peak_load_mw", 0.0))
	peak_load_pct = float(data.get("peak_load_pct", 0.0))
	lowest_air_pct = float(data.get("lowest_air_pct", 100.0))
	worst_air_room_id = str(data.get("worst_air_room_id", ""))
	worst_air_room_name = str(data.get("worst_air_room_name", ""))
	lowest_water_pct = float(data.get("lowest_water_pct", 100.0))
	peak_temp_c = float(data.get("peak_temp_c", 21.0))
	hottest_room_id = str(data.get("hottest_room_id", ""))
	hottest_room_name = str(data.get("hottest_room_name", ""))
	breaker_trips_total = int(data.get("breaker_trips_total", 0))
	breaker_trip_counts = (data.get("breaker_trip_counts", {}) as Dictionary).duplicate(true)
	part_stockouts_total = int(data.get("part_stockouts_total", 0))
	collapsed = bool(data.get("collapsed", false))
	collapse_cycle = int(data.get("collapse_cycle", 0))
	collapse_cause = str(data.get("collapse_cause", ""))
	collapse_chain.clear()
	for s in data.get("collapse_chain", []):
		collapse_chain.append(str(s))
	_low_air_collapse_s = float(data.get("low_air_collapse_s", 0.0))
