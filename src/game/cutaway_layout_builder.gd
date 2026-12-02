class_name CutawayLayoutBuilder
extends RefCounted
## Shared cutaway builder used by SiloStage AND runtime SiloWorkbench (ADR-031, ADR-037).
## Supports arbitrary 3-12 level blueprints with zero hardcoded 10-level or SILO-09 assumptions.


static func create_radial_light_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.65, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.88, 0.88, 0.88, 0.82),
		Color(0.32, 0.32, 0.32, 0.30),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 512
	tex.height = 512
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


static func create_unshaded_add_material() -> CanvasItemMaterial:
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return mat


static func build_cutaway(
	parent: Node2D,
	layout_raw: Dictionary,
	catalog: EquipmentCatalog,
	light_tex: Texture2D,
	unshaded_add_mat: Material
) -> Dictionary:
	var resolver := BlueprintResolver.new()
	resolver.bind(layout_raw)
	var bp := resolver.blueprint
	var grid: Dictionary = bp.get("grid", BlueprintSchema.DEFAULT_GRID)
	var bay_w := float(grid.get("bay_width", 1024.0))
	var spine_w := float(grid.get("spine_width", 768.0))
	var level_h := float(grid.get("level_height", 576.0))
	var slab_gap := float(grid.get("slab_gap", 18.0))

	var backdrop_frame := SiloBackdropFrame.new()
	backdrop_frame.name = "BackdropFrame"
	backdrop_frame.z_as_relative = false
	backdrop_frame.z_index = -10
	parent.add_child(backdrop_frame)

	var rooms_root := Node2D.new()
	rooms_root.name = "Rooms"
	rooms_root.z_as_relative = false
	rooms_root.z_index = 1
	parent.add_child(rooms_root)

	var level_labels: Array = bp.get("level_labels", [])
	var level_centers_y: Dictionary = {}
	var level_rows: Array[Dictionary] = []
	for i in range(resolver.level_count):
		var lvl_num := i + 1
		var y_top := float(i) * (level_h + slab_gap)
		level_centers_y[lvl_num] = y_top + level_h * 0.5
		var lbl := "L%02d" % lvl_num
		if i < level_labels.size():
			lbl = str(level_labels[i].get("label", lbl))
		level_rows.append({
			"level": lvl_num,
			"y_top": y_top,
			"y_bottom": y_top + level_h,
			"label": lbl,
		})

	var spine_cfg: Dictionary = bp.get("spine", {})
	var gen_half_w := (bay_w * 2.0 + spine_w) * 0.5
	var spine_view := SpineShaftView.new()
	spine_view.name = "CentralSpine"
	parent.add_child(spine_view)
	spine_view.setup(
		spine_w,
		level_h,
		slab_gap,
		resolver.spine_levels,
		resolver.level_count,
		gen_half_w,
		str(spine_cfg.get("chasm_tres", "")),
		str(spine_cfg.get("chasm_emission", "")),
		light_tex,
		unshaded_add_mat,
		resolver.has_generator_gantry
	)

	var room_views: Dictionary = {}
	var room_rect_map: Dictionary = {}
	for rid in resolver.room_order:
		var room_cfg: Dictionary = resolver.rooms_by_id[rid]
		var rect: Rect2 = resolver.room_rects[rid]
		var view := RoomBayView.new()
		view.name = rid
		view.position = rect.get_center()
		rooms_root.add_child(view)
		view.setup(room_cfg, rect.size, light_tex, unshaded_add_mat)
		room_views[rid] = view
		room_rect_map[rid] = rect

	# Mount simulation-owned interactive EquipmentNodeViews into their host RoomBayViews
	var equipment_views: Dictionary = {}
	if catalog != null:
		for iid in resolver.equipment_order:
			var eq_cfg: Dictionary = resolver.equipment_by_id[iid]
			var rid := str(eq_cfg.get("room_id", ""))
			var def_id := str(eq_cfg.get("def_id", ""))
			if room_views.has(rid) and catalog.has_def(def_id):
				var rview: RoomBayView = room_views[rid]
				var ev := rview.mount_equipment(eq_cfg, catalog.get_def(def_id), unshaded_add_mat, spine_view.floor_inset_from_bottom)
				if ev != null:
					equipment_views[iid] = ev

	var doors_overlay := CutawayDoorsOverlay.new()
	doors_overlay.name = "CutawayDoors"
	doors_overlay.z_as_relative = false
	doors_overlay.z_index = 8
	parent.add_child(doors_overlay)
	var door_records: Array[Dictionary] = []
	for d in resolver.door_records:
		door_records.append((d as Dictionary).duplicate(true))
	doors_overlay.set_doorways(door_records)

	backdrop_frame.configure(
		resolver.shaft_rect,
		resolver.outer_rect,
		level_rows,
		slab_gap,
		spine_w,
		resolver.spine_levels
	)

	return {
		"resolver": resolver,
		"backdrop_frame": backdrop_frame,
		"spine_view": spine_view,
		"rooms_root": rooms_root,
		"doors_overlay": doors_overlay,
		"room_views": room_views,
		"room_rect_map": room_rect_map,
		"equipment_views": equipment_views,
		"door_records": door_records,
		"level_centers_y": level_centers_y,
		"level_rows": level_rows,
		"shaft_rect": resolver.shaft_rect,
		"outer_rect": resolver.outer_rect,
	}
