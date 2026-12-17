# File: addons/empanada_kit/TouchControls/TouchControls.gd
# DOCU: On-screen controls for phones, from Godot's own nodes: a VirtualJoystick in a shaded box at the lower left (it
# appears where the thumb lands in the box) and up to four TouchScreenButtons in an arc on the right, the first one big;
# a fifth (rarely used, like SWAP) sits smaller just above the fourth.
# Tested on the phone (Yungib, 2026-11-13): buttons press on a fresh tap only (sliding a thumb onto one pressed it by
# accident), sit a thumb's width apart, and the stick's box is shaded so gestures can stay out of it. Both feed input
# actions, so the game reads them like keys: Input.get_axis("move_left", "move_right"),
# Input.is_action_just_pressed("jump"). Each action also gets keyboard keys (arrows/WASD, Space, Shift, J, K), so the
# game plays on a desktop too.
#   var controls := TouchControls.new()
#   add_child(controls)
#   controls.setup(["jump", "dash", "throw", "hit"])
#   if controls.isOnControl(touch.position): ...      # gesture code: leave touches on the controls alone
#   controls.setEnabled("dash", false)                 # a locked ability: the button dims and presses nothing
# Buttons are yellow, green, blue and red in the EMPANADA look with Lilita labels; warm `fontItem()` on the loading
# screen. They show only on touchscreens unless `always_show` is set before setup (desktop tests).
# Last Updated At: 2026-11-13
# @author Tenkai
class_name TouchControls
extends CanvasLayer

const TITLE_FONT: Font = preload("res://resources/fonts/Title.tres")
const COLOURS: Array[Color] = [Color("ffd84d"), Color("63f08a"), Color("3c8cf5"), Color("ff6b6b"), Color("8a3ffc")]
const INK: Color = Color("0b0e1f")
const KEYS: Dictionary = {
	"move_left": [KEY_LEFT, KEY_A], "move_right": [KEY_RIGHT, KEY_D], "move_up": [KEY_UP, KEY_W],
	"move_down": [KEY_DOWN, KEY_S], "jump": [KEY_SPACE], "dash": [KEY_SHIFT], "throw": [KEY_J], "hit": [KEY_K],
	"swap": [KEY_L],
}
const MARGIN: float = 0.04               # of the screen's width, from the edges (a notch sits in the side in landscape)
const BIG: float = 0.055                 # the first button's radius, of the screen's width (0.07: too big on the phone)
const SMALL: float = 0.04
const FIFTH: float = 0.032               # the fifth button's radius: smaller, it's for rare presses
const LABEL_SIZE: int = 22

## Show the controls without a touchscreen too (desktop tests)
var always_show: bool = false
## The stick's box: a square at the lower left, its side this share of the screen's height (0.45 = 45%). Change it any
## time; the box and stick follow
var stick_box: float = 0.45:
	set(v):
		stick_box = clampf(v, 0.2, 0.9)
		if stick:
			_place()
var stick: VirtualJoystick
var stick_area: Panel                    # the stick's box, shaded: touches in it move the stick
var buttons: Dictionary = {}             # action -> TouchScreenButton
const OFF: Color = Color(0.45, 0.45, 0.5, 0.45)

var _actions: Array = []

# DOCU: Makes the stick and one button per action (first = big), and their input actions
# @param actions: Array - button actions, most used first (at most 5)
func setup(actions: Array) -> void:
	layer = 10
	_actions = actions.slice(0, 5)
	for action in ["move_left", "move_right", "move_up", "move_down"] + _actions:
		_ensureAction(action)
	stick_area = Panel.new()
	stick_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.06)
	box.border_color = Color(1, 1, 1, 0.22)
	box.set_border_width_all(2)
	box.set_corner_radius_all(24)
	stick_area.add_theme_stylebox_override("panel", box)
	add_child(stick_area)
	stick = VirtualJoystick.new()
	stick.joystick_mode = VirtualJoystick.JOYSTICK_DYNAMIC
	stick.deadzone_ratio = 0.2
	stick.action_left = "move_left"
	stick.action_right = "move_right"
	stick.action_up = "move_up"
	stick.action_down = "move_down"
	stick.visibility_mode = VirtualJoystick.VISIBILITY_ALWAYS
	add_child(stick)
	for i in _actions.size():
		var b := TouchScreenButton.new()
		var r := 64 if i == 0 else (46 if i < 4 else 38)
		b.texture_normal = _disc(r, COLOURS[i], false)
		b.texture_pressed = _disc(r, COLOURS[i].darkened(0.25), true)
		b.shape = CircleShape2D.new()
		b.shape.radius = r + 8.0            # a little bigger than drawn: thumbs land near the edge
		b.shape_centered = true
		b.passby_press = false              # a fresh tap only: sliding onto it pressed it by accident on the phone
		b.action = _actions[i]
		b.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS if always_show \
				else TouchScreenButton.VISIBILITY_TOUCHSCREEN_ONLY
		var label := Label.new()
		label.text = String(_actions[i]).to_upper()
		label.add_theme_font_override("font", TITLE_FONT)
		label.add_theme_font_size_override("font_size", LABEL_SIZE)
		label.add_theme_color_override("font_outline_color", INK)
		label.add_theme_constant_override("outline_size", 8)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size = Vector2(r * 2 + 16, r * 2 + 16)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(label)
		add_child(b)
		buttons[_actions[i]] = b
	stick.visible = always_show or DisplayServer.is_touchscreen_available()
	stick_area.visible = stick.visible
	if is_inside_tree():
		_hook()
	else:
		ready.connect(_hook, CONNECT_ONE_SHOT)

