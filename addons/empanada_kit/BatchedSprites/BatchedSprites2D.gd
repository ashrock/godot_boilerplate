# File: addons/empanada_kit/BatchedSprites/BatchedSprites2D.gd
# DOCU: Many animated 2D sprites (enemies, coins, bullets, a crowd), ALL in one draw call: one MultiMeshInstance2D,
# and the shader (sprite_2d.gdshader) picks each sprite's frame from the sheet by time. No node per sprite and no
# per-frame script work for the animation. Use it instead of one AnimatedSprite2D per sprite once there are more
# than a few dozen.
#   var coins := BatchedSprites2D.new()
#   add_child(coins)
#   coins.setup(sheet, Vector2i(8, 1), Vector2(48, 48))     # size in pixels
#   coins.reserve(500)
#   var c := coins.add(Vector2(100, 200))                    # plays every frame at 10 fps
#   coins.setPosition(c, p)
# Sprites draw in the order added. Warm `coins.material` with ShaderWarmup.
# Last Updated At: 2026-11-13
# @author Tenkai
class_name BatchedSprites2D
extends Node2D

const SHADER: Shader = preload("res://addons/empanada_kit/BatchedSprites/sprite_2d.gdshader")
const STRIDE: int = 16                       # transform 8, colour 4, custom 4 (first frame, frames, fps, phase)

var _mm: MultiMesh
var _node: MultiMeshInstance2D
var _buf := PackedFloat32Array()
var _count: int = 0
var _frames: int = 1
var _dirty: bool = false

func _init() -> void:
	var shader_material := ShaderMaterial.new()
	shader_material.shader = SHADER
	material = shader_material               # this node's own (CanvasItem) material; the batch below uses it
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_node = MultiMeshInstance2D.new()
	_node.multimesh = _mm
	_node.use_parent_material = true
	add_child(_node)

func _process(_delta: float) -> void:
	if _dirty and _count > 0:
		_mm.buffer = _buf
	_dirty = false

# DOCU: The sheet (frames in a grid of `grid` columns x rows) and each sprite's size in pixels
func setup(sheet: Texture2D, grid: Vector2i, size: Vector2) -> void:
	_node.texture = sheet
	material.set_shader_parameter("grid", Vector2(grid))
	_frames = grid.x * grid.y
	var quad := QuadMesh.new()
	quad.size = Vector2(size.x, -size.y)     # 2D's y points down: flip, or the sheet draws upside down
	_mm.mesh = quad

# DOCU: Make room for `n` sprites (clears them)
func reserve(n: int) -> void:
	_count = 0
	_buf.resize(n * STRIDE)
	_buf.fill(0.0)
	_mm.instance_count = n
	_mm.visible_instance_count = 0

# DOCU: A new sprite at `p`, playing every frame at 10 fps from a random point
# @return: int - its handle, or -1 if reserve() was too small
# Last Updated At: 2026-11-13
# @author Tenkai
func add(p: Vector2) -> int:
	if _count * STRIDE >= _buf.size():
		push_error("BatchedSprites2D: full; reserve() more")
		return -1
	var h := _count
	_count += 1
	_mm.visible_instance_count = _count
	var at := h * STRIDE
	_buf[at] = 1.0
	_buf[at + 5] = 1.0
	for c in 4:
		_buf[at + 8 + c] = 1.0
	setPosition(h, p)
	play(h, 0, _frames, 10.0, randf() * 10.0)
	return h

# DOCU: Loop frames first .. first + frames - 1 at `fps`; `phase` (seconds) shifts where in the loop it is
func play(h: int, first: int, frames: int, fps: float, phase: float = 0.0) -> void:
	var at := h * STRIDE + 12
	_buf[at] = first
	_buf[at + 1] = frames
	_buf[at + 2] = fps
	_buf[at + 3] = phase
	_dirty = true

# DOCU: Move a sprite
func setPosition(h: int, p: Vector2) -> void:
	var at := h * STRIDE
	_buf[at + 3] = p.x
	_buf[at + 7] = p.y
	_dirty = true

# DOCU: Tint a sprite; alpha 0 hides it
func setColour(h: int, colour: Color) -> void:
	for c in 4:
		_buf[h * STRIDE + 8 + c] = colour[c]
	_dirty = true

# DOCU: Sprites added since reserve()
func count() -> int:
	return _count
