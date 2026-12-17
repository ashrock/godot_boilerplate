# File: tests/TestCatchGame.gd
# DOCU: The starter game's rules: same seed same game, taps take HP, a catch scores and respawns, the round ends
# Last Updated At: 2026-11-13
# @author EMPANADA
extends TestCase

func testSameSeedSameGame() -> void:
	var a := CatchGame.new(42)
	var b := CatchGame.new(42)
	for i in 20:
		checkEqual(a.step(), b.step(), "tick %d matches" % i)

func testTapsCatchAndRespawn() -> void:
	var game := CatchGame.new(7)
	var hit := game.tap(3)
	checkEqual(hit, [{"type": "hit", "id": 3, "hp": CatchGame.HP - 1}], "a tap takes one HP")
	var caught := game.tap(3)
	checkEqual(caught.size(), 3, "the last HP: hit, caught, spawn")
	checkEqual(caught[1], {"type": "caught", "id": 3, "score": 1}, "the catch scores")
	checkEqual(game.critters[3].hp, CatchGame.HP, "a fresh critter takes its place")
	checkEqual(game.tap(99), [], "a tap on no critter does nothing")

func testCommandGoesThroughTheDispatcher() -> void:
	var game := CatchGame.new(1)
	var dispatcher := CommandDispatcher.new()
	var tap := TapCommand.new(game, 0)
	check(dispatcher.run(tap), "the dispatcher runs it")
	checkEqual(tap.events.size(), 1, "the rules' events come back on the command")
	checkEqual(dispatcher.history, [&"tap"], "the dispatcher logged it")

func testAutoPlayer() -> void:
	var game := CatchGame.new(5)
	var bot := AutoPlayer.new()
	checkEqual(bot.tick(0.5, game), -1, "waits a beat before the first tap")
	var first := bot.tick(0.6, game)
	check(first >= 0 and first < CatchGame.CRITTERS, "then picks a critter")
	checkEqual(bot.tick(0.1, game), -1, "and waits EVERY seconds between taps")
	game.tap(first)
	checkEqual(bot.pick(game), first, "it finishes a hurt critter first")
	for i in CatchGame.ROUND_TICKS:
		game.step()
	checkEqual(bot.tick(1.0, game), -1, "no taps once the round is over")

func testRoundEnds() -> void:
	var game := CatchGame.new(3)
	var last: Array[Dictionary] = []
	for i in CatchGame.ROUND_TICKS:
		last = game.step()
	check(game.isOver(), "over after ROUND_TICKS")
	checkEqual(last.back(), {"type": "over", "score": 0}, "the last tick says so")
	checkEqual(game.step(), [], "nothing moves after the end")
	checkEqual(game.tap(0), [], "no taps after the end")
