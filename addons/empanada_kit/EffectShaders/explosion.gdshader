// File: addons/empanada_kit/EffectShaders/explosion.gdshader
// DOCU: Explosions for ShaderBursts: a camera-facing fireball that swells fast, burns white -> yellow -> orange, then
// turns to dark smoke and fades, its edge broken up by the noise texture. Spawn time in INSTANCE_CUSTOM.w; lasts `life`.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform float now = 0.0;
uniform float life = 0.9;
uniform float size = 2.2;                // metres across at its biggest

varying float age;
varying float seed;

void vertex() {
	age = (now - INSTANCE_CUSTOM.w) / life;
	seed = INSTANCE_CUSTOM.w;
	float alive = step(0.0, age) * step(age, 1.0);
	float grow = (0.35 + 0.65 * (1.0 - pow(1.0 - clamp(age * 2.5, 0.0, 1.0), 3.0))) * size * alive;
	vec3 p = MODEL_MATRIX[3].xyz + vec3(0.0, 0.6 + age * 0.8, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(p, 1.0));
	VERTEX *= grow;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float n = texture(noise, UV * 1.4 + vec2(seed * 3.7, age * 0.6)).r;
	float edge = 0.55 + 0.45 * n;
	float body = 1.0 - smoothstep(edge - 0.15, edge, d);
	if (body <= 0.01) {
		discard;
	}
	float heat = clamp(1.0 - age * 2.2 - d * 0.6 + n * 0.3, 0.0, 1.0);
	vec3 fire = mix(vec3(1.0, 0.35, 0.05), mix(vec3(1.0, 0.85, 0.3), vec3(1.0), smoothstep(0.7, 1.0, heat)), smoothstep(0.2, 0.7, heat));
	vec3 smoke = vec3(0.18, 0.17, 0.19) * (0.7 + n * 0.5);
	ALBEDO = mix(smoke, fire, smoothstep(0.05, 0.35, heat));
	ALPHA = body * (1.0 - smoothstep(0.6, 1.0, age));
}
