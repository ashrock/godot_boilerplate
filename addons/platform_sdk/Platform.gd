# File: addons/platform_sdk/Platform.gd
# DOCU: The only way a game talks to the EMPANADA app (platform plan, "SDK API v1" and "Platform SDK build plan").
# Loaded at startup as the `Platform` autoload. Every call awaits the app's reply and never throws: a failure returns
# the empty value and leaves the reason in `last_error`. A call gives up after 10 s, except the ones that wait for the
# player to answer a sheet (getPlayer, purchase, share), which wait up to 5 minutes: on the phone, the first share
# timed out while the share sheet was still open (POC, 2026-11-11).
# The first call starts the session (init) by itself, so games never have to order their first calls.
# The game's rules (the pure simulation) never call Platform; screens and managers do.
# In the editor and in tests the bridge is a MockBridge; on a page with platform_host.js it is the WebBridge.
# Last Updated At: 2026-11-11
# @author Tenkai
class_name PlatformSdk
extends Node

signal paused            # the app went to the background: stop timers and sound
signal resumed           # the app is back
signal back_requested    # the phone's back button: run the screen's Back command
signal session_started   # init() finished; `session` is set

const SDK_VERSION: String = "1.0.0"
const SAVE_CAP_BYTES: int = 65536  # 64 KB per slot (decided 2026-11-11)
const MOCK_SAVES: String = "user://platform_mock_saves.json"
const WAITS_FOR_PLAYER: Array[String] = ["getPlayer", "purchase", "share"]  # the app shows a sheet the player answers

var bridge: PlatformBridge         # set with useBridge(); a MockBridge when nothing else is set
var session: PlatformSession       # null until init() succeeds
var last_error: Dictionary = {}    # {code, message} of the last call that failed
var timeout_seconds: float = 10.0          # the plan's 10 s; tests shorten it
var player_timeout_seconds: float = 300.0  # calls in WAITS_FOR_PLAYER: the player may take a while to decide

var _next_id: int = 0
var _pending: Dictionary = {}      # call id -> _Pending
var _starting: bool = false        # init() is on its way

class _Pending:
	signal done
	var reply: Dictionary = {}
	var finished: bool = false

# ==================== LIFECYCLE ====================
func _ready() -> void:
	if bridge == null:
		# On a page with platform_host.js the app (or its desktop test shim) answers; anywhere else, the mock does
		useBridge(WebBridge.new() if WebBridge.isAvailable() else MockBridge.new(MOCK_SAVES))

# ==================== PUBLIC API ====================
# DOCU: Use a bridge (the web bridge in the app; a MockBridge with switches in tests)
# @param new_bridge: PlatformBridge
# Last Updated At: 2026-11-11
# @author Tenkai
func useBridge(new_bridge: PlatformBridge) -> void:
	if bridge and bridge.received.is_connected(_onReceived):
		bridge.received.disconnect(_onReceived)
	bridge = new_bridge
	bridge.received.connect(_onReceived)

# DOCU: Start the session with the app. Called by the first other call if the game doesn't call it first.
# @return: PlatformSession - null when the app refused or didn't answer
# Last Updated At: 2026-11-11
# @author Tenkai
func init() -> PlatformSession:
	if session:
		return session
	if _starting:
		await session_started
		return session
	_starting = true
	var reply := await _send("init", {"sdk": SDK_VERSION})
	session = PlatformSession.fromDict(reply.payload) if reply.ok else null
	_starting = false
	session_started.emit()
	return session

# DOCU: The player's profile; the app asks the player first (Apple 4.7.3)
# @return: PlatformPlayer - null when the player said no (last_error.code "NOT_ALLOWED") or the call failed
# Last Updated At: 2026-11-11
# @author Tenkai
func getPlayer() -> PlatformPlayer:
	var reply := await _call("getPlayer", {})
	return PlatformPlayer.fromDict(reply.payload) if reply.ok else null

# DOCU: Save to the cloud. JSON types only, never Godot resources; at most 64 KB per slot.
# @param slot: String - e.g. "main"
# @param data: Dictionary
# @return: bool - true once the app has it (offline, the app queues it and still says true)
# Last Updated At: 2026-11-11
# @author Tenkai
func save(slot: String, data: Dictionary) -> bool:
	if slot == "":
		return _localFail("INVALID", "save: empty slot name")
	if JSON.stringify(data).to_utf8_buffer().size() > SAVE_CAP_BYTES:
		return _localFail("INVALID", "save: slot %s is over %d bytes" % [slot, SAVE_CAP_BYTES])
	var reply := await _call("save", {"slot": slot, "data": data})
	return reply.ok

