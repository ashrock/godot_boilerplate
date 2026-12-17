# File: tests/TestBatchedBars3D.gd
# DOCU: BatchedBars3D: handles, fill and its colour, hiding, capacity
# Last Updated At: 2026-11-13
# @author Tenkai
extends TestCase

func testBars() -> void:
	var bars := BatchedBars3D.new()
	tree.root.add_child(bars)
	bars.reserve(2)
	var a := bars.addBar()
	var b := bars.addBar()
	checkEqual([a, b, bars.count()], [0, 1, 2], "handles in order")
	checkEqual(bars.addBar(), -1, "a full set refuses more")
	var buf := bars._buf
	checkEqual(buf[16], 1.0, "a new bar is full")
	bars.setFill(a, 0.25)
	check(absf(buf[16] - 0.25) < 0.001, "fill stored")
	check(buf[12] > buf[13], "a low bar leans red")
	bars.setFill(a, 2.0)
	checkEqual(buf[16], 1.0, "fill is clamped")
	bars.setPosition(b, Vector3(1, 2, 3))
	checkEqual([buf[23], buf[27], buf[31]], [1.0, 2.0, 3.0], "position in the buffer")
	bars.hideBar(b)
	checkEqual(buf[35], 0.0, "hidden: alpha 0")
	bars.queue_free()
