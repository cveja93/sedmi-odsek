extends SceneTree
## Minimal test runner (no addons). Runs every res://tests/test_*.gd.
##   godot --headless --path . -s res://tests/framework/run_tests.gd
##   godot --headless --path . -s res://tests/framework/run_tests.gd -- conditions   (only files matching)
## Exit code 0 = all passed, 1 = failures.

const TESTS_DIR: String = "res://tests/"


func _initialize() -> void:
	# Run deferred so every autoload has finished _ready() first.
	_run.call_deferred()


func _run() -> void:
	var filter: String = ""
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		filter = args[0]
	var files: PackedStringArray = DirAccess.get_files_at(TESTS_DIR)
	files.sort()
	var total: int = 0
	var failed: int = 0
	for file_name: String in files:
		if not (file_name.begins_with("test_") and file_name.ends_with(".gd")):
			continue
		if not filter.is_empty() and not file_name.contains(filter):
			continue
		var script: GDScript = load(TESTS_DIR + file_name)
		if script == null:
			print("FAIL  %s: could not load (parse error?)" % file_name)
			failed += 1
			continue
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			var test: TestCase = script.new()
			test.before_each()
			test.call(method_name)
			test.after_each()
			total += 1
			if test.failures.is_empty():
				print("ok    %s :: %s" % [file_name, method_name])
			else:
				failed += 1
				print("FAIL  %s :: %s" % [file_name, method_name])
				for failure: String in test.failures:
					print("        " + failure)
	print("\n%d tests, %d failed" % [total, failed])
	quit(1 if failed > 0 else 0)
