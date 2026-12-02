class_name GridSnapOverlay
extends Node2D
## Authoring grid overlay for SiloWorkbench (ADR-031).
## Shows valid (level, wing, slot) room bay slots and 64px equipment placement sub-grid in Edit Mode.

const COL_EMPTY_FILL := Color(0.10, 0.16, 0.22, 0.22)
const COL_EMPTY_BORDER := Color(0.32, 0.48, 0.62, 0.55)
const COL_HOVER_OK := Color(0.28, 0.88, 0.56, 0.88)
const COL_HOVER_FILL := Color(0.20, 0.72, 0.44, 0.24)
const COL_SUBGRID := Color(0.45, 0.72, 0.86, 0.16)

var active: bool = true
var show_empty_slots: bool = false
var show_subgrid_room_id: String = ""
var hovered_cell: Dictionary = {}

var _grid: Dictionary = BlueprintSchema.DEFAULT_GRID
var _max_levels: int = 6
var _wing_slots: int = 2
var _occupied: Dictionary = {} # "lvl:wing:slot" -> true
var _room_rects: Dictionary = {}


func _ready() -> void:
	z_as_relative = false
	z_index = 11
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat


func configure(blueprint: Dictionary, room_rects: Dictionary) -> void:
	_grid = blueprint.get("grid", BlueprintSchema.DEFAULT_GRID)
	_room_rects = room_rects
	_wing_slots = maxi(int(_grid.get("wing_slots", 2)), 1)
	var labels: Array = blueprint.get("level_labels", [])
	var max_rule := int((blueprint.get("rules", {}) as Dictionary).get("max_levels", 12))
	_max_levels = mini(maxi(labels.size() + 1, 4), max_rule)
	_occupied.clear()
	for r in blueprint.get("rooms", []):
		if not (r is Dictionary):
			continue
		var rd := r as Dictionary
		var l0 := int(rd.get("level", 1))
		var rspan := maxi(int(rd.get("row_span", 1)), 1)
		var wing := str(rd.get("wing", "left"))
		var s0 := int(rd.get("slot", 0))
		var cspan := maxi(int(rd.get("col_span", 1)), 1)
		for dl in range(rspan):
			if wing == "center_mega":
				_occupied["%d:left:0" % (l0 + dl)] = true
				_occupied["%d:right:0" % (l0 + dl)] = true
			else:
				for ds in range(cspan):
					_occupied["%d:%s:%d" % [l0 + dl, wing, s0 + ds]] = true
	queue_redraw()


func pick_empty_cell_at_world(world_pos: Vector2) -> Dictionary:
	for lvl in range(1, _max_levels + 1):
		for wing in ["left", "right"]:
			for slot in range(_wing_slots):
				var key := "%d:%s:%d" % [lvl, wing, slot]
				if _occupied.has(key):
					continue
				var rect := BlueprintResolver.compute_room_rect({"level": lvl, "wing": wing, "slot": slot, "col_span": 1, "row_span": 1}, _grid)
				if rect.has_point(world_pos):
					return {"ok": true, "level": lvl, "wing": wing, "slot": slot, "rect": rect}
	return {"ok": false}


func set_hovered_cell(cell: Dictionary) -> void:
	if hovered_cell != cell:
		hovered_cell = cell
		queue_redraw()


func _draw() -> void:
	if not active:
		return
	var font := SiloUITheme.sans_bold()

	if show_empty_slots:
		for lvl in range(1, _max_levels + 1):
			for wing: String in ["left", "right"]:
				for slot in range(_wing_slots):
					var key := "%d:%s:%d" % [lvl, wing, slot]
					if _occupied.has(key):
						continue
					var rect := BlueprintResolver.compute_room_rect({"level": lvl, "wing": wing, "slot": slot, "col_span": 1, "row_span": 1}, _grid)
					var is_hov: bool = bool(hovered_cell.get("ok", false)) and int(hovered_cell.get("level", -1)) == lvl and str(hovered_cell.get("wing", "")) == wing and int(hovered_cell.get("slot", -1)) == slot
					draw_rect(rect.grow(-8.0), COL_HOVER_FILL if is_hov else COL_EMPTY_FILL, true)
					draw_rect(rect.grow(-8.0), COL_HOVER_OK if is_hov else COL_EMPTY_BORDER, false, 3.5 if is_hov else 2.0)
					if font != null:
						var lbl := "+ ADD BAY · L%02d %s" % [lvl, wing.to_upper()]
						draw_string(font, rect.get_center() + Vector2(-110.0, 6.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, 240.0, 16, COL_HOVER_OK if is_hov else COL_EMPTY_BORDER.lightened(0.25))

	if not show_subgrid_room_id.is_empty() and _room_rects.has(show_subgrid_room_id):
		var rr: Rect2 = _room_rects[show_subgrid_room_id]
		var x := rr.position.x + 64.0
		while x < rr.end.x:
			draw_line(Vector2(x, rr.position.y), Vector2(x, rr.end.y), COL_SUBGRID, 1.5)
			x += 64.0
		var y := rr.position.y + 64.0
		while y < rr.end.y:
			draw_line(Vector2(rr.position.x, y), Vector2(rr.end.x, y), COL_SUBGRID, 1.5)
			y += 64.0
		draw_rect(rr.grow(-4.0), COL_HOVER_OK, false, 3.0)
