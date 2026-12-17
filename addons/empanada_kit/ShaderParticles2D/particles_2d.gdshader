// File: addons/empanada_kit/ShaderParticles2D/particles_2d.gdshader
// DOCU: Looping 2D particles for ShaderParticles2D: each MultiMesh instance is one particle, placed at its emitter by
// the instance transform; the shader moves it by time. INSTANCE_CUSTOM: x = its start in the loop (0-1), y = a random
// number (0-1) for its own direction and speed. No CPU work per frame.
// Last Updated At: 2026-11-12
// @author Tenkai
shader_type canvas_item;

uniform float life = 0.8;                          // seconds a particle lives
uniform vec2 velocity = vec2(0.0, -40.0);          // px a second at the start
uniform float spread = 0.6;                        // radians either way of `velocity`
uniform vec2 gravity = vec2(0.0, -10.0);
uniform vec2 quad = vec2(6.0, 6.0);                // the mesh's size, px
uniform float size_end = 0.3;                      // size at the end, times the start
uniform vec4 colour_start : source_color = vec4(1.0, 0.85, 0.3, 1.0);
uniform vec4 colour_end : source_color = vec4(1.0, 0.25, 0.05, 0.0);

varying float age;

void vertex() {
	float r = INSTANCE_CUSTOM.y;
	age = fract(TIME / life + INSTANCE_CUSTOM.x);
	float a = (fract(r * 7.13) - 0.5) * 2.0 * spread;
	vec2 v = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * velocity * (0.6 + 0.8 * fract(r * 3.71));
	float s = age * life;
	// Shrink about the particle's own middle (UV says which corner this is), then move it
	VERTEX += (UV - 0.5) * quad * (mix(1.0, size_end, age) - 1.0) + v * s + 0.5 * gravity * s * s;
}

void fragment() {
	COLOR = texture(TEXTURE, UV) * mix(colour_start, colour_end, age);
}
