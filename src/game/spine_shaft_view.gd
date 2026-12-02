class_name SpineShaftView
extends Node2D
## Monumental Continuous Curved Double-Helix Central Spine + Engineering Cavern Access Stairs.
## Renders in true subterranean depth order:
##   0. Seamless vertically-tileable curved cylindrical chasm backdrop (normal-mapped)
##   1. Continuous Rear Circular Ring Gallery connecting Left <-> Right wings BEHIND the stairs
##   2. Back-half sweeping 3D-projected double-helix stair ribbons (darkened behind central core)
##   3. Central vertical steel truss core & conduit spine
##   4. Broad cantilevered Left & Right Floor Landings FLUSH with every room floor (48px inset)
##   5. Front-half sweeping 3D-projected double-helix stair ribbons catching warm PointLight2D lights
##   6. Lower Engineering Access Descent: open ceiling hatch into Main Generator Cavern,
##      full-width L09 Steel Inspection Gantry (reaching L09 Turbine Control & HV Substation),
##      twin 30-deg descent stairs to L10 Generator Floor, plus upper mezzanine stairs in 2-story rooms!
##
## Zero lifts/elevators. Exposes exact walkable pathing APIs for Sprint 1 dwellers & Porters!

const COL_GALLERY_DECK := Color(0.16, 0.185, 0.21, 0.98)
const COL_GALLERY_SLAB := Color(0.095, 0.11, 0.13, 0.98)
const COL_GALLERY_RAIL := Color(0.24, 0.27, 0.30, 0.92)

const COL_BACK_STAIR_FILL := Color(0.11, 0.13, 0.155, 0.96)
const COL_BACK_STAIR_TREAD := Color(0.165, 0.19, 0.215, 0.96)
const COL_BACK_STAIR_RAIL := Color(0.22, 0.25, 0.28, 0.92)

const COL_CORE_BG := Color(0.08, 0.095, 0.11, 0.98)
const COL_CORE_STEEL := Color(0.20, 0.23, 0.26, 1.0)
const COL_CORE_RIVET := Color(0.32, 0.36, 0.40, 0.9)
const COL_CORE_PIPE := Color(0.34, 0.21, 0.15, 1.0)

const COL_LANDING_DECK := Color(0.26, 0.29, 0.32, 1.0)
const COL_LANDING_SLAB := Color(0.15, 0.175, 0.20, 1.0)
const COL_LANDING_EDGE := Color(0.42, 0.38, 0.30, 1.0)
const COL_LANDING_STRUT := Color(0.18, 0.205, 0.23, 1.0)

const COL_FRONT_STAIR_TREAD := Color(0.30, 0.33, 0.36, 1.0)
const COL_FRONT_STAIR_UNDERSIDE := Color(0.135, 0.155, 0.18, 1.0)
const COL_FRONT_STAIR_RAIL := Color(0.41, 0.44, 0.47, 1.0)
const COL_FRONT_STAIR_INK := Color(0.065, 0.08, 0.095, 1.0)
const COL_HAZARD_YELLOW := Color(0.68, 0.50, 0.18, 0.92)

var spine_width: float = 768.0
var level_height: float = 576.0
var slab_gap: float = 18.0
var floor_inset_from_bottom: float = 48.0 # Measured exact top surface of painted room floor slabs
var num_spine_levels: int = 8
var total_levels: int = 10
var generator_half_w: float = 1408.0
var has_generator_gantry: bool = true

var _floor_ys: Array[float] = [] # Exact walkable floor Y for L01..LN (index 0 = L01)
var _helix_radius: float = 252.0
var _ellipse_bow_y: float = 34.0
var _core_half_w: float = 52.0
var _landing_outer_x: float = 384.0
var _landing_inner_x: float = 252.0

var _backdrop_root: Node2D
var _gallery_layer: _RearGalleryDrawer
var _back_helix_layer: _HelixPassDrawer
var _core_layer: _CoreAndLandingsDrawer
var _front_helix_layer: _HelixPassDrawer
var _engineering_access_layer: _EngineeringAccessDrawer
var _lights_root: Node2D


