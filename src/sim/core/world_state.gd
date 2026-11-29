class_name WorldState
extends RefCounted
## Authoritative root state container for SILO v2 (SceneTree-independent).
## Sprint 0 scope: deterministic RNG, Watch Cycles clock, CommandBus, and room lighting/power state.

const POWER_POWERED := "powered"
const POWER_BROWNOUT := "brownout"
const POWER_BLACKOUT := "blackout"
const POWER_EMERGENCY := "emergency"

const POWER_ORDER: Array[String] = [
	POWER_POWERED,
	POWER_BROWNOUT,
	POWER_BLACKOUT,
	POWER_EMERGENCY,
]

const CMD_SET_ROOM_POWER := "set_room_power"
const CMD_CYCLE_ROOM_POWER := "cycle_room_power"
const CMD_SET_ALL_ROOMS_POWER := "set_all_rooms_power"
const CMD_SET_CLOCK_SPEED := "set_clock_speed"
const CMD_TOGGLE_PAUSE := "toggle_pause"

var rng: SeededRandom
var clock: SimClock
var command_bus: CommandBus

var silo_name: String = "SILO-09"
var rooms: Dictionary = {} # room_id -> Dictionary{id, name, level, wing, tier, department, power_state}
var room_order: Array[String] = []
var tick_count: int = 0


func _init(seed_value: int = 1337) -> void:
	rng = SeededRandom.new(seed_value)
	clock = SimClock.new()
	command_bus = CommandBus.new()
	_register_default_handlers()


func _register_default_handlers() -> void:
	command_bus.register_handler(CMD_SET_ROOM_POWER, _handle_set_room_power)
	command_bus.register_handler(CMD_CYCLE_ROOM_POWER, _handle_cycle_room_power)
	command_bus.register_handler(CMD_SET_ALL_ROOMS_POWER, _handle_set_all_rooms_power)
	command_bus.register_handler(CMD_SET_CLOCK_SPEED, _handle_set_clock_speed)
	command_bus.register_handler(CMD_TOGGLE_PAUSE, _handle_toggle_pause)


func load_configs(sim_cfg: Dictionary, layout_cfg: Dictionary) -> void:
	if sim_cfg.has("clock"):
		clock.configure(sim_cfg["clock"])

	silo_name = str(layout_cfg.get("silo_name", silo_name))
	rooms.clear()
	room_order.clear()

	# Supports v0.2 multi-bay / multi-story rooms array cleanly
	if layout_cfg.has("rooms"):
		for r in layout_cfg.get("rooms", []):
			var room_id := str(r.get("id", ""))
			if room_id.is_empty():
				continue
			var initial_power := str(r.get("initial_power", POWER_POWERED))
			if initial_power not in POWER_ORDER:
				initial_power = POWER_POWERED
			rooms[room_id] = {
				"id": room_id,
				"name": str(r.get("name", room_id)),
				"level": int(r.get("level", 1)),
				"wing": str(r.get("wing", "left")),
				"slot": int(r.get("slot", 0)),
				"col_span": int(r.get("col_span", 1)),
				"row_span": int(r.get("row_span", 1)),
				"tier": str(r.get("tier", "mid_deck")),
				"department": str(r.get("department", "neutral")),
				"power_state": initial_power,
			}
			room_order.append(room_id)
		return

	# Backwards fallback for legacy left_room/right_room level list
	for lvl_data in layout_cfg.get("levels", []):
		var level_num := int(lvl_data.get("level", 1))
		var tier := str(lvl_data.get("tier", "mid_deck"))
		for wing_key in ["left_room", "right_room"]:
			if not lvl_data.has(wing_key):
				continue
			var r: Dictionary = lvl_data[wing_key]
			var room_id := str(r.get("id", ""))
			if room_id.is_empty():
				continue
			var initial_power := str(r.get("initial_power", POWER_POWERED))
			if initial_power not in POWER_ORDER:
				initial_power = POWER_POWERED
			rooms[room_id] = {
				"id": room_id,
				"name": str(r.get("name", room_id)),
				"level": level_num,
				"wing": "left" if wing_key == "left_room" else "right",
				"slot": 0,
				"col_span": 1,
				"row_span": 1,
				"tier": tier,
				"department": str(r.get("department", "neutral")),
				"power_state": initial_power,
			}
			room_order.append(room_id)


func enqueue_command(command_type: String, payload: Dictionary = {}) -> void:
	command_bus.enqueue(command_type, payload)


func step(real_delta_seconds: float) -> Dictionary:
	## Executes queued commands and advances Watch Cycle clock deterministically.
	var cmd_results := command_bus.process_all()
	var cycles_completed := clock.advance(real_delta_seconds)
	tick_count += 1
	return {
		"commands": cmd_results,
		"cycles_completed": cycles_completed,
	}


func get_room(room_id: String) -> Dictionary:
	if not rooms.has(room_id):
		return {}
	return rooms[room_id]


func get_room_power_state(room_id: String) -> String:
	if not rooms.has(room_id):
		return POWER_POWERED
	return str(rooms[room_id].get("power_state", POWER_POWERED))


func count_rooms_by_power() -> Dictionary:
	var counts := {
		POWER_POWERED: 0,
		POWER_BROWNOUT: 0,
		POWER_BLACKOUT: 0,
		POWER_EMERGENCY: 0,
	}
	for room_id in room_order:
		var state := get_room_power_state(room_id)
		counts[state] = int(counts.get(state, 0)) + 1
	return counts


func _handle_set_room_power(payload: Dictionary) -> bool:
	var room_id := str(payload.get("room_id", ""))
	var state := str(payload.get("power_state", ""))
	if not rooms.has(room_id) or state not in POWER_ORDER:
		return false
	rooms[room_id]["power_state"] = state
	return true


func _handle_cycle_room_power(payload: Dictionary) -> bool:
	var room_id := str(payload.get("room_id", ""))
	if not rooms.has(room_id):
		return false
	var current := get_room_power_state(room_id)
	var idx := POWER_ORDER.find(current)
	var next_idx := (idx + 1) % POWER_ORDER.size()
	rooms[room_id]["power_state"] = POWER_ORDER[next_idx]
	return true


func _handle_set_all_rooms_power(payload: Dictionary) -> bool:
	var state := str(payload.get("power_state", ""))
	if state not in POWER_ORDER:
		return false
	for room_id in room_order:
		rooms[room_id]["power_state"] = state
	return true


func _handle_set_clock_speed(payload: Dictionary) -> bool:
	var speed := float(payload.get("speed", 1.0))
	clock.set_speed(speed)
	return true


func _handle_toggle_pause(_payload: Dictionary) -> bool:
	clock.toggle_pause()
	return true
