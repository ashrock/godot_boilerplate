# File: addons/platform_sdk/MockBridge.gd
# DOCU: Answers every call the way the app would, so games run in the editor, in headless tests and in the
# recorder with no app. A sample player, saves kept in memory (or in one local file when `persist_path` is set),
# and switches that make a call fail, never answer, or get cancelled, so tests can cover the unhappy paths.
# Every reply goes through JSON, as the real bridge's do, so numbers come back as floats here too.
# Last Updated At: 2026-11-11
# @author Tenkai
class_name MockBridge
extends PlatformBridge

const SDK_HOST: String = "mock-1"

var player: Dictionary = {"id": "sample-player", "display_name": "Sample Player", "age_band": "adult"}
var locale: String = "en"
var safe_area: Dictionary = {"top": 0, "bottom": 0, "left": 0, "right": 0}
var consent: bool = true           # false: getPlayer() is refused (NOT_ALLOWED)
var purchase_cancelled: bool = false
var share_cancelled: bool = false
var fail_next: Dictionary = {}     # call type -> error code, used once
var silent: Array[String] = []     # call types that never get a reply (timeout tests)
var persist_path: String = ""      # set: saves are kept in this JSON file between runs

var saves: Dictionary = {}         # slot -> data
var scores: Dictionary = {}        # board -> Array of values
var sent: Array[Dictionary] = []   # every call the game sent, oldest first
var tracked: Array[Dictionary] = []  # every track() call: {event, props}
var exit_result: Variant = null    # what exit() handed over, once called

# DOCU: Make a mock bridge
# @param saves_file: String - a user:// JSON file to keep saves in; "" keeps them in memory only
# Last Updated At: 2026-11-11
# @author Tenkai
func _init(saves_file: String = "") -> void:
	persist_path = saves_file
	if persist_path != "" and FileAccess.file_exists(persist_path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(persist_path))
		saves = data if data is Dictionary else {}

# DOCU: Answer one call like the app would
# @param message: Dictionary - a call
# Last Updated At: 2026-11-11
# @author Tenkai
func send(message: Dictionary) -> void:
	sent.append(message)
	if message.type in silent:
		return
	var reply := _answer(message)
	if not reply.is_empty():
		received.emit(JSON.parse_string(JSON.stringify(reply)))

# DOCU: Send an app event to the game, as if the app went to the background or the back button was pressed
# @param type: String - one of PlatformEnvelope.EVENTS
# Last Updated At: 2026-11-11
# @author Tenkai
func sendEvent(type: String) -> void:
	received.emit(PlatformEnvelope.makeEvent(type))

# ==================== PRIVATE HELPERS ====================
func _answer(m: Dictionary) -> Dictionary:
	var id: String = m.id
	var type: String = m.type
	var p: Dictionary = m.payload
	if fail_next.has(type):
		var code: String = fail_next[type]
		fail_next.erase(type)
		return PlatformEnvelope.errorReply(id, type, code, "mock: failed on purpose")
	match type:
		"init":
			return PlatformEnvelope.okReply(id, type, {"player_id": player.id, "locale": locale, "safe_area": safe_area, "host": SDK_HOST})
		"getPlayer":
			if not consent:
				return PlatformEnvelope.errorReply(id, type, "NOT_ALLOWED", "mock: the player said no")
			return PlatformEnvelope.okReply(id, type, player)
		"save":
			saves[p.slot] = p.data
			_persist()
			return PlatformEnvelope.okReply(id, type, {})
		"load":
			return PlatformEnvelope.okReply(id, type, {"data": saves.get(p.slot, {})})
		"submitScore":
			var board: Array = scores.get(p.board, [])
			board.append(p.value)
			scores[p.board] = board
			return PlatformEnvelope.okReply(id, type, {"rank": board.filter(func(v): return v > p.value).size() + 1})
		"purchase":
			if purchase_cancelled:
				return PlatformEnvelope.errorReply(id, type, "CANCELLED", "mock: the player closed the store sheet")
			return PlatformEnvelope.okReply(id, type, {"sku": p.sku, "granted": true})
		"share":
			return PlatformEnvelope.okReply(id, type, {"shared": not share_cancelled})
		"track":
			tracked.append({"event": p.event, "props": p.props})
			return {}  # fire and forget: the app doesn't answer
		"exit":
			exit_result = p.result
			return {}
	return PlatformEnvelope.errorReply(id, type, "UNSUPPORTED", "mock: no such call")

func _persist() -> void:
	if persist_path == "":
		return
	var file := FileAccess.open(persist_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(saves))
