# File: tests/TestLoadingScreen.gd
# DOCU: LoadingScreen covers everything, warms one item a frame with its bar filling, ends on Start while sound is
# locked (the first web launch screen), then leaves nothing behind;
# ShaderWarmup reports progress per item
# Last Updated At: 2026-11-13
# @author Tenkai
extends TestCase

func _canvasMaterial() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment() { COLOR = vec4(1.0); }"
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func testWarmupReportsEachItem() -> void:
	var host := Node3D.new()
	tree.root.add_child(host)
	var seen: Array = []
	await ShaderWarmup.warm(host, [_canvasMaterial(), StandardMaterial3D.new(), {"font": ThemeDB.fallback_font, "size": 19}],
		func(done: int, total: int) -> void: seen.append([done, total]))
	checkEqual(seen, [[1, 3], [2, 3], [3, 3]], "one progress call per item, in order")
	await tree.process_frame
	checkEqual(host.get_child_count(), 0, "the warm-up layer and its copies are gone")
	host.queue_free()

func testLoadingScreenRuns() -> void:
	var host := Node3D.new()
	tree.root.add_child(host)
	var loading := LoadingScreen.new()
	loading.fade_seconds = 0.0
	host.add_child(loading)
	checkEqual(loading.layer, 128, "over everything, the warm-up's copies included")
	check(loading.panel.mouse_filter == Control.MOUSE_FILTER_STOP, "taps don't reach the game while it loads")
	var ms: int = await loading.run(["res://icon.png"], [_canvasMaterial(), StandardMaterial3D.new()])
	check(ms >= 0 and loading.ms == ms, "returns the time it took")
	checkEqual(loading.progress(), 1.0, "the bar ends full")
	check(loading.loaded.get("res://icon.png") is Texture2D, "loaded what it was given")
	await tree.process_frame
	checkEqual(host.get_child_count(), 0, "it freed itself")
	host.queue_free()

func testStartButtonWaitsForTheTap() -> void:
	var was: bool = AudioManager._unlocked
	AudioManager._unlocked = false                  # sound locked, as in a web launch before any touch
	var host := Node3D.new()
	tree.root.add_child(host)
	var loading := LoadingScreen.new()
	loading.fade_seconds = 0.0
	host.add_child(loading)
	var done := [false]
	loading.finished.connect(func(_ms: int) -> void: done[0] = true)
	loading.run([], [_canvasMaterial()])
	for i in 30:
		if loading.start.visible:
			break
		await tree.process_frame
	check(loading.start.visible, "ends on the Start button while sound is locked")
	check(not done[0], "and waits there")
	loading.start.pressed.emit()
	await tree.process_frame
	check(done[0], "the tap ends it")
	AudioManager._unlocked = was
	await tree.process_frame
	host.queue_free()

func testNoStartButtonOnceSoundIsOn() -> void:
	var host := Node3D.new()
	tree.root.add_child(host)
	var loading := LoadingScreen.new()
	loading.fade_seconds = 0.0
	host.add_child(loading)
	var was: bool = AudioManager._unlocked
	AudioManager._unlocked = true                   # a later loading screen, or a desktop run
	await loading.run([], [])
	check(not loading.start.visible, "no Start button when sound already plays")
	AudioManager._unlocked = was
	await tree.process_frame
	host.queue_free()
