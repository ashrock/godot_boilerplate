# File: addons/empanada_kit/ShaderWarmup/ShaderWarmup.gd
# DOCU: Draws every given material once, behind the loading screen, so its shader compiles before play instead of as
# a stutter the first time it shows (Tenkai Clash's LoadingScreen does the same). 2D materials go on a 1-pixel
# ColorRect; 3D materials on a small quad in front of the current camera (a temporary camera if there's none),
# once as a plain mesh and once as a one-instance MultiMesh: Godot compiles a separate version for each.
# Effect nodes (GPUParticles3D, CPUParticles3D, a whole effect scene) can be passed too: a copy plays once, so its
# particle shaders compile as well. On the test phone a new shader's first use cost a 130-145 ms frame; warmed, 33-58.
#   var ms := await ShaderWarmup.warm(self, [mat_a, mat_b, spark_particles_template])
# Warm everything a screen will show: bodies, text, effects, and their batched (MultiMesh) materials.
# Fonts too: {"font": f, "size": 28, "outline": 8} draws every character once at that size and outline, so the
# glyphs are made now and not as a stutter when that text first shows (each size + outline pair is new work for a
# normal font; an MSDF font needs it once for all sizes). "chars" overrides the characters.
# ONE ITEM A FRAME (2026-11-13): each item's shaders compile in their own frame, ~0.4 s each on the test phone, so the
# game keeps drawing in between and a loading bar can move. Before, every item went in one frame: Arena 3D's 36 items
# froze the phone for 12-16 s in a single frame, on every launch (phones don't keep compiled shaders between launches).
# Run it under LoadingScreen, which covers the copies (they draw full size: billboards ignore scale) and shows progress.
# Last Updated At: 2026-11-13
# @author Tenkai
class_name ShaderWarmup
extends RefCounted

const LAYER: int = 127                   # 2D copies draw here: over the game, under a LoadingScreen (128)

# Every character a font warm-up draws unless told otherwise: printable ASCII and the peso sign
const WARM_CHARS: String = " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~₱"

# DOCU: Shows each item for one drawn frame, one item a frame, then removes it
# @param host: Node - a node in the tree (the loading screen)
# @param materials: Array - CanvasItemMaterial, BaseMaterial3D, ShaderMaterial (canvas_item or spatial), Node3D or
#   Node2D effect templates (not in the tree; copied), or font sizes ({"font", "size", "outline", "chars"})
# @param progress: Callable - called with (done, total) after each item, e.g. to move a loading bar
# @return: int - milliseconds it took
# Last Updated At: 2026-11-13
# @author Tenkai
static func warm(host: Node, materials: Array, progress: Callable = Callable()) -> int:
	var started := Time.get_ticks_msec()
	var tree := host.get_tree()
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	host.add_child(layer)
	var camera := host.get_viewport().get_camera_3d()
	var own_camera: Camera3D = null
	var done := 0
	for m in materials:
		var made: Array[Node] = []
		var needs_camera: bool = m is Node3D or (m is Material and _is3D(m))
		if needs_camera and camera == null:
			own_camera = Camera3D.new()
			host.add_child(own_camera)
			camera = own_camera
		if m is Node3D:
			# An effect node (GPUParticles3D, CPUParticles3D, any effect scene): a copy plays once in front of the camera,
			# which compiles its particle-process and draw shaders, which a material alone can't
			var copy: Node3D = m.duplicate()
			camera.add_child(copy)
			copy.position = Vector3(0, 0, -1)
			copy.scale = Vector3.ONE * 0.01
			if "emitting" in copy:
				copy.set("emitting", true)
			if copy is GPUParticles3D:
				copy.restart()
			made.append(copy)
		elif m is Material and _is3D(m):
			var quad := MeshInstance3D.new()
			quad.mesh = QuadMesh.new()
			quad.material_override = m
			camera.add_child(quad)
			quad.position = Vector3(0, 0, -1)
			quad.scale = Vector3.ONE * 0.01
			made.append(quad)
			# A MultiMesh draws with its own shader version (instancing): warm that one too, for batched effects
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = quad.mesh
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)
			var batch := MultiMeshInstance3D.new()
			batch.multimesh = mm
			batch.material_override = m
			camera.add_child(batch)
			batch.position = Vector3(0, 0, -1)
			batch.scale = Vector3.ONE * 0.01
			made.append(batch)
		elif m is Node2D:
			# A 2D effect node (GPUParticles2D, CPUParticles2D, a lit sprite): a copy plays once on the warm-up layer
			var copy2: Node2D = m.duplicate()
			layer.add_child(copy2)
			if "emitting" in copy2:
				copy2.set("emitting", true)
			if copy2 is GPUParticles2D:
				copy2.restart()
			made.append(copy2)
		elif m is CanvasItemMaterial or m is ShaderMaterial:
			var rect := ColorRect.new()
			rect.size = Vector2.ONE
			rect.material = m
			layer.add_child(rect)
			made.append(rect)
			# A 2D MultiMesh draws with its own version too (BatchedSprites2D)
			var mm2 := MultiMesh.new()
			mm2.transform_format = MultiMesh.TRANSFORM_2D
			mm2.use_colors = true
			mm2.use_custom_data = true
			mm2.mesh = QuadMesh.new()
			mm2.instance_count = 1
			mm2.set_instance_transform_2d(0, Transform2D.IDENTITY)
			var batch2 := MultiMeshInstance2D.new()
			batch2.multimesh = mm2
			batch2.material = m
			layer.add_child(batch2)
			made.append(batch2)
		elif m is Dictionary and m.has("font"):
			var label := Label.new()
			label.text = m.get("chars", WARM_CHARS)
			label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY   # every glyph on screen, so every glyph is drawn
			label.size = Vector2(host.get_viewport().get_visible_rect().size.x, 0)
			label.add_theme_font_override("font", m.font)
			label.add_theme_font_size_override("font_size", m.get("size", 16))
			label.add_theme_constant_override("outline_size", m.get("outline", 0))
			layer.add_child(label)
			made.append(label)
		# Added before this frame draws; resumed in the next frame, after it drew (and compiled)
		await tree.process_frame
		for node in made:
			node.queue_free()
		done += 1
		if progress.is_valid():
			progress.call(done, materials.size())
	layer.queue_free()
	if own_camera:
		own_camera.queue_free()
	return Time.get_ticks_msec() - started

static func _is3D(m: Material) -> bool:
	if m is BaseMaterial3D:
		return true
	return m is ShaderMaterial and m.shader != null and m.shader.get_mode() == Shader.MODE_SPATIAL
