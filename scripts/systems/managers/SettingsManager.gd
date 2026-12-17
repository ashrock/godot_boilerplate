# File: scripts/systems/managers/SettingsManager.gd
# DOCU: Loads, applies and saves player settings. Kept in the save (SaveManager key "settings"), not in a local
# file, because local storage inside the app can be wiped. Defaults apply at once; saved values once loaded.
# From Tenkai Clash (handoff section 4), with its card-game settings taken out: a game adds its own to DEFAULTS.
# Last Updated At: 2026-11-11
# @author Tenkai
extends Node

const SAVE_KEY: String = "settings"
const DEFAULTS: Dictionary = {
	"master_volume": 1.0,
	"music_volume": 0.7,
	"sfx_volume": 1.0,
	"game_speed": 1.0,  # 1, 2 or 4, for games that replay a log
}

var _values: Dictionary = DEFAULTS.duplicate()

# ==================== INITIALIZATION ====================
func _ready() -> void:
	_applyAll()
	await SaveManager.waitLoaded()
	var saved = SaveManager.getValue(SAVE_KEY, {})
	if saved is Dictionary:
		for key in DEFAULTS:
			_values[key] = saved.get(key, DEFAULTS[key])
	_applyAll()

# ==================== PUBLIC API ====================
# DOCU: Get a setting value
# @param key: One of the DEFAULTS keys
# @return: Variant - Current value
# Last Updated At: 2026-11-11
# @author Tenkai
func getValue(key: String) -> Variant:
	return _values.get(key)

# DOCU: Set a setting, apply it now and save it
# @param key: One of the DEFAULTS keys
# @param value: New value
# Last Updated At: 2026-11-11
# @author Tenkai
func setValue(key: String, value: Variant) -> void:
	if not DEFAULTS.has(key):
		push_error("SettingsManager: Unknown setting: %s" % key)
		return
	_values[key] = value
	_applyAll()
	SaveManager.setValue(SAVE_KEY, _values.duplicate())

# ==================== PRIVATE HELPERS ====================
func _applyAll() -> void:
	AudioManager.setMasterVolume(_values.master_volume)
	AudioManager.setMusicVolume(_values.music_volume)
	AudioManager.setSfxVolume(_values.sfx_volume)
