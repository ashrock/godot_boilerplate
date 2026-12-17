// File: addons/empanada_kit/EffectShaders/tornado.gdshader
// DOCU: A tornado: an open funnel mesh (a CylinderMesh, narrow at the bottom) twisted, spun and swayed in the vertex
// shader, with dust streaks from two scrolling reads of the noise texture. For BatchedSprites3D.useShader(shader,
// funnel); INSTANCE_CUSTOM.w = phase (seconds). Stands on its position.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 dust : source_color = vec4(0.62, 0.56, 0.5, 1.0);
uniform float spin = 3.0;                // turns of the pattern, radians per second
uniform float height = 5.0;              // the funnel mesh's height

varying float phase;
varying float h;

void vertex() {
	phase = INSTANCE_CUSTOM.w;
	float t = TIME + phase;
	h = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);
	float a = t * spin + h * 4.0;
	VERTEX.xz = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * VERTEX.xz;
	VERTEX.x += sin(t * 1.3 + h * 3.0) * 0.45 * h;
	VERTEX.z += cos(t * 1.1 + h * 2.5) * 0.3 * h;
	VERTEX.y += height * 0.5;
}

void fragment() {
	float t = TIME + phase;
	float n = texture(noise, vec2(UV.x * 2.0 - t * 0.8, h * 1.5 - t * 0.3)).r;
	float n2 = texture(noise, vec2(UV.x * 5.0 - t * 1.6, h * 3.0)).r;
	float streak = smoothstep(0.4, 0.8, n * 0.6 + n2 * 0.4);
	ALBEDO = dust.rgb * (0.7 + 0.5 * n2);
	ALPHA = streak * (0.35 + 0.5 * h) * smoothstep(0.0, 0.1, h) * (1.0 - smoothstep(0.9, 1.0, h));
}
