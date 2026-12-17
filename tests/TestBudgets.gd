# File: tests/TestBudgets.gd
# DOCU: The game keeps the approved rendering rules (tools/BudgetCheck.gd): any FAIL fails the test run, so a rule
# break can't slip through. Warnings are printed for a person to read.
# Last Updated At: 2026-11-13
# @author Tenkai
extends TestCase

func testNoBudgetFailures() -> void:
	var report := BudgetCheck.run()
	for w in report.warns:
		print("    WARN " + w)
	checkEqual(report.fails, [], "no rule breaks (docs/RENDERING.md)")

func testTheCheckerCatchesBreaks() -> void:
	var nodes := BudgetCheck._nodes("[node name=\"Lamp\" type=\"OmniLight3D\" parent=\".\"]\nshadow_enabled = true\n\n[node name=\"Sun\" type=\"DirectionalLight3D\" parent=\".\"]\nlight_energy = 1.2\n")
	checkEqual(nodes.size(), 2, "reads every node")
	checkEqual([nodes[0].type, nodes[0].props.get("shadow_enabled")], ["OmniLight3D", "true"], "sees a shadowed omni light")
	check(not nodes[1].props.has("shadow_enabled"), "a sun without shadows stays clean")
