// File: addons/empanada_kit/EffectShaders/smoke.gdshader
// DOCU: A rising, see-through smoke column on a camera-facing quad, from two scrolling reads of the tiling noise
// texture. Blended (not additive), so it costs every pixel it covers, and covered pixels stack: smoke is the
// classic overdraw effect. INSTANCE_CUSTOM.w = phase (seconds).
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 tint : source_color = vec4(0.62, 0.64, 0.72, 1.0);
uniform float speed = 0.35;
uniform float density = 0.75;

varying float phase;

void vertex() {
	phase = INSTANCE_CUSTOM.w;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float t = (TIME + phase) * speed;
	float n = texture(noise, UV * 0.8 + vec2(phase, t)).r * 0.65 + texture(noise, UV * 1.7 + vec2(-phase * 0.5, t * 1.6)).r * 0.35;
	float up = 1.0 - UV.y;
	float column = 1.0 - smoothstep(0.15 + up * 0.3, 0.5, abs(UV.x - 0.5));   // widens as it rises
	float fade = smoothstep(0.0, 0.15, up) * (1.0 - smoothstep(0.6, 1.0, up));
	ALBEDO = tint.rgb * (0.75 + n * 0.35);
	ALPHA = clamp(column * fade * smoothstep(0.3, 0.75, n) * density, 0.0, 1.0);
}
