# File: tests/TestBakedCrowd.gd
# DOCU: BakedCrowd and ShaderBursts: handles, animation data, hiding, capacity, and the effect pool's ring
# Last Updated At: 2026-11-13
# @author Tenkai
extends TestCase

func _crowd() -> BakedCrowd:
	var crowd := BakedCrowd.new()
	var tex := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBAH))
	crowd.setupFrom(BoxMesh.new(), tex, tex, {"width": 4, "rows_per_frame": 1, "fps": 10.0,
		"anims": {"walk": {"start": 0, "frames": 8, "loop": true}, "attack": {"start": 8, "frames": 5, "loop": false}}})
	tree.root.add_child(crowd)
	return crowd

func testCrowdCopies() -> void:
	var crowd := _crowd()
	crowd.reserve(2)
	var a := crowd.add(Transform3D(Basis.IDENTITY, Vector3(1, 2, 3)))
	var b := crowd.add(Transform3D.IDENTITY, Color.RED)
	checkEqual([a, b, crowd.count()], [0, 1, 2], "handles in order")
	checkEqual(crowd.add(Transform3D.IDENTITY), -1, "a full crowd refuses more")
	var buf := crowd._buf
	checkEqual([buf[3], buf[7], buf[11]], [1.0, 2.0, 3.0], "position in the buffer")
	checkEqual(buf[20 + 12], 1.0, "tint red")
	checkEqual([buf[16], buf[17], buf[19]], [0.0, 1.0, 0.0], "added standing: one frame, no loop")
	crowd.play(a, "walk")
	checkEqual([buf[16], buf[17], buf[19]], [0.0, 8.0, 1.0], "walk loops over its 8 frames")
	crowd.play(a, "attack")
	checkEqual([buf[16], buf[17], buf[19]], [8.0, 5.0, 0.0], "attack plays once from frame 8")
	check(absf(crowd.animLength("attack") - 0.5) < 0.001, "5 frames at 10 fps = 0.5 s")
	crowd.hideCopy(b)
	checkEqual([buf[20], buf[25], buf[30]], [0.0, 0.0, 0.0], "hidden: zero scale")
	crowd.queue_free()

func testBurstsRing() -> void:
	var pool := ShaderBursts.new()
	pool.setup(Shader.new(), QuadMesh.new(), 3)
	tree.root.add_child(pool)
	for i in 4:
		pool.emit(Vector3(i, 0, 0), Vector3.UP, Color.WHITE)
	checkEqual(pool._used, 3, "capped at capacity")
	checkEqual(pool._buf[3], 3.0, "the oldest slot reused by the 4th")
	pool._process(0.0)
	checkEqual(pool._mm.visible_instance_count, 3, "draws what was used")
	pool._last_emit = pool.now() - 10.0      # every effect long over
	pool._process(0.0)
	checkEqual(pool._mm.visible_instance_count, 3, "without `life`, it keeps drawing them")
	pool.life = 0.5
	pool._process(0.0)
	checkEqual(pool._mm.visible_instance_count, 0, "with `life`, it stops drawing once the last one ended")
	pool.emit(Vector3.ZERO, Vector3.UP, Color.WHITE)
	pool._process(0.0)
	checkEqual(pool._mm.visible_instance_count, 1, "and draws again on the next emit")
	pool.queue_free()
