extends SceneTree
## Headless test runner for SILO v2.
## Usage: godot --headless -s tools/test_runner.gd [-- <filter>]

const TEST_DIRS: Array[String] = [
	"res://tests/unit",
	"res://tests/simulation",
]

var _total_passed: int = 0
var _total_failed: int = 0
var _suites_run: int = 0
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0].to_lower()

	var test_files: Array[String] = []
	for dir_path in TEST_DIRS:
		_collect_tests(dir_path, test_files)
	test_files.sort()

	print("============================================================")
	print("SILO v2 Headless Test Runner")
	print("============================================================")

	for script_path in test_files:
		if not filter.is_empty() and script_path.to_lower().find(filter) == -1:
			continue
		_run_suite(script_path)

	print("------------------------------------------------------------")
	print("Suites: %d | Passed: %d | Failed: %d" % [_suites_run, _total_passed, _total_failed])
	if not _failures.is_empty():
		print("Failures:")
		for msg in _failures:
			print("  - %s" % msg)
	print("============================================================")

	quit(0 if _total_failed == 0 and _suites_run > 0 else 1)


func _collect_tests(dir_path: String, out_files: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.begins_with("test_") and fname.ends_with(".gd"):
			out_files.append(dir_path.path_join(fname))
		fname = dir.get_next()
	dir.list_dir_end()


func _run_suite(script_path: String) -> void:
	var script: Variant = load(script_path)
	if script == null or not (script is GDScript) or not (script as GDScript).can_instantiate():
		_total_failed += 1
		_failures.append("Failed to load/compile test script: %s" % script_path)
		return

	var instance: Variant = (script as GDScript).new()
	if instance == null:
		_total_failed += 1
		_failures.append("Failed to instantiate test script: %s" % script_path)
		return

	_suites_run += 1
	var ctx := TestContext.new(script_path)
	if instance.has_method("run_tests"):
		instance.run_tests(ctx)
	else:
		ctx.fail("Missing run_tests(ctx) entrypoint")

	_total_passed += ctx.passed
	_total_failed += ctx.failed
	for err in ctx.errors:
		_failures.append("%s :: %s" % [script_path.get_file(), err])

	var status := "PASS" if ctx.failed == 0 else "FAIL"
	print("[%s] %s (%d passed, %d failed)" % [status, script_path.get_file(), ctx.passed, ctx.failed])


class TestContext extends RefCounted:
	var suite_name: String = ""
	var passed: int = 0
	var failed: int = 0
	var errors: Array[String] = []

	func _init(name_str: String) -> void:
		suite_name = name_str

	func assert_true(cond: bool, msg: String) -> void:
		if cond:
			passed += 1
		else:
			failed += 1
			errors.append(msg)

	func assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
		if actual == expected:
			passed += 1
		else:
			failed += 1
			errors.append("%s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])

	func assert_approx(actual: float, expected: float, eps: float, msg: String) -> void:
		if absf(actual - expected) <= eps:
			passed += 1
		else:
			failed += 1
			errors.append("%s (expected=%f±%f, actual=%f)" % [msg, expected, eps, actual])

	func fail(msg: String) -> void:
		failed += 1
		errors.append(msg)
