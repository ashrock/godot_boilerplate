# File: scenes/screens/GameScreen/GameScreen.gd
# DOCU: The 3D starter game, and a working example of every platform rule. Glowing critters wander a field; tap one
# twice to catch it; a round lasts 30 s; then the results show the score and the best score, and post the score to a
# leaderboard. Change it into your game step by step: the patterns stay.
#   - LoadingScreen first, warming every material and font size the screen can show, the tap ring included (rule 26)
#   - critters in one MultiMesh (rule 1), low-poly (rule 5), the sun without shadows (rule 6)
#   - HP bars in one BatchedBars3D, shown only once hurt (rule 11); sparks from one ShaderBursts pool with `life`
#     (rules 8, 20); shake through CameraShake (rule 15)
#   - taps pick the critter drawn nearest within 10% of the screen width (rule 14) and go through CommandDispatcher
#   - the rules (CatchGame) are pure; this screen only draws their events
#   - Platform: SaveManager for the best score, submitScore, track; paused/resumed stop the round; Back exits
#   - autoplay (`-- --autoplay`, `?autoplay=1`): AutoPlayer taps like a finger, so a run shows the whole game
#   - HUD text changes only when its value changes (rule 12)
# Last Updated At: 2026-11-13
# @author EMPANADA
class_name GameScreen
extends Node3D

const TICK: float = 0.25                 # seconds per rules tick; movement is smoothed in between
const UNIT: float = 0.01                 # metres per field unit: the field is 10 x 16 m
const BODY_Y: float = 0.35
const BAR_Y: float = 0.95
const TAP_SHARE: float = 0.10            # a tap picks a critter drawn within this share of the screen width
const BOARD: String = "catch"            # the leaderboard's id
const SPARK_SHADER: Shader = preload("res://addons/empanada_kit/ShaderBursts/spark.gdshader")
const HEALTHY: Color = Color("#ff4fa3")
const HURT: Color = Color("#ffd84d")

var game: CatchGame

var _dispatcher := CommandDispatcher.new()
var _loading := LoadingScreen.new()
var _camera := Camera3D.new()
var _critters := MultiMeshInstance3D.new()
var _bars := BatchedBars3D.new()
var _sparks := ShaderBursts.new()
var _shake := CameraShake.new()
var _ring := MeshInstance3D.new()
var _materials: Array = []               # everything this screen draws, for the warm-up
var _from: Array[Vector3] = []
var _to: Array[Vector3] = []
var _since_tick: float = 0.0
var _paused: bool = false
var _bot: AutoPlayer = AutoPlayer.new() if AutoPlayer.wanted() else null
var _ring_id: int = -1
var _ring_left: float = 0.0
var _ui := RoundUi.new()                 # score, time, results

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
	await _loading.run([], _warmItems())
	await SaveManager.waitLoaded()
	_start()

func _exit_tree() -> void:
	Platform.paused.disconnect(_onPaused)
	Platform.resumed.disconnect(_onResumed)
	Platform.back_requested.disconnect(_onBack)

func _process(delta: float) -> void:
	_updateRing(delta)
	if _bot and not _paused:
		var id := _bot.tick(delta, game)
		if id >= 0:
			_tapAt(_camera.unproject_position(_bodyAt(id)))
	if game == null or _paused or game.isOver():
		return
	_since_tick += delta
	if _since_tick >= TICK:
		_since_tick -= TICK
		_from = _to.duplicate()
		for e in game.step():
			_play(e)
	_drawCritters(clampf(_since_tick / TICK, 0.0, 1.0))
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
# DOCU: Draw one event from the rules
func _play(e: Dictionary) -> void:
	match e.type:
		"move":
			_to[e.id] = _world(e.x, e.y)
		"hit":
			var at := _bodyAt(e.id)
			_bars.setFill(e.id, e.hp / float(CatchGame.HP))
			for i in 8:
				_sparks.emit(at, Vector3(randf_range(-1, 1), randf_range(0.6, 1.6), randf_range(-1, 1)) * 2.5, HURT)
			_ring_id = e.id
			_ring_left = 0.4
			_ring.visible = true
		"caught":
			var at := _bodyAt(e.id)
			for i in 24:
				_sparks.emit(at, Vector3(randf_range(-1, 1), randf_range(0.8, 2.0), randf_range(-1, 1)) * 3.5, HEALTHY)
			_shake.add(0.35)
			Platform.track("caught", {"score": e.score})
		"spawn":
			_from[e.id] = _world(e.x, e.y)
			_to[e.id] = _from[e.id]
			_bars.hideBar(e.id)
		"over":
			_finish(e.score)

