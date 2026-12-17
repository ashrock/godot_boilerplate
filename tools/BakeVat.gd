# File: tools/BakeVat.gd
# DOCU: Bakes a rigged model's animations into textures ("vertex animation textures"), so a whole crowd of it can
# draw as ONE MultiMesh with one material (layer 1, version 2). For each model it:
#   1. merges every surface into one, colouring vertices with their surface's material colour (one material, not 6);
#   2. plays each animation at FPS frames per second and skins every vertex itself (bone pose x bind pose x vertex,
#      by the mesh's weights), in the model's own space;
#   3. saves positions (half floats, RGB) and normals (8-bit, RGB) into two textures, one row block per frame,
#      vertices along the width (exactly as wide as needed), compressed on disk. vat.gdshader blends between frames,
#      so 10 frames per second look smooth.
# Which models: res://tools/bake_vat.json (or the path after --), e.g.
#   {"out": "res://assets/vat/", "fps": 10, "models": {
#     "crab": {"scene": "res://assets/models/crab.glb", "anims": ["walk_side", "claw_attack"], "loop": ["walk_side"]}}}
# Output in "out": <name>_mesh.res, <name>_pos.res, <name>_nrm.res, <name>_vat.json (anims and layout); BakedCrowd
# loads them. Run in the game's project (tools/ isn't exported), again whenever a model or animation changes:
#   godot --headless --path . -s tools/BakeVat.gd [-- res://tools/bake_vat.json]
# Budget: keep crowd models under ~1,000 triangles (rule 16); the textures add to the .pck (about vertices x frames x 9 B
# before compression).
# Last Updated At: 2026-11-13
# @author Tenkai
extends SceneTree

const WIDTH: int = 2048
const CONFIG: String = "res://tools/bake_vat.json"

var FPS: float = 10.0
var OUT: String = "res://assets/vat/"

func _initialize() -> void:
	_run.call_deferred()   # once the tree is up, so the model gets real global transforms

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else CONFIG
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not config is Dictionary or not config.has("models"):
		push_error("BakeVat: no models in %s" % path)
		quit(1)
		return
	FPS = float(config.get("fps", FPS))
	OUT = config.get("out", OUT)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for model_name in config.models:
		_bake(model_name, config.models[model_name])
	quit()

func _bake(model_name: String, spec: Dictionary) -> void:
	var started := Time.get_ticks_msec()
	var root: Node3D = load(spec.scene).instantiate()
	get_root().add_child(root)
	var skeleton: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var mesh_node: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var player: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	var skin: Skin = mesh_node.skin
	var to_root := root.global_transform.affine_inverse() * skeleton.global_transform

	# 1. One surface: positions, normals, weights, bones, colours and indices, all surfaces in a row
	var rest := PackedVector3Array()
	var rest_n := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	var per := 4
	for s in mesh_node.mesh.get_surface_count():
		var arrays := mesh_node.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var mat := mesh_node.get_active_material(s)
		var colour: Color = mat.albedo_color if mat is BaseMaterial3D else Color.WHITE
		per = arrays[Mesh.ARRAY_BONES].size() / verts.size()
		for i in arrays[Mesh.ARRAY_INDEX]:
			indices.append(i + rest.size())
		rest.append_array(verts)
		rest_n.append_array(arrays[Mesh.ARRAY_NORMAL])
		bones.append_array(arrays[Mesh.ARRAY_BONES])
		weights.append_array(arrays[Mesh.ARRAY_WEIGHTS])
		# the material's colour times the vertex's own colour (the crab is painted with vertex colours)
		var painted: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] else PackedColorArray()
		var uses_paint: bool = mat is BaseMaterial3D and mat.vertex_color_use_as_albedo and painted.size() == verts.size()
		for i in verts.size():
			colours.append(colour * painted[i] if uses_paint else colour)
	var count := rest.size()
	var rows := ceili(count / float(WIDTH))
	var width := ceili(count / float(rows))    # no padding: as wide as the vertices need

	# Each skin bind's bone in the skeleton
	var bind_bone := PackedInt32Array()
	for b in skin.get_bind_count():
		var bone := skin.get_bind_bone(b)
		bind_bone.append(bone if bone >= 0 else skeleton.find_bone(skin.get_bind_name(b)))

	# 2. Every animation, frame by frame
	var anims := {}
	var frames_total := 0
	var pos_rows: Array[PackedFloat32Array] = []
	var nrm_rows: Array[PackedFloat32Array] = []
	for anim_name in spec.anims:
		var length := player.get_animation(anim_name).length
		var frames := maxi(1, int(round(length * FPS)))
		anims[anim_name] = {"start": frames_total, "frames": frames, "loop": anim_name in spec.loop}
		player.play(anim_name)
		for f in frames:
			player.seek(f / FPS, true)
			skeleton.force_update_all_bone_transforms()
			var xf: Array[Transform3D] = []
			for b in skin.get_bind_count():
				xf.append(to_root * skeleton.get_bone_global_pose(bind_bone[b]) * skin.get_bind_pose(b))
			var pos := PackedFloat32Array()
			var nrm := PackedFloat32Array()
			pos.resize(rows * width * 4)
			nrm.resize(rows * width * 4)
			for v in count:
				var p := Vector3.ZERO
				var n := Vector3.ZERO
				for k in per:
					var w := weights[v * per + k]
					if w <= 0.0:
						continue
					var t: Transform3D = xf[bones[v * per + k]]
					p += (t * rest[v]) * w
					n += (t.basis * rest_n[v]) * w
				n = n.normalized()
				pos[v * 4] = p.x
				pos[v * 4 + 1] = p.y
				pos[v * 4 + 2] = p.z
				pos[v * 4 + 3] = 1.0
				nrm[v * 4] = n.x * 0.5 + 0.5       # 0..1, so it fits 8 bits; the shader undoes it
				nrm[v * 4 + 1] = n.y * 0.5 + 0.5
				nrm[v * 4 + 2] = n.z * 0.5 + 0.5
				nrm[v * 4 + 3] = 1.0
			pos_rows.append(pos)
			nrm_rows.append(nrm)
		frames_total += frames

	# 3. Save
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = rest
	arrays[Mesh.ARRAY_NORMAL] = rest_n
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var merged := ArrayMesh.new()
	merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ResourceSaver.save(merged, OUT + model_name + "_mesh.res", ResourceSaver.FLAG_COMPRESS)
	for kind in ["pos", "nrm"]:
		var data := PackedFloat32Array()
		for row in (pos_rows if kind == "pos" else nrm_rows):
			data.append_array(row)
		var img := Image.create_from_data(width, rows * frames_total, false, Image.FORMAT_RGBAF, data.to_byte_array())
		img.convert(Image.FORMAT_RGBH if kind == "pos" else Image.FORMAT_RGB8)
		ResourceSaver.save(ImageTexture.create_from_image(img), OUT + model_name + "_" + kind + ".res", ResourceSaver.FLAG_COMPRESS)
	var layout := {"vertices": count, "width": width, "rows_per_frame": rows, "normals": "rgb8", "fps": FPS, "frames": frames_total,
		"anims": anims, "triangles": indices.size() / 3}
	var file := FileAccess.open(OUT + model_name + "_vat.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(layout, " "))
	file.close()
	print("%s: %d vertices, %d triangles, %d frames, texture %dx%d, %d ms" % [
		model_name, count, indices.size() / 3, frames_total, width, rows * frames_total, Time.get_ticks_msec() - started])
	root.queue_free()
