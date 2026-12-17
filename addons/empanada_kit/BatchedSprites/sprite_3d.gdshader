// File: addons/empanada_kit/BatchedSprites/sprite_3d.gdshader
// DOCU: Animated sprites for BatchedSprites3D: camera-facing quads in one MultiMesh, each picking its frame from
// the sheet by time. INSTANCE_CUSTOM: x = first frame, y = frame count, z = fps, w = phase (seconds).
// COLOR tints; alpha 0 hides. See-through pixels are cut (no sorting needed, no blending cost).
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D sheet : source_color, filter_linear;
uniform vec2 grid = vec2(8.0, 1.0);      // columns, rows of frames

varying vec4 tint;

void vertex() {
	float f = INSTANCE_CUSTOM.x + mod(floor((TIME + INSTANCE_CUSTOM.w) * INSTANCE_CUSTOM.z), max(INSTANCE_CUSTOM.y, 1.0));
	vec2 cell = vec2(mod(f, grid.x), floor(f / grid.x));
	UV = (cell + UV) / grid;
	tint = COLOR;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a * tint.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb * tint.rgb;
}
