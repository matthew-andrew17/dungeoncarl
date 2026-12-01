class_name TestCase
extends RefCounted
## Minimal test base: methods named test_* are run by tests/run_tests.gd.

var failures: PackedStringArray = []
var current_test: String = ""


func assert_true(condition: bool, message: String = "") -> void:
	if not condition:
		_fail("expected true. %s" % message)


func assert_false(condition: bool, message: String = "") -> void:
	if condition:
		_fail("expected false. %s" % message)


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		_fail("expected %s, got %s. %s" % [var_to_str(expected), var_to_str(actual), message])


func assert_almost(actual: float, expected: float, epsilon: float = 0.0001, message: String = "") -> void:
	if absf(actual - expected) > epsilon:
		_fail("expected %f ± %f, got %f. %s" % [expected, epsilon, actual, message])


func _fail(text: String) -> void:
	failures.append("%s: %s" % [current_test, text])
