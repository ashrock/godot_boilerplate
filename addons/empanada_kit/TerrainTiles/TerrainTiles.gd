# File: addons/empanada_kit/TerrainTiles/TerrainTiles.gd
# DOCU: A tileset from tools/art-prep.py (its JSON) as two TileMapLayers: `ground` (the 47 shape pieces and terrain
# platforms, painted by terrain.gdshader from the rock and grass textures by world position) and `deco` (bridge
# pieces and the animated tile). paint() picks every ground tile's piece from its 8 neighbours, so you only say
# what each cell is. Solid ground tiles carry a light occluder for shadows from PointLight2D, but only while
# `shadows = true`: a TileMapLayer makes one occluder per tile, and copies of a big map ran Godot out of room for them
# (Yungib, 2026-11-12: millions of occluders, "Parameter mem is null" in initialize_rid). Copies of `ground`
# (background layers) should keep occlusion_enabled off.
#   var tiles := TerrainTiles.new()
#   add_child(tiles)
#   tiles.setup("res://assets/tiles/cave.json")
#   tiles.paint(cells, width, height)     # PackedByteArray row by row: 1 ground, 2 platform, 3 bridge, 4 animated
# Collision (physics layer 0): ground tiles are solid squares; terrain platforms and bridges are one-way, their top
# half. Off until `collision = true`, like shadows: a layer that doesn't collide shouldn't make physics bodies.
# Warm `tiles.material_terrain` (the terrain shader) on the loading screen.
# Last Updated At: 2026-11-12
# @author Tenkai
class_name TerrainTiles
extends Node2D

const SHADER: Shader = preload("res://addons/empanada_kit/TerrainTiles/terrain.gdshader")
const GROUND: int = 1
const PLATFORM: int = 2
const BRIDGE: int = 3
const ANIMATED: int = 4
const FRAME_SECONDS: float = 0.15
# Neighbour bits, as art-prep.py: N, NE, E, SE, S, SW, W, NW
const BITS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1),
	Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]

var ground: TileMapLayer
var deco: TileMapLayer
var material_terrain: ShaderMaterial
var tile: int = 32
## Ground, platforms and bridges collide (physics layer 0); off by default
var collision: bool = false:
	set(on):
		collision = on
		if ground:
			ground.collision_enabled = on
			deco.collision_enabled = on
## Ground tiles cast shadows from lights with shadows on; off by default (one occluder per tile costs)
var shadows: bool = false:
	set(on):
		shadows = on
		if ground:
			ground.occlusion_enabled = on

var _blob: Dictionary = {}          # blob mask -> atlas coords
var _platforms: Dictionary = {}     # left/mid/right/single -> atlas coords
var _deco_tiles: Dictionary = {}    # bridge_left.. / anim_0 -> atlas coords