func setup(
	p_spine_width: float,
	p_level_height: float,
	p_slab_gap: float,
	p_num_spine_levels: int,
	p_total_levels: int,
	p_generator_half_w: float,
	chasm_tres_path: String,
	chasm_em_path: String,
	light_tex: Texture2D,
	unshaded_add_mat: Material,
	p_has_generator_gantry: bool = true
) -> void:
	spine_width = p_spine_width
	level_height = p_level_height
	slab_gap = p_slab_gap
	num_spine_levels = p_num_spine_levels
	total_levels = p_total_levels
	generator_half_w = p_generator_half_w
	has_generator_gantry = p_has_generator_gantry and (total_levels >= 10) and (num_spine_levels < total_levels)

	_landing_outer_x = spine_width * 0.5
	_landing_inner_x = spine_width * 0.328 # ~252px radius -> wide 504px sweeping double-helix!
	_helix_radius = _landing_inner_x
	_core_half_w = spine_width * 0.068

	_floor_ys.clear()
	for i in range(total_levels):
		var y_top := float(i) * (level_height + slab_gap)
		_floor_ys.append(y_top + level_height - floor_inset_from_bottom)

	_build_layers(chasm_tres_path, chasm_em_path, light_tex, unshaded_add_mat)


func get_floor_y(level_num: int) -> float:
	var idx := clampi(level_num - 1, 0, _floor_ys.size() - 1)
	return _floor_ys[idx]


func sample_helix_point(level_float: float, helix_index: int) -> Dictionary:
	## Exact continuous 3D-projected walkable point on Double Helix A (0) or B (1).
	## Sweeps ONE FULL 360-DEGREE (TAU) rotation per floor with true cylindrical foreshortening
	## (ellipse_bow_y * sin(angle)), producing graceful monumental double-helix ribbons at a
	## realistic ~26-32 degree walking angle from Level 1 all the way down to Level 9 Gantry!
	var max_lvl := float(mini(num_spine_levels + (1 if has_generator_gantry else 0), _floor_ys.size()))
	var lf := clampf(level_float, 1.0, maxf(max_lvl, 1.0))
	var i0 := clampi(int(floor(lf)) - 1, 0, maxi(_floor_ys.size() - 2, 0))
	var frac := lf - float(i0 + 1)

	var y0 := _floor_ys[i0] if _floor_ys.size() > 0 else 0.0
	var y1 := _floor_ys[mini(i0 + 1, _floor_ys.size() - 1)] if _floor_ys.size() > 0 else y0
	var y_lin := lerpf(y0, y1, frac)
	var angle := (lf - 1.0) * TAU + (0.0 if helix_index == 0 else PI)
	var x := -cos(angle) * _helix_radius
	var z_depth := sin(angle) # >= 0.0 FRONT of core, < 0.0 BEHIND core
	var y := y_lin + z_depth * _ellipse_bow_y

	return {
		"pos": Vector2(x, y),
		"is_front": z_depth >= 0.0,
		"z_depth": z_depth,
	}


func get_landing_span(level_num: int, side: String) -> Dictionary:
	var y := get_floor_y(level_num)
	if side == "left":
		return {"x_min": -_landing_outer_x, "x_max": -_landing_inner_x, "y": y}
	return {"x_min": _landing_inner_x, "x_max": _landing_outer_x, "y": y}


func get_cross_gallery_span(level_num: int) -> Dictionary:
	## Continuous rear circular walkway behind the stairs connecting Left <-> Right wings on the same floor.
	return {
		"x_min": -_landing_outer_x,
		"x_max": _landing_outer_x,
		"y": get_floor_y(level_num),
	}


