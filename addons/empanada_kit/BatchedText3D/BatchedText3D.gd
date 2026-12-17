# File: addons/empanada_kit/BatchedText3D/BatchedText3D.gd
# DOCU: 3D text for many labels in two draw calls: floating labels (HP, names, counters) and pop-up numbers
# (damage, heals, coins) drawn as glyph sprites from one atlas (tools/make-glyph-atlas.py), all in one MultiMesh each.
# Use it instead of a Label3D per number: on the test phone, Label3D damage numbers dropped a 24 v 24 battle to
# 28 fps at 3 per hit; with this, 128 per hit held 49 fps (PROGRESS.md, Arena 3D 0.2).
#   var text := BatchedText3D.new()
#   add_child(text)
#   text.setup(SheetAtlas.open("res://assets/atlas/glyphs_sheet.json"))
#   var hp := text.addLabel("100")            # a handle
#   text.setPosition(hp, unit.position + Vector3.UP * 1.6)   # every frame it moves
#   text.setText(hp, "87")
#   text.pop(unit.position + Vector3.UP * 1.8, "-13", Color("#ff6b6b"))   # rises and fades by itself
# Labels face the camera, are depth tested and hold up to `max_chars` characters (others are cut). Pops are drawn
# on top, rise `pop_rise` metres and fade over `pop_life` seconds in the shader, so they cost no work per frame; the
# oldest are reused after `pop_capacity` glyphs. A character missing from the atlas is left blank. Characters sit
# side by side by their own widths (the atlas's "advance"), so "100" has no gaps; `tracking` tightens or loosens it.
# Last Updated At: 2026-11-12
# @author Tenkai
class_name BatchedText3D
extends Node3D

const STRIDE: int = 20                       # floats per instance: transform 12, colour 4, custom 4
const SOLID: Shader = preload("res://addons/empanada_kit/BatchedText3D/glyph_solid.gdshader")
const POP: Shader = preload("res://addons/empanada_kit/BatchedText3D/glyph_pop.gdshader")

@export var glyph_size: Vector2 = Vector2(0.18, 0.24)   # metres
@export var tracking: float = -0.01                      # metres added between characters (negative: outlines overlap)
@export var max_chars: int = 3
@export var pop_scale: float = 1.3
@export var pop_capacity: int = 4096
@export var pop_life: float = 0.7
@export var pop_rise: float = 0.9

var _uv: Dictionary = {}                     # character -> Vector2 (its cell's top-left, in UV)
var _advance: Dictionary = {}                # character -> metres it takes in a line (from the atlas's "advance")
var _labels: MultiMeshInstance3D
var _label_buf := PackedFloat32Array()
var _label_count: int = 0
var _pops: MultiMeshInstance3D
var _pop_buf := PackedFloat32Array()
var _pop_material: ShaderMaterial
var _pop_next: int = 0
var _pop_used: int = 0
var _dirty: bool = false
var _pop_dirty: bool = false
var _started_ms: int = 0

# ==================== LIFECYCLE ====================
func _process(_delta: float) -> void:
	flush()

# ==================== PUBLIC API ====================
# DOCU: Build the two batches from a glyph atlas
# @param frames: Dictionary - SheetAtlas.open() of a make-glyph-atlas.py sheet (ids "glyph_<code point>")
# Last Updated At: 2026-11-12
# @author Tenkai
func setup(frames: Dictionary) -> void:
	_started_ms = Time.get_ticks_msec()
	var sheet: Texture2D
	var cell := Vector2.ZERO
	for frame_id: String in frames:
		if not frame_id.begins_with("glyph_"):
			continue
		var tex: AtlasTexture = frames[frame_id]
		sheet = tex.atlas
		var c := char(int(frame_id.trim_prefix("glyph_")))
		_uv[c] = tex.region.position / Vector2(sheet.get_size())
		# a glyph's own width, so "100" sits tight; older sheets without "advance" use the whole cell
		_advance[c] = float(tex.get_meta("advance", tex.region.size.x)) / tex.region.size.x * glyph_size.x
		cell = tex.region.size / Vector2(sheet.get_size())
	if sheet == null:
		push_error("BatchedText3D: no glyph_ frames in the atlas")
		return
	_labels = _batch(SOLID, sheet, cell, glyph_size)
	_pops = _batch(POP, sheet, cell, glyph_size * pop_scale)
	_pop_material = _pops.material_override
	_pop_material.set_shader_parameter("life", pop_life)
	_pop_material.set_shader_parameter("rise", pop_rise)
	_pop_buf.resize(pop_capacity * STRIDE)
	_pops.multimesh.instance_count = pop_capacity
	_pops.multimesh.visible_instance_count = 0

# DOCU: A new floating label
# @param text: String - up to max_chars characters
# @param colour: Color - tint of the glyphs' white fill
# @return: int - its handle
# Last Updated At: 2026-11-12
# @author Tenkai
func addLabel(text: String = "", colour: Color = Color.WHITE) -> int:
	var handle := _label_count
	_label_count += 1
	_label_buf.resize(_label_count * max_chars * STRIDE)
	_labels.multimesh.instance_count = _label_count * max_chars
	setText(handle, text, colour)
	return handle

