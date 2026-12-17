# File: addons/empanada_kit/ShaderParticles2D/ShaderParticles2D.gd
# DOCU: Many looping 2D particle emitters (torch embers, fire, sparks) in ONE draw call: one MultiMeshInstance2D, one
# instance per particle, moved by particles_2d.gdshader with no CPU work per frame. The batched alternative to a
# GPUParticles2D or CPUParticles2D node per emitter.
#   var embers := ShaderParticles2D.new()
#   add_child(embers)
#   embers.setup(dot_texture, 24)            # particles per emitter
#   embers.reserve(64)                       # emitters
#   var e := embers.addEmitter(Vector2(100, 200))
#   embers.setEmitter(e, p)                  # moving it moves its particles that are already out, too
#   embers.material.set_shader_parameter("velocity", Vector2(0, -60))   # life, spread, gravity, colours: see the shader
# Warm `embers.material` with ShaderWarmup.
# Last Updated At: 2026-11-12
# @author Tenkai
class_name ShaderParticles2D
extends MultiMeshInstance2D

const SHADER: Shader = preload("res://addons/empanada_kit/ShaderParticles2D/particles_2d.gdshader")

var per_emitter: int = 24
var _emitters: int = 0
var _at: PackedVector2Array = []    # each emitter's place, kept here: reading a MultiMesh back is slow on phones

# DOCU: The particle picture and how many particles each emitter keeps in the air
func setup(dot: Texture2D, particles_per_emitter: int, size: Vector2 = Vector2(6, 6)) -> void:
	texture = dot
	per_emitter = particles_per_emitter
	var quad := QuadMesh.new()
	quad.size = size
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("quad", size)

# DOCU: Makes room for n emitters (keeps what's there)
func reserve(n: int) -> void:
	multimesh.instance_count = n * per_emitter              # this clears every instance: put the emitters back
	multimesh.visible_instance_count = _emitters * per_emitter
	for e in _emitters:
		_place(e)

# DOCU: Adds an emitter at p (local to this node); returns its handle. reserve() first.
func addEmitter(p: Vector2) -> int:
	var e := _emitters
	if (e + 1) * per_emitter > multimesh.instance_count:
		push_error("ShaderParticles2D: full; reserve() more")
		return -1
	_at.append(p)
	_place(e)
	_emitters += 1
	multimesh.visible_instance_count = _emitters * per_emitter
	return e

# DOCU: Moves emitter e
func setEmitter(e: int, p: Vector2) -> void:
	_at[e] = p
	for k in per_emitter:
		multimesh.set_instance_transform_2d(e * per_emitter + k, Transform2D(0.0, p))

# DOCU: Where emitter e is
func emitterAt(e: int) -> Vector2:
	return _at[e]

# Writes emitter e's particles: its place, each one's start in the loop and a random number
func _place(e: int) -> void:
	for k in per_emitter:
		var i := e * per_emitter + k
		multimesh.set_instance_transform_2d(i, Transform2D(0.0, _at[e]))
		multimesh.set_instance_custom_data(i, Color(float(k) / per_emitter, fposmod(k * 0.618 + e * 0.377, 1.0), 0.0, 0.0))

# DOCU: Removes every emitter (keeps the room)
func clear() -> void:
	_emitters = 0
	_at.clear()
	multimesh.visible_instance_count = 0

# DOCU: How many emitters there are
func count() -> int:
	return _emitters
