class_name TestCase
extends RefCounted
## Base class for tests. Every method named test_* is a test.
## before_each()/after_each() run around each test.
## Run all tests:  godot --headless --path . -s res://tests/framework/run_tests.gd

var failures: Array[String] = []


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func fail(message: String) -> void:
	var stack: Array[Dictionary] = get_stack()
	var line: String = ""
	# Find the first frame inside the test file (skip the assert helpers).
	for frame: Dictionary in stack:
		if str(frame.get("source", "")) != "res://tests/framework/test_case.gd":
			line = "%s:%d" % [str(frame["source"]).get_file(), int(frame["line"])]
			break
	failures.append("%s  %s" % [line, message])


func assert_true(condition: bool, message: String = "expected true") -> void:
	if not condition:
		fail(message)


func assert_false(condition: bool, message: String = "expected false") -> void:
	if condition:
		fail(message)


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		fail("expected %s, got %s  %s" % [var_to_str(expected), var_to_str(actual), message])


func assert_has(container: Variant, item: Variant, message: String = "") -> void:
	if not (container is Array or container is Dictionary) or not container.has(item):
		fail("%s does not contain %s  %s" % [var_to_str(container), var_to_str(item), message])


func assert_not_has(container: Variant, item: Variant, message: String = "") -> void:
	if (container is Array or container is Dictionary) and container.has(item):
		fail("%s should not contain %s  %s" % [var_to_str(container), var_to_str(item), message])
