# File: tests/TestBatchedSprites.gd
# DOCU: BatchedSprites3D and BatchedSprites2D: handles, positions, animation data, hiding, capacity
# Last Updated At: 2026-11-13
# @author Tenkai
extends TestCase

func _sheet() -> Texture2D:
	return ImageTexture.create_from_image(Image.create(16, 2, false, Image.FORMAT_RGBA8))

func testSprites3D() -> void:
	var s := BatchedSprites3D.new()
	tree.root.add_child(s)
	s.setup(_sheet(), Vector2i(8, 1), Vector2.ONE)
	s.reserve(2)
	var a := s.add(Vector3(1, 2, 3))
	var b := s.add(Vector3.ZERO)
	checkEqual([a, b, s.count()], [0, 1, 2], "handles in order")
	checkEqual(s.add(Vector3.ZERO), -1, "a full set refuses more")
	var buf := s._buf
	checkEqual([buf[3], buf[7], buf[11]], [1.0, 2.0, 3.0], "position in the buffer")
	checkEqual([buf[16], buf[17], buf[18]], [0.0, 8.0, 10.0], "a new sprite plays every frame at 10 fps")
	s.play(b, 2, 4, 12.0, 0.5)
	checkEqual([buf[36], buf[37], buf[38], buf[39]], [2.0, 4.0, 12.0, 0.5], "play stored")
	s.setColour(a, Color(1, 1, 1, 0))
	checkEqual(buf[15], 0.0, "alpha 0 hides")
	s.queue_free()

func testSprites2D() -> void:
	var s := BatchedSprites2D.new()
	tree.root.add_child(s)
	s.setup(_sheet(), Vector2i(8, 1), Vector2(48, 48))
	s.reserve(2)
	var a := s.add(Vector2(10, 20))
	var b := s.add(Vector2.ZERO)
	checkEqual([a, b, s.count()], [0, 1, 2], "handles in order")
	checkEqual(s.add(Vector2.ZERO), -1, "a full set refuses more")
	var buf := s._buf
	checkEqual([buf[0], buf[5], buf[3], buf[7]], [1.0, 1.0, 10.0, 20.0], "identity scale and position")
	checkEqual([buf[12], buf[13], buf[14]], [0.0, 8.0, 10.0], "a new sprite plays every frame at 10 fps")
	s.play(b, 2, 4, 12.0, 0.5)
	checkEqual([buf[28], buf[29], buf[30], buf[31]], [2.0, 4.0, 12.0, 0.5], "play stored")
	s.setColour(a, Color(1, 1, 1, 0))
	checkEqual(buf[11], 0.0, "alpha 0 hides")
	s.queue_free()

func testCameraShake() -> void:
	var cam := Camera3D.new()
	tree.root.add_child(cam)
	var shake := CameraShake.new()
	shake.camera = cam
	shake._process(0.5)                      # move off the noise's origin, where it is 0
	shake.add(0.7)
	shake.add(0.7)
	checkEqual(shake.trauma, 1.0, "trauma stops at 1")
	shake._process(0.1)
	check(absf(shake.trauma - 0.88) < 0.001, "trauma fades by itself")
	check(cam.h_offset != 0.0 or cam.v_offset != 0.0, "it moves the picture")
	check(absf(cam.h_offset) <= 2.0 * shake.max_offset and absf(cam.v_offset) <= 2.0 * shake.max_offset, "within its range")
	# Big enough to see, and jittering: over 30 frames at full trauma it must reach a third of max_offset
	var widest := 0.0
	var moves := 0
	var last := cam.h_offset
	for i in 30:
		shake.trauma = 1.0
		shake._process(1.0 / 60.0)
		widest = maxf(widest, Vector2(cam.h_offset, cam.v_offset).length())
		if absf(cam.h_offset - last) > 0.001:
			moves += 1
		last = cam.h_offset
	check(widest > shake.max_offset / 3.0, "full trauma shakes visibly (reached %.3f of %.2f)" % [widest, shake.max_offset])
	check(moves > 20, "it jitters frame to frame, not a slow drift")
	shake._process(5.0)
	checkEqual([cam.h_offset, cam.v_offset], [0.0, 0.0], "still once the trauma is gone")
	CameraShake.strength = 0.0
	shake.add(1.0)
	shake._process(0.01)
	checkEqual([cam.h_offset, cam.v_offset], [0.0, 0.0], "the player's setting at 0 turns it off")
	CameraShake.strength = 1.0
	shake.free()
	cam.queue_free()
