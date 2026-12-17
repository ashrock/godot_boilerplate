# File: scripts/game/commands/TapCommand.gd
# DOCU: The player tapped a critter. Screens send taps here through CommandDispatcher instead of changing the game
# themselves, so one place sees (and can block) every action. The rules' events come back in `events`.
# Last Updated At: 2026-11-13
# @author EMPANADA
class_name TapCommand
extends PlayerCommand

var game: CatchGame
var critter: int
var events: Array[Dictionary] = []

# DOCU: Make the command
# @param catch_game: CatchGame - the rules to act on
# @param critter_id: int - which critter was tapped
# Last Updated At: 2026-11-13
# @author EMPANADA
func _init(catch_game: CatchGame, critter_id: int) -> void:
	action = &"tap"
	game = catch_game
	critter = critter_id

# DOCU: Tap the critter; the rules' events go to `events`
# Last Updated At: 2026-11-13
# @author EMPANADA
func execute() -> void:
	events = game.tap(critter)
