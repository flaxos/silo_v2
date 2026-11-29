class_name CutawayCamera
extends Camera2D
## Smooth 2D cutaway camera with WASD/drag pan, cursor-centered zoom, and tier fly-to.

const PAN_SPEED_PX: float = 1100.0
const ZOOM_MIN: float = 0.11
const ZOOM_MAX: float = 1.45
const ZOOM_STEP: float = 1.16
const SMOOTH_SPEED: float = 11.0

var target_position: Vector2 = Vector2.ZERO
var target_zoom: float = 0.24
var world_bounds: Rect2 = Rect2(-2200, -600, 4400, 6200)

var _dragging: bool = false
var _last_drag_mouse: Vector2 = Vector2.ZERO


func _ready() -> void:
	position = target_position
	zoom = Vector2.ONE * target_zoom
	position_smoothing_enabled = false


func configure_bounds(bounds: Rect2, initial_center: Vector2, overview_zoom: float) -> void:
	world_bounds = bounds
	target_position = initial_center
	target_zoom = clampf(overview_zoom, ZOOM_MIN, ZOOM_MAX)
	position = target_position
	zoom = Vector2.ONE * target_zoom


func fly_to(world_pos: Vector2, desired_zoom: float) -> void:
	target_position = _clamp_pos(world_pos)
	target_zoom = clampf(desired_zoom, ZOOM_MIN, ZOOM_MAX)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
			_last_drag_mouse = mb.position
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at_cursor(ZOOM_STEP)
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at_cursor(1.0 / ZOOM_STEP)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var delta_screen := mm.position - _last_drag_mouse
		_last_drag_mouse = mm.position
		target_position = _clamp_pos(target_position - delta_screen / maxf(zoom.x, 0.05))
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var pan_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		pan_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		pan_dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		pan_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		pan_dir.y += 1.0

	if pan_dir != Vector2.ZERO:
		pan_dir = pan_dir.normalized()
		target_position = _clamp_pos(target_position + pan_dir * (PAN_SPEED_PX / maxf(zoom.x, 0.12)) * delta)

	var t := 1.0 - exp(-SMOOTH_SPEED * delta)
	position = position.lerp(target_position, t)
	var next_z := lerpf(zoom.x, target_zoom, t)
	zoom = Vector2(next_z, next_z)


func _zoom_at_cursor(factor: float) -> void:
	var old_zoom := target_zoom
	var new_zoom := clampf(old_zoom * factor, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(old_zoom, new_zoom):
		return

	var viewport_size := get_viewport_rect().size
	var mouse_from_center := get_viewport().get_mouse_position() - viewport_size * 0.5
	var world_before := target_position + mouse_from_center / old_zoom
	var world_after := target_position + mouse_from_center / new_zoom
	target_zoom = new_zoom
	target_position = _clamp_pos(target_position + (world_before - world_after))


func _clamp_pos(pos: Vector2) -> Vector2:
	return Vector2(
		clampf(pos.x, world_bounds.position.x, world_bounds.end.x),
		clampf(pos.y, world_bounds.position.y, world_bounds.end.y)
	)
