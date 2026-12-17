// File: addons/empanada_kit/BatchedSprites/sprite_2d.gdshader
// DOCU: Animated 2D sprites for BatchedSprites2D: one MultiMeshInstance2D, each instance picking its frame from the
// sheet (the node's texture) by time. INSTANCE_CUSTOM: x = first frame, y = frame count, z = fps, w = phase
// (seconds). The instance colour tints.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type canvas_item;

uniform vec2 grid = vec2(8.0, 1.0);      // columns, rows of frames

void vertex() {
	float f = INSTANCE_CUSTOM.x + mod(floor((TIME + INSTANCE_CUSTOM.w) * INSTANCE_CUSTOM.z), max(INSTANCE_CUSTOM.y, 1.0));
	vec2 cell = vec2(mod(f, grid.x), floor(f / grid.x));
	UV = (cell + UV) / grid;
}
