# File: addons/platform_sdk/PlatformPlayer.gd
# DOCU: What Platform.getPlayer() returns once the player agrees to share their profile with the game
# (Apple 4.7.3). The age band lets a game hide content; the app already blocks games above the player's age.
# age_band is "child", "teen" or "adult" (the Profile API's words, 2026-11-23; exact ages still open).
# Last Updated At: 2026-11-23
# @author Tenkai
class_name PlatformPlayer
extends RefCounted

var id: String = ""
var display_name: String = ""
var age_band: String = ""

# DOCU: Read a player from getPlayer()'s reply payload
# @param d: Dictionary
# @return: PlatformPlayer
# Last Updated At: 2026-11-11
# @author Tenkai
static func fromDict(d: Dictionary) -> PlatformPlayer:
	var p := PlatformPlayer.new()
	p.id = str(d.get("id", ""))
	p.display_name = str(d.get("display_name", ""))
	p.age_band = str(d.get("age_band", ""))
	return p
