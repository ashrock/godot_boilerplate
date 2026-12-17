# File: scripts/view/EventEffects.gd
# DOCU: Loads every view handler (EventEffect) in the given folders and picks the one for an event: its keyed
# handler if there is one, else its type's. A new effect is a new file. From Tenkai Clash (handoff section 7),
# with the card-game icon pop taken out.
# Last Updated At: 2026-11-11
# @author Tenkai
class_name EventEffects
extends RefCounted

const QUIET_DWELL: float = 0.06  # events with no handler pass almost at once

var _by_type: Dictionary = {}  # event type -> EventEffect
var _by_key: Dictionary = {}   # "type:key" -> EventEffect

# DOCU: Load the handlers in some folders
# @param dirs: Array[String] - res:// folders ending in "/"
# Last Updated At: 2026-11-11
# @author Tenkai
func _init(dirs: Array[String]) -> void:
	for dir in dirs:
		# list_directory also sees exported (remapped) scripts
		for file in ResourceLoader.list_directory(dir):
			if not file.ends_with(".gd"):
				continue
			var effect: EventEffect = load(dir + file).new()
			var keyed := effect.key != &""
			var table: Dictionary = _by_key if keyed else _by_type
			var slot := "%s:%s" % [effect.event_type, effect.key] if keyed else effect.event_type
			if table.has(slot):
				push_error("EventEffects: %s is a second handler for %s" % [dir + file, slot])
				continue
			table[slot] = effect

# DOCU: Play an event's effect
# @param view: Node - the screen replaying the log
# @param e: Dictionary - the event, with "type" and maybe "key"
# @return: float - seconds to linger before the next event
# Last Updated At: 2026-11-11
# @author Tenkai
func play(view: Node, e: Dictionary) -> float:
	var effect: EventEffect = _by_key.get("%s:%s" % [e.type, e.get("key", "")], _by_type.get(e.type))
	return effect.play(view, e) if effect else QUIET_DWELL
