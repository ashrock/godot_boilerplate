# File: scripts/game/rules/Rule.gd
# DOCU: Base of every rule script: one ability, status effect, item, enemy behaviour or level modifier per file.
# RuleLoader loads a folder of them, groups them by hook and sorts each hook by `order`, so changing a number
# changes results. A rule holds no game state: the simulation and the moment come in on every call, so one
# instance serves every run. From Tenkai Clash's KeywordRule (handoff section 7).
# Last Updated At: 2026-11-11
# @author Tenkai
class_name Rule
extends RefCounted

var key: StringName          # the id content data names this rule by; &"" = always on
var hook: StringName         # when it runs: one of the loader's hooks
var order: int = 0           # its place inside the hook; two rules on one hook never share a number
var whose: String = "unit"   # which context entry must have `key` for the rule to run

# DOCU: The rule, on an event hook. RuleLoader calls it only when ctx[whose] has the key.
# @param _sim: RefCounted - the game's simulation
# @param _ctx: Dictionary - the hook's context
# @param _x: int - the key's value on ctx[whose] (1 when it has no value)
# Last Updated At: 2026-11-11
# @author Tenkai
func run(_sim: RefCounted, _ctx: Dictionary, _x: int) -> void:
	pass

# DOCU: The rule, on a value hook: what it adds. Called for every context, so the rule checks the key itself.
# @return: int - the amount to add, 0 when it does not apply
# Last Updated At: 2026-11-11
# @author Tenkai
func amount(_sim: RefCounted, _ctx: Dictionary) -> int:
	return 0
