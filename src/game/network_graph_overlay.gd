class_name NetworkGraphOverlay
extends Node2D
## Unshaded cutaway overlay rendering live Power & Air graphs (MW flows, load colors, air haze)
## AND interactive port sockets + drag-wire preview inside SiloWorkbench (ADR-031, ADR-032).

const COL_PWR_OK := Color(0.32, 0.88, 0.56, 0.94)
const COL_PWR_WARN := Color(0.96, 0.72, 0.24, 0.96)
const COL_PWR_CRIT := Color(0.98, 0.28, 0.24, 0.98)
const COL_PWR_DEAD := Color(0.34, 0.39, 0.44, 0.72)
const COL_DATA_LINE := Color(0.30, 0.80, 0.88, 0.82)
const COL_PORT_POWER := Color(0.95, 0.70, 0.28, 1.0)
const COL_PORT_DATA := Color(0.30, 0.82, 0.90, 1.0)
const COL_PORT_AIR := Color(0.28, 0.86, 0.56, 1.0)

var show_power_graph: bool = true
var show_data_graph: bool = false
var show_air_overlay: bool = true
var show_ports: bool = false
var view_role_id: String = "dev_lab" # Enforces KnowledgeStore blind spots for gameplay roles (ADR-034)

var _equipment_views: Dictionary = {} # instance_id -> EquipmentNodeView
var _room_rects: Dictionary = {} # room_id -> Rect2
var _power_edges: Array[Dictionary] = []
var _data_edges: Array[Dictionary] = []
var _room_air: Dictionary = {} # room_id -> float
var _room_sealed: Dictionary = {} # room_id -> bool
var _room_signal_status: Dictionary = {} # room_id -> String ("live"|"informant"|"no_signal"|"stale"|"ground_truth")
var _spine_half_w: float = 384.0
var _elapsed: float = 0.0

# Interactive wiring state (Workbench Edit Mode)
var wire_active: bool = false
var wire_network: String = "power"
var wire_from_port: Dictionary = {} # {eq_id, port_id, type, dir, world_pos}
var wire_cursor_world: Vector2 = Vector2.ZERO
var wire_hover_port: Dictionary = {}
var wire_hover_compat: bool = false


func _ready() -> void:
	z_as_relative = false
	z_index = 12
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat


func bind_scene(eq_views: Dictionary, room_rects: Dictionary, spine_w: float = 768.0) -> void:
	_equipment_views = eq_views
	_room_rects = room_rects
	_spine_half_w = spine_w * 0.5
	queue_redraw()


func set_blueprint_edges(blueprint: Dictionary) -> void:
	var nets: Dictionary = blueprint.get("networks", {})
	_power_edges.clear()
	for e in nets.get("power", []):
		if e is Dictionary:
			var cp := (e as Dictionary).duplicate(true)
			cp["energized"] = true
			cp["flow_mw"] = -1.0
			cp["load_ratio"] = 0.0
			_power_edges.append(cp)
	_data_edges.clear()
	for e in nets.get("data", []):
		if e is Dictionary:
			_data_edges.append((e as Dictionary).duplicate(true))
	queue_redraw()


func update_from_world(ws: WorldState, elapsed: float) -> void:
	_elapsed = elapsed
	if ws == null or not ws.blueprint_mode:
		return
	_power_edges = ws.power_net.edges
	_data_edges = ws.data_net.edges
	_room_air.clear()
	_room_sealed.clear()
	_room_signal_status.clear()
	for rid in ws.room_order:
		var view := ws.get_role_view(view_role_id, rid)
		var sig := str(view.get("signal_status", KnowledgeStore.SIG_GROUND))
		_room_signal_status[rid] = sig
		_room_sealed[rid] = bool(view.get("vent_sealed", false))
		if sig in [KnowledgeStore.SIG_GROUND, KnowledgeStore.SIG_LIVE, KnowledgeStore.SIG_INFORMANT, KnowledgeStore.SIG_STALE]:
			var air_v := float(view.get("air_quality_pct", -1.0))
			if air_v >= 0.0:
				_room_air[rid] = air_v
	queue_redraw()


