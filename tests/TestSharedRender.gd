# File: tests/TestSharedRender.gd
# DOCU: The shared render-stress helpers: SheetAtlas cuts the right regions, ShaderWarmup adds and removes its nodes
# Last Updated At: 2026-11-12
# @author Tenkai
extends TestCase

func testSheetAtlasCutsEachFrame() -> void:
	var sheet := ImageTexture.create_from_image(Image.create(68, 36, false, Image.FORMAT_RGBA8))
	var layout := {"image": "t_sheet.png", "size": [68, 36], "frames": [
		{"id": "t_0_0", "x": 2, "y": 2, "w": 32, "h": 32},
		{"id": "t_0_1", "x": 34, "y": 2, "w": 32, "h": 32}]}
	var frames := SheetAtlas.fromLayout(layout, sheet)
	checkEqual(frames.keys(), ["t_0_0", "t_0_1"], "every frame, in order")
	checkEqual(frames.t_0_1.region, Rect2(34, 2, 32, 32), "the second frame's region")
	check(frames.t_0_0.atlas == sheet and frames.t_0_1.atlas == sheet, "one shared texture")
	checkEqual(SheetAtlas.open("res://tests/no_such_sheet.json"), {}, "a missing layout gives nothing")

func testWarmupCleansUp() -> void:
	var host := Node3D.new()
	tree.root.add_child(host)
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment() { COLOR = vec4(1.0); }"
	var flat := ShaderMaterial.new()
	flat.shader = shader
	var sparks := GPUParticles3D.new()
	sparks.process_material = ParticleProcessMaterial.new()
	sparks.draw_pass_1 = QuadMesh.new()
	var font_size := {"font": ThemeDB.fallback_font, "size": 23, "outline": 4}
	var ms: int = await ShaderWarmup.warm(host, [flat, StandardMaterial3D.new(), sparks, font_size])
	check(ms >= 0, "returns the time it took")
	await tree.process_frame  # queue_free lands at the end of the frame
	checkEqual(host.get_child_count(), 0, "no warm-up nodes left (rect, temporary camera, particle copy)")
	check(not sparks.is_inside_tree(), "the template itself stays out of the tree")
	sparks.free()
	host.queue_free()
