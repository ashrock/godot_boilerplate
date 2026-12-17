// File: addons/empanada_kit/EffectShaders/shockwave.gdshader
// DOCU: Shockwaves for ShaderBursts: a ring flat on the ground that races out from where it started (spawn time in
// INSTANCE_CUSTOM.w) and bends what's under it by reading the screen texture, with a faint bright rim. Fades out
// over `life`.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float now = 0.0;
uniform float life = 0.6;
uniform float reach = 3.0;               // metres across at the end
uniform float strength = 0.03;

varying float age;

void vertex() {
	age = (now - INSTANCE_CUSTOM.w) / life;
	float alive = step(0.0, age) * step(age, 1.0);
	float size = reach * (0.15 + 0.85 * sqrt(clamp(age, 0.0, 1.0))) * alive;
	vec3 p = MODEL_MATRIX[3].xyz + vec3(VERTEX.x * size, 0.05, VERTEX.y * size);
	VERTEX = p;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	vec2 c = UV - 0.5;
	float d = length(c) * 2.0;
	float ring = smoothstep(0.7, 0.9, d) * (1.0 - smoothstep(0.9, 1.0, d)) * (1.0 - age);
	vec2 bend = normalize(c + 0.0001) * ring * strength;
	ALBEDO = texture(screen, SCREEN_UV - bend).rgb + vec3(ring * 0.25);
	ALPHA = step(0.01, ring);
}
