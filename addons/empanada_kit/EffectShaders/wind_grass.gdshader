// File: addons/empanada_kit/EffectShaders/wind_grass.gdshader
// DOCU: Grass blades bending in the wind, one batch for the whole field (BatchedSprites3D.useShader). Each blade
// leans by a steady breeze plus gusts that roll across the field (a wave over world position), more at its tip;
// gusts also brighten it, so the wind shows as moving light. Opaque: no blending cost.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 root : source_color = vec4(0.12, 0.38, 0.16, 1.0);
uniform vec4 tip : source_color = vec4(0.55, 0.85, 0.35, 1.0);
uniform vec2 wind = vec2(1.0, 0.35);     // direction
uniform float gust_speed = 3.0;

varying float lean;
varying float h;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	h = UV.y < 0.5 ? 1.0 : 0.0;          // QuadMesh: UV.y 0 at the top
	float gust = sin(dot(base.xz, normalize(wind)) * 0.5 - TIME * gust_speed) * 0.5 + 0.5;
	lean = 0.15 + gust * 0.45 + sin(TIME * 7.0 + base.x * 3.0) * 0.04;
	vec2 dir = normalize(wind) * lean * h * 0.5;
	VERTEX.xz += dir;
	VERTEX.y -= lean * h * 0.12;
}

void fragment() {
	ALBEDO = mix(root.rgb, tip.rgb, 1.0 - UV.y) * (0.85 + lean * 0.5);
}
