# File: scripts/systems/managers/SaveManager.gd
# DOCU: The player's saved data, as one JSON object in the cloud through Platform.save()/load() (slot "main",
# at most 64 KB). Never user:// files or .tres: browser storage inside the app can be wiped, and a changed
# resource file can run code (Tenkai Clash's save rule, handoff section 4). Reads once at startup; every
# setValue() saves. Screens that need saved data first `await SaveManager.waitLoaded()`.
# Last Updated At: 2026-11-11
# @author Tenkai
extends Node

signal loaded

const SLOT: String = "main"

var is_loaded: bool = false
var _data: Dictionary = {}

# ==================== LIFECYCLE ====================
func _ready() -> void:
	_load.call_deferred()

# ==================== PUBLIC API ====================
# DOCU: Wait until the save has been read (returns at once if it has)
# Last Updated At: 2026-11-11
# @author Tenkai
func waitLoaded() -> void:
	if not is_loaded:
		await loaded

# DOCU: A saved value
# @param key: String
# @param default: Variant - returned when nothing is saved under key
# @return: Variant - JSON types only (numbers may come back as floats)
# Last Updated At: 2026-11-11
# @author Tenkai
func getValue(key: String, default: Variant = null) -> Variant:
	return _data.get(key, default)

# DOCU: Save a value, and the whole save with it
# @param key: String
# @param value: Variant - JSON types only: bool, number, String, Array, Dictionary
# @return: bool - false when the save failed (Platform.last_error says why)
# Last Updated At: 2026-11-11
# @author Tenkai
func setValue(key: String, value: Variant) -> bool:
	_data[key] = value
	return await Platform.save(SLOT, _data)

# ==================== PRIVATE HELPERS ====================
func _load() -> void:
	_data = await Platform.load(SLOT)
	is_loaded = true
	loaded.emit()
