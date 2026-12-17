// File: addons/empanada_kit/BatchedText3D/billboard_glyph.gdshaderinc
// DOCU: Billboard quads from one atlas, one MultiMesh instance each: unit icons, HP digits and damage numbers.
// Per instance: transform origin = where it floats; COLOR = tint (alpha 0 hides it); INSTANCE_CUSTOM =
// (u, v of its atlas cell, sideways offset in metres, spawn time). With `life` > 0 an instance rises and fades
// over `life` seconds from its spawn time (damage numbers); `now` is set by the game each frame.
// Included by glyph_solid.gdshader (depth tested, alpha scissor) and glyph_pop.gdshader (always on top, blended).
// Last Updated At: 2026-11-12
// @author Tenkai

uniform sampler2D atlas : source_color, filter_linear;
uniform vec2 cell_uv;           // one cell's size in UV
uniform float now = 0.0;
uniform float life = 0.0;
uniform float rise = 0.9;

varying float fade;

void vertex() {
	float age = now - INSTANCE_CUSTOM.w;
	fade = life > 0.0 ? clamp(1.0 - age / life, 0.0, 1.0) : 1.0;
	vec4 origin = MODEL_MATRIX[3] + vec4(0.0, life > 0.0 ? age / life * rise : 0.0, 0.0, 0.0);
	// face the camera, keep the instance's position (the same billboard StandardMaterial3D makes)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], origin);
	VERTEX.x += INSTANCE_CUSTOM.z;
	UV = INSTANCE_CUSTOM.xy + UV * cell_uv;
}

void fragment() {
	vec4 t = texture(atlas, UV);
	float a = t.a * COLOR.a * fade;
	if (a < 0.02) {
		discard;
	}
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = a;
#ifdef SOLID
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#endif
}
