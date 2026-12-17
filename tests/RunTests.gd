# File: tests/RunTests.gd
# DOCU: Runs every tests/Test*.gd and exits with 1 if any test fails. A test method may await (the Platform SDK's
# calls do), so each one is awaited before the next starts. From Tenkai Clash (handoff section 13).
# Run: godot --headless --path . -s tests/RunTests.gd
# Last Updated At: 2026-11-11
# @author Tenkai
extends SceneTree

const TESTS_DIR: String = "res://tests/"
const MAX_REPORTED: int = 5

func _initialize() -> void:
	_runAll.call_deferred()  # after the root is ready, so tests can add nodes to it

func _runAll() -> void:
	var passed := 0
	var failed := 0
	for file in ResourceLoader.list_directory(TESTS_DIR):
		if not file.begins_with("Test") or not file.ends_with(".gd") or file == "TestCase.gd":
			continue
		# A script that fails to compile would otherwise crash the runner before quit(), leaving Godot running
		var script: GDScript = load(TESTS_DIR + file)
		if script == null or not script.can_instantiate():
			failed += 1
			print("FAIL %s (script does not compile)" % file)
			continue
		var suite: TestCase = script.new()
		suite.tree = self
		for method in suite.get_method_list():
			if not method.name.begins_with("test"):
				continue
			suite.failures.clear()
			await Callable(suite, method.name).call()
			var label := "%s.%s" % [file.get_basename(), method.name]
			if suite.failures.is_empty():
				passed += 1
				print("PASS " + label)
			else:
				failed += 1
				print("FAIL %s (%d problems)" % [label, suite.failures.size()])
				for message in suite.failures.slice(0, MAX_REPORTED):
					print("    " + message)
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
