class_name BlueprintResolver
extends RefCounted
## Semantic room/equipment resolver & shared cutaway grid geometry calculator (ADR-037).
## Zero SceneTree dependencies; eliminates hardcoded SILO-09 room IDs and 10-level assumptions.

var blueprint: Dictionary = {}
var rooms_by_id: Dictionary = {} # room_id -> Dictionary
var room_order: Array[String] = []
var room_rects: Dictionary = {} # room_id -> Rect2
var equipment_by_id: Dictionary = {} # instance_id -> Dictionary
var equipment_order: Array[String] = []
var level_count: int = 4
var spine_levels: int = 4
var has_generator_gantry: bool = false
var shaft_rect: Rect2 = Rect2()
var outer_rect: Rect2 = Rect2()
var door_graph: Dictionary = {} # room_id -> Array[String] (includes "SPINE")
var door_records: Array[Dictionary] = []
var _rooms_by_tag: Dictionary = {} # tag -> Array[String] (O(1) cached lookup)


func bind(bp_raw: Dictionary) -> void:
	blueprint = BlueprintSchema.normalize_blueprint(bp_raw)
	rooms_by_id.clear()
	room_order.clear()
	room_rects.clear()
	equipment_by_id.clear()
	equipment_order.clear()
	door_graph.clear()
	door_records.clear()
	_rooms_by_tag.clear()

	var grid: Dictionary = blueprint.get("grid", BlueprintSchema.DEFAULT_GRID)
	var bay_w := float(grid.get("bay_width", 1024.0))
	var bay_gap := float(grid.get("bay_gap", 12.0))
	var spine_w := float(grid.get("spine_width", 768.0))
	var wing_slots := maxi(int(grid.get("wing_slots", 2)), 1)
	var level_h := float(grid.get("level_height", 576.0))
	var slab_gap := float(grid.get("slab_gap", 18.0))
	var wall_margin := float(grid.get("wall_margin", 460.0))
	var cap_h := float(grid.get("crown_cap_height", 360.0))
	var floor_h := float(grid.get("bedrock_floor_height", 360.0))

	var labels: Array = blueprint.get("level_labels", [])
	var max_lvl := labels.size()
	var max_wing_slot := wing_slots - 1
	for r in blueprint.get("rooms", []):
		if not (r is Dictionary):
			continue
		var rd := r as Dictionary
		var rid := str(rd.get("id", ""))
		if rid.is_empty():
			continue
		rooms_by_id[rid] = rd
		room_order.append(rid)
		var r_end := int(rd.get("level", 1)) + maxi(int(rd.get("row_span", 1)), 1) - 1
		max_lvl = maxi(max_lvl, r_end)
		if str(rd.get("wing", "left")) != "center_mega":
			var slot_end := int(rd.get("slot", 0)) + maxi(int(rd.get("col_span", 1)), 1) - 1
			max_wing_slot = maxi(max_wing_slot, slot_end)

	level_count = maxi(max_lvl, 3)
	var eff_slots := maxi(wing_slots, max_wing_slot + 1)
	var spine_cfg: Dictionary = blueprint.get("spine", {})
	spine_levels = clampi(int(spine_cfg.get("spine_levels", level_count)), 1, level_count)
	has_generator_gantry = bool(spine_cfg.get("has_generator_gantry", false))

	var wing_total_w := float(eff_slots) * bay_w + float(maxi(eff_slots - 1, 0)) * bay_gap
	var total_shaft_w := wing_total_w * 2.0 + spine_w
	var total_shaft_h := float(level_count) * level_h + float(maxi(level_count - 1, 0)) * slab_gap
	shaft_rect = Rect2(-total_shaft_w * 0.5, 0.0, total_shaft_w, total_shaft_h)
	outer_rect = Rect2(
		shaft_rect.position - Vector2(wall_margin, cap_h),
		shaft_rect.size + Vector2(wall_margin * 2.0, cap_h + floor_h)
	)

	for rid in room_order:
		var rd: Dictionary = rooms_by_id[rid]
		room_rects[rid] = compute_room_rect(rd, grid)
		for t in rd.get("tags", []):
			var ts := str(t)
			if not _rooms_by_tag.has(ts):
				_rooms_by_tag[ts] = []
			var arr: Array = _rooms_by_tag[ts]
			if rid not in arr:
				arr.append(rid)

	for eq in blueprint.get("equipment", []):
		if not (eq is Dictionary):
			continue
		var ed := eq as Dictionary
		var iid := str(ed.get("instance_id", ""))
		if iid.is_empty():
			continue
		equipment_by_id[iid] = ed
		equipment_order.append(iid)

	_build_door_records_and_graph(spine_w, level_h, slab_gap)


