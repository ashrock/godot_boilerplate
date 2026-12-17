# File: scripts/systems/managers/ExtraActions.gd
# DOCU: One place for the most-used manager actions
# Lets any system (tutorials especially) act beyond its own job.
# Wrappers stay thin: call the manager API, no logic of their own.
# Last Updated At: 2026-10-27
# @author Tenkai
extends Node

# ==================== AUDIO ====================
# DOCU: Play a sound effect from res://assets/sounds/sfx/
# @param sfx_name: File name without extension
# @param volume_db: Volume offset in decibels (default 0)
# Last Updated At: 2026-10-27
# @author Tenkai
func playSfx(sfx_name: String, volume_db: float = 0.0) -> void:
	AudioManager.playSfx(sfx_name, volume_db)

# DOCU: Play music from res://assets/sounds/music/
# @param music_name: File name without extension
# @param fade_duration: Crossfade seconds (0 = instant)
# Last Updated At: 2026-10-27
# @author Tenkai
func playMusic(music_name: String, fade_duration: float = 1.0) -> void:
	AudioManager.playMusic(music_name, fade_duration)

# DOCU: Stop music
# @param fade_duration: Fade-out seconds (0 = instant)
# Last Updated At: 2026-10-27
# @author Tenkai
func stopMusic(fade_duration: float = 1.0) -> void:
	AudioManager.stopMusic(fade_duration)

# ==================== TIME ====================
# DOCU: Pause all gameplay timers (battle playback included)
# Last Updated At: 2026-10-27
# @author Tenkai
func pauseGameplay() -> void:
	TimerManager.pauseCategory("gameplay")

# DOCU: Resume gameplay timers
# Last Updated At: 2026-10-27
# @author Tenkai
func resumeGameplay() -> void:
	TimerManager.resumeCategory("gameplay")

# DOCU: Set playback speed (1.0, 2.0, 4.0)
# @param scale: Time scale multiplier
# Last Updated At: 2026-10-27
# @author Tenkai
func setTimeScale(scale: float) -> void:
	TimerManager.setTimeScale(scale)

# ==================== UI ====================
# DOCU: Show a notification to the local player
# @param message: Text to show
# @param duration: Seconds on screen
# Last Updated At: 2026-10-27
# @author Tenkai
func showNotification(message: String, duration: float = 3.0) -> void:
	EventBus.showNotification(GameStateManager.local_player_id, message, duration)

# ==================== SETTINGS ====================
# DOCU: Change a saved setting (see SettingsManager.DEFAULTS)
# @param key: Setting name
# @param value: New value
# Last Updated At: 2026-10-27
# @author Tenkai
func setSetting(key: String, value: Variant) -> void:
	SettingsManager.setValue(key, value)

# ==================== SCENES ====================
# DOCU: Change to another scene, with the EventBus transition flag and signals
# @param scene_path: res:// path to a .tscn
# Last Updated At: 2026-10-27
# @author Tenkai
func changeScene(scene_path: String) -> void:
	var from_scene := get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	EventBus.is_scene_transitioning = true
	EventBus.scene_transition_started.emit(from_scene, scene_path)
	get_tree().change_scene_to_file(scene_path)
	# change_scene_to_file swaps at the end of this frame
	await get_tree().process_frame
	EventBus.is_scene_transitioning = false
	EventBus.scene_transition_complete.emit(scene_path)
