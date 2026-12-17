# File: tests/TestTouchControls.gd
# DOCU: TouchControls makes its input actions (with keys), a stick and its buttons wired to them; isOnControl() tells
# touches on the controls from the rest. A real press can't be tested here: TouchScreenButton only gets touches through
# a window, and tests run headless. The windowed desktop check and the phone run press them.
# Last Updated At: 2026-11-13
# @author Tenkai
extends TestCase

func testControls() -> void:
	var controls := TouchControls.new()
	controls.always_show = true
	Engine.get_main_loop().root.add_child(controls)
	controls.setup(["jump", "dash", "throw", "hit"])
	for action in ["move_left", "move_right", "jump", "dash", "throw", "hit"]:
		check(InputMap.has_action(action), "%s exists" % action)
		check(not InputMap.action_get_events(action).is_empty(), "%s has keys" % action)
	checkEqual(controls.buttons.size(), 4, "four buttons")
	var jump: TouchScreenButton = controls.buttons["jump"]
	var centre := controls._centre(jump)
	check(controls.isOnControl(centre), "the jump button is a control")
	var top := Vector2(controls.get_viewport().get_visible_rect().size.x / 2.0, 20)
	check(not controls.isOnControl(top), "the top middle isn't")
	check(jump.action == "jump" and not jump.passby_press, "JUMP presses jump, on a fresh tap only")
	var shown := controls.stick_area.visible and controls.stick_area.get_rect() == controls.stick.get_rect()
	check(shown, "the stick's box is shown")
	var r := controls.stick.get_rect()
	check(is_equal_approx(r.size.x, r.size.y), "the stick's box is square")
	controls.setEnabled("dash", false)
	check(not controls.isEnabled("dash") and controls.buttons["dash"].action == "", "a locked button presses nothing")
	controls.setEnabled("dash", true)
	check(controls.isEnabled("dash"), "unlocked again")
	controls.stick_box = 0.3
	check(controls.stick.get_rect().size.x < r.size.x, "stick_box makes it smaller")
	checkEqual(controls.stick.action_left, "move_left", "the stick moves left")
	controls.free()

func testFifthButton() -> void:
	var controls := TouchControls.new()
	controls.always_show = true
	Engine.get_main_loop().root.add_child(controls)
	controls.setup(["jump", "dash", "throw", "hit", "swap"])
	checkEqual(controls.buttons.size(), 5, "five buttons")
	check(InputMap.has_action("swap") and not InputMap.action_get_events("swap").is_empty(), "swap has a key")
	var screen := controls.get_viewport().get_visible_rect()
	var fifth: TouchScreenButton = controls.buttons["swap"]
	var hit: TouchScreenButton = controls.buttons["hit"]
	check(screen.has_point(controls._centre(fifth)), "the fifth is on screen")
	check(fifth.scale.x < hit.scale.x, "the fifth is smaller")
	for action in controls.buttons:
		if action != "swap":
			var b: TouchScreenButton = controls.buttons[action]
			var reach: float = fifth.shape.radius * fifth.scale.x + b.shape.radius * b.scale.x
			var gap: float = controls._centre(fifth).distance_to(controls._centre(b)) - reach
			check(gap > 0.0, "the fifth doesn't overlap %s" % action)
	controls.free()
