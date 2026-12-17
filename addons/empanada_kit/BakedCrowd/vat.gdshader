// File: addons/empanada_kit/BakedCrowd/vat.gdshader
// DOCU: Baked-animation crowds: every instance of one model in one MultiMesh, posed by the shader from textures made
// by tools/BakeVat.gd. Each vertex reads its baked position (half floats) and normal (8-bit, 0..1) for the two frames
// around now and blends them, so 10 baked frames per second still move smoothly (the vertex's index picks the
// column, the frame picks the row block). Per instance INSTANCE_CUSTOM = (first frame of its animation, frame count,
// start time, 1 if it loops); COLOR = tint x the vertex's material colour.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;

uniform sampler2D positions : filter_nearest;
uniform sampler2D normals : filter_nearest;
uniform int width = 2048;
uniform int rows_per_frame = 1;
uniform float fps = 10.0;
uniform float now = 0.0;

// (VERTEX_ID only exists inside vertex(), so the texel is worked out there)
ivec2 texel(int vertex_id, int frame) {
	return ivec2(vertex_id % width, frame * rows_per_frame + vertex_id / width);
}

void vertex() {
	float frames = max(INSTANCE_CUSTOM.y, 1.0);
	bool loops = INSTANCE_CUSTOM.w > 0.5;
	float f = max((now - INSTANCE_CUSTOM.z) * fps, 0.0);
	f = loops ? mod(f, frames) : min(f, frames - 1.0);
	float a = floor(f);
	float b = loops ? mod(a + 1.0, frames) : min(a + 1.0, frames - 1.0);
	float t = f - a;
	int first = int(INSTANCE_CUSTOM.x);
	ivec2 at_a = texel(VERTEX_ID, first + int(a));
	ivec2 at_b = texel(VERTEX_ID, first + int(b));
	VERTEX = mix(texelFetch(positions, at_a, 0).xyz, texelFetch(positions, at_b, 0).xyz, t);
	NORMAL = normalize(mix(texelFetch(normals, at_a, 0).xyz, texelFetch(normals, at_b, 0).xyz, t) * 2.0 - 1.0);
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
