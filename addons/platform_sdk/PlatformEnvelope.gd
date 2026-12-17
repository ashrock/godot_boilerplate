# File: addons/platform_sdk/PlatformEnvelope.gd
# DOCU: Builds and checks the messages between a game and the EMPANADA app (platform plan, "Bridge protocol").
# A call:   {v, id, type, payload}
# A reply:  {v, id, type, ok: true, payload} or {v, id, type, ok: false, error: {code, message}}
# An event: {v, type} from the app, with no id (paused, resumed, back_requested)
# Pure code, no nodes: tested headless like a game's rules. The same sample messages in contract/ are read by
# the app's tests, so the two halves can't drift apart.
# Last Updated At: 2026-11-11
# @author Tenkai
class_name PlatformEnvelope
extends RefCounted

const VERSION: int = 1
const CALLS: Array[String] = ["init", "getPlayer", "save", "load", "submitScore", "purchase", "share", "track", "exit"]
const EVENTS: Array[String] = ["paused", "resumed", "back_requested"]
const ERROR_CODES: Array[String] = ["TIMEOUT", "NOT_ALLOWED", "CANCELLED", "OFFLINE", "UNSUPPORTED", "INVALID", "INTERNAL"]

# DOCU: A call from the game
# @param id: String - unique for this session
# @param type: String - one of CALLS
# @param payload: Dictionary - JSON types only
# @return: Dictionary
# Last Updated At: 2026-11-11
# @author Tenkai
static func makeCall(id: String, type: String, payload: Dictionary) -> Dictionary:
	return {"v": VERSION, "id": id, "type": type, "payload": payload}

# DOCU: A successful reply (the app's side; the mock bridge uses it)
# @return: Dictionary
# Last Updated At: 2026-11-11
# @author Tenkai
static func okReply(id: String, type: String, payload: Dictionary) -> Dictionary:
	return {"v": VERSION, "id": id, "type": type, "ok": true, "payload": payload}

# DOCU: A failed reply
# @param code: String - one of ERROR_CODES
# @param message: String - for logs, never shown to players as is
# @return: Dictionary
# Last Updated At: 2026-11-11
# @author Tenkai
static func errorReply(id: String, type: String, code: String, message: String) -> Dictionary:
	return {"v": VERSION, "id": id, "type": type, "ok": false, "error": {"code": code, "message": message}}

# DOCU: An event from the app
# @param type: String - one of EVENTS
# @return: Dictionary
# Last Updated At: 2026-11-11
# @author Tenkai
static func makeEvent(type: String) -> Dictionary:
	return {"v": VERSION, "type": type}

# DOCU: What is wrong with a message, or "" when it is a valid call, reply or event
# @param m: Variant - a message as parsed from JSON (numbers may be floats)
# @return: String
# Last Updated At: 2026-11-11
# @author Tenkai
static func problem(m: Variant) -> String:
	if not m is Dictionary:
		return "not an object"
	if not (m.get("v") is int or m.get("v") is float) or int(m.v) != VERSION:
		return "v is not %d" % VERSION
	if not m.get("type") is String:
		return "no type"
	if not m.has("id"):
		return "" if m.type in EVENTS else "unknown event %s" % m.type
	if not m.id is String or m.id == "":
		return "id is not a string"
	if not m.type in CALLS:
		return "unknown call %s" % m.type
	if not m.has("ok"):
		return "" if m.get("payload") is Dictionary else "a call needs a payload object"
	if not m.ok is bool:
		return "ok is not true or false"
	if m.ok:
		return "" if m.get("payload") is Dictionary else "a reply needs a payload object"
	var error = m.get("error")
	if not error is Dictionary or not error.get("code") in ERROR_CODES or not error.get("message") is String:
		return "a failed reply needs error {code, message}"
	return ""

# DOCU: Parse a message the app sent as JSON text
# @param text: String
# @return: Dictionary - empty when the text isn't a JSON object
# Last Updated At: 2026-11-11
# @author Tenkai
static func fromJson(text: String) -> Dictionary:
	var parsed = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}
