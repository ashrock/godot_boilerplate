# File: tests/TestBatchedText3D.gd
# DOCU: BatchedText3D: labels take max_chars glyphs each, text is centred and cut, missing characters stay blank,
# pops fill a ring that reuses its oldest glyphs
# Last Updated At: 2026-11-12
# @author Tenkai
extends TestCase

func _text() -> BatchedText3D:
	var sheet := ImageTexture.create_from_image(Image.create(100, 10, false, Image.FORMAT_RGBA8))
	var frames := {}
	for i in 10:  # "0".."9", 10 x 10 px cells side by side
		var t := AtlasTexture.new()
		t.atlas = sheet
		t.region = Rect2(i * 10, 0, 10, 10)
		if i == 1:
			t.set_meta("advance", 4)  # "1" is narrow, like a real font's
		frames["glyph_%d" % (48 + i)] = t
	var text := BatchedText3D.new()
	text.pop_capacity = 8
	tree.root.add_child(text)
	text.setup(frames)
	return text

func testLabels() -> void:
	var text := _text()
	var a := text.addLabel("12")
	var b := text.addLabel("98765")
	checkEqual([a, b], [0, 1], "handles in order")
	checkEqual(text.instanceCounts().x, 6, "3 glyphs per label")
	var buf := text._label_buf
	check(absf(buf[0 * 20 + 16] - 0.1) < 0.001, "first glyph of '12' is '1' (u = 0.1)")
	# centred line of a narrow "1" (0.072 m) and a full "2" (0.18 m): the two centres add up to (w1 - w2) / 2
	check(absf(buf[0 * 20 + 18] + buf[1 * 20 + 18] - (0.072 - 0.18) / 2.0) < 0.001, "'12' is centred on its ink, not on fixed steps")
	check(absf(buf[2 * 20 + 15] - 0.0) < 0.001, "third slot of a 2-character label is hidden")
	check(absf(buf[(3 + 2) * 20 + 16] - 0.7) < 0.001, "'98765' is cut to '987'")
	text.setText(a, "1x")
	check(absf(buf[1 * 20 + 15] - 0.0) < 0.001, "a character not in the atlas is blank")
	text.setPosition(b, Vector3(1, 2, 3))
	checkEqual([buf[3 * 20 + 3], buf[3 * 20 + 7], buf[3 * 20 + 11]], [1.0, 2.0, 3.0], "position reaches every glyph")
	text.queue_free()

func testCharactersSitSideBySide() -> void:
	var text := _text()
	text.tracking = 0.0
	var c := text.lineCentres("100", 1.0)  # "1" is 0.072 m wide, "0" 0.18 m
	check(absf((c[0] + 0.036) - (c[1] - 0.09)) < 0.001, "no gap between '1' and '0'")
	check(absf((c[1] + 0.09) - (c[2] - 0.09)) < 0.001, "no gap between '0' and '0'")
	check(absf(c[0] - 0.036 + c[2] + 0.09) < 0.001, "the line is centred")
	text.tracking = 0.02
	var spaced := text.lineCentres("100", 1.0)
	check(absf((spaced[2] - spaced[1]) - (c[2] - c[1]) - 0.02) < 0.001, "tracking adds its gap")
	var big := text.lineCentres("100", 2.0)
	check(absf(big[2] - spaced[2] * 2.0) < 0.001, "pops scale the whole line")
	text.queue_free()

func testPopsRing() -> void:
	var text := _text()
	text.pop(Vector3.ZERO, "123", Color.RED)
	checkEqual(text.instanceCounts().y, 3, "one glyph per character")
	text.pop(Vector3.ZERO, "45678", Color.RED)
	text.pop(Vector3.ZERO, "9", Color.RED)
	checkEqual(text.instanceCounts().y, 8, "capped at pop_capacity")
	check(absf(text._pop_buf[0 * 20 + 16] - 0.9) < 0.001, "the oldest slot was reused for '9'")
	text.flush()
	checkEqual(text._pops.multimesh.visible_instance_count, 8, "all used glyphs drawn")
	text.queue_free()