# DOCU: Load a cloud save
# @param slot: String
# @return: Dictionary - empty when there is no save yet or the call failed (check last_error)
# Last Updated At: 2026-11-11
# @author Tenkai
func load(slot: String) -> Dictionary:
	var reply := await _call("load", {"slot": slot})
	var data = reply.payload.get("data", {}) if reply.ok else {}
	return data if data is Dictionary else {}

# DOCU: Put a score on a leaderboard
# @param board: String - the board's id, e.g. "high_score"
# @param value: int
# @return: int - the player's rank, from 1; -1 when the call failed
# Last Updated At: 2026-11-11
# @author Tenkai
func submitScore(board: String, value: int) -> int:
	var reply := await _call("submitScore", {"board": board, "value": value})
	return int(reply.payload.get("rank", -1)) if reply.ok else -1

# DOCU: Buy game currency or an item. The app runs In-App Purchase; game currency only, never the cash wallet.
# @param sku: String - the product id
# @return: bool - true when granted; false when cancelled (last_error.code "CANCELLED") or failed
# Last Updated At: 2026-11-11
# @author Tenkai
func purchase(sku: String) -> bool:
	var reply := await _call("purchase", {"sku": sku})
	return reply.ok and reply.payload.get("granted") == true

# DOCU: Open the phone's share sheet with some text, such as a share code
# @param text: String
# @return: bool - true when the player shared it, false when they cancelled or the call failed
# Last Updated At: 2026-11-11
# @author Tenkai
func share(text: String) -> bool:
	var reply := await _call("share", {"text": text})
	return reply.ok and reply.payload.get("shared") == true

# DOCU: Record an analytics event. Fire and forget: never waits, never fails the game.
# @param event: String - e.g. "level_complete"
# @param props: Dictionary - JSON types only, no personal data
# Last Updated At: 2026-11-11
# @author Tenkai
func track(event: String, props: Dictionary = {}) -> void:
	_post("track", {"event": event, "props": props})

# DOCU: Leave the game and go back to the app's game list
# @param result: Dictionary - JSON types only, e.g. {"score": 120}
# Last Updated At: 2026-11-11
# @author Tenkai
func exit(result: Dictionary = {}) -> void:
	_post("exit", {"result": result})

# ==================== PRIVATE HELPERS ====================
# A call that needs the session first
func _call(type: String, payload: Dictionary) -> Dictionary:
	if session == null:
		await init()
	return await _send(type, payload)

func _send(type: String, payload: Dictionary) -> Dictionary:
	_next_id += 1
	var id := str(_next_id)
	var pending := _Pending.new()
	_pending[id] = pending
	if is_inside_tree():
		# process_always and ignore_time_scale: a paused or sped-up game still gives up after 10 real seconds
		var limit := player_timeout_seconds if type in WAITS_FOR_PLAYER else timeout_seconds
		get_tree().create_timer(limit, true, false, true).timeout.connect(
			_finish.bind(id, PlatformEnvelope.errorReply(id, type, "TIMEOUT", "no reply in %s s" % limit)))
	bridge.send(PlatformEnvelope.makeCall(id, type, payload))
	if not pending.finished:  # the mock answers before send() returns
		await pending.done
	if not pending.reply.ok:
		last_error = pending.reply.error
	return pending.reply

# A call the app doesn't answer
func _post(type: String, payload: Dictionary) -> void:
	_next_id += 1
	bridge.send(PlatformEnvelope.makeCall(str(_next_id), type, payload))

func _finish(id: String, reply: Dictionary) -> void:
	var pending: _Pending = _pending.get(id)
	if pending == null:
		return  # answered already (a late reply after a timeout, or the timer after a reply)
	_pending.erase(id)
	pending.reply = reply
	pending.finished = true
	pending.done.emit()

func _onReceived(message: Dictionary) -> void:
	var wrong := PlatformEnvelope.problem(message)
	if wrong != "":
		push_warning("Platform: ignored a message from the app: " + wrong)
		return
	if message.has("id"):
		_finish(message.id, message)
		return
	match message.type:
		"paused": paused.emit()
		"resumed": resumed.emit()
		"back_requested": back_requested.emit()

func _localFail(code: String, message: String) -> bool:
	last_error = {"code": code, "message": message}
	push_warning("Platform: " + message)
	return false
