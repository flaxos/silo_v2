class_name BlueprintPreviewRenderer
extends RefCounted
## Visual PNG preview generator for tools/blueprint_cli.gd -- preview (ADR-035, ADR-043).
## Uses live Vulkan CutawayLayoutBuilder + NetworkGraphOverlay when a display is present,
## and falls back cleanly to a deterministic CPU diagnostic schematic PNG when running --headless!

const COL_BG := Color(0.055, 0.068, 0.082, 1.0)
const COL_CONCRETE := Color(0.11, 0.13, 0.155, 1.0)
const COL_SPINE := Color(0.15, 0.175, 0.205, 1.0)
const COL_BORDER := Color(0.32, 0.39, 0.46, 1.0)
const COL_PWR_OK := Color(0.30, 0.88, 0.56, 1.0)
const COL_PWR_WARN := Color(0.95, 0.72, 0.26, 1.0)
const COL_PWR_DEAD := Color(0.92, 0.26, 0.24, 1.0)
const COL_DATA := Color(0.28, 0.82, 0.90, 1.0)
const COL_EQ_ENG := Color(0.92, 0.64, 0.24, 1.0)
const COL_EQ_IT := Color(0.28, 0.82, 0.90, 1.0)


static func render_headless_schematic(
	bp: Dictionary,
	catalog: EquipmentCatalog,
	ws: WorldState,
	lens: String,
	focus_room_id: String,
	width: int,
	height: int,
	out_path: String
) -> Dictionary:
	var w := clampi(width, 320, 2560)
	var h := clampi(height, 240, 1440)
	var resolver := BlueprintResolver.new()
	resolver.bind(bp)
	var outer: Rect2 = resolver.outer_rect
	var shaft: Rect2 = resolver.shaft_rect
	var room_rects: Dictionary = resolver.room_rects

	var view_rect := outer
	if not focus_room_id.is_empty() and room_rects.has(focus_room_id):
		view_rect = (room_rects[focus_room_id] as Rect2).grow(220.0)

	var pad := 36.0
	var scale_f := minf((float(w) - pad * 2.0) / maxf(view_rect.size.x, 1.0), (float(h) - pad * 2.0) / maxf(view_rect.size.y, 1.0))
	var off := Vector2(
		float(w) * 0.5 - view_rect.get_center().x * scale_f,
		float(h) * 0.5 - view_rect.get_center().y * scale_f
	)

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(COL_BG)

	# Outer bedrock/concrete frame & central zero-lift Spine shaft
	_fill_world_rect(img, outer, scale_f, off, COL_CONCRETE)
	_stroke_world_rect(img, outer, scale_f, off, COL_BORDER, 2)
	_fill_world_rect(img, shaft, scale_f, off, COL_SPINE)
	_stroke_world_rect(img, shaft, scale_f, off, Color(0.86, 0.62, 0.26, 1.0), 2)

	# Draw double-helix stairs diagonal ribs inside the Spine
	var levels := maxi(resolver.level_count, 1)
	var lh := shaft.size.y / float(levels)
	for li in range(levels):
		var y0 := shaft.position.y + float(li) * lh
		var y1 := y0 + lh
		var p_tl := Vector2(shaft.position.x + 60.0, y0) * scale_f + off
		var p_br := Vector2(shaft.end.x - 60.0, y1) * scale_f + off
		var p_tr := Vector2(shaft.end.x - 60.0, y0) * scale_f + off
		var p_bl := Vector2(shaft.position.x + 60.0, y1) * scale_f + off
		_draw_line(img, p_tl, p_br, Color(0.45, 0.36, 0.24, 1.0), 2)
		_draw_line(img, p_tr, p_bl, Color(0.32, 0.38, 0.44, 1.0), 2)

	# Draw Room Bays
	for rid in resolver.room_order:
		if not room_rects.has(rid):
			continue
		var rrect: Rect2 = room_rects[rid]
		var rdata: Dictionary = resolver.rooms_by_id[rid]
		var fill_col := _tier_color(str(rdata.get("tier", "mid_deck")))
		var border_col := COL_BORDER
		if ws != null and ws.blueprint_mode:
			var pstate := ws.get_room_power_state(rid)
			var air := ws.atmosphere.get_room_air(rid)
			if lens == "air":
				fill_col = Color(0.10, 0.30, 0.20, 1.0) if air >= 80.0 else (Color(0.36, 0.24, 0.08, 1.0) if air >= 50.0 else Color(0.42, 0.12, 0.12, 1.0))
			elif pstate == WorldState.POWER_BLACKOUT:
				fill_col = fill_col.darkened(0.55)
				border_col = COL_PWR_DEAD
			elif pstate == WorldState.POWER_BROWNOUT:
				border_col = COL_PWR_WARN
			else:
				border_col = COL_PWR_OK if lens == "power" else COL_BORDER
		if rid == focus_room_id:
			border_col = Color(0.98, 0.80, 0.30, 1.0)
		_fill_world_rect(img, rrect, scale_f, off, fill_col)
		_stroke_world_rect(img, rrect, scale_f, off, border_col, 2)

	# Compute Equipment world centers & draw markers
	var eq_pos: Dictionary = {}
	for eq_raw in bp.get("equipment", []):
		if not (eq_raw is Dictionary):
			continue
		var ed := eq_raw as Dictionary
		var iid := str(ed.get("instance_id", ""))
		var rid := str(ed.get("room_id", ""))
		if not room_rects.has(rid):
			continue
		var rrect: Rect2 = room_rects[rid]
		var lp: Array = ed.get("local_pos", [0.0, 0.24])
		var wp := rrect.get_center() + Vector2(float(lp[0]) * rrect.size.x, float(lp[1]) * rrect.size.y)
		eq_pos[iid] = wp
		var eq_def := catalog.get_def(str(ed.get("def_id", "")))
		var col := COL_EQ_IT if str(eq_def.get("owner_dept", "engineering")) == "it" else COL_EQ_ENG
		if ws != null and ws.blueprint_mode and ws.equipment.instances.has(iid):
			var st := str(ws.equipment.instances[iid]["operational_state"])
			if st == EquipmentStore.STATE_FAULTED:
				col = COL_PWR_DEAD
			elif st == EquipmentStore.STATE_OFF:
				col = Color(0.45, 0.50, 0.56, 1.0)
		var er := Rect2(wp - Vector2(72.0, 72.0), Vector2(144.0, 144.0))
		_fill_world_rect(img, er, scale_f, off, col)
		_stroke_world_rect(img, er, scale_f, off, Color(0.06, 0.08, 0.10, 1.0), 1)

	# Draw Network Edges (Power / Data)
	var nets: Dictionary = bp.get("networks", {})
	if lens in ["power", "normal", "air"]:
		var p_edges: Array = ws.power_net.edges if (ws != null and ws.blueprint_mode) else nets.get("power", [])
		for eg in p_edges:
			if eg is Dictionary:
				var a := str(eg.get("from_eq", ""))
				var b := str(eg.get("to_eq", ""))
				if eq_pos.has(a) and eq_pos.has(b):
					var lcol := COL_PWR_OK
					if ws != null and ws.blueprint_mode:
						lcol = COL_PWR_DEAD if not bool(eg.get("energized", true)) else (COL_PWR_WARN if float(eg.get("load_ratio", 0.0)) > 0.85 else COL_PWR_OK)
					_draw_ortho(img, eq_pos[a], eq_pos[b], scale_f, off, lcol, 3 if lens == "power" else 2)
	if lens in ["data", "normal"]:
		var d_edges: Array = ws.data_net.edges if (ws != null and ws.blueprint_mode) else nets.get("data", [])
		for eg in d_edges:
			if eg is Dictionary:
				var a := str(eg.get("from_eq", ""))
				var b := str(eg.get("to_eq", ""))
				if eq_pos.has(a) and eq_pos.has(b):
					var dcol := COL_DATA
					if ws != null and ws.blueprint_mode and not bool(eg.get("live", true)):
						dcol = COL_PWR_DEAD
					_draw_ortho(img, eq_pos[a], eq_pos[b], scale_f, off, dcol, 3 if lens == "data" else 2)

	var abs_out := ProjectSettings.globalize_path(out_path)
	DirAccess.make_dir_recursive_absolute(abs_out.get_base_dir())
	var err := img.save_png(abs_out)
	if err != OK:
		return {"ok": false, "error": "Failed to save preview PNG (err=%d): %s" % [err, out_path]}
	return {
		"ok": true,
		"render_mode": "headless_schematic",
		"out": out_path,
		"width": w,
		"height": h,
		"blueprint_id": str(bp.get("blueprint_id", "")),
		"lens": lens,
		"rooms": resolver.room_order.size(),
		"equipment": eq_pos.size(),
	}


