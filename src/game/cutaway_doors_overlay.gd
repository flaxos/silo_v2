class_name CutawayDoorsOverlay
extends Node2D
## Draws full-wall-width 2D side-on cutaway cross-section bulkhead doorway passages
## flush with the measured top surface of painted room floor slabs (48px inset).
## Spans completely across both painted side bulkheads so no wall slivers block the passage!

const COL_HEADER_STEEL := Color(0.22, 0.25, 0.28, 1.0)
const COL_HEADER_TRIM := Color(0.32, 0.36, 0.40, 1.0)
const COL_JAMB_STEEL := Color(0.16, 0.19, 0.22, 1.0)
const COL_BLADE_STEEL := Color(0.28, 0.31, 0.34, 1.0)
const COL_FLOOR_THRESHOLD := Color(0.25, 0.28, 0.31, 1.0)
const COL_FLOOR_SLAB_FILL := Color(0.14, 0.165, 0.19, 1.0)
const COL_PASSAGE_DARK := Color(0.032, 0.042, 0.052, 0.96)
const COL_PASSAGE_INNER_TRIM := Color(0.08, 0.095, 0.11, 0.95)
const COL_INK := Color(0.055, 0.07, 0.085, 1.0)
const COL_LED_OPEN := Color(0.27, 0.86, 0.54, 1.0)
const COL_LED_LOCKED := Color(0.92, 0.24, 0.22, 1.0)

var doorways: Array[Dictionary] = [] # {x_left: float, x_right: float, floor_y: float, locked: bool}
var _shockwaves: Array[Dictionary] = []


func set_doorways(p_doorways: Array[Dictionary]) -> void:
	doorways = p_doorways
	queue_redraw()


func trigger_slam_shockwave(world_pos: Vector2) -> void:
	if _shockwaves.size() >= 12:
		_shockwaves.pop_front()
	_shockwaves.append({
		"pos": world_pos,
		"elapsed": 0.0,
		"duration": 0.42,
	})
	queue_redraw()


func update_effects(delta: float) -> void:
	if _shockwaves.is_empty():
		return
	var dt := maxf(delta, 0.0)
	var keep: Array[Dictionary] = []
	for sw in _shockwaves:
		var el := float(sw["elapsed"]) + dt
		if el <= float(sw["duration"]):
			sw["elapsed"] = el
			keep.append(sw)
	_shockwaves = keep
	queue_redraw()


func active_shockwave_count() -> int:
	return _shockwaves.size()


func _draw() -> void:
	var door_h := 134.0
	var header_h := 26.0
	var slab_thick := 26.0

	for d in doorways:
		var xl: float = float(d.get("x_left", -58.0))
		var xr: float = float(d.get("x_right", 58.0))
		var fy: float = float(d.get("floor_y", 0.0))
		var locked: bool = bool(d.get("locked", false))
		var w := maxf(xr - xl, 36.0)
		var cx := (xl + xr) * 0.5

		# 1. Full-wall cutaway corridor opening (cuts cleanly through BOTH rooms' painted side walls!)
		var open_rect := Rect2(xl, fy - door_h, w, door_h)
		draw_rect(open_rect, COL_PASSAGE_DARK, true)
		# Subtle interior steel tunnel depth ribs inside the cut-through bulkhead thickness
		draw_rect(Rect2(xl + 10.0, fy - door_h + 4.0, w - 20.0, door_h - 4.0), COL_PASSAGE_INNER_TRIM, false, 2.0)
		draw_line(Vector2(cx, fy - door_h), Vector2(cx, fy), Color(0.09, 0.11, 0.13, 0.9), 2.0)

		# 2. Continuous concrete & steel threshold floor slab sitting 100% FLUSH with y = fy!
		var floor_rect := Rect2(xl - 4.0, fy, w + 8.0, slab_thick)
		draw_rect(floor_rect, COL_FLOOR_SLAB_FILL, true)
		draw_rect(Rect2(xl - 4.0, fy, w + 8.0, 6.0), COL_FLOOR_THRESHOLD, true)
		draw_line(Vector2(xl - 4.0, fy), Vector2(xr + 4.0, fy), COL_INK, 2.5)
		draw_line(Vector2(xl - 4.0, fy + slab_thick), Vector2(xr + 4.0, fy + slab_thick), COL_INK, 2.0)

		# 3. Left & right outer doorframe trim jambs framing the cut wall cleanly flush into each room
		draw_rect(Rect2(xl - 5.0, fy - door_h - header_h, 8.0, door_h + header_h), COL_JAMB_STEEL, true)
		draw_rect(Rect2(xr - 3.0, fy - door_h - header_h, 8.0, door_h + header_h), COL_JAMB_STEEL, true)
		draw_line(Vector2(xl - 5.0, fy - door_h - header_h), Vector2(xl - 5.0, fy), COL_INK, 2.0)
		draw_line(Vector2(xr + 5.0, fy - door_h - header_h), Vector2(xr + 5.0, fy), COL_INK, 2.0)

		# 4. Overhead hydraulic blast-door housing lintel spanning the entire bulkhead thickness
		var header_rect := Rect2(xl - 6.0, fy - door_h - header_h, w + 12.0, header_h)
		draw_rect(header_rect, COL_HEADER_STEEL, true)
		draw_line(Vector2(xl - 4.0, fy - door_h - header_h + 3.0), Vector2(xr + 4.0, fy - door_h - header_h + 3.0), COL_HEADER_TRIM, 2.0)
		draw_rect(header_rect, COL_INK, false, 2.5)

		# 5. Side-on cross-section sliding blast-door blade centered in the wall slot
		if locked:
			var blade_rect := Rect2(cx - 6.0, fy - door_h, 12.0, door_h)
			draw_rect(blade_rect, COL_BLADE_STEEL, true)
			draw_rect(blade_rect, COL_INK, false, 2.2)
		else:
			var retracted := Rect2(cx - 6.0, fy - door_h, 12.0, 14.0)
			draw_rect(retracted, COL_BLADE_STEEL, true)
			draw_rect(retracted, COL_INK, false, 2.0)

		# 6. Status lock diode on both room-facing sides of the hydraulic header
		var led_col := COL_LED_LOCKED if locked else COL_LED_OPEN
		draw_rect(Rect2(xl + 6.0, fy - door_h - header_h * 0.5 - 3.0, 8.0, 6.0), led_col, true)
		draw_rect(Rect2(xr - 14.0, fy - door_h - header_h * 0.5 - 3.0, 8.0, 6.0), led_col, true)

	# 7. Blast-door slam shockwave rings & metallic impact dust
	for sw in _shockwaves:
		var pos: Vector2 = sw["pos"]
		var u := clampf(float(sw["elapsed"]) / float(sw["duration"]), 0.0, 1.0)
		var radius := lerpf(16.0, 130.0, u)
		var alpha := (1.0 - u) * 0.85
		draw_arc(pos, radius, 0.0, TAU, 28, Color(0.95, 0.46, 0.28, alpha), 4.5)
		draw_arc(pos, radius * 0.65, 0.0, TAU, 24, Color(0.92, 0.86, 0.78, alpha * 0.65), 2.5)
