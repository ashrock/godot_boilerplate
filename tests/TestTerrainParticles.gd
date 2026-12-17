# File: tests/TestTerrainParticles.gd
# DOCU: TerrainTiles picks the right edge piece for each ground cell and places bridges and animated tiles;
# ShaderParticles2D keeps per_emitter particles per emitter and refuses past its room.
# Last Updated At: 2026-11-12
# @author Tenkai
extends TestCase

func testTerrainPieces() -> void:
	var tiles := TerrainTiles.new()
	tiles.setup("res://tests/fixtures/tiles/fixture.json")
	# 4 x 3: a ground block 2 wide, 2 tall, a bridge to its right, water under the bridge
	var cells := PackedByteArray([
		0, 0, 0, 0,
		0, 1, 1, 3,
		0, 1, 1, 4,
	])
	tiles.paint(cells, 4, 3)
	check(tiles.ground.get_cell_source_id(Vector2i(0, 0)) == -1, "empty stays empty")
	# Top-left of the block: solid E, SE and S -> E|SE|S = 4|8|16 = 28
	checkEqual(tiles.ground.get_cell_atlas_coords(Vector2i(1, 1)), tiles._blob[28], "top-left edge piece")
	# Bottom-right: solid N, NW, W -> 1|128|64 = 193
	checkEqual(tiles.ground.get_cell_atlas_coords(Vector2i(2, 2)), tiles._blob[193], "bottom-right edge piece")
	checkEqual(tiles.deco.get_cell_atlas_coords(Vector2i(3, 1)), tiles._deco_tiles["bridge_single"], "a bridge")
	checkEqual(tiles.deco.get_cell_atlas_coords(Vector2i(3, 2)), tiles._deco_tiles["anim_0"], "the animated tile")
	check(tiles.ground.tile_set.get_occlusion_layers_count() == 1, "ground can cast shadows")
	check(not tiles.ground.occlusion_enabled and not tiles.deco.occlusion_enabled, "no occluders until asked")
	tiles.shadows = true
	check(tiles.ground.occlusion_enabled, "shadows on")
	check(not tiles.ground.collision_enabled and not tiles.deco.collision_enabled, "no collision until asked")
	tiles.collision = true
	check(tiles.ground.collision_enabled and tiles.deco.collision_enabled, "collision on")
	var ground_data := tiles.ground.get_cell_tile_data(Vector2i(1, 1))
	check(ground_data.get_collision_polygons_count(0) == 1 and not ground_data.is_collision_polygon_one_way(0, 0), "ground is solid")
	var bridge := tiles.deco.get_cell_tile_data(Vector2i(3, 1))
	check(bridge.is_collision_polygon_one_way(0, 0), "a bridge is one-way")
	tiles.free()

func testParticlesRoom() -> void:
	var p := ShaderParticles2D.new()
	p.setup(PlaceholderTexture2D.new(), 10)
	p.reserve(2)
	checkEqual(p.addEmitter(Vector2(5, 5)), 0, "first emitter")
	checkEqual(p.addEmitter(Vector2(9, 9)), 1, "second emitter")
	checkEqual(p.multimesh.visible_instance_count, 20, "10 particles each")
	p.reserve(3)
	checkEqual(p.emitterAt(1), Vector2(9, 9), "reserve keeps what's there")
	checkEqual(p.multimesh.visible_instance_count, 20, "and shows the same particles")
	p.clear()
	checkEqual(p.count(), 0, "cleared")
	p.free()