static func compute_room_rect(room_cfg: Dictionary, grid: Dictionary) -> Rect2:
	var bay_w := float(grid.get("bay_width", 1024.0))
	var bay_gap := float(grid.get("bay_gap", 12.0))
	var spine_w := float(grid.get("spine_width", 768.0))
	var level_h := float(grid.get("level_height", 576.0))
	var slab_gap := float(grid.get("slab_gap", 18.0))

	var lvl := int(room_cfg.get("level", 1))
	var wing := str(room_cfg.get("wing", "left"))
	var slot := int(room_cfg.get("slot", 0))
	var col_span := maxi(int(room_cfg.get("col_span", 1)), 1)
	var row_span := maxi(int(room_cfg.get("row_span", 1)), 1)

	var y_top := float(lvl - 1) * (level_h + slab_gap)
	var h := float(row_span) * level_h + float(row_span - 1) * slab_gap

	if wing == "center_mega":
		var w := bay_w * 2.0 + spine_w
		return Rect2(-w * 0.5, y_top, w, h)

	var w := float(col_span) * bay_w + float(col_span - 1) * bay_gap
	if wing == "left":
		var right_edge := -spine_w * 0.5 - float(slot) * (bay_w + bay_gap)
		return Rect2(right_edge - w, y_top, w, h)
	var left_edge := spine_w * 0.5 + float(slot) * (bay_w + bay_gap)
	return Rect2(left_edge, y_top, w, h)


func _build_door_records_and_graph(spine_w: float, level_h: float, slab_gap: float) -> void:
	door_graph["SPINE"] = []
	for rid in room_order:
		door_graph[rid] = []

	var floor_inset := 48.0
	var seen_keys: Dictionary = {}

	# 1. Room-to-Spine landing doorways on levels 1..spine_levels
	for lvl in range(1, spine_levels + 1):
		var fy := float(lvl - 1) * (level_h + slab_gap) + level_h - floor_inset
		var left_rid := _find_room_touching_spine(lvl, "left")
		var right_rid := _find_room_touching_spine(lvl, "right")
		if not left_rid.is_empty():
			_link_door_graph(left_rid, "SPINE")
			door_records.append({
				"x_left": -spine_w * 0.5 - 57.0,
				"x_right": -spine_w * 0.5 + 34.0,
				"floor_y": fy,
				"room_a": left_rid,
				"room_b": "",
				"locked": false,
			})
		if not right_rid.is_empty():
			_link_door_graph(right_rid, "SPINE")
			door_records.append({
				"x_left": spine_w * 0.5 - 34.0,
				"x_right": spine_w * 0.5 + 57.0,
				"floor_y": fy,
				"room_a": right_rid,
				"room_b": "",
				"locked": false,
			})

	# Center mega chamber (e.g. L09-L10 Main Generator Cavern) connects via generator gantry
	if has_generator_gantry:
		for rid in room_order:
			if str(rooms_by_id[rid].get("wing", "")) == "center_mega":
				_link_door_graph(rid, "SPINE")

	# 2. Horizontal dividing walls between any two rooms sharing a vertical seam
	for i in range(room_order.size()):
		var id_a := room_order[i]
		var ra: Rect2 = room_rects[id_a]
		var cfga: Dictionary = rooms_by_id[id_a]
		for j in range(i + 1, room_order.size()):
			var id_b := room_order[j]
			var rb: Rect2 = room_rects[id_b]
			var cfgb: Dictionary = rooms_by_id[id_b]

			var gap_ab := rb.position.x - ra.end.x
			var gap_ba := ra.position.x - rb.end.x
			var left_r: Rect2
			var right_r: Rect2
			if gap_ab >= -2.0 and gap_ab <= 24.0:
				left_r = ra
				right_r = rb
			elif gap_ba >= -2.0 and gap_ba <= 24.0:
				left_r = rb
				right_r = ra
			else:
				continue

			var lvl_a0 := int(cfga.get("level", 1))
			var lvl_a1 := lvl_a0 + maxi(int(cfga.get("row_span", 1)), 1) - 1
			var lvl_b0 := int(cfgb.get("level", 1))
			var lvl_b1 := lvl_b0 + maxi(int(cfgb.get("row_span", 1)), 1) - 1
			var ov_start := maxi(lvl_a0, lvl_b0)
			var ov_end := mini(lvl_a1, lvl_b1)
			if ov_end < ov_start:
				continue

			_link_door_graph(id_a, id_b)
			var wall_l := clampf(left_r.size.x * 0.056, 56.0, 158.0)
			var wall_r := clampf(right_r.size.x * 0.056, 56.0, 158.0)
			var x_left := left_r.end.x - wall_l
			var x_right := right_r.position.x + wall_r
			for shared_lvl in range(ov_start, ov_end + 1):
				var fy := float(shared_lvl - 1) * (level_h + slab_gap) + level_h - floor_inset
				var key := "%d_%d" % [int(round((x_left + x_right) * 0.5)), int(round(fy))]
				if seen_keys.has(key):
					continue
				seen_keys[key] = true
				door_records.append({
					"x_left": x_left,
					"x_right": x_right,
					"floor_y": fy,
					"room_a": id_a,
					"room_b": id_b,
					"locked": false,
				})


