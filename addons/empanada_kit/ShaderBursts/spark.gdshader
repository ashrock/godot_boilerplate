// File: addons/empanada_kit/ShaderBursts/spark.gdshader
// DOCU: Hit sparks for ShaderBursts: round billboards that fly out with their velocity (INSTANCE_CUSTOM.xyz), fall,
// shrink and fade over `life` seconds from their spawn time (INSTANCE_CUSTOM.w). Added light, no depth writes.
// Last Updated At: 2026-11-12
// @author Tenkai
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform float now = 0.0;
uniform float life = 0.5;
uniform float gravity = 9.0;

varying float fade;

void vertex() {
	float age = now - INSTANCE_CUSTOM.w;
	fade = step(0.0, age) * clamp(1.0 - age / life, 0.0, 1.0);
	vec3 p = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * age + vec3(0.0, -0.5 * gravity * age * age, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(p, 1.0));
	VERTEX *= fade;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	if (d > 1.0 || fade <= 0.0) {
		discard;
	}
	ALBEDO = COLOR.rgb * (1.0 - d) * fade;
}
