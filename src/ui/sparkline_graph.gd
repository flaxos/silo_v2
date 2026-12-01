class_name SparklineGraph
extends Control
## Industrial CRT oscilloscope sparkline for IT Systems Monitor (Sprint 7A).
## Renders recessed grid, warning/critical thresholds, soft fill, and crisp value trace.

var samples: PackedFloat32Array = PackedFloat32Array()
var min_val: float = 0.0
var max_val: float = 100.0
var warn_level: float = 65.0
var crit_level: float = 35.0
var higher_is_good: bool = true
var line_color: Color = SiloUITheme.COL_OK
var unit_suffix: String = "%"


func _ready() -> void:
	custom_minimum_size = Vector2(220.0, 96.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure_trace(p_samples: Array, p_min: float, p_max: float, p_warn: float, p_crit: float, p_good_hi: bool, p_col: Color, p_unit: String) -> void:
	samples.clear()
	for v in p_samples:
		samples.append(float(v))
	min_val = p_min
	max_val = maxf(p_min + 1.0, p_max)
	warn_level = p_warn
	crit_level = p_crit
	higher_is_good = p_good_hi
	line_color = p_col
	unit_suffix = p_unit
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 16.0 or h < 16.0:
		return

	draw_rect(Rect2(Vector2.ZERO, size), SiloUITheme.COL_BG_INSET, true)
	draw_rect(Rect2(Vector2.ZERO, size), SiloUITheme.COL_BORDER_STEEL, false, 1.0)

	var pad_l := 8.0
	var pad_r := 8.0
	var pad_t := 8.0
	var pad_b := 10.0
	var gw := maxf(1.0, w - pad_l - pad_r)
	var gh := maxf(1.0, h - pad_t - pad_b)

	# Horizontal gridlines
	for step_i in range(1, 4):
		var gy := pad_t + gh * (float(step_i) / 4.0)
		draw_line(Vector2(pad_l, gy), Vector2(w - pad_r, gy), Color(0.20, 0.28, 0.34, 0.45), 1.0)

	# Threshold markers
	for lvl_spec in [[warn_level, Color(SiloUITheme.COL_WARN, 0.45)], [crit_level, Color(SiloUITheme.COL_CRIT, 0.55)]]:
		var lv := float(lvl_spec[0])
		if lv > min_val and lv < max_val:
			var ly := pad_t + gh * (1.0 - clampf((lv - min_val) / (max_val - min_val), 0.0, 1.0))
			draw_line(Vector2(pad_l, ly), Vector2(w - pad_r, ly), lvl_spec[1] as Color, 1.0)

	if samples.is_empty():
		return

	var pts := PackedVector2Array()
	var n := samples.size()
	if n == 1:
		var y0 := _val_to_y(samples[0], pad_t, gh)
		pts.append(Vector2(pad_l, y0))
		pts.append(Vector2(w - pad_r, y0))
	else:
		for i in range(n):
			var px := pad_l + gw * (float(i) / float(n - 1))
			pts.append(Vector2(px, _val_to_y(samples[i], pad_t, gh)))

	# Subtle area fill under trace
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(p)
	poly.append(Vector2(pts[pts.size() - 1].x, pad_t + gh))
	poly.append(Vector2(pts[0].x, pad_t + gh))
	draw_colored_polygon(poly, Color(line_color.r, line_color.g, line_color.b, 0.14))

	draw_polyline(pts, line_color, 2.2, true)
	var last_pt := pts[pts.size() - 1]
	draw_circle(last_pt, 4.0, line_color)
	draw_circle(last_pt, 2.0, Color.WHITE)


func _val_to_y(v: float, pad_t: float, gh: float) -> float:
	var norm := clampf((v - min_val) / (max_val - min_val), 0.0, 1.0)
	return pad_t + gh * (1.0 - norm)