func build_traced_polyline(path_eq_ids: Array[String]) -> PackedVector2Array:
	## Converts a DataNetworkSim equipment-ID hop list into an orthogonal Spine-routed polyline!
	var out := PackedVector2Array()
	if path_eq_ids.size() < 2:
		return out
	for i in range(path_eq_ids.size() - 1):
		var a_id := path_eq_ids[i]
		var b_id := path_eq_ids[i + 1]
		if not _equipment_views.has(a_id) or not _equipment_views.has(b_id):
			continue
		var p0: Vector2 = (_equipment_views[a_id] as EquipmentNodeView).global_position
		var p1: Vector2 = (_equipment_views[b_id] as EquipmentNodeView).global_position
		var seg := _route_orthogonal(p0, p1, 18.0)
		for k in range(seg.size()):
			if k == 0 and not out.is_empty():
				continue
			out.append(seg[k])
	return out


func update_edit_time(elapsed: float) -> void:
	_elapsed = elapsed
	queue_redraw()


func pick_port_at_world(world_pos: Vector2, radius: float = 24.0, network_filter: String = "") -> Dictionary:
	var best: Dictionary = {}
	var best_dist := radius
	for iid in _equipment_views.keys():
		var ev: EquipmentNodeView = _equipment_views[iid]
		for p in ev.get_all_port_world_positions():
			if not network_filter.is_empty() and str(p["type"]) != network_filter:
				continue
			var d := (p["world_pos"] as Vector2).distance_to(world_pos)
			if d <= best_dist:
				best_dist = d
				best = p
	return best


