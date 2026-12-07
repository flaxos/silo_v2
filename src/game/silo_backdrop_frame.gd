class_name SiloBackdropFrame
extends Node2D
## Draws subterranean bedrock strata, reinforced shaft bulkheads, surface cap,
## sealed deep bedrock foundation, and tier level markers framing the 10-level cutaway.

const COL_BEDROCK_DEEP := Color(0.055, 0.064, 0.074, 1.0)
const COL_STRATA_DARK := Color(0.075, 0.086, 0.098, 1.0)
const COL_STRATA_RUST := Color(0.115, 0.090, 0.078, 1.0)
const COL_CONCRETE_SHELL := Color(0.145, 0.165, 0.185, 1.0)
const COL_STEEL_BEAM := Color(0.21, 0.24, 0.27, 1.0)
const COL_STEEL_TRIM := Color(0.32, 0.36, 0.40, 1.0)
const COL_PIPE_COPPER := Color(0.36, 0.22, 0.16, 1.0)
const COL_LABEL_BG := Color(0.075, 0.095, 0.115, 0.94)
const COL_LABEL_TEXT := Color(0.90, 0.73, 0.46, 1.0)

var shaft_rect: Rect2 = Rect2()
var outer_rect: Rect2 = Rect2()
var level_rows: Array[Dictionary] = []
var slab_gap: float = 18.0
var spine_x_min: float = -384.0
var spine_x_max: float = 384.0
var spine_levels: int = 8


func configure(
	p_shaft_rect: Rect2,
	p_outer_rect: Rect2,
	p_level_rows: Array[Dictionary],
	p_slab_gap: float,
	p_spine_width: float,
	p_spine_levels: int = 8
) -> void:
	shaft_rect = p_shaft_rect
	outer_rect = p_outer_rect
	level_rows = p_level_rows
	slab_gap = p_slab_gap
	spine_x_min = -p_spine_width * 0.5
	spine_x_max = p_spine_width * 0.5
	spine_levels = p_spine_levels
	queue_redraw()


func _draw() -> void:
	if shaft_rect.size == Vector2.ZERO:
		return

	# 1. Deep subterranean bedrock backdrop
	draw_rect(outer_rect, COL_BEDROCK_DEEP, true)

	# 2. Horizontal geological strata bands on left and right rock flanks
	var band_h := 160.0
	var y := outer_rect.position.y
	var idx := 0
	while y < outer_rect.end.y:
		var col := COL_STRATA_DARK if (idx % 3 != 0) else COL_STRATA_RUST
		var h := minf(band_h, outer_rect.end.y - y)
		var left_w := shaft_rect.position.x - outer_rect.position.x
		var right_x := shaft_rect.end.x
		var right_w := outer_rect.end.x - right_x
		draw_rect(Rect2(outer_rect.position.x, y, left_w, h - 6.0), col, true)
		draw_rect(Rect2(right_x, y, right_w, h - 6.0), col, true)
		y += band_h
		idx += 1

	# 3. Reinforced concrete outer casing around the silo cylinder
	var casing := Rect2(
		shaft_rect.position - Vector2(64.0, 64.0),
		shaft_rect.size + Vector2(128.0, 128.0)
	)
	draw_rect(casing, COL_CONCRETE_SHELL, true)
	draw_rect(casing, COL_STEEL_TRIM, false, 5.0)
	# Dark interior shaft recessed fill behind all rooms/gaps
	draw_rect(shaft_rect, Color(0.06, 0.072, 0.084, 1.0), true)

	# 4. Top Surface Cap Dome / Airlock Complex above Level 1
	var cap_rect := Rect2(shaft_rect.position.x - 64.0, shaft_rect.position.y - 250.0, shaft_rect.size.x + 128.0, 186.0)
	draw_rect(cap_rect, Color(0.11, 0.13, 0.15, 1.0), true)
	draw_rect(cap_rect, COL_STEEL_BEAM, false, 5.0)
	var cap_mid_x := shaft_rect.position.x + shaft_rect.size.x * 0.5
	var cap_bottom := shaft_rect.position.y - 64.0
	var cap_top := cap_rect.position.y + 20.0
	var cap_half := shaft_rect.size.x * 0.48
	for frac in [-0.90, -0.64, -0.38, -0.16, 0.16, 0.38, 0.64, 0.90]:
		var dx := cap_half * float(frac)
		draw_line(Vector2(cap_mid_x + dx, cap_bottom), Vector2(cap_mid_x + dx * 0.78, cap_top), COL_STEEL_TRIM, 7.0)
	# Central topside sensor dome & hatch block
	draw_rect(Rect2(cap_mid_x - 240.0, cap_top - 28.0, 480.0, 50.0), COL_STEEL_BEAM, true)
	draw_rect(Rect2(cap_mid_x - 240.0, cap_top - 28.0, 480.0, 50.0), COL_STEEL_TRIM, false, 3.0)

	# 5. Deep Sealed Bedrock Anchor Foundation below bottom deck
	var base_rect := Rect2(shaft_rect.position.x - 64.0, shaft_rect.end.y + 64.0, shaft_rect.size.x + 128.0, 210.0)
	draw_rect(base_rect, Color(0.085, 0.10, 0.115, 1.0), true)
	draw_rect(base_rect, COL_STEEL_BEAM, false, 5.0)
	for frac in [-0.92, -0.66, -0.38, -0.14, 0.14, 0.38, 0.66, 0.92]:
		var dx := cap_half * float(frac)
		draw_line(Vector2(cap_mid_x + dx, base_rect.position.y), Vector2(cap_mid_x + dx, base_rect.end.y), COL_STEEL_BEAM, 12.0)

	# 6. Vertical outer utility riser pipes running along left/right concrete walls
	for pipe_x in [shaft_rect.position.x - 36.0, shaft_rect.position.x - 18.0, shaft_rect.end.x + 18.0, shaft_rect.end.x + 36.0]:
		draw_line(Vector2(pipe_x, shaft_rect.position.y), Vector2(pipe_x, shaft_rect.end.y), COL_PIPE_COPPER, 6.0)

	# 7. Tier marker plates on left outer bulkhead
	var font := ThemeDB.fallback_font
	for row in level_rows:
		var y_top: float = float(row["y_top"])
		var label_str: String = str(row["label"])
		var plate_rect := Rect2(shaft_rect.position.x - 430.0, y_top + 20.0, 350.0, 46.0)
		draw_rect(plate_rect, COL_LABEL_BG, true)
		draw_rect(plate_rect, COL_STEEL_TRIM, false, 2.0)
		if font != null:
			draw_string(font, plate_rect.position + Vector2(14.0, 30.0), label_str, HORIZONTAL_ALIGNMENT_LEFT, 326.0, 14, COL_LABEL_TEXT)
