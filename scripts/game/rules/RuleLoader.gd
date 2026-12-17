# File: scripts/game/rules/RuleLoader.gd
# DOCU: Loads every Rule script in the given folders once and runs them by hook. A new rule is a new file; this
# file and the game's turn loop never change for it. Inside a hook, rules run in their `order`. Two rules on one
# hook with the same number would make the order depend on file names, so loading refuses the second and records
# an error. From Tenkai Clash's BattleKeywords (handoff section 7), with the card-game parts taken out.
# A context entry named by a rule's `whose` must answer kw(key) -> int (0 = doesn't have it).
# Last Updated At: 2026-11-11
# @author Tenkai
class_name RuleLoader
extends RefCounted

var _hooks: Dictionary = {}  # hook -> Array[Rule], sorted by order
var _errors: PackedStringArray = []

# DOCU: Load the rules in some folders
# @param hooks: Array[StringName] - every hook the game has; a rule on any other hook is refused
# @param dirs: Array[String] - res:// folders ending in "/"
# Last Updated At: 2026-11-11
# @author Tenkai
func _init(hooks: Array[StringName], dirs: Array[String]) -> void:
	for hook in hooks:
		_hooks[hook] = []
	for dir in dirs:
		_addFolder(dir)

# DOCU: Run a hook's rules, in order, for the ones whose key ctx[whose] has
# @param sim: RefCounted - the game's simulation
# @param hook: StringName - one of the hooks given to the loader
# @param ctx: Dictionary - the hook's context
# Last Updated At: 2026-11-11
# @author Tenkai
func run(sim: RefCounted, hook: StringName, ctx: Dictionary) -> void:
	for rule in _hooks.get(hook, []):
		var x := _valueFor(rule, ctx)
		if x:
			rule.run(sim, ctx, x)

# DOCU: Add up a value hook: every rule's amount()
# @return: int
# Last Updated At: 2026-11-11
# @author Tenkai
func total(sim: RefCounted, hook: StringName, ctx: Dictionary) -> int:
	var sum := 0
	for rule in _hooks.get(hook, []):
		sum += rule.amount(sim, ctx)
	return sum

# DOCU: The rules on a hook, in the order they run
# @return: Array - of Rule
# Last Updated At: 2026-11-11
# @author Tenkai
func rulesFor(hook: StringName) -> Array:
	return _hooks.get(hook, [])

# DOCU: Problems found while loading (unknown hook, a shared order number, a script that isn't a Rule)
# @return: PackedStringArray - empty when every script loaded
# Last Updated At: 2026-11-11
# @author Tenkai
func loadErrors() -> PackedStringArray:
	return _errors

# ==================== PRIVATE HELPERS ====================
func _valueFor(rule: Rule, ctx: Dictionary) -> int:
	return 1 if rule.key == &"" else ctx[rule.whose].kw(rule.key)

# list_directory also sees exported (remapped) scripts. Sorted, so load order never depends on the file system.
func _addFolder(dir: String) -> void:
	var files := Array(ResourceLoader.list_directory(dir))
	files.sort()
	for file in files:
		if not file.ends_with(".gd"):
			continue
		var script: GDScript = load(dir + file)
		var item: Object = script.new() if script and script.can_instantiate() else null
		if item is Rule:
			_addRule(item, dir + file)
		else:
			_fail("%s is not a Rule" % (dir + file))

func _addRule(rule: Rule, path: String) -> void:
	if not _hooks.has(rule.hook):
		_fail("%s: unknown hook %s" % [path, rule.hook])
		return
	var rules: Array = _hooks[rule.hook]
	for other in rules:
		if other.order == rule.order:
			_fail("%s: order %d on %s is taken by %s" % [path, rule.order, rule.hook, other.key])
			return
	rules.append(rule)
	rules.sort_custom(func(a: Rule, b: Rule) -> bool: return a.order < b.order)

func _fail(message: String) -> void:
	_errors.append(message)
	push_error("RuleLoader: " + message)