static func _tier_color(tier: String) -> Color:
	match tier:
		"crown":
			return Color(0.18, 0.21, 0.25, 1.0)
		"it_core":
			return Color(0.10, 0.22, 0.26, 1.0)
		"deep_mechanical":
			return Color(0.22, 0.16, 0.13, 1.0)
		_:
			return Color(0.16, 0.20, 0.18, 1.0)


static func _fill_world_rect(img: Image, r: Rect2, s: float, off: Vector2, col: Color) -> void:
	var x0 := clampi(int(round(r.position.x * s + off.x)), 0, img.get_width() - 1)
	var y0 := clampi(int(round(r.position.y * s + off.y)), 0, img.get_height() - 1)
	var x1 := clampi(int(round(r.end.x * s + off.x)), 0, img.get_width() - 1)
	var y1 := clampi(int(round(r.end.y * s + off.y)), 0, img.get_height() - 1)
	if x1 > x0 and y1 > y0:
		img.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), col)


static func _stroke_world_rect(img: Image, r: Rect2, s: float, off: Vector2, col: Color, t: int) -> void:
	var p0 := r.position * s + off
	var p1 := r.end * s + off
	_draw_line(img, Vector2(p0.x, p0.y), Vector2(p1.x, p0.y), col, t)
	_draw_line(img, Vector2(p0.x, p1.y), Vector2(p1.x, p1.y), col, t)
	_draw_line(img, Vector2(p0.x, p0.y), Vector2(p0.x, p1.y), col, t)
	_draw_line(img, Vector2(p1.x, p0.y), Vector2(p1.x, p1.y), col, t)


static func _draw_ortho(img: Image, a: Vector2, b: Vector2, s: float, off: Vector2, col: Color, t: int) -> void:
	var pa := a * s + off
	var pb := b * s + off
	var mid := Vector2(off.x, pa.y)
	var mid2 := Vector2(off.x, pb.y)
	_draw_line(img, pa, mid, col, t)
	_draw_line(img, mid, mid2, col, t)
	_draw_line(img, mid2, pb, col, t)


static func _draw_line(img: Image, p0: Vector2, p1: Vector2, col: Color, thickness: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var steps := maxi(1, int(ceil(p0.distance_to(p1))))
	var rad := maxi(0, thickness / 2)
	for i in range(steps + 1):
		var pt := p0.lerp(p1, float(i) / float(steps))
		var cx := int(round(pt.x))
		var cy := int(round(pt.y))
		for dy in range(-rad, rad + 1):
			var yy := cy + dy
			if yy < 0 or yy >= h:
				continue
			for dx in range(-rad, rad + 1):
				var xx := cx + dx
				if xx >= 0 and xx < w:
					img.set_pixel(xx, yy, col)
