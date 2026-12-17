# File: addons/platform_sdk/PlatformSession.gd
# DOCU: What Platform.init() returns: who is playing (an id only; the profile needs consent), their language, and
# the safe-area margins of the game view in its own pixels (SafeAreaManager scales them to the canvas).
# Last Updated At: 2026-11-11
# @author Tenkai
class_name PlatformSession
extends RefCounted

var player_id: String = ""
var locale: String = "en"
var safe_top: float = 0.0
var safe_bottom: float = 0.0
var safe_left: float = 0.0
var safe_right: float = 0.0
var host_version: String = ""

# DOCU: Read a session from init()'s reply payload; missing fields keep their defaults
# @param d: Dictionary
# @return: PlatformSession
# Last Updated At: 2026-11-11
# @author Tenkai
static func fromDict(d: Dictionary) -> PlatformSession:
	var s := PlatformSession.new()
	s.player_id = str(d.get("player_id", ""))
	s.locale = str(d.get("locale", "en"))
	var safe: Dictionary = d.get("safe_area", {}) if d.get("safe_area") is Dictionary else {}
	s.safe_top = float(safe.get("top", 0.0))
	s.safe_bottom = float(safe.get("bottom", 0.0))
	s.safe_left = float(safe.get("left", 0.0))
	s.safe_right = float(safe.get("right", 0.0))
	s.host_version = str(d.get("host", ""))
	return s
