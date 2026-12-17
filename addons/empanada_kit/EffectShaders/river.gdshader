// File: addons/empanada_kit/EffectShaders/river.gdshader
// DOCU: A flowing river on a ribbon mesh: UV.x runs along the river (downstream), UV.y across it. Two noise reads
// scroll downstream at different speeds; foam gathers at the banks and where the noise peaks. No vertex work.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 water : source_color = vec4(0.12, 0.45, 0.75, 1.0);
uniform vec4 foam : source_color = vec4(0.9, 0.97, 1.0, 1.0);
uniform float flow = 0.25;               // UV per second downstream
uniform float length_uv = 8.0;           // how many noise tiles fit along the river

void fragment() {
	vec2 uv = vec2(UV.x * length_uv, UV.y);
	float a = texture(noise, uv * vec2(1.0, 0.6) - vec2(TIME * flow * length_uv * 0.12, 0.0)).r;
	float b = texture(noise, uv * vec2(2.3, 1.1) - vec2(TIME * flow * length_uv * 0.2, 0.3)).r;
	float n = a * 0.6 + b * 0.4;
	float bank = smoothstep(0.32, 0.5, abs(UV.y - 0.5));
	float f = clamp(smoothstep(0.62, 0.8, n) + bank * smoothstep(0.3, 0.6, n + 0.2), 0.0, 1.0);
	ALBEDO = mix(water.rgb * (0.8 + n * 0.4), foam.rgb, f);
	ALPHA = mix(0.8, 1.0, f);
}
