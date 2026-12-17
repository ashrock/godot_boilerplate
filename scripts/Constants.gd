# File: scripts/Constants.gd
# DOCU: Values many scripts share: the version, the debug flag, shared timings, the colour palette and physics
# layers. Game content (stats, costs, odds) lives in Resources; a value one script uses is a const in that script.
# Shared gameplay defaults retained for Godot Boilerplate compatibility.
# Last Updated At: 2026-11-11
# @author Tenkai
extends Node

# ==================== VERSION ====================
const VERSION: String = "0.1.0"
const DEBUG_MODE: bool = true  # pre-production: debug readouts on; set false for release

# ==================== UI TIMING ====================
const NOTIFICATION_DURATION: float = 3.0
const FADE_IN_DURATION: float = 0.5
const FADE_OUT_DURATION: float = 0.5

# ==================== EMPANADA PALETTE ====================
# The Pop-up Arena look (super-app style guide). A game may add its own colours below; keep these for shared UI.
const INK: Color = Color("#0b0e1f")       # every outline, drop shadow and text stroke
const NAVY: Color = Color("#141a3f")      # backgrounds
const PANEL: Color = Color("#22286a")     # dark cards and rows
const BLUE: Color = Color("#3c8cf5")      # pop-up panels
const YELLOW: Color = Color("#ffd84d")    # main actions, highlights, coins
const GREEN: Color = Color("#63f08a")     # confirm, start, success
const RED: Color = Color("#ff6b6b")       # close, cancel
const PINK: Color = Color("#ff9fcb")      # the player
const PURPLE: Color = Color("#8a3ffc")    # special
const MUTED: Color = Color("#aeb6f0")     # secondary text

# Roles the example component reads; point them at the palette
const COLOR_PRIMARY: Color = BLUE
const COLOR_SECONDARY: Color = PINK
const COLOR_SUCCESS: Color = GREEN
const COLOR_WARNING: Color = YELLOW
const COLOR_DANGER: Color = RED
const COLOR_INFO: Color = MUTED

# ==================== LAYERS (Physics & Render) ====================
const LAYER_PLAYER: int = 1
const LAYER_ENEMY: int = 2
const LAYER_COLLECTIBLE: int = 4
const LAYER_TERRAIN: int = 8
const LAYER_PROJECTILE: int = 16

# ==================== CORE GAMEPLAY ====================
const MAX_HEALTH: int = 100
const MAX_SPEED: float = 300.0
const GRAVITY: float = 980.0
const JUMP_FORCE: float = 400.0

# ==================== GRID SYSTEM ====================
const GRID_CELL_WIDTH: int = 64
const GRID_CELL_HEIGHT: int = 64
const GRID_SNAP_ENABLED: bool = false

# ==================== TIMING ====================
const GAME_START_DELAY: float = 1.0
const RESPAWN_TIME: float = 3.0
const INVINCIBILITY_DURATION: float = 2.0

# ==================== DIFFICULTY SETTINGS ====================
const DIFFICULTY_SETTINGS: Dictionary = {
	"EASY": {
		"health_multiplier": 1.5,
		"damage_multiplier": 0.75,
		"enemy_speed_multiplier": 0.8
	},
	"NORMAL": {
		"health_multiplier": 1.0,
		"damage_multiplier": 1.0,
		"enemy_speed_multiplier": 1.0
	},
	"HARD": {
		"health_multiplier": 0.75,
		"damage_multiplier": 1.5,
		"enemy_speed_multiplier": 1.2
	}
}

const AUTO_SAVE_INTERVAL: float = 60.0  # seconds

# ==================== HELPER METHODS ====================
# DOCU: Get difficulty multiplier
# @param difficulty: The difficulty level ("EASY", "NORMAL", "HARD")
# @param multiplier_type: The type of multiplier to get
# @return: float - The multiplier value
# Last Updated At: 2026-07-22
# @author Godot Boilerplate
func getDifficultyMultiplier(difficulty: String, multiplier_type: String) -> float:
	if not DIFFICULTY_SETTINGS.has(difficulty):
		push_warning("Constants: Unknown difficulty '%s', using NORMAL" % difficulty)
		difficulty = "NORMAL"

	var settings = DIFFICULTY_SETTINGS[difficulty]
	if not settings.has(multiplier_type):
		push_error("Constants: Unknown multiplier type '%s'" % multiplier_type)
		return 1.0

	return settings[multiplier_type]
