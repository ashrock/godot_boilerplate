# File: scenes/ui/RoundUi.gd
# DOCU: The starter games' HUD and results: score and time at the top (text changes only when a value changes,
# rule 12), and a results panel with Play again and Exit. Its fonts are in fontItems(), for the loading screen's
# warm-up. Uses the project theme: Title labels in Lilita One, the rest in Nunito Black.
#   var ui := RoundUi.new()
#   add_child(ui)
#   ui.play_again.connect(_start)
#   ui.exit_pressed.connect(_onBack)
#   ui.showRound(score, seconds_left)       # every frame is fine: it only changes text when a value changes
#   ui.showResults(score, best)
# Last Updated At: 2026-11-13
# @author EMPANADA
class_name RoundUi
extends CanvasLayer

signal play_again
signal exit_pressed

const TITLE_FONT: Font = preload("res://resources/fonts/Title.tres")
const BODY_FONT: Font = preload("res://resources/fonts/NunitoBlack.tres")
const TITLE_SIZE: int = 30
const RESULT_SIZE: int = 44

var _score := Label.new()
var _time := Label.new()
var _shown := Vector2i(-1, -1)
var _results := PanelContainer.new()
var _results_title := Label.new()
var _results_best := Label.new()

# DOCU: The font sizes this UI shows, for LoadingScreen.run()'s warm-up list
static func fontItems() -> Array:
	return [
		{"font": TITLE_FONT, "size": TITLE_SIZE, "outline": 8},
		{"font": TITLE_FONT, "size": RESULT_SIZE, "outline": 8},
		{"font": BODY_FONT, "size": 18},
	]

func _ready() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 24
	top.offset_left = 24
	top.offset_right = -24
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	for label in [_score, _time]:
		label.theme_type_variation = "Title"
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(label)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.add_child(_results)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	_results.add_child(box)
	_results_title.theme_type_variation = "Title"
	_results_title.add_theme_font_size_override("font_size", RESULT_SIZE)
	for label in [_results_title, _results_best]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	var again := Button.new()
	again.text = "Play again"
	again.pressed.connect(func() -> void: play_again.emit())
	box.add_child(again)
	var leave := Button.new()
	leave.text = "Exit"
	leave.pressed.connect(func() -> void: exit_pressed.emit())
	box.add_child(leave)
	_results.visible = false

# DOCU: Show the score and seconds left (changes the text only when a value changed)
func showRound(score: int, seconds_left: int) -> void:
	var now := Vector2i(score, seconds_left)
	if now == _shown:
		return
	_shown = now
	_score.text = "Caught %d" % score
	_time.text = "%d s" % seconds_left

# DOCU: Show the results panel
func showResults(score: int, best: int) -> void:
	_results_title.text = "Caught %d" % score
	_results_best.text = "Best %d" % best
	_results.visible = true

# DOCU: Hide the results panel (a new round)
func hideResults() -> void:
	_results.visible = false
