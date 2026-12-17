// File: addons/empanada_kit/EffectShaders/dust_puff.gdshader
// DOCU: Dust and smoke puffs for ShaderBursts: a soft camera-facing puff that starts small where it spawned, drifts
// with its velocity (INSTANCE_CUSTOM.xyz) while slowing, swells, and fades over `life`. COLOR tints it (tan for
// footstep dust, dark grey for explosion smoke). Spawn time in INSTANCE_CUSTOM.w.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform float now = 0.0;
uniform float life = 0.8;
uniform float size = 0.7;                // metres across at the end

varying float age;
varying float seed;
varying vec4 tint;

void vertex() {
	age = (now - INSTANCE_CUSTOM.w) / life;
	seed = INSTANCE_CUSTOM.w;
	tint = COLOR;
	float alive = step(0.0, age) * step(age, 1.0);
	float a = clamp(age, 0.0, 1.0);
	vec3 p = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * life * (a - 0.5 * a * a) + vec3(0.0, 0.15 + a * 0.3, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(p, 1.0));
	VERTEX *= size * (0.3 + 0.7 * sqrt(a)) * alive;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float n = texture(noise, UV * 0.9 + vec2(seed * 5.3, age * 0.2)).r;
	float a = (1.0 - smoothstep(0.35 + n * 0.4, 1.0, d)) * (1.0 - age) * 0.7;
	if (a <= 0.01) {
		discard;
	}
	ALBEDO = tint.rgb * (0.85 + n * 0.3);
	ALPHA = a;
}
