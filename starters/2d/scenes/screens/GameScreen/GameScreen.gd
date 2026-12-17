# File: scenes/screens/GameScreen/GameScreen.gd
# DOCU: The 2D starter game, and a working example of the platform rules for 2D. Glowing critters hop around a field;
# tap one twice to catch it; a round lasts 30 s; then the results show the score and the best score, and post the
# score to a leaderboard. Change it into your game step by step: the patterns stay.
#   - LoadingScreen first, warming every material and font size the screen can show (rule 26)
#   - critters drawn by one BatchedSprites2D, animated in its shader (rule 13); fine as nodes up to a few hundred,
#     batched past that
#   - one reusable particle burst, moved and restarted, not a new node per hit
#   - shake through CameraShake on a Camera2D (rule 15); taps pick the critter drawn nearest within 10% of the screen
#     width (rule 14) and go through CommandDispatcher
#   - the rules (CatchGame) are pure; this screen only draws their events
#   - Platform: SaveManager for the best score, submitScore, track; paused/resumed stop the round; Back exits
#   - autoplay (`-- --autoplay`, `?autoplay=1`): AutoPlayer taps like a finger, so a run shows the whole game
# Coming: a tilemap level, parallax and touch controls (from the Yungib 2D tests).
# Last Updated At: 2026-11-13
# @author EMPANADA
class_name GameScreen
extends Node2D

const TICK: float = 0.25
const MARGIN: float = 40.0               # pixels around the field
const SPRITE: float = 72.0               # critter size, pixels
const FRAME: int = 64                    # pixels per frame in the generated sheet
const TAP_SHARE: float = 0.10
const BOARD: String = "catch"
const HEALTHY: Color = Color("#ff4fa3")
const HURT: Color = Color("#ffd84d")

var game: CatchGame

var _dispatcher := CommandDispatcher.new()
var _loading := LoadingScreen.new()
var _camera := Camera2D.new()
var _critters := BatchedSprites2D.new()
var _burst := CPUParticles2D.new()
var _shake := CameraShake.new()
var _ui := RoundUi.new()
var _scale: float = 1.0                  # pixels per field unit
var _from: Array[Vector2] = []
var _to: Array[Vector2] = []
var _since_tick: float = 0.0
var _paused: bool = false
var _bot: AutoPlayer = AutoPlayer.new() if AutoPlayer.wanted() else null

# ==================== LIFECYCLE ====================
func _ready() -> void:
	_loading.title = str(ProjectSettings.get_setting("application/config/name", "Loading"))
	_loading.start_button = _bot == null    # Start unlocks sound with a real tap; the bot can't make one
	add_child(_loading)                  # covers the screen from the first frame
	_buildWorld()
	add_child(_ui)
	_ui.play_again.connect(_start)
	_ui.exit_pressed.connect(_onBack)
	Platform.paused.connect(_onPaused)
	Platform.resumed.connect(_onResumed)
	Platform.back_requested.connect(_onBack)
	await _loading.run([], [_critters.material] + RoundUi.fontItems())
	await SaveManager.waitLoaded()
	_start()

func _exit_tree() -> void:
	Platform.paused.disconnect(_onPaused)
	Platform.resumed.disconnect(_onResumed)
	Platform.back_requested.disconnect(_onBack)

func _process(delta: float) -> void:
	if _bot and not _paused:
		var id := _bot.tick(delta, game)
		if id >= 0:
			_tapAt(get_canvas_transform() * _spotOf(id))
	if game == null or _paused or game.isOver():
		return
	_since_tick += delta
	if _since_tick >= TICK:
		_since_tick -= TICK
		_from = _to.duplicate()
		for e in game.step():
			_play(e)
	_drawCritters()
	_ui.showRound(game.score, ceili(game.ticksLeft() * TICK))

func _unhandled_input(event: InputEvent) -> void:
	# On a phone a touch also arrives as this mouse event (emulate_mouse_from_touch), so this covers both
	if game == null or _paused or game.isOver() or not (event is InputEventMouseButton and event.pressed):
		return
	var id := _pick(event.position)
	if id < 0:
		return
	var tap := TapCommand.new(game, id)
	if _dispatcher.run(tap):
		for e in tap.events:
			_play(e)

# ==================== RULES EVENTS ====================
func _play(e: Dictionary) -> void:
	match e.type:
		"move":
			_to[e.id] = _field(e.x, e.y)
		"hit":
			_critters.setColour(e.id, HURT)
			_burstAt(_spotOf(e.id), HURT, 10)
		"caught":
			_burstAt(_spotOf(e.id), HEALTHY, 24)
			_shake.add(0.4)
			Platform.track("caught", {"score": e.score})
		"spawn":
			_from[e.id] = _field(e.x, e.y)
			_to[e.id] = _from[e.id]
			_critters.setColour(e.id, HEALTHY)
		"over":
			_finish(e.score)

