extends RefCounted
## Unit tests for SimClock Watch Cycles pacing, rollover, pause, and serialization.


func run_tests(ctx: Variant) -> void:
	var clock := SimClock.new()
	clock.configure({
		"cycles_per_year": 12,
		"seconds_per_cycle": 100.0,
		"starting_year": 142,
		"starting_cycle_in_year": 11,
	})
	clock.phase = 0.0

	ctx.assert_eq(clock.year, 142, "Initial year configured")
	ctx.assert_eq(clock.cycle_in_year, 11, "Initial cycle configured")
	ctx.assert_eq(clock.get_shift_name(), SimClock.SHIFT_WORK, "Phase 0.0 starts in WORK SHIFT")

	# Advance half a cycle -> EVENING RUSH
	var done := clock.advance(50.0)
	ctx.assert_eq(done, 0, "Half cycle does not roll over")
	ctx.assert_approx(clock.phase, 0.5, 0.0001, "Phase advances to 0.5")
	ctx.assert_eq(clock.get_shift_name(), SimClock.SHIFT_EVENING, "Phase 0.5 is EVENING RUSH")

	# Advance to 0.85 -> NIGHT MAINTENANCE
	clock.advance(35.0)
	ctx.assert_eq(clock.get_shift_name(), SimClock.SHIFT_NIGHT, "Phase 0.85 is NIGHT MAINTENANCE")

	# Advance 2 cycles at 2x speed (100 real sec * 2x = 200 sim sec -> wraps cycle 11 -> 12 -> Year 143 Cycle 1)
	clock.set_speed(2.0)
	var completed := clock.advance(100.0)
	ctx.assert_eq(completed, 2, "200 sim seconds completes 2 full cycles")
	ctx.assert_eq(clock.total_cycles, 2, "Total cycles tracks cumulative rollovers")
	ctx.assert_eq(clock.year, 143, "Year rolls over after 12 cycles")
	ctx.assert_eq(clock.cycle_in_year, 1, "Cycle wraps to 1 on new year")

	# Paused clock does not advance
	clock.set_paused(true)
	var phase_before := clock.phase
	var paused_done := clock.advance(500.0)
	ctx.assert_eq(paused_done, 0, "Paused clock completes 0 cycles")
	ctx.assert_approx(clock.phase, phase_before, 0.00001, "Paused clock preserves phase")

	# Serialize / deserialize roundtrip
	var snap := clock.serialize()
	var restored := SimClock.new()
	restored.deserialize(snap)
	ctx.assert_eq(restored.year, clock.year, "Serialized year matches")
	ctx.assert_eq(restored.cycle_in_year, clock.cycle_in_year, "Serialized cycle matches")
	ctx.assert_eq(restored.total_cycles, clock.total_cycles, "Serialized total_cycles matches")
	ctx.assert_approx(restored.phase, clock.phase, 0.00001, "Serialized phase matches")
	ctx.assert_eq(restored.paused, clock.paused, "Serialized pause state matches")
