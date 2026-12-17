// File: addons/empanada_kit/TerrainTiles/terrain.gdshader
// DOCU: Paints tools/art-prep.py's shape tiles: each tile pixel says how much is rock (R), grass (G), shading (B) and
// covered (A; what's left after rock and grass is ink). Rock and grass come from two seamless textures sampled by
// world position, so neighbouring tiles continue one painting with no repeats. Same maths as art-prep's preview.
// Last Updated At: 2026-11-12
// @author Tenkai
shader_type canvas_item;

uniform sampler2D rock_tex : repeat_enable, filter_linear;
uniform sampler2D grass_tex : repeat_enable, filter_linear;
uniform float texture_px = 256.0;                  // world px before the textures repeat
uniform vec3 ink = vec3(0.13, 0.1, 0.11);

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 s = texture(TEXTURE, UV);
	if (s.a <= 0.0) {
		discard;
	}
	vec2 uv = world / texture_px;
	float shade = s.b * 1.1;
	float ink_part = max(0.0, s.a - s.r - s.g);
	vec3 paint = texture(rock_tex, uv).rgb * s.r * shade + texture(grass_tex, uv).rgb * s.g * shade + ink * ink_part;
	COLOR = vec4(paint / s.a, s.a);
}