func _draw() -> void:
	var font := SiloUITheme.sans_bold()

	# 1. Room-zone Atmospheric Air Quality tint & badge + IT Blind-Spot [NO SIGNAL] overlay
	if show_air_overlay or view_role_id == KnowledgeStore.ROLE_IT:
		for rid in _room_rects.keys():
			var rect: Rect2 = _room_rects[rid]
			var sig := str(_room_signal_status.get(rid, KnowledgeStore.SIG_GROUND))
			if view_role_id == KnowledgeStore.ROLE_IT and sig == KnowledgeStore.SIG_NO_SIGNAL:
				# Strict Epistemic Blind-Spot overlay: NEVER show ground-truth air %!
				draw_rect(rect.grow(-8.0), Color(0.18, 0.03, 0.04, 0.34), true)
				draw_rect(rect.grow(-6.0), Color(COL_PWR_CRIT.r, COL_PWR_CRIT.g, COL_PWR_CRIT.b, 0.78), false, 3.0)
				if font != null:
					var btxt := "NO SIGNAL · BLIND SPOT"
					var fs_b := 24
					var bw := font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_b).x + 28.0
					var bh := 40.0
					var br := Rect2(rect.position.x + 20.0, rect.end.y - bh - 18.0, bw, bh)
					draw_rect(br, Color(0.10, 0.02, 0.03, 0.94), true)
					draw_rect(br, COL_PWR_CRIT, false, 3.0)
					var by := br.position.y + (bh + font.get_ascent(fs_b) - font.get_descent(fs_b)) * 0.5
					draw_string(font, Vector2(br.position.x + 14.0, by), btxt, HORIZONTAL_ALIGNMENT_LEFT, bw - 18.0, fs_b, Color(1.0, 0.56, 0.52, 1.0))
				continue
			if not show_air_overlay or not _room_air.has(rid):
				continue
			var air := float(_room_air[rid])
			var sealed := bool(_room_sealed.get(rid, false))
			var col := COL_PWR_OK
			var haze_a := 0.04
			if air < 55.0:
				col = COL_PWR_CRIT
				haze_a = 0.24
			elif air < 80.0:
				col = COL_PWR_WARN
				haze_a = 0.16
			if haze_a > 0.05:
				draw_rect(rect.grow(-8.0), Color(col.r, col.g, col.b, haze_a), true)
				draw_rect(rect.grow(-6.0), Color(col.r, col.g, col.b, 0.72), false, 2.5)
			if font != null:
				var prefix := "EYES · " if sig == KnowledgeStore.SIG_INFORMANT else ("STALE · " if sig == KnowledgeStore.SIG_STALE else "")
				var txt := "%sAIR %d%%%s" % [prefix, int(round(air)), " · SEALED" if sealed else ""]
				var fs := 26
				var mw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var pw := maxf(mw + 28.0, 156.0)
				var ph := 40.0
				var pr := Rect2(rect.position.x + 20.0, rect.end.y - ph - 18.0, pw, ph)
				var bcol := COL_DATA_LINE if sig == KnowledgeStore.SIG_INFORMANT else col
				draw_rect(pr, Color(0.03, 0.05, 0.07, 0.92), true)
				draw_rect(pr, bcol, false, 3.0)
				var ty := pr.position.y + (ph + font.get_ascent(fs) - font.get_descent(fs)) * 0.5
				draw_string(font, Vector2(pr.position.x + 14.0, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, pw - 20.0, fs, bcol.lightened(0.25))

	# 2. Data edges (live cyan telemetry links vs crimson LINK DOWN severed trunks!)
	if show_data_graph:
		for e in _data_edges:
			var p0 := _resolve_port(str(e.get("from_eq", "")), str(e.get("from_port", "")))
			var p1 := _resolve_port(str(e.get("to_eq", "")), str(e.get("to_port", "")))
			if p0 == Vector2.ZERO and p1 == Vector2.ZERO:
				continue
			var pts := _route_orthogonal(p0, p1, 18.0)
			var is_on := bool(e.get("online", true))
			var dcol := COL_DATA_LINE if is_on else COL_PWR_CRIT
			draw_polyline(pts, Color(0.02, 0.04, 0.06, 0.85), 9.5, true)
			draw_polyline(pts, dcol, 5.0 if is_on else 4.5, true)
			draw_circle(p0, 7.0, dcol)
			draw_circle(p1, 7.0, dcol)
			if is_on:
				_draw_flow_beads(pts, COL_DATA_LINE, 0.72)
			elif font != null:
				var mid_d := _sample_polyline(pts, 0.5)
				var dlbl := "LINK DOWN"
				var fs_d := 22
				var mw_d := font.get_string_size(dlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_d).x
				var lr_d := Rect2(mid_d - Vector2((mw_d + 22.0) * 0.5, 16.0), Vector2(mw_d + 22.0, 32.0))
				draw_rect(lr_d, Color(0.14, 0.02, 0.03, 0.94), true)
				draw_rect(lr_d, COL_PWR_CRIT, false, 2.5)
				var tyd := lr_d.position.y + (32.0 + font.get_ascent(fs_d) - font.get_descent(fs_d)) * 0.5
				draw_string(font, Vector2(lr_d.position.x + 11.0, tyd), dlbl, HORIZONTAL_ALIGNMENT_LEFT, mw_d + 6.0, fs_d, Color(1.0, 0.58, 0.55, 1.0))

	# 3. Power edges (orthogonal conduits + live load coloring + animated flow dots + MW labels)
	if show_power_graph:
		for e in _power_edges:
			var p0 := _resolve_port(str(e.get("from_eq", "")), str(e.get("from_port", "")))
			var p1 := _resolve_port(str(e.get("to_eq", "")), str(e.get("to_port", "")))
			if p0 == Vector2.ZERO and p1 == Vector2.ZERO:
				continue
			var energized := bool(e.get("energized", false))
			var flow_mw := float(e.get("flow_mw", -1.0))
			var lratio := float(e.get("load_ratio", 0.0))
			var col := COL_PWR_DEAD
			if energized:
				if flow_mw < 0.0:
					col = COL_PORT_POWER # Edit mode schematic amber
				elif lratio > 0.98:
					col = COL_PWR_CRIT
				elif lratio > 0.78:
					col = COL_PWR_WARN
				else:
					col = COL_PWR_OK
			var pts := _route_orthogonal(p0, p1, 0.0)
			draw_polyline(pts, Color(0.02, 0.03, 0.05, 0.85), 11.0, true)
			draw_polyline(pts, col, 6.0, true)
			draw_circle(p0, 8.0, col)
			draw_circle(p1, 8.0, col)

			if energized and flow_mw > 0.05:
				_draw_flow_beads(pts, col, clampf(0.45 + lratio * 0.9, 0.4, 1.5))
			if font != null and flow_mw >= 0.0:
				var mid := _sample_polyline(pts, 0.5)
				var lbl := "%.1f MW" % flow_mw if energized else "0 MW"
				var fs := 22
				var mw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var lw := mw + 22.0
				var lh := 32.0
				var lr := Rect2(mid - Vector2(lw * 0.5, lh * 0.5), Vector2(lw, lh))
				draw_rect(lr, Color(0.03, 0.05, 0.07, 0.92), true)
				draw_rect(lr, col, false, 2.5)
				var ty := lr.position.y + (lh + font.get_ascent(fs) - font.get_descent(fs)) * 0.5
				draw_string(font, Vector2(lr.position.x + 11.0, ty), lbl, HORIZONTAL_ALIGNMENT_LEFT, mw + 6.0, fs, col.lightened(0.28))

	# 4. Interactive Port Sockets (Workbench Edit Mode)
	if show_ports:
		for iid in _equipment_views.keys():
			var ev: EquipmentNodeView = _equipment_views[iid]
			for p in ev.get_all_port_world_positions():
				var ptype := str(p["type"])
				var pos: Vector2 = p["world_pos"]
				var col := COL_PORT_POWER if ptype == "power" else (COL_PORT_DATA if ptype == "data" else COL_PORT_AIR)
				var rad := 10.0
				if not wire_hover_port.is_empty() and str(wire_hover_port.get("eq_id", "")) == str(p["eq_id"]) and str(wire_hover_port.get("port_id", "")) == str(p["port_id"]):
					rad = 14.0
					if wire_active:
						col = COL_PWR_OK if wire_hover_compat else COL_PWR_CRIT
				draw_circle(pos, rad + 2.5, Color(0.03, 0.04, 0.06, 0.95))
				draw_circle(pos, rad, col)
				if str(p["dir"]) == "in":
					draw_circle(pos, 4.0, Color(0.04, 0.06, 0.08, 1.0))

	# 5. Live Drag-Wire Preview
	if wire_active and not wire_from_port.is_empty():
		var p_start: Vector2 = wire_from_port["world_pos"]
		var p_end: Vector2 = wire_hover_port["world_pos"] if not wire_hover_port.is_empty() else wire_cursor_world
		var preview_col := COL_PWR_OK if (not wire_hover_port.is_empty() and wire_hover_compat) else (COL_PWR_CRIT if not wire_hover_port.is_empty() else (COL_PORT_POWER if wire_network == "power" else COL_PORT_DATA))
		var pts := _route_orthogonal(p_start, p_end, 0.0)
		draw_polyline(pts, Color(0.02, 0.03, 0.05, 0.8), 8.0, true)
		draw_polyline(pts, preview_col, 4.0, true)
		draw_circle(p_end, 8.0, preview_col)


func _resolve_port(eq_id: String, port_id: String) -> Vector2:
	if _equipment_views.has(eq_id):
		return (_equipment_views[eq_id] as EquipmentNodeView).get_port_world_pos(port_id)
	return Vector2.ZERO


func _route_orthogonal(p0: Vector2, p1: Vector2, offset: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(p0)
	if absf(p0.y - p1.y) < 120.0 and signf(p0.x) == signf(p1.x):
		var mid_y := minf(p0.y, p1.y) - 36.0 - offset
		pts.append(Vector2(p0.x, mid_y))
		pts.append(Vector2(p1.x, mid_y))
	else:
		# Route cleanly through the central Spine riser trunk when crossing floors or wings!
		var riser_x := (-_spine_half_w + 48.0 + offset) if p0.x < 0.0 else (_spine_half_w - 48.0 - offset)
		var ceil_a := p0.y - 42.0
		var ceil_b := p1.y - 42.0
		pts.append(Vector2(p0.x, ceil_a))
		pts.append(Vector2(riser_x, ceil_a))
		pts.append(Vector2(riser_x, ceil_b))
		pts.append(Vector2(p1.x, ceil_b))
	pts.append(p1)
	return pts


func _draw_flow_beads(pts: PackedVector2Array, col: Color, speed: float) -> void:
	for k in range(3):
		var u := fposmod(_elapsed * speed * 0.42 + float(k) / 3.0, 1.0)
		var pos := _sample_polyline(pts, u)
		draw_circle(pos, 6.5, Color(1.0, 1.0, 1.0, 0.90))
		draw_circle(pos, 4.0, col.lightened(0.30))


func _sample_polyline(pts: PackedVector2Array, u: float) -> Vector2:
	if pts.size() < 2:
		return pts[0] if pts.size() == 1 else Vector2.ZERO
	var total := 0.0
	for i in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	if total <= 0.001:
		return pts[0]
	var target := clampf(u, 0.0, 1.0) * total
	var acc := 0.0
	for i in range(pts.size() - 1):
		var seg := pts[i].distance_to(pts[i + 1])
		if acc + seg >= target and seg > 0.001:
			return pts[i].lerp(pts[i + 1], (target - acc) / seg)
		acc += seg
	return pts[pts.size() - 1]
