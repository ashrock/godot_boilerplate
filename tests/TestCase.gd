# File: tests/TestCase.gd
# DOCU: Base class for tests run by tests/RunTests.gd. Methods named test* are run in order.
# Last Updated At: 2026-10-27
# @author Tenkai
class_name TestCase
extends RefCounted

const GOLDEN_DIR: String = "res://tests/golden/"

var failures: Array[String] = []
var tree: SceneTree  # set by RunTests, for tests that add nodes (the Platform SDK) or wait for frames

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func checkEqual(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		failures.append("%s: got %s, expected %s" % [message, actual, expected])

# Parsed JSON from tests/golden/ (reference results a game's rules must keep reproducing).
# JSON numbers come back as floats; whole numbers are turned back into ints.
func golden(file_name: String) -> Variant:
	return _ints(JSON.parse_string(FileAccess.get_file_as_string(GOLDEN_DIR + file_name)))

func _ints(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			return int(value) if value == floorf(value) else value
		TYPE_ARRAY:
			return value.map(_ints)
		TYPE_DICTIONARY:
			var out := {}
			for key in value:
				out[key] = _ints(value[key])
			return out
	return value