func _build_layers(chasm_tres_path: String, chasm_em_path: String, light_tex: Texture2D, unshaded_add_mat: Material) -> void:
	# 0. Seamless vertically-tileable curved cylindrical chasm backdrop (L01..L08)
	_backdrop_root = Node2D.new()
	_backdrop_root.name = "ChasmBackdrop"
	_backdrop_root.z_as_relative = false
	_backdrop_root.z_index = 0
	add_child(_backdrop_root)

	var chasm_tex: Texture2D = load(chasm_tres_path) if ResourceLoader.exists(chasm_tres_path) else null
	var chasm_em: Texture2D = load(chasm_em_path) if ResourceLoader.exists(chasm_em_path) else null
	var scale_y := (level_height + slab_gap + 2.0) / level_height

	for i in range(num_spine_levels):
		var y_center := float(i) * (level_height + slab_gap) + level_height * 0.5
		if chasm_tex != null:
			var sp := Sprite2D.new()
			sp.name = "Chasm_L%02d" % (i + 1)
			sp.texture = chasm_tex
			sp.position = Vector2(0.0, y_center)
			sp.scale = Vector2(1.0, scale_y)
			_backdrop_root.add_child(sp)
		if chasm_em != null:
			var em := Sprite2D.new()
			em.texture = chasm_em
			em.position = Vector2(0.0, y_center)
			em.scale = Vector2(1.0, scale_y)
			em.material = unshaded_add_mat
			_backdrop_root.add_child(em)

	# 1. Continuous Rear Circular Gallery Walkway behind the stairs (L01..L08)
	_gallery_layer = _RearGalleryDrawer.new()
	_gallery_layer.name = "RearCircularGallery"
	_gallery_layer.z_as_relative = false
	_gallery_layer.z_index = 1
	_gallery_layer.setup(self)
	add_child(_gallery_layer)

	# 2. Back-side curved double-helix flights (behind central steel truss core)
	_back_helix_layer = _HelixPassDrawer.new()
	_back_helix_layer.name = "BackHelixFlights"
	_back_helix_layer.z_as_relative = false
	_back_helix_layer.z_index = 2
	_back_helix_layer.setup(self, false)
	add_child(_back_helix_layer)

	# 3. Central vertical steel truss column + floor-aligned wide landings + mid-turn brackets
	_core_layer = _CoreAndLandingsDrawer.new()
	_core_layer.name = "CoreAndLandings"
	_core_layer.z_as_relative = false
	_core_layer.z_index = 4
	_core_layer.setup(self)
	add_child(_core_layer)

	# 4. Front-side curved double-helix flights (in front of central column, catching warm lights)
	_front_helix_layer = _HelixPassDrawer.new()
	_front_helix_layer.name = "FrontHelixFlights"
	_front_helix_layer.z_as_relative = false
	_front_helix_layer.z_index = 5
	_front_helix_layer.setup(self, true)
	add_child(_front_helix_layer)

	# 5. Engineering Generator Cavern L09 full-width catwalk gantry + twin L09->L10 descent stairs
	#    + upper-half mezzanine balconies & stairs inside the 2-story Farms & Water Tanks!
	_engineering_access_layer = _EngineeringAccessDrawer.new()
	_engineering_access_layer.name = "EngineeringAndMezzanineStairs"
	_engineering_access_layer.z_as_relative = false
	_engineering_access_layer.z_index = 5
	_engineering_access_layer.setup(self)
	add_child(_engineering_access_layer)

	# 6. Warm landing & rear-gallery PointLight2D fixtures
	_lights_root = Node2D.new()
	_lights_root.name = "SpineLights"
	_lights_root.z_as_relative = false
	_lights_root.z_index = 6
	add_child(_lights_root)

	for i in range(num_spine_levels):
		var fy := _floor_ys[i]
		for sx: float in [-1.0, 1.0]:
			var pt := PointLight2D.new()
			pt.texture = light_tex
			pt.position = Vector2(sx * (_landing_outer_x - 62.0), fy - 155.0)
			pt.color = Color(0.95, 0.67, 0.34, 1.0)
			pt.energy = 1.25
			pt.texture_scale = 1.95
			pt.height = 65.0
			_lights_root.add_child(pt)

		var mid_pt := PointLight2D.new()
		mid_pt.texture = light_tex
		mid_pt.position = Vector2(0.0, fy - 95.0)
		mid_pt.color = Color(0.86, 0.65, 0.40, 1.0)
		mid_pt.energy = 0.72
		mid_pt.texture_scale = 2.15
		mid_pt.height = 90.0
		_lights_root.add_child(mid_pt)


