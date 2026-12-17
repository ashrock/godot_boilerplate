# File: tests/TestCutoutPuppet.gd
# DOCU: CutoutPuppet places joints where the layout says and parts on their pivots; actions ease, blend, release once,
# strike only in their window and wait at a hold; reach() puts the elbow where both bones fit; stride() swings a leg.
# Last Updated At: 2026-11-13
# @author Tenkai
extends TestCase

const PARTS: String = "res://tests/fixtures/puppet/parts.json"

func testJointsAndSprites() -> void:
	var p := CutoutPuppet.new()
	Engine.get_main_loop().root.add_child(p)
	p.loadParts(PARTS)
	checkEqual(p.store_scale, 3.0, "store scale from the layout")
	var hip := p.addPivot(p.partAt("leg"))
	var knee := p.addJoint("foot", hip)
	var sprite := p.addSprite(knee, "foot")
	checkEqual(hip.position, Vector2(1, -10), "a joint under root sits at its place")
	checkEqual(knee.position, Vector2(0, 8), "a child joint sits at its place minus its parent's")
	checkEqual(knee.global_position, Vector2(1, -2), "so it lands where the layout says")
	checkEqual(sprite.offset, Vector2(-6, -27), "the picture's pivot is on the joint")
	checkEqual(sprite.scale, Vector2.ONE / 3.0, "drawn at the stored scale")
	p.facing = -1
	p.setBody(10.0)
	check(p.root.scale.x < 0.0, "facing left flips the drawing")
	check(p.root.rotation < 0.0, "and leans it the other way")
	p.free()

func testActions() -> void:
	var p := CutoutPuppet.new()
	var action := {"release": 0.2, "active": [0.1, 0.3], "hold": 0.1, "keys": [[0.0, 0.0], [0.2, 10.0], [0.4, 0.0]]}
	p.play(action)
	var k := p.actionStep(0.03)
	check(k.w > 0.0 and k.w < 1.0, "blends in at the start")
	check(k.values[0] > 0.0 and k.values[0] < 10.0, "eases toward the next key")
	check(not p.isStriking(), "not striking before its window")
	k = p.actionStep(0.1)
	check(p.isStriking(), "striking in its window")
	check(not k.released, "not released yet")
	k = p.actionStep(0.08)
	check(k.released and k.values[0] > 9.5, "released as it passes the key, near its value")
	check(not p.actionStep(0.01).released, "released once")
	p.actionStep(0.5)
	check(not p.isPlaying(), "over after the last key")
	checkEqual(p.actionStep(0.1).w, 0.0, "nothing plays: no weight")

	p.play(action, true)
	p.actionStep(0.5)
	check(p.isPlaying() and not p.isStriking(), "held at the charge: no strike")
	p.releaseHold()
	check(p.actionStep(0.1).released, "let go: on to the release")
	p.free()

func testReachAndStride() -> void:
	var r := CutoutPuppet.reach(Vector2.ZERO, Vector2(10, 0), 6.0, 6.0, Vector2.UP)
	var elbow: Vector2 = r.elbow
	check(r.reached, "in reach")
	check(is_equal_approx(elbow.length(), 6.0) and is_equal_approx(elbow.distance_to(Vector2(10, 0)), 6.0), "both bones fit")
	check(elbow.y > 0.0, "the elbow bends away from UP")
	var far := CutoutPuppet.reach(Vector2.ZERO, Vector2(20, 0), 6.0, 6.0, Vector2.UP, 0.1)
	check(not far.reached and is_equal_approx(far.stretch, 1.1), "out of reach: stretched at most 10%")
	checkEqual(CutoutPuppet.stride(0.0, 30.0, 40.0).x, 0.0, "the thigh starts straight down")
	check(is_equal_approx(CutoutPuppet.stride(PI / 2.0, 30.0, 40.0).x, -30.0), "a quarter on, swung forward")
