class_name SignalPulseOverlay
extends Node2D
## Renders illuminated cable-signal telemetry packets traveling from L03 IT Core
## along Spine risers out to target rooms whenever IT dispatches a command.

const MAX_ACTIVE_PULSES := 24
const TRAVEL_DURATION := 0.85
const PING_DURATION := 0.45

var _it_core_pos: Vector2 = Vector2.ZERO
var _spine_half_w: float = 384.0
var _room_centers: Dictionary = {} # room_id -> Vector2
var _pulses: Array[Dictionary] = []


func _ready() -> void:
	z_as_relative = false
	z_index = 10
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat


func setup(it_core_pos: Vector2, spine_half_w: float, room_rect_map: Dictionary) -> void:
	_it_core_pos = it_core_pos
	_spine_half_w = spine_half_w
	_room_centers.clear()
	for rid in room_rect_map.keys():
		var r: Rect2 = room_rect_map[rid]
		_room_centers[rid] = r.get_center()


func emit_signal_pulse(target_room_id: String, col: Color, tag: String = "") -> void:
	var target_pos: Vector2 = _room_centers.get(target_room_id, _it_core_pos)
	if not _room_centers.has(target_room_id) and target_room_id.is_empty():
		return
	var riser_x := _spine_half_w + 14.0
	if target_pos.x < 0.0:
		riser_x = -_spine_half_w - 14.0
	var points := PackedVector2Array([
		_it_core_pos,
		Vector2(riser_x, _it_core_pos.y),
		Vector2(riser_x, target_pos.y),
		target_pos,
	])
	emit_traced_pulse(points, col, false, tag)


func emit_traced_pulse(points: PackedVector2Array, col: Color, failed_at_end: bool = false, tag: String = "") -> void:
	## V3-2 upgrade: animates a telemetry packet along exact DataNetworkSim shortest-path hops,
	## sparking crimson with an X marker at the exact broken junction when failed_at_end == true!
	if points.size() < 2:
		return
	var total_len := 0.0
	for i in range(points.size() - 1):
		total_len += points[i].distance_to(points[i + 1])
	if _pulses.size() >= MAX_ACTIVE_PULSES:
		_pulses.pop_front()
	_pulses.append({
		"points": points,
		"total_len": maxf(total_len, 1.0),
		"elapsed": 0.0,
		"travel_dur": TRAVEL_DURATION,
		"ping_dur": 0.95 if failed_at_end else PING_DURATION,
		"color": col,
		"failed_at_end": failed_at_end,
		"tag": tag,
	})
	queue_redraw()


func update_pulses(delta: float) -> void:
	if _pulses.is_empty():
		return
	var dt := maxf(delta, 0.0)
	var keep: Array[Dictionary] = []
	for p in _pulses:
		var el := float(p["elapsed"]) + dt
		var limit := float(p["travel_dur"]) + float(p["ping_dur"])
		if el <= limit:
			p["elapsed"] = el
			keep.append(p)
	_pulses = keep
	queue_redraw()


func active_pulse_count() -> int:
	return _pulses.size()


func _draw() -> void:
	if _pulses.is_empty():
		return
	for p in _pulses:
		var pts: PackedVector2Array = p["points"]
		var col: Color = p["color"]
		var el := float(p["elapsed"])
		var tdur := float(p["travel_dur"])
		var pdur := float(p["ping_dur"])
		var total_len := float(p["total_len"])

		# Subtle illuminated conduit trace
		draw_polyline(pts, Color(col.r, col.g, col.b, 0.24), 4.0)

		if el <= tdur:
			var prog := clampf(el / tdur, 0.0, 1.0)
			# 5-segment trailing comet tail + glowing packet head
			for s in range(5, -1, -1):
				var frac := clampf(prog - float(s) * 0.032, 0.0, 1.0)
				var pos := _sample_polyline(pts, total_len * frac)
				var alpha := (1.0 - float(s) / 6.0) * 0.92
				var radius := lerpf(11.0, 4.0, float(s) / 5.0)
				draw_circle(pos, radius, Color(col.r, col.g, col.b, alpha))
			var head_pos := _sample_polyline(pts, total_len * prog)
			draw_circle(head_pos, 5.5, Color(1.0, 1.0, 1.0, 0.95))
		else:
			var ping_u := clampf((el - tdur) / pdur, 0.0, 1.0)
			var dst := pts[pts.size() - 1]
			var failed := bool(p.get("failed_at_end", false))
			if failed:
				var spark_col := Color(1.0, 0.24, 0.22, (1.0 - ping_u * 0.65))
				var burst_r := lerpf(18.0, 68.0, ping_u)
				for k in range(8):
					var ang := float(k) * (TAU / 8.0) + 0.35
					var p_a := dst + Vector2(cos(ang), sin(ang)) * (burst_r * 0.35)
					var p_b := dst + Vector2(cos(ang), sin(ang)) * burst_r
					draw_line(p_a, p_b, spark_col, 4.0)
				# Bold crimson X at exact broken junction
				var xr := 20.0
				draw_line(dst + Vector2(-xr, -xr), dst + Vector2(xr, xr), spark_col, 5.5)
				draw_line(dst + Vector2(xr, -xr), dst + Vector2(-xr, xr), spark_col, 5.5)
				var font := SiloUITheme.sans_bold()
				var lbl := str(p.get("tag", "SIGNAL LOST"))
				if font != null and not lbl.is_empty():
					var fs := 22
					var mw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
					var br := Rect2(dst.x - mw * 0.5 - 12.0, dst.y - 60.0, mw + 24.0, 32.0)
					draw_rect(br, Color(0.14, 0.02, 0.03, 0.94 * (1.0 - ping_u * 0.5)), true)
					draw_rect(br, spark_col, false, 2.5)
					draw_string(font, Vector2(br.position.x + 12.0, br.position.y + 23.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, mw + 6.0, fs, Color(1.0, 0.55, 0.52, 1.0 - ping_u * 0.5))
			else:
				var ring_r := lerpf(16.0, 78.0, ping_u)
				var ring_a := (1.0 - ping_u) * 0.85
				draw_arc(dst, ring_r, 0.0, TAU, 24, Color(col.r, col.g, col.b, ring_a), 4.5)
				draw_circle(dst, lerpf(10.0, 2.0, ping_u), Color(col.r, col.g, col.b, ring_a * 0.7))


func _sample_polyline(pts: PackedVector2Array, dist_target: float) -> Vector2:
	var remaining := maxf(dist_target, 0.0)
	for i in range(pts.size() - 1):
		var seg_len := pts[i].distance_to(pts[i + 1])
		if remaining <= seg_len or i == pts.size() - 2:
			var u := clampf(remaining / maxf(seg_len, 1.0), 0.0, 1.0)
			return pts[i].lerp(pts[i + 1], u)
		remaining -= seg_len
	return pts[pts.size() - 1]