# ==================== ROUND ====================
func _start() -> void:
	game = CatchGame.new(int(Time.get_ticks_usec() % 2147483647))
	_from.clear()
	_to.clear()
	_critters.reserve(CatchGame.CRITTERS)
	for c in game.critters:
		_from.append(_field(c.x, c.y))
		_to.append(_from.back())
		_critters.add(_from.back())
		_critters.setColour(c.id, HEALTHY)
	_since_tick = 0.0
	_ui.hideResults()
	Platform.track("round_start")

func _finish(score: int) -> void:
	var best := maxi(int(SaveManager.getValue("best", 0)), score)
	_ui.showResults(score, best)
	Platform.track("round_over", {"score": score})
	if _bot:
		get_tree().create_timer(AutoPlayer.NEXT_ROUND).timeout.connect(_start)
	await SaveManager.setValue("best", best)        # returns false offline or on failure: the game carries on
	await Platform.submitScore(BOARD, score)

func _onPaused() -> void:
	_paused = true

func _onResumed() -> void:
	_paused = false

func _onBack() -> void:
	_dispatcher.run(ExitCommand.new({"score": game.score if game else 0}))

# ==================== DRAWING ====================
func _buildWorld() -> void:
	var view := get_viewport().get_visible_rect().size
	_scale = minf((view.x - 2.0 * MARGIN) / CatchGame.WIDTH, (view.y - 2.0 * MARGIN) / CatchGame.HEIGHT)
	var back := CanvasLayer.new()
	back.layer = -1
	add_child(back)
	var bg := ColorRect.new()
	bg.color = Color("#141a3f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(bg)
	var field := ColorRect.new()
	field.color = Color("#2b3478")
	field.position = Vector2.ZERO
	field.size = Vector2(CatchGame.WIDTH, CatchGame.HEIGHT) * _scale
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(field)
	_critters.setup(ImageTexture.create_from_image(_sheet()), Vector2i(8, 1), Vector2.ONE * SPRITE)
	add_child(_critters)
	_burst.emitting = false
	_burst.one_shot = true
	_burst.explosiveness = 1.0
	_burst.lifetime = 0.5
	_burst.amount = 24
	_burst.spread = 180.0
	_burst.initial_velocity_min = 120.0
	_burst.initial_velocity_max = 260.0
	_burst.gravity = Vector2(0, 500)
	_burst.scale_amount_min = 4.0
	_burst.scale_amount_max = 7.0
	add_child(_burst)
	_camera.position = field.size / 2.0
	add_child(_camera)
	_camera.make_current()
	_shake.camera = _camera
	_shake.max_offset = 16.0             # pixels for a Camera2D
	add_child(_shake)

func _drawCritters() -> void:
	var t := clampf(_since_tick / TICK, 0.0, 1.0)
	for c in game.critters:
		_critters.setPosition(c.id, _from[c.id].lerp(_to[c.id], t))

func _burstAt(at: Vector2, colour: Color, amount: int) -> void:
	_burst.position = at
	_burst.color = colour
	_burst.amount = amount
	_burst.restart()

# 8 frames of a hopping blob with an ink outline and one eye (no art files needed); replace with your sheet
func _sheet() -> Image:
	var img := Image.create(FRAME * 8, FRAME, false, Image.FORMAT_RGBA8)
	var ink := Color("#0b0e1f")
	for f in 8:
		var hop := absf(sin(f / 8.0 * PI)) * 12.0
		var centre := Vector2(32, 40 - hop)
		for y in FRAME:
			for x in FRAME:
				var r := Vector2(x, y).distance_to(centre)
				var c := Color(0, 0, 0, 0)
				if r < 20.0:
					c = ink
				if r < 17.0:
					c = Color.WHITE.lerp(Color(0.85, 0.85, 0.85), clampf((y - centre.y) / 17.0, 0.0, 1.0))
				var eye := Vector2(x, y).distance_to(centre + Vector2(7, -5))
				if eye < 3.0:
					c = ink
				img.set_pixel(f * FRAME + x, y, c)
	return img

# ==================== HELPERS ====================
# The critter drawn nearest to a screen point, if within TAP_SHARE of the screen width; -1 if none
func _pick(at: Vector2) -> int:
	var best := -1
	var best_px := get_viewport().get_visible_rect().size.x * TAP_SHARE
	var to_screen := get_canvas_transform()
	for c in game.critters:
		var d := at.distance_to(to_screen * _spotOf(c.id))
		if d <= best_px:
			best_px = d
			best = c.id
	return best

# A tap at a screen point, delivered like a finger's (autoplay)
func _tapAt(at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = at
	get_viewport().push_input(ev, true)

func _spotOf(id: int) -> Vector2:
	return _from[id].lerp(_to[id], clampf(_since_tick / TICK, 0.0, 1.0))

func _field(x: int, y: int) -> Vector2:
	return Vector2(x, y) * _scale
