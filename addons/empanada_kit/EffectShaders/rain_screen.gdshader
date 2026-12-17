// File: addons/empanada_kit/EffectShaders/rain_screen.gdshader
// DOCU: Rain as one full-screen 2D overlay (a ColorRect over everything): three layers of falling streaks made from a
// hash per column, so it costs one quad whatever the "amount" of rain. It doesn't sit in the world (no depth).
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.7, 0.8, 1.0, 1.0);
uniform float density = 0.35;            // share of columns with a drop

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

float layer(vec2 uv, float cols, float speed, float len) {
	float col = floor(uv.x * cols);
	float h = hash(col);
	float y = fract(uv.y * 0.6 - TIME * speed - h * 7.0);
	float across = 1.0 - abs(fract(uv.x * cols) - 0.5) * 6.0;
	return step(h, density) * smoothstep(1.0 - len, 1.0, y) * clamp(across, 0.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV + vec2(SCREEN_UV.y * 0.08, 0.0);   // a little slant
	float r = layer(uv, 90.0, 1.4, 0.12) * 0.5 + layer(uv + 0.37, 60.0, 1.9, 0.16) * 0.7 + layer(uv + 0.71, 35.0, 2.6, 0.2);
	COLOR = vec4(tint.rgb, clamp(r, 0.0, 1.0) * 0.55);
}