class _RearGalleryDrawer extends Node2D:
	var owner_spine: SpineShaftView

	func setup(p_owner: SpineShaftView) -> void:
		owner_spine = p_owner
		queue_redraw()

	func _draw() -> void:
		if owner_spine == null:
			return
		var outer_x := owner_spine._landing_outer_x
		var span_w := outer_x * 2.0

		for i in range(owner_spine.num_spine_levels):
			var fy := owner_spine._floor_ys[i]
			var gallery_slab := Rect2(-outer_x, fy - 2.0, span_w, 24.0)
			draw_rect(gallery_slab, SpineShaftView.COL_GALLERY_SLAB, true)
			draw_rect(Rect2(-outer_x, fy - 2.0, span_w, 8.0), SpineShaftView.COL_GALLERY_DECK, true)
			draw_rect(Rect2(-outer_x, fy + 22.0, span_w, 16.0), Color(0.02, 0.025, 0.03, 0.65), true)

			var rail_y := fy - 36.0
			draw_line(Vector2(-outer_x, rail_y), Vector2(outer_x, rail_y), SpineShaftView.COL_FRONT_STAIR_INK, 4.0)
			draw_line(Vector2(-outer_x, rail_y), Vector2(outer_x, rail_y), SpineShaftView.COL_GALLERY_RAIL, 2.0)
			draw_line(Vector2(-outer_x, fy - 18.0), Vector2(outer_x, fy - 18.0), SpineShaftView.COL_GALLERY_RAIL.darkened(0.25), 1.4)
			var px := -outer_x + 28.0
			while px < outer_x - 20.0:
				draw_line(Vector2(px, fy - 2.0), Vector2(px, rail_y), SpineShaftView.COL_GALLERY_RAIL.darkened(0.15), 2.0)
				px += 48.0

			# Subtle iron-caged wall sconces on the back circular gallery
			for gx: float in [-130.0, 130.0]:
				var s_rect := Rect2(gx - 7.0, fy - 104.0, 14.0, 18.0)
				draw_rect(s_rect, Color(0.14, 0.16, 0.18, 0.95), true)
				draw_rect(Rect2(gx - 4.0, fy - 101.0, 8.0, 12.0), Color(0.92, 0.66, 0.32, 0.85), true)
				draw_rect(s_rect, SpineShaftView.COL_FRONT_STAIR_INK, false, 1.5)
				draw_line(Vector2(gx, fy - 104.0), Vector2(gx, fy - 86.0), Color(0.14, 0.16, 0.18, 0.8), 1.2)

			draw_line(Vector2(-outer_x, fy - 2.0), Vector2(outer_x, fy - 2.0), SpineShaftView.COL_FRONT_STAIR_INK, 2.5)
			draw_line(Vector2(-outer_x, fy + 22.0), Vector2(outer_x, fy + 22.0), SpineShaftView.COL_FRONT_STAIR_INK, 2.5)


class _HelixPassDrawer extends Node2D:
	var owner_spine: SpineShaftView
	var draw_front: bool = true

	func setup(p_owner: SpineShaftView, p_front: bool) -> void:
		owner_spine = p_owner
		draw_front = p_front
		queue_redraw()

	func _draw() -> void:
		if owner_spine == null:
			return
		var steps_per_half := 26
		# Run double helix cleanly down to L09 Generator Gantry (canonical) or bottom floor (custom 3-12 levels)
		var total_flights := owner_spine.num_spine_levels if owner_spine.has_generator_gantry else maxi(owner_spine.num_spine_levels - 1, 1)
		var deck_thick := 22.0 if draw_front else 17.0
		var rail_h := 42.0 if draw_front else 32.0

		for seg_lvl in range(1, total_flights + 1):
			for helix_idx: int in [0, 1]:
				for half_idx: int in [0, 1]:
					var t_start := 0.0 if half_idx == 0 else 0.5
					var t_end := 0.5 if half_idx == 0 else 1.0
					var mid_sample := owner_spine.sample_helix_point(float(seg_lvl) + (t_start + t_end) * 0.5, helix_idx)
					if bool(mid_sample["is_front"]) != draw_front:
						continue

					var pts_top: PackedVector2Array = PackedVector2Array()
					var pts_bot: PackedVector2Array = PackedVector2Array()
					var pts_rail: PackedVector2Array = PackedVector2Array()

					for s in range(steps_per_half + 1):
						var u := float(s) / float(steps_per_half)
						var lf := float(seg_lvl) + lerpf(t_start, t_end, u)
						var sample := owner_spine.sample_helix_point(lf, helix_idx)
						var p: Vector2 = sample["pos"]
						pts_top.append(p)
						pts_bot.append(p + Vector2(0.0, deck_thick))
						pts_rail.append(p + Vector2(0.0, -rail_h))

					var poly: PackedVector2Array = PackedVector2Array()
					for p in pts_top:
						poly.append(p)
					for k in range(pts_bot.size() - 1, -1, -1):
						poly.append(pts_bot[k])

					if draw_front:
						draw_colored_polygon(poly, SpineShaftView.COL_FRONT_STAIR_UNDERSIDE)
						var tread_poly: PackedVector2Array = PackedVector2Array()
						for p in pts_top:
							tread_poly.append(p)
						for k in range(pts_top.size() - 1, -1, -1):
							tread_poly.append(pts_top[k] + Vector2(0.0, 8.0))
						draw_colored_polygon(tread_poly, SpineShaftView.COL_FRONT_STAIR_TREAD)

						for s in range(0, steps_per_half + 1):
							var p_t := pts_top[s]
							var p_r := pts_rail[s]
							if s % 2 == 0:
								draw_line(p_t, p_r, SpineShaftView.COL_FRONT_STAIR_INK, 3.0)
								draw_line(p_t + Vector2(1.0, 0.0), p_r + Vector2(1.0, 0.0), SpineShaftView.COL_FRONT_STAIR_RAIL, 1.5)
							if s > 0 and s < steps_per_half:
								draw_line(p_t, p_t + Vector2(0.0, deck_thick), SpineShaftView.COL_FRONT_STAIR_INK, 1.4)

						var mid_rail: PackedVector2Array = PackedVector2Array()
						for s in range(pts_top.size()):
							mid_rail.append(pts_top[s].lerp(pts_rail[s], 0.5))
						draw_polyline(mid_rail, SpineShaftView.COL_FRONT_STAIR_RAIL.darkened(0.25), 2.0, true)
						draw_polyline(pts_rail, SpineShaftView.COL_FRONT_STAIR_INK, 6.0, true)
						draw_polyline(pts_rail, SpineShaftView.COL_FRONT_STAIR_RAIL, 3.0, true)
						draw_polyline(pts_top, SpineShaftView.COL_FRONT_STAIR_INK, 2.8, true)
						draw_polyline(pts_bot, SpineShaftView.COL_FRONT_STAIR_INK, 3.2, true)
					else:
						draw_colored_polygon(poly, SpineShaftView.COL_BACK_STAIR_FILL)
						var back_tread: PackedVector2Array = PackedVector2Array()
						for p in pts_top:
							back_tread.append(p)
						for k in range(pts_top.size() - 1, -1, -1):
							back_tread.append(pts_top[k] + Vector2(0.0, 6.0))
						draw_colored_polygon(back_tread, SpineShaftView.COL_BACK_STAIR_TREAD)
						for s in range(0, steps_per_half + 1, 3):
							draw_line(pts_top[s], pts_rail[s], SpineShaftView.COL_BACK_STAIR_RAIL.darkened(0.2), 1.8)
						draw_polyline(pts_rail, SpineShaftView.COL_BACK_STAIR_RAIL, 2.2, true)
						draw_polyline(pts_bot, SpineShaftView.COL_FRONT_STAIR_INK, 2.0, true)


