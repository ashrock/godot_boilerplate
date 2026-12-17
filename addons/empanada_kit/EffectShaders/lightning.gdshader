// File: addons/empanada_kit/EffectShaders/lightning.gdshader
// DOCU: A flickering lightning bolt on a tall camera-facing quad: the bolt's path is read from the noise texture and
// jumps to a new path 12 times a second; a bright core with a glow, additive. INSTANCE_CUSTOM.w = phase (seconds).
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 glow : source_color = vec4(0.55, 0.75, 1.0, 1.0);
uniform float flashes = 12.0;             // new paths per second

varying float phase;

void vertex() {
	phase = INSTANCE_CUSTOM.w;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float step_t = floor((TIME + phase) * flashes);
	float row = fract(step_t * 0.137 + phase);
	float jag = texture(noise, vec2(UV.y * 1.5, row)).r - 0.5;
	float fine = texture(noise, vec2(UV.y * 6.0, row + 0.5)).r - 0.5;
	float d = abs(UV.x - 0.5 - jag * 0.55 - fine * 0.12);
	float on = step(0.35, fract(step_t * 0.618 + phase));             // off some of the time: it flickers
	float core = smoothstep(0.03, 0.0, d);
	float halo = 0.012 / (d + 0.012) * 0.6;
	float a = (core + halo * glow.a) * on * smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.92, UV.y);
	ALBEDO = mix(glow.rgb, vec3(1.0), core) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
