# File: scripts/game/AutoPlayer.gd
# DOCU: Autoplay: a bot that plays the game by itself, so recordings, desktop and phone runs (and an AI assistant
# checking its own work) see the whole game, effects included, without a person. Turn it on with `-- --autoplay` on
# the command line, or `?autoplay=1` on the web page. Each frame the screen asks tick() whether to tap and which
# critter; the screen then taps that critter's spot on screen the way a finger does (an input event), so picking,
# commands, rules and effects all run. Rounds restart by themselves after NEXT_ROUND seconds.
# Every game keeps one: change pick() for your game, keep the rest.
#   var bot: AutoPlayer = AutoPlayer.new() if AutoPlayer.wanted() else null
#   if bot: var id := bot.tick(delta, game)        # >= 0: tap critter id now
# Last Updated At: 2026-11-13
# @author EMPANADA
class_name AutoPlayer
extends RefCounted

const EVERY: float = 0.35                # seconds between taps
const NEXT_ROUND: float = 3.0            # seconds on the results before the next round

var _wait: float = 1.0                   # a beat before the first tap
var _turn: int = 0

# DOCU: Was autoplay asked for? (`-- --autoplay` on the command line, or `?autoplay=1` on the web page)
static func wanted() -> bool:
	if "--autoplay" in OS.get_cmdline_user_args():
		return true
	return OS.has_feature("web") and str(JavaScriptBridge.get_interface("location").search).contains("autoplay=1")

# DOCU: Call every frame
# @return: int - the critter to tap now, or -1
# Last Updated At: 2026-11-13
# @author EMPANADA
func tick(delta: float, game: CatchGame) -> int:
	_wait -= delta
	if _wait > 0.0 or game == null or game.isOver():
		return -1
	_wait = EVERY
	return pick(game)

# DOCU: Which critter to tap: finish a hurt one first, else the next in turn
func pick(game: CatchGame) -> int:
	for c in game.critters:
		if c.hp < CatchGame.HP:
			return c.id
	_turn += 1
	return _turn % game.critters.size()
