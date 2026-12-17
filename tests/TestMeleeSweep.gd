# File: tests/TestMeleeSweep.gd
# DOCU: MeleeSweep finds a body in the middle of a 160-degree swing made in one frame, which a check of the two ends
# misses; the blade follows its arc around the arm; each body counts once a swing.
# Last Updated At: 2026-11-13
# @author Tenkai
extends TestCase

func testSweepFindsWhatOneFrameSkips() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	# A bat in the middle of the arc, on layer 2
	var bat := StaticBody2D.new()
	bat.collision_layer = 2
	bat.position = Vector2(60, 0)
	var bat_shape := CollisionShape2D.new()
	bat_shape.shape = CircleShape2D.new()
	(bat_shape.shape as CircleShape2D).radius = 8.0
	bat.add_child(bat_shape)
	world.add_child(bat)
	# A blade on an arm around the origin: overhead, then on the ground the next frame
	var arm := Node2D.new()
	world.add_child(arm)
	var blade := CollisionShape2D.new()
	blade.shape = RectangleShape2D.new()
	(blade.shape as RectangleShape2D).size = Vector2(30, 6)
	blade.position = Vector2(60, 0)
	arm.add_child(blade)
	arm.rotation = deg_to_rad(-80.0)                     # nearly overhead
	await tree.physics_frame
	await tree.physics_frame

	var once := MeleeSweep.new(blade, 2, 1)              # 1 step: only last frame's pose and this one
	var swept := MeleeSweep.new(blade, 2, 6)
	once.step(false)
	swept.step(false)
	arm.rotation = deg_to_rad(80.0)                      # nearly on the ground: it passed the bat on the way
	checkEqual(once.step(true).size(), 0, "checked at the ends only, the swing misses the bat")
	var hits := swept.step(true)
	checkEqual(hits.size(), 1, "swept, the swing finds the bat")
	check(hits.size() == 1 and hits[0] == bat, "and it's the bat")

	arm.rotation = deg_to_rad(-80.0)                     # back up through the bat, same swing
	checkEqual(swept.step(true).size(), 0, "a body counts once a swing")
	swept.startSwing()
	arm.rotation = deg_to_rad(80.0)
	checkEqual(swept.step(true).size(), 1, "a new swing hits it again")
	checkEqual(swept.step(false).size(), 0, "nothing hurts outside the strike")
	world.free()
