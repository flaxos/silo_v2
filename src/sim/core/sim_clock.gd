class_name SimClock
extends RefCounted
## Watch Cycle simulation clock (ADR-001).
## 1 Watch Cycle = 1 compressed Silo Month (12 Cycles = 1 Silo Year).
## Phase sweeps 0.0..1.0 within each Cycle to drive shift lighting rhythms.

const SHIFT_WORK := "WORK SHIFT"
const SHIFT_EVENING := "EVENING RUSH"
const SHIFT_NIGHT := "NIGHT MAINTENANCE"
const TACTICAL_SLOWMO_SPEED := 0.25

var cycles_per_year: int = 12
var shifts_per_cycle: int = 1
var seconds_per_cycle: float = 96.0
var work_shift_end: float = 0.45
var evening_rush_end: float = 0.75

var year: int = 142
var cycle_in_year: int = 1
var total_cycles: int = 0
var phase: float = 0.15
var sim_elapsed_seconds: float = 0.0

var paused: bool = false
var speed_multiplier: float = 1.0
var tactical_slowmo: bool = false


func configure(cfg: Dictionary) -> void:
	cycles_per_year = int(cfg.get("cycles_per_year", cycles_per_year))
	shifts_per_cycle = maxi(1, int(cfg.get("shifts_per_cycle", shifts_per_cycle)))
	seconds_per_cycle = maxf(1.0, float(cfg.get("seconds_per_cycle", seconds_per_cycle)))
	year = int(cfg.get("starting_year", year))
	cycle_in_year = clampi(int(cfg.get("starting_cycle_in_year", cycle_in_year)), 1, cycles_per_year)
	var thresholds: Dictionary = cfg.get("shift_thresholds", {})
	work_shift_end = float(thresholds.get("work_shift_end", work_shift_end))
	evening_rush_end = float(thresholds.get("evening_rush_end", evening_rush_end))
	tactical_slowmo = false


func set_paused(value: bool) -> void:
	paused = value


func toggle_pause() -> bool:
	paused = not paused
	return paused


func set_speed(multiplier: float) -> void:
	speed_multiplier = clampf(multiplier, 0.0, 20.0)
	if speed_multiplier <= 0.0:
		paused = true
	else:
		paused = false


func set_tactical_slowmo(enabled: bool) -> void:
	## Dual-horizon tactical focus (ADR-029): scales step accumulation to 0.25x without mutating
	## fixed-timestep determinism or overwriting the player's chosen strategic speed.
	tactical_slowmo = enabled


func get_effective_speed() -> float:
	if paused or speed_multiplier <= 0.0:
		return 0.0
	if tactical_slowmo:
		return minf(speed_multiplier, TACTICAL_SLOWMO_SPEED)
	return speed_multiplier


func advance(real_delta_seconds: float) -> int:
	## Advances the clock by real_delta_seconds scaled by effective speed.
	## Returns the number of whole Watch Cycles completed during this step.
	var eff := get_effective_speed()
	if real_delta_seconds <= 0.0 or eff <= 0.0:
		return 0
	return advance_sim_seconds(real_delta_seconds * eff)


func advance_sim_seconds(sim_dt: float) -> int:
	## Advances the clock by exact simulated seconds (used by fixed-timestep loop so
	## 1x/2x/4x speeds and 30/60/120 FPS execute identical fixed simulation increments).
	if paused or sim_dt <= 0.0:
		return 0

	sim_elapsed_seconds += sim_dt
	phase += sim_dt / seconds_per_cycle

	var completed_cycles := 0
	while phase >= 1.0:
		phase -= 1.0
		completed_cycles += 1
		total_cycles += 1
		cycle_in_year += 1
		if cycle_in_year > cycles_per_year:
			cycle_in_year = 1
			year += 1

	return completed_cycles


func get_shift_name() -> String:
	if phase < work_shift_end:
		return SHIFT_WORK
	if phase < evening_rush_end:
		return SHIFT_EVENING
	return SHIFT_NIGHT


func format_label() -> String:
	return "YR %d · CYCLE %02d · %s" % [year, cycle_in_year, get_shift_name()]


func serialize() -> Dictionary:
	return {
		"cycles_per_year": cycles_per_year,
		"shifts_per_cycle": shifts_per_cycle,
		"seconds_per_cycle": seconds_per_cycle,
		"year": year,
		"cycle_in_year": cycle_in_year,
		"total_cycles": total_cycles,
		"phase": phase,
		"sim_elapsed_seconds": sim_elapsed_seconds,
		"paused": paused,
		"speed_multiplier": speed_multiplier,
		"tactical_slowmo": tactical_slowmo,
	}


func deserialize(data: Dictionary) -> void:
	cycles_per_year = int(data.get("cycles_per_year", 12))
	shifts_per_cycle = maxi(1, int(data.get("shifts_per_cycle", 1)))
	seconds_per_cycle = maxf(1.0, float(data.get("seconds_per_cycle", 96.0)))
	year = int(data.get("year", 142))
	cycle_in_year = clampi(int(data.get("cycle_in_year", 1)), 1, cycles_per_year)
	total_cycles = int(data.get("total_cycles", 0))
	phase = clampf(float(data.get("phase", 0.0)), 0.0, 0.999999)
	sim_elapsed_seconds = float(data.get("sim_elapsed_seconds", 0.0))
	paused = bool(data.get("paused", false))
	speed_multiplier = float(data.get("speed_multiplier", 1.0))
	tactical_slowmo = bool(data.get("tactical_slowmo", false))