# DOCU: Change a label's text (centred) and colour
func setText(handle: int, text: String, colour: Color = Color.WHITE) -> void:
	text = text.left(max_chars)
	var centres := lineCentres(text, 1.0)
	for i in max_chars:
		var at := (handle * max_chars + i) * STRIDE
		if i < text.length() and _uv.has(text[i]):
			_glyph(_label_buf, at, _uv[text[i]], centres[i], colour, 0.0)
		else:
			_label_buf[at + 15] = 0.0            # alpha 0: hidden
	_dirty = true

# DOCU: Move a label (call it each frame for labels that follow something)
func setPosition(handle: int, p: Vector3) -> void:
	for i in max_chars:
		_origin(_label_buf, (handle * max_chars + i) * STRIDE, p)
	_dirty = true

# DOCU: Hide a label; setText shows it again
func hideLabel(handle: int) -> void:
	for i in max_chars:
		_label_buf[(handle * max_chars + i) * STRIDE + 15] = 0.0
	_dirty = true

# DOCU: Drop every label and pop (e.g. a new round); handles start from 0 again
func clear() -> void:
	_label_count = 0
	_label_buf.resize(0)
	_labels.multimesh.instance_count = 0
	_pop_used = 0
	_pop_next = 0
	_pops.multimesh.visible_instance_count = 0

# DOCU: A number that rises and fades by itself (damage, heal, coins)
# @param p: Vector3 - where it starts, in this node's space
# @param text: String - its characters (any length)
# @param colour: Color - tint
# Last Updated At: 2026-11-12
# @author Tenkai
func pop(p: Vector3, text: String, colour: Color) -> void:
	var now := (Time.get_ticks_msec() - _started_ms) / 1000.0
	var centres := lineCentres(text, pop_scale)
	for i in text.length():
		if not _uv.has(text[i]):
			continue
		var at := _pop_next * STRIDE
		_origin(_pop_buf, at, p)
		_glyph(_pop_buf, at, _uv[text[i]], centres[i], colour, now)
		_pop_next = (_pop_next + 1) % pop_capacity
		_pop_used = mini(_pop_used + 1, pop_capacity)
	_pop_dirty = true

# DOCU: Hand changed buffers to the GPU (runs every frame by itself; call it yourself only to force it sooner)
func flush() -> void:
	if _labels == null:
		return
	if _dirty and _label_count > 0:
		_labels.multimesh.buffer = _label_buf
	_dirty = false
	if _pop_dirty:
		_pops.multimesh.buffer = _pop_buf
		_pops.multimesh.visible_instance_count = _pop_used
		_pop_dirty = false
	_pop_material.set_shader_parameter("now", (Time.get_ticks_msec() - _started_ms) / 1000.0)

# DOCU: Where each character's centre goes, in metres from the line's centre: characters sit side by side by their
# own widths plus `tracking`, and the line is centred. A character missing from the atlas takes half a cell.
# @param text: String
# @param scale: float - 1 for labels, pop_scale for pops
# @return: PackedFloat32Array - one centre per character
# Last Updated At: 2026-11-12
# @author Tenkai
func lineCentres(text: String, scale: float) -> PackedFloat32Array:
	var widths := PackedFloat32Array()
	var total := tracking * maxi(text.length() - 1, 0)
	for c in text:
		widths.append(_advance.get(c, glyph_size.x * 0.5))
		total += widths[-1]
	var centres := PackedFloat32Array()
	var x := -total / 2.0
	for w in widths:
		centres.append((x + w / 2.0) * scale)
		x += w + tracking
	return centres

# DOCU: The two materials, for ShaderWarmup behind the loading screen (else the first label or pop stutters)
func materials() -> Array[Material]:
	return [_labels.material_override, _pops.material_override]

# DOCU: Glyph instances in use (labels x max_chars, pops alive or not yet reused), for stats and tests
func instanceCounts() -> Vector2i:
	return Vector2i(_labels.multimesh.instance_count, _pop_used)

# ==================== PRIVATE HELPERS ====================
func _batch(shader: Shader, sheet: Texture2D, cell_uv: Vector2, size: Vector2) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("atlas", sheet)
	mat.set_shader_parameter("cell_uv", cell_uv)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 16384.0             # glyphs can be anywhere; never cull the whole batch
	add_child(node)
	return node

# Identity basis (billboards ignore it), colour, and custom data: cell UV, sideways offset, spawn time
func _glyph(buf: PackedFloat32Array, at: int, uv: Vector2, offset: float, colour: Color, spawned: float) -> void:
	buf[at] = 1.0
	buf[at + 5] = 1.0
	buf[at + 10] = 1.0
	buf[at + 12] = colour.r
	buf[at + 13] = colour.g
	buf[at + 14] = colour.b
	buf[at + 15] = colour.a
	buf[at + 16] = uv.x
	buf[at + 17] = uv.y
	buf[at + 18] = offset
	buf[at + 19] = spawned

func _origin(buf: PackedFloat32Array, at: int, p: Vector3) -> void:
	buf[at + 3] = p.x
	buf[at + 7] = p.y
	buf[at + 11] = p.z
