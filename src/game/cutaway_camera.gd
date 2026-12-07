class_name CutawayCamera
extends Camera2D
## Smooth 2D cutaway camera with WASD/drag pan, cursor-centered zoom, and tier fly-to.

const PAN_SPEED_PX: float = 1100.0
const ZOOM_MIN: float = 0.11
const ZOOM_MAX: float = 1.45
const ZOOM_STEP: float = 1.16
const SMOOTH_SPEED: float = 11.0
const LEFT_DRAG_THRESHOLD_PX: float = 12.0
const TOUCH_DRAG_THRESHOLD_PX: float = 20.0

var target_position: Vector2 = Vector2.ZERO
var target_zoom: float = 0.24
var world_bounds: Rect2 = Rect2(-2200, -600, 4400, 6200)
var left_pan_enabled: bool = true

var _dragging: bool = false
var _last_drag_mouse: Vector2 = Vector2.ZERO
var _left_pressed: bool = false
var _left_dragging: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO
var _left_drag_accum: float = 0.0
var _touches: Dictionary = {} # touch_idx -> Vector2
var _touch_drag_accum: float = 0.0
var _last_pinch_dist: float = 0.0
var _had_multi_touch: bool = false

var shake_trauma: float = 0.0
var _shake_intensity: float = 12.0
var _shake_decay: float = 3.2
var _shake_phase: float = 0.0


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


func add_shake(intensity: float = 12.0, duration: float = 0.28) -> void:
	_shake_intensity = maxf(intensity, 1.0)
	_shake_decay = 1.0 / maxf(duration, 0.05)
	shake_trauma = 1.0


func is_gesture_active() -> bool:
	return _touches.size() >= 2 or _had_multi_touch or _touch_drag_accum >= TOUCH_DRAG_THRESHOLD_PX or _left_drag_accum >= LEFT_DRAG_THRESHOLD_PX


func _mark_input_handled() -> void:
	if is_inside_tree() and get_viewport() != null:
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
			_last_drag_mouse = mb.position
			_mark_input_handled()
		elif left_pan_enabled and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_left_pressed = true
				_left_dragging = false
				_left_press_pos = mb.position
				_last_drag_mouse = mb.position
				_left_drag_accum = 0.0
			else:
				_left_pressed = false
				_left_dragging = false
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at_cursor(ZOOM_STEP)
			_mark_input_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at_cursor(1.0 / ZOOM_STEP)
			_mark_input_handled()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _dragging:
			var delta_screen := mm.position - _last_drag_mouse
			_last_drag_mouse = mm.position
			target_position = _clamp_pos(target_position - delta_screen / maxf(zoom.x, 0.05))
			_mark_input_handled()
		elif left_pan_enabled and _left_pressed:
			if not _left_dragging and mm.position.distance_to(_left_press_pos) >= LEFT_DRAG_THRESHOLD_PX:
				_left_dragging = true
				var delta_first := mm.position - _last_drag_mouse
				_last_drag_mouse = mm.position
				_left_drag_accum = mm.position.distance_to(_left_press_pos)
				target_position = _clamp_pos(target_position - delta_first / maxf(zoom.x, 0.05))
				_mark_input_handled()
			elif _left_dragging:
				var delta_l := mm.position - _last_drag_mouse
				_last_drag_mouse = mm.position
				_left_drag_accum += delta_l.length()
				target_position = _clamp_pos(target_position - delta_l / maxf(zoom.x, 0.05))
				_mark_input_handled()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_left_drag_accum = 0.0
		_left_pressed = false
		_left_dragging = false
		if st.pressed:
			if _touches.is_empty():
				_had_multi_touch = false
				_touch_drag_accum = 0.0
			_touches[st.index] = st.position
			if _touches.size() >= 2:
				_had_multi_touch = true
				var pts := _touches.values()
				_last_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			_touches.erase(st.index)
			_last_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() == 1 and not _had_multi_touch:
			_touch_drag_accum += sd.relative.length()
			if _touch_drag_accum >= TOUCH_DRAG_THRESHOLD_PX:
				target_position = _clamp_pos(target_position - sd.relative / maxf(zoom.x, 0.05))
				_mark_input_handled()
		elif _touches.size() >= 2:
			_had_multi_touch = true
			var pts := _touches.values()
			var dist := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _last_pinch_dist > 12.0 and dist > 12.0:
				var factor := clampf(dist / _last_pinch_dist, 0.85, 1.18)
				target_zoom = clampf(target_zoom * factor, ZOOM_MIN, ZOOM_MAX)
			_last_pinch_dist = dist
			_mark_input_handled()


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

	if shake_trauma > 0.001:
		shake_trauma = maxf(0.0, shake_trauma - _shake_decay * delta)
		_shake_phase += delta
		var amp := _shake_intensity * shake_trauma * shake_trauma
		offset = Vector2(sin(_shake_phase * 47.0), cos(_shake_phase * 59.0)) * amp
		if shake_trauma <= 0.001:
			shake_trauma = 0.0
			offset = Vector2.ZERO
	elif offset != Vector2.ZERO:
		offset = Vector2.ZERO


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
