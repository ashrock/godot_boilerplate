# File: scripts/game/commands/PlayerCommand.gd
# DOCU: Base of every player action: one class per action, run through CommandDispatcher.
# A command only executes; there is no undo (a game replays from its seed and choices instead).
# `action` is the name ActionGate allows or blocks it by. From Tenkai Clash (handoff section 8).
# Last Updated At: 2026-11-11
# @author Tenkai
class_name PlayerCommand
extends RefCounted

var action: StringName

# DOCU: Do the action
# Last Updated At: 2026-10-31
# @author Tenkai
func execute() -> void:
	pass