class _CoreAndLandingsDrawer extends Node2D:
	var owner_spine: SpineShaftView

	func setup(p_owner: SpineShaftView) -> void:
		owner_spine = p_owner
		queue_redraw()

	func _draw() -> void:
		if owner_spine == null:
			return
		# Central structural truss core runs cleanly down to the L09 Generator Gantry or bottom floor
		var core_end_y := owner_spine.get_floor_y(owner_spine.num_spine_levels + 1) if owner_spine.has_generator_gantry else (owner_spine.get_floor_y(owner_spine.num_spine_levels) + 46.0)
		var cw := owner_spine._core_half_w
		var outer_x := owner_spine._landing_outer_x
		var inner_x := owner_spine._landing_inner_x

		# 1. Central Vertical Steel Truss & Utility Pipe Core
		var core_rect := Rect2(-cw, 0.0, cw * 2.0, core_end_y)
		draw_rect(core_rect, SpineShaftView.COL_CORE_BG, true)
		for px: float in [-cw * 0.55, -cw * 0.2, cw * 0.2, cw * 0.55]:
			draw_line(Vector2(px, 0.0), Vector2(px, core_end_y), SpineShaftView.COL_CORE_PIPE, 5.0)
		draw_rect(Rect2(-cw, 0.0, 11.0, core_end_y), SpineShaftView.COL_CORE_STEEL, true)
		draw_rect(Rect2(cw - 11.0, 0.0, 11.0, core_end_y), SpineShaftView.COL_CORE_STEEL, true)
		var ty := 0.0
		while ty < core_end_y:
			var next_y := minf(ty + 96.0, core_end_y)
			draw_line(Vector2(-cw + 10.0, ty), Vector2(cw - 10.0, next_y), SpineShaftView.COL_CORE_STEEL, 3.0)
			draw_line(Vector2(cw - 10.0, ty), Vector2(-cw + 10.0, next_y), SpineShaftView.COL_CORE_STEEL, 3.0)
			draw_line(Vector2(-cw, ty), Vector2(cw, ty), SpineShaftView.COL_CORE_RIVET, 2.5)
			ty = next_y
		draw_rect(core_rect, SpineShaftView.COL_FRONT_STAIR_INK, false, 3.5)

		# 2. Broad Floor-Aligned Cantilevered Landings + Mid-Flight Turnaround Platforms (L01..L08)
		var font := ThemeDB.fallback_font
		for i in range(owner_spine.num_spine_levels):
			var fy := owner_spine._floor_ys[i]
			var fy_next := owner_spine._floor_ys[mini(i + 1, owner_spine._floor_ys.size() - 1)]
			var fy_mid := (fy + fy_next) * 0.5
			var lvl_num := i + 1

			for sx: float in [-1.0, 1.0]:
				var x_wall: float = sx * outer_x
				var x_tip: float = sx * inner_x
				var x_left: float = minf(x_wall, x_tip)
				var plat_w: float = absf(x_wall - x_tip)

				# Caged warm bulkhead lamp sconce above landing doorway
				var lamp_pos := Vector2(x_wall - sx * 52.0, fy - 156.0)
				draw_rect(Rect2(lamp_pos - Vector2(9.0, 12.0), Vector2(18.0, 24.0)), Color(0.18, 0.20, 0.22, 1.0), true)
				draw_rect(Rect2(lamp_pos - Vector2(6.0, 8.0), Vector2(12.0, 16.0)), Color(0.98, 0.76, 0.36, 1.0), true)

				# Heavy diagonal cantilevered iron support brackets underneath the floor landing
				var strut_base := Vector2(x_wall, fy + 92.0)
				var strut_tip := Vector2(x_tip - sx * 10.0, fy + 24.0)
				var strut_mid := Vector2(x_wall - sx * (plat_w * 0.48), fy + 24.0)
				draw_line(strut_base, strut_tip, SpineShaftView.COL_FRONT_STAIR_INK, 13.0)
				draw_line(strut_base, strut_tip, SpineShaftView.COL_LANDING_STRUT, 8.0)
				draw_line(Vector2(x_wall, fy + 52.0), strut_mid, SpineShaftView.COL_LANDING_STRUT, 5.5)

				# Broad concrete-and-steel landing slab flush at y = fy
				var slab := Rect2(x_left, fy, plat_w, 26.0)
				draw_rect(slab, SpineShaftView.COL_LANDING_SLAB, true)
				draw_rect(Rect2(x_left, fy, plat_w, 9.0), SpineShaftView.COL_LANDING_DECK, true)
				draw_rect(Rect2(x_tip - (24.0 if sx < 0.0 else 0.0), fy + 10.0, 24.0, 6.0), SpineShaftView.COL_HAZARD_YELLOW, true)
				draw_rect(slab, SpineShaftView.COL_FRONT_STAIR_INK, false, 3.0)

				# Safety railing on main landing
				var rail_y := fy - 42.0
				draw_line(Vector2(x_left + 8.0, rail_y), Vector2(x_left + plat_w - 8.0, rail_y), SpineShaftView.COL_FRONT_STAIR_INK, 5.0)
				draw_line(Vector2(x_left + 8.0, rail_y), Vector2(x_left + plat_w - 8.0, rail_y), SpineShaftView.COL_FRONT_STAIR_RAIL, 2.4)
				draw_line(Vector2(x_left + 8.0, fy - 21.0), Vector2(x_left + plat_w - 8.0, fy - 21.0), SpineShaftView.COL_FRONT_STAIR_RAIL.darkened(0.25), 1.5)
				var post_x := x_left + 16.0
				while post_x < x_left + plat_w - 10.0:
					draw_line(Vector2(post_x, fy), Vector2(post_x, rail_y), SpineShaftView.COL_FRONT_STAIR_INK, 2.8)
					draw_line(Vector2(post_x + 1.0, fy), Vector2(post_x + 1.0, rail_y), SpineShaftView.COL_FRONT_STAIR_RAIL, 1.4)
					post_x += 34.0

				# Mid-flight turnaround brackets (only inside L01..L07 shaft; L08->L09 opens into Generator!)
				if i < owner_spine.num_spine_levels - 1:
					var turn_w := 56.0
					var turn_x: float = (x_tip - turn_w) if sx < 0.0 else x_tip
					var turn_slab := Rect2(turn_x, fy_mid, turn_w, 20.0)
					draw_line(Vector2(x_wall, fy_mid + 52.0), Vector2(x_tip, fy_mid + 18.0), SpineShaftView.COL_LANDING_STRUT, 5.0)
					draw_rect(turn_slab, SpineShaftView.COL_LANDING_SLAB, true)
					draw_rect(Rect2(turn_x, fy_mid, turn_w, 7.0), SpineShaftView.COL_LANDING_DECK, true)
					draw_rect(turn_slab, SpineShaftView.COL_FRONT_STAIR_INK, false, 2.5)
					draw_line(Vector2(turn_x, fy_mid - 38.0), Vector2(turn_x + turn_w, fy_mid - 38.0), SpineShaftView.COL_FRONT_STAIR_RAIL, 2.2)

			var badge_rect := Rect2(-32.0, fy - 30.0, 64.0, 26.0)
			draw_rect(badge_rect, Color(0.06, 0.08, 0.10, 0.92), true)
			draw_rect(badge_rect, SpineShaftView.COL_LANDING_EDGE, false, 1.5)
			if font != null:
				draw_string(font, badge_rect.position + Vector2(14.0, 18.0), "L%02d" % lvl_num, HORIZONTAL_ALIGNMENT_LEFT, 44.0, 14, Color(0.92, 0.72, 0.42, 1.0))


