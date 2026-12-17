# File: scripts/systems/managers/SafeAreaManager.gd
# DOCU: Keeps every screen's content clear of the phone's notch, status bar and home bar. After each scene change
# (and once the app's session arrives) it moves the screen's root Control, or the Control a screen names in
# `safe_area_root`, inside the safe area. A screen whose bottom panel should reach the screen's edge names a
# spacer in `safe_area_spacer`: it gets the bottom inset instead, so the panel's background fills the strip.
# Inside the app the margins come from Platform.init()'s session, in the game view's pixels; outside it, from
# the display on iOS, and none elsewhere. From Tenkai Clash (handoff sections 4 and 12).
# Last Updated At: 2026-11-11
# @author Tenkai
extends Node

func _ready() -> void:
	get_tree().scene_changed.connect(padScene)
	Platform.session_started.connect(padScene)
	padScene.call_deferred()  # the main scene isn't in yet

# ==================== PUBLIC API ====================

# DOCU: Pad the current scene's content by the safe area
# Last Updated At: 2026-11-11
# @author Tenkai
func padScene() -> void:
	padWith(insets())

# DOCU: Pad the current scene's content by the given insets (padScene's work; checks pass a made-up inset)
# @param inset: Vector2 - x the top inset, y the bottom inset, in canvas units
# Last Updated At: 2026-11-05
# @author Tenkai
func padWith(inset: Vector2) -> void:
	var scene := get_tree().current_scene
	var target := scene as Control
	if scene and "safe_area_root" in scene:
		target = scene.safe_area_root
	if not target:
		return
	var spacer: Control = scene.safe_area_spacer if "safe_area_spacer" in scene else null
	if spacer:
		spacer.custom_minimum_size.y = inset.y
		spacer.visible = inset.y > 0  # hidden, it takes no row and no separation
		inset.y = 0
	pad(target, inset)

# DOCU: The safe area's top and bottom insets in canvas units
# @return: Vector2 - x the top inset, y the bottom inset
# Last Updated At: 2026-11-11
# @author Tenkai
func insets() -> Vector2:
	var scale := get_tree().root.get_final_transform().get_scale().y
	if Platform.session:
		return Vector2(Platform.session.safe_top, Platform.session.safe_bottom) / scale
	if OS.get_name() != "iOS":
		return Vector2.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var window := DisplayServer.window_get_size()
	return Vector2(safe.position.y, window.y - safe.end.y) / scale

# DOCU: Move a full-screen Control's edges in by the insets; its own Background moves with it, and the
# project's clear colour fills what is left
# @param control: Control - anchored to the full screen
# @param inset: Vector2 - x the top inset, y the bottom inset
# Last Updated At: 2026-11-04
# @author Tenkai
func pad(control: Control, inset: Vector2) -> void:
	control.offset_top = inset.x
	control.offset_bottom = -inset.y
