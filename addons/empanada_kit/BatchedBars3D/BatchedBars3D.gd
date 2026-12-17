# File: addons/empanada_kit/BatchedBars3D/BatchedBars3D.gd
# DOCU: Health (or any progress) bars over 3D things, ALL in one draw call: each bar is a camera-facing quad in one
# MultiMesh, and the shader (hp_bar.gdshader) draws its outline, empty part and fill from one number. Use it instead
# of a bar made of nodes per unit (two quads, a Sprite3D, or a ProgressBar in a SubViewport): those cost draw calls
# per unit, like Label3D numbers did.
#   var bars := BatchedBars3D.new()
#   add_child(bars)
#   bars.reserve(64)
#   var b := bars.addBar()
#   bars.setPosition(b, unit.position + Vector3.UP * 1.6)   # every frame it moves
#   bars.setFill(b, hp / float(max_hp))                    # colour goes green -> yellow -> red by default
# Warm `bars.material` with ShaderWarmup.
# Last Updated At: 2026-11-13
# @author Tenkai
class_name BatchedBars3D
extends Node3D

const SHADER: Shader = preload("res://addons/empanada_kit/BatchedBars3D/hp_bar.gdshader")
const STRIDE: int = 20                       # transform 12, colour 4, custom 4 (x = fill)

@export var size: Vector2 = Vector2(0.6, 0.09)   # metres

var material: ShaderMaterial

var _mm: MultiMesh
var _buf := PackedFloat32Array()
var _count: int = 0
var _dirty: bool = false

func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = SHADER
	var quad := QuadMesh.new()
	quad.size = size
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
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

# DOCU: Make room for `n` bars (clears them)
func reserve(n: int) -> void:
	_count = 0
	_buf.resize(n * STRIDE)
	_buf.fill(0.0)
	_mm.instance_count = n
	_mm.visible_instance_count = 0

# DOCU: A new bar, full
# @return: int - its handle, or -1 if reserve() was too small
# Last Updated At: 2026-11-13
# @author Tenkai
func addBar() -> int:
	if _count * STRIDE >= _buf.size():
		push_error("BatchedBars3D: full; reserve() more")
		return -1
	var h := _count
	_count += 1
	_mm.visible_instance_count = _count
	var at := h * STRIDE
	_buf[at] = 1.0
	_buf[at + 5] = 1.0
	_buf[at + 10] = 1.0
	setFill(h, 1.0)
	return h

# DOCU: How full a bar is (0..1); its colour follows unless `colour` is given
func setFill(h: int, fill: float, colour: Color = Color(0, 0, 0, 0)) -> void:
	fill = clampf(fill, 0.0, 1.0)
	if colour.a == 0.0:
		colour = Color("#ff4f4f").lerp(Color("#ffd84d"), clampf(fill * 2.0, 0.0, 1.0)) if fill < 0.5 else Color("#ffd84d").lerp(Color("#63f08a"), (fill - 0.5) * 2.0)
	var at := h * STRIDE
	_buf[at + 12] = colour.r
	_buf[at + 13] = colour.g
	_buf[at + 14] = colour.b
	_buf[at + 15] = 1.0
	_buf[at + 16] = fill
	_dirty = true

# DOCU: Move a bar (call it each frame for bars that follow something)
func setPosition(h: int, p: Vector3) -> void:
	var at := h * STRIDE
	_buf[at + 3] = p.x
	_buf[at + 7] = p.y
	_buf[at + 11] = p.z
	_dirty = true

# DOCU: Hide a bar; setFill shows it again
func hideBar(h: int) -> void:
	_buf[h * STRIDE + 15] = 0.0
	_dirty = true

# DOCU: Bars added since reserve()
func count() -> int:
	return _count