class _EngineeringAccessDrawer extends Node2D:
	## Connects the Double-Helix Spine cleanly down into the Colossal Main Generator Cavern (L09-L10),
	## provides a full-width L09 steel gantry reaching L09 Turbine Control & L09 HV Substation,
	## adds twin 30-deg descent stairs down to the L10 Generator Floor (reaching L10 Sump & Bedrock),
	## and adds upper-level mezzanine walkways + descent stairs inside the 2-story Farms & Water Tanks!
	var owner_spine: SpineShaftView

	func setup(p_owner: SpineShaftView) -> void:
		owner_spine = p_owner
		queue_redraw()

	func _draw() -> void:
		if owner_spine == null or not owner_spine.has_generator_gantry or owner_spine._floor_ys.size() < 10:
			return

		var fy9 := owner_spine.get_floor_y(9)
		var fy10 := owner_spine.get_floor_y(10)
		var gen_hw := owner_spine.generator_half_w

		# 1. FULL-WIDTH L09 STEEL INSPECTION GANTRY across the Colossal Main Generator Cavern
		#    Connects Spine arrival directly to L09 Turbine Control (left) & L09 HV Substation (right)!
		_draw_catwalk_span(-gen_hw, gen_hw, fy9, true)

		# Heavy vertical support columns anchoring the L09 Gantry down to L10 floor
		for sx: float in [-1.0, 1.0]:
			var col_x := sx * (gen_hw - 340.0)
			draw_rect(Rect2(col_x - 8.0, fy9 + 22.0, 16.0, fy10 - fy9 - 22.0), SpineShaftView.COL_CORE_STEEL, true)
			draw_rect(Rect2(col_x - 8.0, fy9 + 22.0, 16.0, fy10 - fy9 - 22.0), SpineShaftView.COL_FRONT_STAIR_INK, false, 2.5)

		# 2. TWIN 30-DEGREE INDUSTRIAL DESCENT STAIRS from L09 Gantry -> L10 Main Generator Floor
		#    Placed symmetrically left & right flanking the giant central glowing turbine!
		_draw_industrial_stair(Vector2(-gen_hw + 220.0, fy9), Vector2(-gen_hw + 920.0, fy10))
		_draw_industrial_stair(Vector2(gen_hw - 220.0, fy9), Vector2(gen_hw - 920.0, fy10))

		# 3. UPPER MEZZANINE CATWALK + DESCENT STAIRS INSIDE 2-STORY SPECIALTY ROOMS
		#    a) L05-L06 2-Story Hydroponics & Agro-Farm Atrium (Left Wing):
		var fy5 := owner_spine.get_floor_y(5)
		var fy6 := owner_spine.get_floor_y(6)
		var spine_hw := owner_spine._landing_outer_x
		_draw_catwalk_span(-spine_hw - 680.0, -spine_hw, fy5, false)
		_draw_industrial_stair(Vector2(-spine_hw - 640.0, fy5), Vector2(-spine_hw - 1220.0, fy6))

		#    b) L06-L07 2-Story Water Reservoir Tanks & Deep Pumps (Right Wing):
		var fy7 := owner_spine.get_floor_y(7)
		_draw_catwalk_span(spine_hw, spine_hw + 680.0, fy6, false)
		_draw_industrial_stair(Vector2(spine_hw + 640.0, fy6), Vector2(spine_hw + 1220.0, fy7))

		# Crisp L09 gantry stencil on central core base
		var font := ThemeDB.fallback_font
		var badge := Rect2(-44.0, fy9 - 30.0, 88.0, 26.0)
		draw_rect(badge, Color(0.06, 0.08, 0.10, 0.94), true)
		draw_rect(badge, SpineShaftView.COL_HAZARD_YELLOW, false, 1.5)
		if font != null:
			draw_string(font, badge.position + Vector2(10.0, 18.0), "L09 GEN", HORIZONTAL_ALIGNMENT_LEFT, 70.0, 13, Color(0.95, 0.75, 0.42, 1.0))

	func _draw_catwalk_span(x_min: float, x_max: float, fy: float, hazard_trim: bool) -> void:
		var w := x_max - x_min
		var slab := Rect2(x_min, fy, w, 22.0)
		draw_rect(slab, SpineShaftView.COL_LANDING_SLAB, true)
		draw_rect(Rect2(x_min, fy, w, 7.0), SpineShaftView.COL_LANDING_DECK, true)
		if hazard_trim:
			# Subtle industrial yellow-black hazard bar along gantry fascia
			var hx := x_min + 24.0
			while hx < x_max - 48.0:
				draw_rect(Rect2(hx, fy + 10.0, 26.0, 5.0), SpineShaftView.COL_HAZARD_YELLOW, true)
				hx += 58.0
		draw_rect(slab, SpineShaftView.COL_FRONT_STAIR_INK, false, 2.5)

		# Steel safety railing along catwalk
		var rail_y := fy - 40.0
		draw_line(Vector2(x_min, rail_y), Vector2(x_max, rail_y), SpineShaftView.COL_FRONT_STAIR_INK, 4.5)
		draw_line(Vector2(x_min, rail_y), Vector2(x_max, rail_y), SpineShaftView.COL_FRONT_STAIR_RAIL, 2.2)
		draw_line(Vector2(x_min, fy - 20.0), Vector2(x_max, fy - 20.0), SpineShaftView.COL_FRONT_STAIR_RAIL.darkened(0.25), 1.5)
		var px := x_min + 24.0
		while px < x_max - 12.0:
			draw_line(Vector2(px, fy), Vector2(px, rail_y), SpineShaftView.COL_FRONT_STAIR_INK, 2.6)
			draw_line(Vector2(px + 1.0, fy), Vector2(px + 1.0, rail_y), SpineShaftView.COL_FRONT_STAIR_RAIL, 1.3)
			px += 52.0

	func _draw_industrial_stair(p_top: Vector2, p_bot: Vector2) -> void:
		var steps := 18
		var deck_h := 20.0
		var rail_h := 40.0
		var pts_t := PackedVector2Array()
		var pts_b := PackedVector2Array()
		var pts_r := PackedVector2Array()
		for s in range(steps + 1):
			var t := float(s) / float(steps)
			var p := p_top.lerp(p_bot, t)
			pts_t.append(p)
			pts_b.append(p + Vector2(0.0, deck_h))
			pts_r.append(p + Vector2(0.0, -rail_h))

		var poly := PackedVector2Array()
		for p in pts_t:
			poly.append(p)
		for k in range(pts_b.size() - 1, -1, -1):
			poly.append(pts_b[k])
		draw_colored_polygon(poly, SpineShaftView.COL_FRONT_STAIR_UNDERSIDE)

		var tread := PackedVector2Array()
		for p in pts_t:
			tread.append(p)
		for k in range(pts_t.size() - 1, -1, -1):
			tread.append(pts_t[k] + Vector2(0.0, 7.0))
		draw_colored_polygon(tread, SpineShaftView.COL_FRONT_STAIR_TREAD)

		for s in range(steps + 1):
			if s % 2 == 0:
				draw_line(pts_t[s], pts_r[s], SpineShaftView.COL_FRONT_STAIR_INK, 2.8)
				draw_line(pts_t[s] + Vector2(1.0, 0.0), pts_r[s] + Vector2(1.0, 0.0), SpineShaftView.COL_FRONT_STAIR_RAIL, 1.4)
			if s > 0 and s < steps:
				draw_line(pts_t[s], pts_b[s], SpineShaftView.COL_FRONT_STAIR_INK, 1.4)

		draw_polyline(pts_r, SpineShaftView.COL_FRONT_STAIR_INK, 5.5, true)
		draw_polyline(pts_r, SpineShaftView.COL_FRONT_STAIR_RAIL, 2.6, true)
		draw_polyline(pts_t, SpineShaftView.COL_FRONT_STAIR_INK, 2.5, true)
		draw_polyline(pts_b, SpineShaftView.COL_FRONT_STAIR_INK, 3.0, true)