func _hook() -> void:
	get_viewport().size_changed.connect(_place)
	_place()

# DOCU: Turns a button on or off: off, it's dimmed and presses nothing (a locked ability); on, it presses its action
func setEnabled(action: String, on: bool) -> void:
	var b: TouchScreenButton = buttons.get(action)
	if b == null:
		return
	b.action = action if on else ""
	b.modulate = Color.WHITE if on else OFF

# DOCU: Whether a button is on (see setEnabled)
func isEnabled(action: String) -> bool:
	return buttons.has(action) and buttons[action].action == action

# DOCU: Whether a screen point (canvas units) is on the stick's area or a button: gestures should ignore it
func isOnControl(p: Vector2) -> bool:
	if stick and stick.visible and stick.get_global_rect().has_point(p):
		return true
	for action in buttons:
		var b: TouchScreenButton = buttons[action]
		if b.is_visible_in_tree() and p.distance_to(_centre(b)) <= b.shape.radius * b.scale.x:
			return true
	return false

# DOCU: The font size the button labels use, for LoadingScreen's warm-up
static func fontItem() -> Dictionary:
	return {"font": TITLE_FONT, "size": LABEL_SIZE, "outline": 8}

func _centre(b: TouchScreenButton) -> Vector2:
	return b.position + b.texture_normal.get_size() * b.scale / 2.0

# The stick's box is a square at the lower left (side = stick_box of the height); the buttons sit in an arc at the
# lower right
func _place() -> void:
	var size := get_viewport().get_visible_rect().size
	var m := size.x * MARGIN
	var side := size.y * stick_box
	stick.position = Vector2(m, size.y - m * 0.5 - side)
	stick.size = Vector2(side, side)
	stick_area.position = stick.position
	stick_area.size = stick.size
	stick.joystick_size = minf(size.x * 0.11, side * 0.6)
	stick.tip_size = stick.joystick_size * 0.45
	stick.initial_offset_ratio = Vector2(0.5, 0.5)
	var big := size.x * BIG
	var small := size.x * SMALL
	var anchor := Vector2(size.x - m - big, size.y - m - big)
	# the big button in the corner, the others on an arc around it (left, up-left, up), a thumb's gap apart
	var arc := big + small + 48.0            # 28 put DASH and THROW close enough to tap both (phone test)
	var spots: Array[Vector2] = [anchor]
	for deg in [180.0, 228.0, 276.0]:
		spots.append(anchor + Vector2.from_angle(deg_to_rad(deg)) * arc)
	var fifth := size.x * FIFTH                # the fifth: on past the fourth, a thumb's gap beyond it
	spots.append(anchor + Vector2.from_angle(deg_to_rad(276.0)) * (arc + small + fifth + 48.0))
	for i in _actions.size():
		var b: TouchScreenButton = buttons[_actions[i]]
		var r := big if i == 0 else (small if i < 4 else fifth)
		var drawn := b.texture_normal.get_size().x / 2.0 - 8.0       # the disc's radius in its texture (minus shadow)
		b.scale = Vector2.ONE * (r / drawn)
		b.position = spots[i] - b.texture_normal.get_size() * b.scale / 2.0
		b.shape.radius = (drawn + 8.0)

# A button: a filled disc with an ink outline, a lighter top edge and a hard shadow below (pressed: no shadow, lower)
func _disc(r: int, colour: Color, pressed: bool) -> ImageTexture:
	var shadow := 0 if pressed else 6
	var pad := 8
	var size := (r + pad) * 2
	var img := Image.create(size, size + 6, false, Image.FORMAT_RGBA8)
	var c := Vector2(size / 2.0, size / 2.0 + (6 if pressed else 0))
	for y in img.get_height():
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			var ds := p.distance_to(c + Vector2(0, shadow))
			if d <= r - 4:
				var top := (p.y - (c.y - r)) < r * 0.35
				img.set_pixel(x, y, colour.lightened(0.25) if top and not pressed else colour)
			elif d <= r:
				img.set_pixel(x, y, INK)
			elif shadow > 0 and ds <= r:
				img.set_pixel(x, y, INK)
	return ImageTexture.create_from_image(img)

func _ensureAction(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	if InputMap.action_get_events(action).is_empty():
		for key in KEYS.get(action, []):
			var e := InputEventKey.new()
			e.physical_keycode = key
			InputMap.action_add_event(action, e)