# DOCU: Loads the tileset's JSON and sheets and makes the TileSet, the terrain material and the two layers.
# @param json_path: String - art-prep.py's JSON (its sheets sit next to it)
func setup(json_path: String) -> void:
	var dir := json_path.get_base_dir() + "/"
	var layout: Dictionary = (load(json_path) as JSON).data
	tile = int(layout.tile)
	var ter: Dictionary = layout.terrain
	material_terrain = ShaderMaterial.new()
	material_terrain.shader = SHADER
	material_terrain.set_shader_parameter("rock_tex", load(dir + String(ter.rock)))
	material_terrain.set_shader_parameter("grass_tex", load(dir + String(ter.grass)))
	material_terrain.set_shader_parameter("texture_px", float(ter.texture_px))
	material_terrain.set_shader_parameter("ink", Vector3(ter.ink[0], ter.ink[1], ter.ink[2]) / 255.0)
	var tile_set_res := TileSet.new()
	tile_set_res.tile_size = Vector2i(tile, tile)
	tile_set_res.add_occlusion_layer()
	tile_set_res.add_physics_layer()
	var src := _source(load(dir + String(ter.atlas)))
	tile_set_res.add_source(src, 0)                      # first: tiles get the set's occlusion layer
	var square := OccluderPolygon2D.new()
	var h := tile / 2.0
	var full := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	var top := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, 0), Vector2(-h, 0)])
	square.polygon = full
	for mask in ter.blob:
		var at := Vector2i(ter.blob[mask][0], ter.blob[mask][1])
		_blob[int(mask)] = at
		src.create_tile(at)
		src.get_tile_data(at, 0).set_occluder(0, square)
		_collide(src.get_tile_data(at, 0), full, false)
	for kind in ter.platforms:
		var at := Vector2i(ter.platforms[kind][0], ter.platforms[kind][1])
		_platforms[kind] = at
		src.create_tile(at)
		_collide(src.get_tile_data(at, 0), top, true)
	var deco_layout: Dictionary = layout.deco
	if deco_layout.atlas:
		var dsrc := _source(load(dir + String(deco_layout.atlas)))
		tile_set_res.add_source(dsrc, 1)                 # first, so its tiles get the physics layer
		for id in deco_layout.tiles:
			var info: Dictionary = deco_layout.tiles[id]
			var at := Vector2i(info.x, info.y)
			_deco_tiles[id] = at
			if id.begins_with("anim_") and id != "anim_0":
				continue                                    # later frames of anim_0's animation
			dsrc.create_tile(at)
			if info.get("solid", false):
				_collide(dsrc.get_tile_data(at, 0), top if info.get("one_way", false) else full, info.get("one_way", false))
			if info.has("frames"):
				dsrc.set_tile_animation_frames_count(at, int(info.frames))
				for f in int(info.frames):
					dsrc.set_tile_animation_frame_duration(at, f, FRAME_SECONDS)
	ground = TileMapLayer.new()
	ground.tile_set = tile_set_res
	ground.material = material_terrain
	ground.occlusion_enabled = shadows
	ground.collision_enabled = collision
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR    # smooth ink edges; the atlas pads its tiles
	add_child(ground)
	deco = TileMapLayer.new()
	deco.tile_set = tile_set_res
	deco.occlusion_enabled = false
	deco.collision_enabled = collision
	deco.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(deco)

# DOCU: Fills both layers from a grid of cells (row by row): 1 ground, 2 terrain platform, 3 bridge, 4 animated tile.
func paint(cells: PackedByteArray, width: int, height: int) -> void:
	ground.clear()
	deco.clear()
	for y in height:
		for x in width:
			var kind := cells[y * width + x]
			if kind == GROUND:
				ground.set_cell(Vector2i(x, y), 0, _blob[_mask(cells, width, height, x, y)])
			elif kind == PLATFORM:
				ground.set_cell(Vector2i(x, y), 0, _platforms[_run(cells, width, x, y, kind)])
			elif kind == BRIDGE and _deco_tiles.has("bridge_mid"):
				deco.set_cell(Vector2i(x, y), 1, _deco_tiles["bridge_" + _run(cells, width, x, y, kind)])
			elif kind == ANIMATED and _deco_tiles.has("anim_0"):
				deco.set_cell(Vector2i(x, y), 1, _deco_tiles["anim_0"])

func _collide(data: TileData, points: PackedVector2Array, one_way: bool) -> void:
	data.add_collision_polygon(0)
	data.set_collision_polygon_points(0, 0, points)
	data.set_collision_polygon_one_way(0, 0, one_way)

func _source(texture: Texture2D) -> TileSetAtlasSource:
	var src := TileSetAtlasSource.new()
	src.texture = texture
	src.texture_region_size = Vector2i(tile, tile)
	return src

# The 47-piece mask: a neighbour bit for each solid neighbour, a corner kept only when both sides next to it are solid
func _mask(cells: PackedByteArray, width: int, height: int, x: int, y: int) -> int:
	var bits := 0
	for i in 8:
		var n := Vector2i(x, y) + BITS[i]
		var solid := n.x >= 0 and n.y >= 0 and n.x < width and n.y < height and cells[n.y * width + n.x] == GROUND
		if solid:
			bits |= 1 << i
	for corner in [1, 3, 5, 7]:                         # NE, SE, SW, NW need both sides next to them
		var sides: int = (1 << (corner - 1)) | (1 << ((corner + 1) % 8))
		if bits & sides != sides:
			bits &= ~(1 << corner)
	return bits

func _run(cells: PackedByteArray, width: int, x: int, y: int, kind: int) -> String:
	var left := x > 0 and cells[y * width + x - 1] == kind
	var right := x < width - 1 and cells[y * width + x + 1] == kind
	return "mid" if left and right else "left" if right else "right" if left else "single"
