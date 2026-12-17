# File: tests/TestPatterns.gd
# DOCU: The patterns copied from Tenkai Clash: the rule loader's order and refusals, the seeded RNG, and the
# command dispatcher with its gate
# Last Updated At: 2026-11-11
# @author Tenkai
extends TestCase

const HOOKS: Array[StringName] = [&"on_turn", &"bonus"]

func testRulesRunInOrderAndClashesAreRefused() -> void:
	var loader := RuleLoader.new(HOOKS, ["res://tests/fixtures/rules/"])
	var sim := FakeSim.new()
	loader.run(sim, &"on_turn", {})
	checkEqual(sim.log, ["first", "second"], "run in order, whatever the file names")
	checkEqual(loader.total(sim, &"bonus", {}), 5, "value hook adds up")
	var errors := loader.loadErrors()
	checkEqual(errors.size(), 2, "two problems: a shared order number and a script that isn't a Rule")
	check(Array(errors).any(func(e): return "order 10" in e), "shared order refused")
	check(Array(errors).any(func(e): return "is not a Rule" in e), "non-rule refused")

func testSeededRngRepeats() -> void:
	var a := Mulberry32.new(42)
	var b := Mulberry32.new(42)
	var first := []
	var second := []
	for i in 20:
		first.append(a.ri(1000))
		second.append(b.ri(1000))
	checkEqual(first, second, "same seed, same numbers")
	check(Mulberry32.new(43).ri(1000000) != Mulberry32.new(42).ri(1000000), "another seed, other numbers")

func testGateBlocksCommands() -> void:
	var dispatcher := CommandDispatcher.new()
	dispatcher.gate = ActionGate.new()
	dispatcher.gate.block([&"exit"])
	var command := PlayerCommand.new()
	command.action = &"exit"
	check(not dispatcher.run(command), "blocked")
	dispatcher.gate.allow([&"exit"])
	check(dispatcher.run(command), "allowed again")
	checkEqual(dispatcher.history, [&"exit"], "only the run that happened is logged")
