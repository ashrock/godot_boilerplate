// File: addons/empanada_kit/EffectShaders/sea.gdshader
// DOCU: Wavy sea water on a plane. Big waves move the vertices (three sine waves summed, with their normal worked
// out exactly), so they need a subdivided plane; small ripples come from two scrolling reads of the noise texture,
// so they cost nothing per vertex. With wave_height 0 on a two-triangle quad it's the flat version (ripples only).
// Lit in the shader (sun direction below), see-through.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 deep : source_color = vec4(0.05, 0.25, 0.55, 1.0);
uniform vec4 shallow : source_color = vec4(0.2, 0.65, 0.85, 1.0);
uniform float wave_height = 0.15;        // metres; 0 = flat
uniform float ripple = 0.35;
uniform vec3 sun = vec3(0.4, 0.8, 0.3);

varying vec3 wave_normal;
varying float crest;
varying vec3 world;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 dirs[3] = vec2[](vec2(1.0, 0.3), vec2(-0.4, 1.0), vec2(0.7, -0.8));
	float lens[3] = float[](7.0, 4.3, 2.9);
	float h = 0.0;
	vec2 slope = vec2(0.0);
	for (int i = 0; i < 3; i++) {
		vec2 d = normalize(dirs[i]);
		float k = 6.2831 / lens[i];
		float a = wave_height / float(i + 1);
		float ph = dot(d, w.xz) * k + TIME * sqrt(9.8 * k);
		h += a * sin(ph);
		slope += d * a * k * cos(ph);
	}
	VERTEX.y += h;
	crest = h / max(wave_height * 1.8, 0.0001);
	wave_normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	world = w;
}

void fragment() {
	vec2 r = vec2(texture(noise, world.xz * 0.15 + vec2(TIME * 0.03, 0.0)).r,
		texture(noise, world.xz * 0.23 + vec2(0.0, TIME * 0.04)).r) - 0.5;
	vec3 n = normalize(wave_normal + vec3(r.x, 0.0, r.y) * ripple);
	vec3 l = normalize(sun);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world);
	float diffuse = clamp(dot(n, l), 0.0, 1.0);
	float spec = pow(clamp(dot(reflect(-l, n), v), 0.0, 1.0), 48.0);
	vec3 c = mix(deep.rgb, shallow.rgb, clamp(0.5 + crest * 0.5, 0.0, 1.0)) * (0.55 + 0.45 * diffuse) + vec3(spec);
	ALBEDO = c;
	ALPHA = 0.85;
}
