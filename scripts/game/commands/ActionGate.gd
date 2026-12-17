# File: scripts/game/commands/ActionGate.gd
# DOCU: Allows or blocks player actions by name (a PlayerCommand's `action`, e.g. back, pause, speed, exit).
# Everything is allowed until blocked. CommandDispatcher asks it before running a command; screens grey out
# blocked buttons when `changed` fires. Tutorials and scenarios set it; nothing else does.
# From Tenkai Clash (handoff section 8).
# Last Updated At: 2026-11-11
# @author Tenkai
class_name ActionGate
extends RefCounted

signal changed

var _blocked: Dictionary = {}  # action -> true

# DOCU: Whether an action may run
# @param action: StringName - a PlayerCommand's action
# @return: bool
# Last Updated At: 2026-10-31
# @author Tenkai
func isAllowed(action: StringName) -> bool:
	return not _blocked.has(action)

# DOCU: Block actions until they are allowed again
# @param actions: Array[StringName]
# Last Updated At: 2026-10-31
# @author Tenkai
func block(actions: Array[StringName]) -> void:
	for action in actions:
		_blocked[action] = true
	changed.emit()

# DOCU: Block exactly these actions and allow every other (a scenario's blocked_at_start)
# @param actions: Array[StringName]
# Last Updated At: 2026-10-31
# @author Tenkai
func reset(actions: Array[StringName]) -> void:
	_blocked.clear()
	block(actions)

# DOCU: Allow actions again
# @param actions: Array[StringName]
# Last Updated At: 2026-10-31
# @author Tenkai
func allow(actions: Array[StringName]) -> void:
	for action in actions:
		_blocked.erase(action)
	changed.emit()
