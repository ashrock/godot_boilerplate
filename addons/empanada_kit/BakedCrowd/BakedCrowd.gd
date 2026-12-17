# File: addons/empanada_kit/BakedCrowd/BakedCrowd.gd
# DOCU: Many animated copies of one model in ONE draw call: the model's animations are baked into textures by
# tools/BakeVat.gd and vat.gdshader poses every copy from them. Use it for any crowd (units, enemies, villagers);
# one AnimationPlayer per character only up to about 16 on screen (docs/RENDERING.md, rows 8-9).
# On the test phone: one model node per unit was smooth to 16 a side; baked crowds to 32, under 30 fps at 147, in
# 18 draw calls.
#   var crabs := BakedCrowd.new()
#   add_child(crabs)
#   crabs.setup("res://assets/vat/crab")           # the files BakeVat wrote: crab_mesh.res, _pos.res, _nrm.res, _vat.json
#   crabs.reserve(40)
#   var c := crabs.add(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.55), Vector3(1, 0, 2)))
#   crabs.play(c, "walk_side")                       # loops if it was baked as a loop
#   crabs.setTransform(c, new_xf)                    # every frame it moves
#   crabs.play(c, "claw_attack")                     # a one-shot holds its last frame; animLength() says how long
# Warm crabs.material behind the loading screen with ShaderWarmup. Turn shadows off for crowds (rule 15).
# Last Updated At: 2026-11-13
# @author Tenkai
class_name BakedCrowd
extends Node3D

const SHADER: Shader = preload("res://addons/empanada_kit/BakedCrowd/vat.gdshader")
const STRIDE: int = 20                      # transform 12, colour 4, custom 4 (first frame, frames, start, loops)

var material: ShaderMaterial
var layout: Dictionary = {}                 # from <name>_vat.json: vertices, width, rows_per_frame, fps, anims

var _mm: MultiMesh
var _buf := PackedFloat32Array()
var _count: int = 0
var _started_ms: int = 0

# ==================== LIFECYCLE ====================
func _process(_delta: float) -> void:
	if _count > 0:
		_mm.buffer = _buf
	material.set_shader_parameter("now", now())

# ==================== PUBLIC API ====================
# DOCU: Load a baked model
# @param base: String - res:// path without the suffix, e.g. "res://assets/vat/crab"
# Last Updated At: 2026-11-13
# @author Tenkai
func setup(base: String) -> void:
	var baked: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + "_vat.json"))
	if not baked is Dictionary:
		push_error("BakedCrowd: no %s_vat.json (in the export, include *.json)" % base)
		return
	setupFrom(load(base + "_mesh.res"), load(base + "_pos.res"), load(base + "_nrm.res"), baked)

# DOCU: Build from already-loaded parts (tests use this)
func setupFrom(mesh: Mesh, positions: Texture2D, normals: Texture2D, baked: Dictionary) -> void:
	_started_ms = Time.get_ticks_msec()
	layout = baked
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("positions", positions)
	material.set_shader_parameter("normals", normals)
	material.set_shader_parameter("width", int(layout.width))
	material.set_shader_parameter("rows_per_frame", int(layout.rows_per_frame))
	material.set_shader_parameter("fps", float(layout.fps))
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = mesh
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # rule 15: no shadows on crowds
	node.extra_cull_margin = 16384.0       # baked poses reach outside the rest mesh's box
	add_child(node)

# DOCU: Make room for `n` copies (call before adding; clears the crowd)
func reserve(n: int) -> void:
	_count = 0
	_buf.resize(n * STRIDE)
	_buf.fill(0.0)
	_mm.instance_count = n
	_mm.visible_instance_count = 0

# DOCU: Add a copy, standing in the first frame of the first animation
# @param xf: Transform3D - where, which way and how big
# @param tint: Color - multiplies the model's colours
# @return: int - its handle
# Last Updated At: 2026-11-13
# @author Tenkai
func add(xf: Transform3D, tint: Color = Color.WHITE) -> int:
	if _count * STRIDE >= _buf.size():
		push_error("BakedCrowd: full; reserve() more")
		return -1
	var h := _count
	_count += 1
	_mm.visible_instance_count = _count
	setTransform(h, xf)
	for c in 4:
		_buf[h * STRIDE + 12 + c] = tint[c]
	hold(h, layout.anims.keys()[0])
	return h

# DOCU: Move, turn or scale a copy
func setTransform(h: int, xf: Transform3D) -> void:
	var at := h * STRIDE
	var b := xf.basis
	_buf[at] = b.x.x
	_buf[at + 1] = b.y.x
	_buf[at + 2] = b.z.x
	_buf[at + 3] = xf.origin.x
	_buf[at + 4] = b.x.y
	_buf[at + 5] = b.y.y
	_buf[at + 6] = b.z.y
	_buf[at + 7] = xf.origin.y
	_buf[at + 8] = b.x.z
	_buf[at + 9] = b.y.z
	_buf[at + 10] = b.z.z
	_buf[at + 11] = xf.origin.z

# DOCU: Play an animation from now; it loops if it was baked as a loop, else it holds its last frame
func play(h: int, anim: String) -> void:
	var info: Dictionary = layout.anims[anim]
	_custom(h, info.start, info.frames, now(), 1.0 if info.loop else 0.0)

# DOCU: Hold one frame of an animation (standing still)
func hold(h: int, anim: String, frame: int = 0) -> void:
	_custom(h, layout.anims[anim].start + frame, 1, now(), 0.0)

# DOCU: Hide a copy (zero scale); setTransform shows it again
func hideCopy(h: int) -> void:
	for i in 12:
		_buf[h * STRIDE + i] = 0.0

# DOCU: Seconds an animation lasts
func animLength(anim: String) -> float:
	return layout.anims[anim].frames / float(layout.fps)

# DOCU: Seconds on this crowd's clock (what the shader's `now` means)
func now() -> float:
	return (Time.get_ticks_msec() - _started_ms) / 1000.0

# DOCU: Copies added since reserve()
func count() -> int:
	return _count

# ==================== PRIVATE HELPERS ====================
func _custom(h: int, first: float, frames: float, start: float, loops: float) -> void:
	var at := h * STRIDE + 16
	_buf[at] = first
	_buf[at + 1] = frames
	_buf[at + 2] = start
	_buf[at + 3] = loops
