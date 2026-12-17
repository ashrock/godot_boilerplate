# File: addons/empanada_kit/LoadingScreen/LoadingScreen.gd
# DOCU: The screen every game shows while it gets ready. It covers everything from the frame it's added (CanvasLayer
# 128, taps blocked), loads the given resources one a frame, warms every shader, effect and font size one a frame
# (ShaderWarmup) while its bar fills, then fades out and frees itself.
# START BUTTON (2026-11-13): on the first loading screen of a web launch it ends on a Start button, and run() returns
# only after the player taps it. Browsers (iOS above all) play no sound before the player touches the screen; that
# tap is the touch, so sound works from the first moment of play and no game has to tell players to tap for sound.
# Later loading screens skip it (sound is already on), and so do desktop and editor runs.
# Why every game needs it: phones don't keep compiled shaders between launches, and each new shader costs ~0.4 s
# on the test phone. Arena 3D warmed 36 items without one: the game froze for 12-16 s in one frame on every launch,
# with the warm-up copies drawn full screen (a giant "0", a row of font glyphs).
#   var loading := LoadingScreen.new()
#   add_child(loading)                          # in _ready, before anything else draws
#   await loading.run(["res://assets/atlas/sheet.png"], [body_mat, crowd.material, {"font": title_font, "size": 30}])
#   var sheet: Texture2D = loading.loaded["res://assets/atlas/sheet.png"]
# Make it yours: set `title`, `background` and `bar_colour` before adding it, or put your own Controls under `panel`
# (art, tips) in your screen's code. Warm only what this screen shows; warm the next screen's items on its own
# loading screen.
# Last Updated At: 2026-11-13
# @author Tenkai
class_name LoadingScreen
extends CanvasLayer

signal finished(ms: int)

const LAYER: int = 128                   # over everything, including ShaderWarmup's 2D copies (127)
const BAR: Vector2 = Vector2(0.6, 16)    # width as a share of the screen, height in pixels
const START: Vector2 = Vector2(240, 72)  # the Start button: big enough for a thumb

@export var title: String = "Loading"
@export var background: Color = Color("#141a3f")
@export var bar_colour: Color = Color("#ffd84d")
@export var fade_seconds: float = 0.25
# Ends on Start while sound is still locked (see the header). Set false only when your own first screen has a Start
# or Play button before any sound plays, or for a bot that can't make a real tap (autoplay).
@export var start_button: bool = true

var panel: Control                       # the whole screen; add your own art here
var start: Button                        # the Start button, shown once everything is ready
var loaded: Dictionary = {}              # path -> resource, from run()
var ms: int = 0                          # how long run() took

var _ratio: float = 0.0
var _back: ColorRect
var _fill: ColorRect
var _status: Label

func _init() -> void:
	layer = LAYER

func _ready() -> void:
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP           # no taps reach the game while it loads
	add_child(panel)
	var bg := ColorRect.new()
	bg.color = background
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(bg)
	var heading := Label.new()
	heading.theme_type_variation = "Title"
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.set_anchors_preset(Control.PRESET_CENTER)
	heading.anchor_left = 0.0
	heading.anchor_right = 1.0
	heading.offset_top = -72
	panel.add_child(heading)
	_back = ColorRect.new()
	_back.color = Color("#0b0e1f")
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.anchor_left = 0.5 - BAR.x / 2.0
	_back.anchor_right = 0.5 + BAR.x / 2.0
	_back.anchor_top = 0.5
	_back.anchor_bottom = 0.5
	_back.offset_bottom = BAR.y
	panel.add_child(_back)
	_fill = ColorRect.new()
	_fill.color = bar_colour
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill.size = Vector2(0, BAR.y)
	_back.add_child(_fill)
	_back.resized.connect(func() -> void: _fill.size = Vector2(_back.size.x * _ratio, BAR.y))
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.anchor_left = 0.0
	_status.anchor_right = 1.0
	_status.anchor_top = 0.5
	_status.anchor_bottom = 0.5
	_status.offset_top = BAR.y + 12
	_status.add_theme_color_override("font_color", Color("#aeb6f0"))
	panel.add_child(_status)
	start = Button.new()
	start.text = "Start"
	start.anchor_left = 0.5
	start.anchor_right = 0.5
	start.anchor_top = 0.5
	start.anchor_bottom = 0.5
	start.offset_left = -START.x / 2.0
	start.offset_right = START.x / 2.0
	start.offset_bottom = START.y
	start.visible = false
	panel.add_child(start)

# DOCU: Load `paths`, then warm `warm` (ShaderWarmup's items), one a frame, filling the bar; then wait for Start
# while sound is locked (the first launch screen on the web), fade out and free
# @param paths: Array - resource paths to load (big textures, scenes)
# @param warm: Array - what ShaderWarmup.warm() takes: materials, effect templates, font sizes
# @return: int - milliseconds the loading took, not counting the wait for Start (also in `ms`); the resources are in
#   `loaded`
# Last Updated At: 2026-11-13
# @author Tenkai
func run(paths: Array = [], warm: Array = []) -> int:
	var started := Time.get_ticks_msec()
	var total := maxi(paths.size() + warm.size(), 1)
	_show(0, total)
	await get_tree().process_frame                          # the cover is on screen before any stall
	var done := 0
	for path in paths:
		loaded[path] = load(path)
		done += 1
		_show(done, total)
		await get_tree().process_frame
	var base := done
	await ShaderWarmup.warm(self, warm, func(n: int, _all: int) -> void: _show(base + n, total))
	_show(total, total)
	ms = Time.get_ticks_msec() - started
	if start_button and not AudioManager.isUnlocked():
		_back.visible = false
		_status.visible = false
		start.visible = true
		await start.pressed                                 # its touch already unlocked sound (AudioManager._input)
	if fade_seconds > 0.0:
		var tween := create_tween()
		tween.tween_property(panel, "modulate:a", 0.0, fade_seconds)
		await tween.finished
	finished.emit(ms)
	queue_free()
	return ms

# DOCU: How far it got (0..1)
func progress() -> float:
	return _ratio

func _show(done: int, total: int) -> void:
	_ratio = done / float(total)
	_fill.size = Vector2(_back.size.x * _ratio, BAR.y)
	_status.text = "%d / %d" % [done, total]
