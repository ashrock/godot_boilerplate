# File: scripts/game/commands/CommandDispatcher.gd
# DOCU: Runs every player command that the gate allows, and logs it. Screens send their buttons' commands
# here instead of acting themselves, so one place sees and gates every action.
# Last Updated At: 2026-10-31
# @author Tenkai
class_name CommandDispatcher
extends RefCounted

var gate: ActionGate  # null = every action allowed
var history: Array[StringName] = []  # every action run, oldest first (blocked ones are not)

# DOCU: Execute a command and log it, unless the gate blocks its action
# @param command: PlayerCommand
# @return: bool - false when the gate blocked it
# Last Updated At: 2026-10-31
# @author Tenkai
func run(command: PlayerCommand) -> bool:
	if gate and not gate.isAllowed(command.action):
		return false
	history.append(command.action)
	command.execute()
	return true
