class_name DepartmentHeads
extends RefCounted
## Manages the 5 named Department Heads (Engineering, Security, Medical, Council, Deep Labor),
## their Loyalty & Suspicion toward IT, and their autonomous crew directives.

var player_director: Dictionary = {}
var heads: Dictionary = {} # dept_id -> Dictionary
var head_order: Array[String] = []


func load_from_config(cfg: Dictionary) -> void:
	player_director = cfg.get("player_director", {}).duplicate(true)
	heads.clear()
	head_order.clear()
	for h in cfg.get("heads", []):
		var hid := str(h.get("id", ""))
		if hid.is_empty():
			continue
		heads[hid] = {
			"id": hid,
			"name": str(h.get("name", hid)),
			"title": str(h.get("title", "")),
			"age": int(h.get("age", 45)),
			"office_room": str(h.get("office_room", "")),
			"portrait": str(h.get("portrait", "")),
			"loyalty": float(h.get("initial_loyalty", 55.0)),
			"suspicion": float(h.get("initial_suspicion", 20.0)),
			"agenda": str(h.get("agenda", "")),
			"directive": "Monitoring routine tier operations.",
		}
		head_order.append(hid)


func get_head(dept_id: String) -> Dictionary:
	return heads.get(dept_id, {})


func adjust_head(dept_id: String, loyalty_delta: float, suspicion_delta: float) -> void:
	if not heads.has(dept_id):
		return
	var h: Dictionary = heads[dept_id]
	h["loyalty"] = clampf(float(h["loyalty"]) + loyalty_delta, 0.0, 100.0)
	h["suspicion"] = clampf(float(h["suspicion"]) + suspicion_delta, 0.0, 100.0)


func set_directive(dept_id: String, text: String) -> void:
	if heads.has(dept_id):
		heads[dept_id]["directive"] = text


func step_attitudes(
	cycle_dt: float,
	global_suspicion: float,
	civil_unrest: float,
	water_air_pct: float,
	rations_pct: float,
	ration_bias: int,
	power_deficit_mw: float
) -> void:
	## Updates each Department Head's attitude and visible directive cleanly from real habitat state.
	if heads.has("engineering"):
		var eng: Dictionary = heads["engineering"]
		if power_deficit_mw > 4.0:
			eng["loyalty"] = clampf(float(eng["loyalty"]) - cycle_dt * 1.8, 0.0, 100.0)
		else:
			eng["loyalty"] = clampf(float(eng["loyalty"]) + cycle_dt * 0.6, 0.0, 100.0)
		eng["suspicion"] = lerpf(float(eng["suspicion"]), clampf(global_suspicion * 0.9, 5.0, 100.0), clampf(cycle_dt * 0.8, 0.0, 1.0))

	if heads.has("security"):
		var sec: Dictionary = heads["security"]
		sec["suspicion"] = lerpf(float(sec["suspicion"]), clampf(global_suspicion * 1.18 + 6.0, 8.0, 100.0), clampf(cycle_dt * 1.1, 0.0, 1.0))
		if global_suspicion >= 55.0:
			sec["directive"] = "Auditing IT telemetry overrides & Spine checkpoints!"
		elif civil_unrest >= 45.0:
			sec["directive"] = "Deploying patrols to restless decks."
		else:
			sec["directive"] = "Standard Spine & Holding Cell watch."

	if heads.has("medical"):
		var med: Dictionary = heads["medical"]
		if water_air_pct < 65.0:
			med["loyalty"] = clampf(float(med["loyalty"]) - cycle_dt * 2.5, 0.0, 100.0)
			med["directive"] = "Treating rising water/air sickness in Central Hospital!"
		else:
			med["loyalty"] = clampf(float(med["loyalty"]) + cycle_dt * 0.9, 0.0, 100.0)
			med["directive"] = "Triage beds stable across Crown & Mids."

	if heads.has("council"):
		var cn: Dictionary = heads["council"]
		if ration_bias == 1:
			cn["loyalty"] = clampf(float(cn["loyalty"]) + cycle_dt * 2.2, 0.0, 100.0)
		elif ration_bias == 2:
			cn["loyalty"] = clampf(float(cn["loyalty"]) - cycle_dt * 2.4, 0.0, 100.0)
		if civil_unrest > 50.0:
			cn["directive"] = "Demanding immediate unrest containment before panic hits Crown."
		else:
			cn["directive"] = "Maintaining Crown rations & Topside Feed order."

	if heads.has("deep_labor"):
		var dl: Dictionary = heads["deep_labor"]
		if ration_bias == 2:
			dl["loyalty"] = clampf(float(dl["loyalty"]) + cycle_dt * 2.4, 0.0, 100.0)
		elif ration_bias == 1 or rations_pct < 65.0:
			dl["loyalty"] = clampf(float(dl["loyalty"]) - cycle_dt * 2.8, 0.0, 100.0)
		if float(dl["loyalty"]) < 35.0:
			dl["directive"] = "Organizing Down-Deep slowdown — furious over shortages!"
		else:
			dl["directive"] = "Coordinating Porter Brigades & Deep shift rotations."
