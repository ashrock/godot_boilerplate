// File: addons/empanada_kit/EffectShaders/whirlwind.gdshader
// DOCU: A whirlwind on the ground: a flat quad laid on its position with spinning spiral arms of dust, worked out in
// polar coordinates and broken up by the noise texture. For BatchedSprites3D.useShader(); INSTANCE_CUSTOM.w = phase.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 dust : source_color = vec4(0.72, 0.66, 0.55, 1.0);
uniform float size = 2.4;                // metres across
uniform float spin = 6.0;

varying float phase;

void vertex() {
	phase = INSTANCE_CUSTOM.w;
	vec2 local = (UV - 0.5) * size;
	VERTEX = vec3(local.x, 0.06, local.y);
}

void fragment() {
	vec2 c = UV - 0.5;
	float r = length(c) * 2.0;
	float ang = atan(c.y, c.x);
	float t = TIME + phase;
	float arms = sin(ang * 3.0 + r * 10.0 - t * spin) * 0.5 + 0.5;
	float n = texture(noise, c * 1.5 + vec2(t * 0.2, phase)).r;
	float a = smoothstep(0.45, 0.95, arms * (0.6 + n * 0.6)) * (1.0 - smoothstep(0.6, 1.0, r)) * smoothstep(0.0, 0.15, r);
	ALBEDO = dust.rgb * (0.8 + n * 0.3);
	ALPHA = a * 0.8;
}