func _link_door_graph(a: String, b: String) -> void:
	if not door_graph.has(a):
		door_graph[a] = []
	if not door_graph.has(b):
		door_graph[b] = []
	var la: Array = door_graph[a]
	var lb: Array = door_graph[b]
	if b not in la:
		la.append(b)
	if a not in lb:
		lb.append(a)


func _find_room_touching_spine(lvl: int, wing: String) -> String:
	for rid in room_order:
		var cfg: Dictionary = rooms_by_id[rid]
		if str(cfg.get("wing", "")) != wing or int(cfg.get("slot", 0)) != 0:
			continue
		var l0 := int(cfg.get("level", 1))
		var l1 := l0 + maxi(int(cfg.get("row_span", 1)), 1) - 1
		if lvl >= l0 and lvl <= l1:
			return rid
	return ""


func get_rooms_with_tag(tag: String) -> Array[String]:
	var out: Array[String] = []
	for rid in _rooms_by_tag.get(tag, []):
		out.append(str(rid))
	return out


func get_first_room_with_tag(tag: String, fallback: String = "") -> String:
	var cached: Array = _rooms_by_tag.get(tag, [])
	return str(cached[0]) if not cached.is_empty() else fallback


func has_room_tag(room_id: String, tag: String) -> bool:
	if not rooms_by_id.has(room_id):
		return false
	return tag in (rooms_by_id[room_id].get("tags", []) as Array)


func get_rooms_with_any_tag(tags: Array[String]) -> Array[String]:
	var seen: Dictionary = {}
	var out: Array[String] = []
	for rid in room_order:
		var rtags: Array = rooms_by_id[rid].get("tags", [])
		for t in tags:
			if t in rtags and not seen.has(rid):
				seen[rid] = true
				out.append(rid)
				break
	return out


func get_room_neighbors(room_id: String) -> Array[String]:
	var out: Array[String] = []
	for n in door_graph.get(room_id, []):
		var ns := str(n)
		if ns != "SPINE":
			out.append(ns)
	return out


func get_spine_reachable_rooms() -> Dictionary:
	var visited: Dictionary = {"SPINE": true}
	var queue: Array[String] = ["SPINE"]
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		for nxt in door_graph.get(cur, []):
			var ns := str(nxt)
			if not visited.has(ns):
				visited[ns] = true
				queue.append(ns)
	visited.erase("SPINE")
	return visited


func get_equipment_world_pos(instance_id: String) -> Vector2:
	if not equipment_by_id.has(instance_id):
		return Vector2.ZERO
	var eq: Dictionary = equipment_by_id[instance_id]
	var rid := str(eq.get("room_id", ""))
	if not room_rects.has(rid):
		return Vector2.ZERO
	var rect: Rect2 = room_rects[rid]
	var lp: Array = eq.get("local_pos", [0.0, 0.24])
	var lx := float(lp[0]) if lp.size() >= 1 else 0.0
	var ly := float(lp[1]) if lp.size() >= 2 else 0.24
	return rect.get_center() + Vector2(lx * rect.size.x, ly * rect.size.y)