# ==================== ROUND ====================
func _start() -> void:
	game = CatchGame.new(int(Time.get_ticks_usec() % 2147483647))
	_from.clear()
	_to.clear()
	for c in game.critters:
		_from.append(_world(c.x, c.y))
		_to.append(_from.back())
		_bars.hideBar(c.id)
	_since_tick = 0.0
	_ui.hideResults()
	_drawCritters(0.0)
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
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#141a3f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8890c0")
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.shadow_enabled = false           # rule 6: shadows only as a player setting, off by default
	add_child(sun)
	var w := CatchGame.WIDTH * UNIT
	var h := CatchGame.HEIGHT * UNIT
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color("#2b3478")
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(w + 2.0, h + 2.0)
	ground.material_override = ground_mat
	ground.position = Vector3(w / 2.0, 0, h / 2.0)
	add_child(ground)
	var reach := maxf(h * 0.75, w * 1.2)
	_camera.position = Vector3(w / 2.0, reach * 0.95, h + reach * 0.35)
	add_child(_camera)
	_camera.look_at(Vector3(w / 2.0, 0, h * 0.48))
	_camera.make_current()
	var body_mat := StandardMaterial3D.new()
	body_mat.vertex_color_use_as_albedo = true
	var body := SphereMesh.new()         # ~250 triangles: rule 5
	body.radius = BODY_Y
	body.height = BODY_Y * 2.0
	body.radial_segments = 16
	body.rings = 8
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = body
	mm.instance_count = CatchGame.CRITTERS
	_critters.multimesh = mm
	_critters.material_override = body_mat
	_critters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_critters)
	_bars.reserve(CatchGame.CRITTERS)
	for i in CatchGame.CRITTERS:
		_bars.hideBar(_bars.addBar())
	add_child(_bars)
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * 0.14
	_sparks.setup(SPARK_SHADER, dot, 2048)
	_sparks.life = 0.5                   # rule 20: the pool stops drawing when its sparks are over
	add_child(_sparks)
	_shake.camera = _camera
	add_child(_shake)
	var ring_mat := StandardMaterial3D.new()  # made now, not on the first tap, so the warm-up compiles it
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = HURT
	ring_mat.no_depth_test = true
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.55
	_ring.mesh = torus
	_ring.material_override = ring_mat
	_ring.visible = false
	add_child(_ring)
	_materials = [ground_mat, body_mat, _bars.material, _sparks.material, ring_mat]

func _warmItems() -> Array:
	return _materials + RoundUi.fontItems()

func _drawCritters(t: float) -> void:
	var mm := _critters.multimesh
	for c in game.critters:
		var p := _from[c.id].lerp(_to[c.id], t)
		mm.set_instance_transform(c.id, Transform3D(Basis.IDENTITY, p + Vector3(0, BODY_Y, 0)))
		mm.set_instance_color(c.id, HEALTHY if c.hp == CatchGame.HP else HURT)
		_bars.setPosition(c.id, p + Vector3(0, BAR_Y, 0))

func _updateRing(delta: float) -> void:
	if _ring_left <= 0.0:
		return
	_ring_left -= delta
	_ring.visible = _ring_left > 0.0
	if _ring_id >= 0 and _ring_id < _to.size():
		var t := clampf(_since_tick / TICK, 0.0, 1.0)
		_ring.position = _from[_ring_id].lerp(_to[_ring_id], t) + Vector3(0, 0.05, 0)

# ==================== HELPERS ====================
# The critter drawn nearest to a screen point, if within TAP_SHARE of the screen width; -1 if none
func _pick(at: Vector2) -> int:
	var best := -1
	var best_px := get_viewport().get_visible_rect().size.x * TAP_SHARE
	var t := clampf(_since_tick / TICK, 0.0, 1.0)
	for c in game.critters:
		var p := _from[c.id].lerp(_to[c.id], t) + Vector3(0, BODY_Y, 0)
		if _camera.is_position_behind(p):
			continue
		var d := at.distance_to(_camera.unproject_position(p))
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

func _bodyAt(id: int) -> Vector3:
	return _from[id].lerp(_to[id], clampf(_since_tick / TICK, 0.0, 1.0)) + Vector3(0, BODY_Y, 0)

func _world(x: int, y: int) -> Vector3:
	return Vector3(x * UNIT, 0, y * UNIT)
