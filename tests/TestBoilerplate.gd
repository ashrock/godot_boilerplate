# File: tests/TestBoilerplate.gd
# DOCU: Verify the shared API after setup in either starter.
extends TestCase

# DOCU: Check the original balancing defaults and named difficulty levels.
func testGameplayDefaults() -> void:
	var config = tree.root.get_node("Constants")
	checkEqual(config.GRID_CELL_WIDTH, 64, "grid width")
	checkEqual(config.MAX_HEALTH, 100, "health")
	checkEqual(config.getDifficultyMultiplier("EASY", "health_multiplier"), 1.5, "easy health")
	checkEqual(config.getDifficultyMultiplier("NORMAL", "damage_multiplier"), 1.0, "normal damage")
	checkEqual(config.getDifficultyMultiplier("HARD", "enemy_speed_multiplier"), 1.2, "hard speed")

# DOCU: Ensure the kit implements the original audio interface and platform pause wiring.
func testSharedManagers() -> void:
	var audio := tree.root.get_node("AudioManager")
	for method in ["playSfx", "playSfxAtPosition", "playMusic", "stopMusic", "setMasterVolume", "setSfxVolume", "setMusicVolume"]:
		check(audio.has_method(method), method)
	var platform := tree.root.get_node("Platform")
	var timers := tree.root.get_node("TimerManager")
	check(platform.is_connected("paused", Callable(timers, "pauseAll")), "background pause")
	check(platform.is_connected("resumed", Callable(timers, "resumeAll")), "foreground resume")

# DOCU: Verify orientation and storage identity in the shell and engine.
func testManifestMatchesProject() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://manifest.json"))
	var size := tree.root.content_scale_size
	checkEqual(manifest.orientation, "landscape" if size.x > size.y else "portrait", "orientation")
	checkEqual(manifest.id, ProjectSettings.get_setting("application/config/custom_user_dir_name"), "save namespace")
