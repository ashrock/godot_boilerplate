# File: scripts/game/commands/ExitCommand.gd
# DOCU: Leave the game and go back to the app's game list, with a result (score, level reached...). The one way a
# game ends inside the app: the Home button and the last Back both send it.
# Last Updated At: 2026-11-11
# @author Tenkai
class_name ExitCommand
extends PlayerCommand

var result: Dictionary

# DOCU: Make the command
# @param game_result: Dictionary - JSON types only; handed to the app
# Last Updated At: 2026-11-11
# @author Tenkai
func _init(game_result: Dictionary = {}) -> void:
	action = &"exit"
	result = game_result

# DOCU: Hand the result to the app and leave
# Last Updated At: 2026-11-11
# @author Tenkai
func execute() -> void:
	Platform.exit(result)
