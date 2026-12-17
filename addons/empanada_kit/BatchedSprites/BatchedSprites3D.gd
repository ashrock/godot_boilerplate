# File: addons/empanada_kit/BatchedSprites/BatchedSprites3D.gd
# DOCU: Many animated sprites in a 3D world (2.5D characters, crowds, pickups), ALL in one draw call: each sprite
# is a camera-facing quad in one MultiMesh, and the shader (sprite_3d.gdshader) picks its frame from the sheet by
# time. No node per sprite, no per-frame script work for the animation. Use it instead of one AnimatedSprite3D
# per sprite once there are more than a few dozen.
#   var crowd := BatchedSprites3D.new()
#   add_child(crowd)
#   crowd.setup(sheet, Vector2i(8, 1), Vector2(0.8, 0.8))   # sheet: frames in a grid, left to right, top to bottom
#   crowd.reserve(200)
#   var s := crowd.add(Vector3(2, 0, 3))                     # plays every frame at 10 fps
#   crowd.play(s, 0, 4, 12.0)                                # frames 0-3 at 12 fps
#   crowd.setPosition(s, p)                                  # when it moves
# The quad stands on its position (its bottom edge). Warm `crowd.material` with ShaderWarmup.
# Last Updated At: 2026-11-13
# @author Tenkai
class_name BatchedSprites3D
extends Node3D

const SHADER: Shader = preload("res://addons/empanada_kit/BatchedSprites/sprite_3d.gdshader")
const STRIDE: int = 20                       # transform 12, colour 4, custom 4 (first frame, frames, fps, phase)

var material: ShaderMaterial

var _mm: MultiMesh
var _buf := PackedFloat32Array()
var _count: int = 0
var _frames: int = 1
var _dirty: bool = false

func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = SHADER
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 16384.0
	add_child(node)

func _process(_delta: float) -> void:
	if _dirty and _count > 0:
		_mm.buffer = _buf
	_dirty = false

# DOCU: The sheet (frames in a grid of `grid` columns x rows) and each sprite's size in metres
func setup(sheet: Texture2D, grid: Vector2i, size: Vector2) -> void:
	material.set_shader_parameter("sheet", sheet)
	material.set_shader_parameter("grid", Vector2(grid))
	_frames = grid.x * grid.y
	var quad := QuadMesh.new()
	quad.size = size
	quad.center_offset = Vector3(0, size.y / 2.0, 0)
	_mm.mesh = quad

# DOCU: Draw with your own shader (a looping effect: fire, smoke, lightning...) instead of the sprite sheet. It gets
# the same per-sprite data; INSTANCE_CUSTOM.w is a random phase (seconds) so copies don't move in step. Call after
# setup(); set its textures with material.set_shader_parameter(). `mesh` replaces the quad (a funnel for a tornado, a
# subdivided strip for something that bends).
func useShader(shader: Shader, mesh: Mesh = null) -> void:
	material.shader = shader
	if mesh:
		_mm.mesh = mesh

# DOCU: Make room for `n` sprites (clears them)
func reserve(n: int) -> void:
	_count = 0
	_buf.resize(n * STRIDE)
	_buf.fill(0.0)
	_mm.instance_count = n
	_mm.visible_instance_count = 0

# DOCU: A new sprite at `p`, playing every frame at 10 fps from a random point, so crowds don't move in step
# @return: int - its handle, or -1 if reserve() was too small
# Last Updated At: 2026-11-13
# @author Tenkai
func add(p: Vector3) -> int:
	if _count * STRIDE >= _buf.size():
		push_error("BatchedSprites3D: full; reserve() more")
		return -1
	var h := _count
	_count += 1
	_mm.visible_instance_count = _count
	var at := h * STRIDE
	_buf[at] = 1.0
	_buf[at + 5] = 1.0
	_buf[at + 10] = 1.0
	for c in 4:
		_buf[at + 12 + c] = 1.0
	setPosition(h, p)
	play(h, 0, _frames, 10.0, randf() * 10.0)
	return h

# DOCU: Loop frames first .. first + frames - 1 at `fps`; `phase` (seconds) shifts where in the loop it is
func play(h: int, first: int, frames: int, fps: float, phase: float = 0.0) -> void:
	var at := h * STRIDE + 16
	_buf[at] = first
	_buf[at + 1] = frames
	_buf[at + 2] = fps
	_buf[at + 3] = phase
	_dirty = true

# DOCU: Move a sprite
func setPosition(h: int, p: Vector3) -> void:
	var at := h * STRIDE
	_buf[at + 3] = p.x
	_buf[at + 7] = p.y
	_buf[at + 11] = p.z
	_dirty = true

# DOCU: Tint a sprite; alpha 0 hides it
func setColour(h: int, colour: Color) -> void:
	for c in 4:
		_buf[h * STRIDE + 12 + c] = colour[c]
	_dirty = true

# DOCU: Sprites added since reserve()
func count() -> int:
	return _count
