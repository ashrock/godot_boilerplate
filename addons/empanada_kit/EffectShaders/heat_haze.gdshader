// File: addons/empanada_kit/EffectShaders/heat_haze.gdshader
// DOCU: Heat haze (or a shockwave's wobble): a round camera-facing quad that bends what's behind it, by reading the
// screen texture with a noise offset. Reading the screen makes Godot copy it first, so this tests that cost.
// INSTANCE_CUSTOM.w = phase (seconds).
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float strength = 0.02;

varying float phase;

void vertex() {
	phase = INSTANCE_CUSTOM.w;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float edge = 1.0 - smoothstep(0.25, 0.5, distance(UV, vec2(0.5)));
	vec2 wobble = vec2(texture(noise, UV * 1.3 + vec2(phase, (TIME + phase) * 0.8)).r,
		texture(noise, UV * 1.3 + vec2(0.5 - phase, (TIME + phase) * 0.6)).r) - 0.5;
	ALBEDO = texture(screen, SCREEN_UV + wobble * strength * edge).rgb;
	ALPHA = edge;
}
