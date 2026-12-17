// File: addons/empanada_kit/BatchedBars3D/hp_bar.gdshader
// DOCU: Health bars for BatchedBars3D: one camera-facing quad per bar, all in one MultiMesh. Per instance
// INSTANCE_CUSTOM.x = how full (0..1); COLOR = the fill colour (alpha 0 hides the bar). The shader draws the ink
// outline, the dark empty part and the fill, so a bar costs no node and no texture.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 empty : source_color = vec4(0.13, 0.16, 0.42, 1.0);
uniform vec4 ink : source_color = vec4(0.043, 0.055, 0.122, 1.0);
uniform vec2 border = vec2(0.03, 0.18);   // outline thickness, as a share of the bar's width and height

varying float full;
varying vec4 tint;

void vertex() {
	full = INSTANCE_CUSTOM.x;
	tint = COLOR;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	if (tint.a < 0.5) {
		discard;
	}
	bool edge = UV.x < border.x || UV.x > 1.0 - border.x || UV.y < border.y || UV.y > 1.0 - border.y;
	float x = (UV.x - border.x) / (1.0 - 2.0 * border.x);
	ALBEDO = edge ? ink.rgb : (x <= full ? tint.rgb : empty.rgb);
}
