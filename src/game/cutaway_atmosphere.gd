class_name CutawayAtmosphere
extends Node2D
## Renders translucent drifting subterranean shaft depth haze across the Spine
## and deep mechanical decks, reacting gently to Habitat Integrity & average wear.

const SHADER_PATH := "res://src/game/shaders/shaft_haze.gdshader"

var haze_intensity: float = 0.08
var _haze_rect: ColorRect
var _shader_mat: ShaderMaterial


func _ready() -> void:
	z_as_relative = false
	z_index = 6


func setup(shaft_rect: Rect2) -> void:
	if _haze_rect != null:
		remove_child(_haze_rect)
		_haze_rect.free()
	_haze_rect = ColorRect.new()
	_haze_rect.name = "ShaftDepthHaze"
	_haze_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_haze_rect.position = shaft_rect.position
	_haze_rect.size = shaft_rect.size
	_haze_rect.color = Color(0.16, 0.21, 0.25, 0.06)

	if ResourceLoader.exists(SHADER_PATH):
		var sh: Shader = load(SHADER_PATH)
		if sh != null:
			_shader_mat = ShaderMaterial.new()
			_shader_mat.shader = sh
			_shader_mat.set_shader_parameter("u_time", 0.0)
			_shader_mat.set_shader_parameter("u_intensity", haze_intensity)
			_shader_mat.set_shader_parameter("u_haze_col", Color(0.16, 0.21, 0.25, 1.0))
			_haze_rect.material = _shader_mat
	add_child(_haze_rect)


func has_shader_material() -> bool:
	return _shader_mat != null and _haze_rect != null and _haze_rect.material == _shader_mat


func update_atmosphere(elapsed: float, habitat_integrity: float, avg_wear: float) -> void:
	var stress := clampf((100.0 - habitat_integrity) / 100.0, 0.0, 1.0)
	var wear_f := clampf(avg_wear / 100.0, 0.0, 1.0)
	haze_intensity = clampf(0.06 + stress * 0.06 + wear_f * 0.04, 0.05, 0.16)
	var haze_col := Color(0.16, 0.21, 0.25, 1.0).lerp(Color(0.24, 0.19, 0.15, 1.0), stress * 0.65)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("u_time", elapsed)
		_shader_mat.set_shader_parameter("u_intensity", haze_intensity)
		_shader_mat.set_shader_parameter("u_haze_col", haze_col)
	elif _haze_rect != null:
		_haze_rect.color = Color(haze_col.r, haze_col.g, haze_col.b, haze_intensity * 0.4)
