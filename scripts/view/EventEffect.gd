# File: scripts/view/EventEffect.gd
# DOCU: Base of every view handler: one event type's animation and sound, or one keyed variant of it (a handler
# that sets `key` wins over its type's plain handler). EventEffects loads them. Handlers only draw and play
# sounds; the game's state always comes from the event, never from here. From Tenkai Clash (handoff section 7).
# Last Updated At: 2026-11-11
# @author Tenkai
class_name EventEffect
extends RefCounted

var event_type: String          # the event's type, e.g. "damage"
var key: StringName = &""       # set: only events of that type whose "key" field is this

# DOCU: Start the event's animation and sound
# @param _view: Node - the screen replaying the event log
# @param _e: Dictionary - the event
# @return: float - seconds to linger before the next event
# Last Updated At: 2026-11-11
# @author Tenkai
func play(_view: Node, _e: Dictionary) -> float:
	return EventEffects.QUIET_DWELL
