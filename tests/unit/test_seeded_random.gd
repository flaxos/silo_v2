extends RefCounted
## Unit tests for SeededRandom determinism and state save/restore.


func run_tests(ctx: Variant) -> void:
	var rng_a := SeededRandom.new(4242)
	var rng_b := SeededRandom.new(4242)
	var rng_c := SeededRandom.new(9999)

	var seq_a: Array[int] = []
	var seq_b: Array[int] = []
	var seq_c: Array[int] = []

	for _i in range(25):
		seq_a.append(rng_a.next_int())
		seq_b.append(rng_b.next_int())
		seq_c.append(rng_c.next_int())

	ctx.assert_eq(seq_a, seq_b, "Identical seeds must produce bit-identical integer sequences")
	ctx.assert_true(seq_a != seq_c, "Different seeds must produce distinct sequences")

	var saved_state := rng_a.get_state()
	var after_a: Array[float] = [rng_a.next_float(), rng_a.range_float(-10.0, 10.0), rng_a.next_float()]
	rng_a.set_state(saved_state)
	var replay_a: Array[float] = [rng_a.next_float(), rng_a.range_float(-10.0, 10.0), rng_a.next_float()]
	ctx.assert_eq(after_a, replay_a, "Restoring RNG state must replay exact float stream")

	var picked: Variant = rng_b.pick(["alpha", "beta", "gamma"])
	ctx.assert_true(picked in ["alpha", "beta", "gamma"], "pick() selects valid item")
	ctx.assert_eq(rng_b.pick([]), null, "pick() on empty array returns null")
