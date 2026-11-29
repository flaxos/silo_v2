class_name SeededRandom
extends RefCounted
## Deterministic PRNG wrapper for SILO v2.
## Never call global randi()/randf() in src/sim/ — route all randomness here.

var _rng := RandomNumberGenerator.new()
var _initial_seed: int = 0


func _init(seed_value: int = 1337) -> void:
	set_seed(seed_value)


func set_seed(seed_value: int) -> void:
	_initial_seed = seed_value
	_rng.seed = seed_value


func get_initial_seed() -> int:
	return _initial_seed


func get_state() -> int:
	return _rng.state


func set_state(state_value: int) -> void:
	_rng.state = state_value


func next_int() -> int:
	return _rng.randi()


func next_float() -> float:
	return _rng.randf()


func range_int(min_val: int, max_val: int) -> int:
	return _rng.randi_range(min_val, max_val)


func range_float(min_val: float, max_val: float) -> float:
	return _rng.randf_range(min_val, max_val)


func chance(probability: float) -> bool:
	return _rng.randf() < clampf(probability, 0.0, 1.0)


func pick(items: Array) -> Variant:
	if items.is_empty():
		return null
	return items[_rng.randi_range(0, items.size() - 1)]
