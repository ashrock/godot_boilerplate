# File: addons/empanada_kit/ShaderBursts/ShaderBursts.gd
# DOCU: Arena 3D layer 2: a pool of short-lived effects (sparks, projectiles, rings) in ONE MultiMesh whose shader
# animates every instance from its spawn data, so an effect costs one buffer write when it starts and nothing after.
# Per instance: transform origin = where it starts; COLOR = tint; INSTANCE_CUSTOM = (x, y, z, spawn time), where xyz
# is a velocity (sparks) or a path (projectiles); the shader decides. The shader gets `now` every frame. The oldest
# instances are reused after `capacity`. This is the batched alternative to one particle node per hit.
# Last Updated At: 2026-11-12
# @author Tenkai
class_name ShaderBursts
extends Node3D

const STRIDE: int = 20                  # transform 12, colour 4, custom 4

var material: ShaderMaterial
var life: float = 0.0                    # seconds one effect lasts (its shader's life + any trail). Set it: once all
                                         # effects have ended, the pool stops drawing. 0 = always draw what was used.
var _last_emit: float = -1000.0

var _mm: MultiMesh
var _buf := PackedFloat32Array()
var _capacity: int = 0
var _next: int = 0
var _used: int = 0
var _dirty: bool = false
var _started_ms: int = 0

# DOCU: Build the pool
# @param shader: Shader - a spatial shader reading `now` and INSTANCE_CUSTOM
# @param mesh: Mesh - one effect's mesh (a quad for billboards, a small sphere for projectiles)
# @param capacity: int - instances alive at once
# Last Updated At: 2026-11-12
# @author Tenkai
func setup(shader: Shader, mesh: Mesh, capacity: int) -> void:
	_started_ms = Time.get_ticks_msec()
	_capacity = capacity
	material = ShaderMaterial.new()
	material.shader = shader
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = mesh
	_mm.instance_count = capacity
	_mm.visible_instance_count = 0
	_buf.resize(capacity * STRIDE)
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 16384.0
	add_child(node)

# DOCU: Seconds on this pool's clock (what the shader's `now` means)
func now() -> float:
	return (Time.get_ticks_msec() - _started_ms) / 1000.0

# DOCU: Start one effect instance
# @param origin: Vector3 - where it starts
# @param data: Vector3 - velocity or path, as the shader reads it
# @param colour: Color - tint
# Last Updated At: 2026-11-12
# @author Tenkai
func emit(origin: Vector3, data: Vector3, colour: Color) -> void:
	var at := _next * STRIDE
	_buf[at] = 1.0
	_buf[at + 5] = 1.0
	_buf[at + 10] = 1.0
	_buf[at + 3] = origin.x
	_buf[at + 7] = origin.y
	_buf[at + 11] = origin.z
	_buf[at + 12] = colour.r
	_buf[at + 13] = colour.g
	_buf[at + 14] = colour.b
	_buf[at + 15] = colour.a
	_buf[at + 16] = data.x
	_buf[at + 17] = data.y
	_buf[at + 18] = data.z
	_buf[at + 19] = now()
	_last_emit = now()
	_next = (_next + 1) % _capacity
	_used = mini(_used + 1, _capacity)
	_dirty = true

# DOCU: Forget every effect (a new battle)
func clear() -> void:
	_used = 0
	_next = 0
	_mm.visible_instance_count = 0

func _process(_delta: float) -> void:
	# Once filled, a pool would draw its whole capacity forever (dead effects are still vertices: Arena 3D 0.10.1
	# carried ~270,000 extra triangles and lost ~6 fps). With `life` set it stops drawing when the last effect ends.
	if life > 0.0 and _used > 0 and not _dirty and now() - _last_emit > life:
		clear()
	if _dirty:
		_mm.buffer = _buf
		_mm.visible_instance_count = _used
		_dirty = false
	material.set_shader_parameter("now", now())
