// File: addons/empanada_kit/EffectShaders/fire.gdshader
// DOCU: A looping flame on a camera-facing quad, from two scrolling reads of a small tiling noise texture: cheap
// (2 texture reads, a few multiplies). For BatchedSprites3D.useShader(); INSTANCE_CUSTOM.w = phase (seconds).
// Additive, so overlapping flames need no sorting.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 hot : source_color = vec4(1.0, 0.9, 0.45, 1.0);
uniform vec4 cool : source_color = vec4(1.0, 0.3, 0.05, 1.0);
uniform float speed = 1.2;

varying float phase;

void vertex() {
	phase = INSTANCE_CUSTOM.w;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float t = (TIME + phase) * speed;
	float n = texture(noise, UV * vec2(1.0, 0.7) + vec2(phase, t)).r * 0.6
		+ texture(noise, UV * vec2(2.1, 1.4) + vec2(-phase, t * 1.8)).r * 0.4;
	float up = 1.0 - UV.y;                          // 0 at the bottom, 1 at the top
	float body = 1.0 - abs(UV.x - 0.5) * 2.0 / max(1.0 - up * 0.85, 0.05);   // narrows to a tip
	float f = clamp(body * 1.3 - up * 0.6, 0.0, 1.0) * n * 2.2;
	f = smoothstep(0.25, 0.85, f);
	ALBEDO = mix(cool.rgb, hot.rgb, f) * f;
	ALPHA = f;
}
