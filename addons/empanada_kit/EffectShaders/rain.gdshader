// File: addons/empanada_kit/EffectShaders/rain.gdshader
// DOCU: Rain as falling streaks, all in one batch (BatchedSprites3D.useShader): each instance sits on the ground at
// its position and falls from `height` again and again, offset by its phase (INSTANCE_CUSTOM.w). The streak stays
// upright and turns about the vertical to face the camera. No script work per drop.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.55, 0.7, 1.0, 1.0);
uniform float height = 8.0;
uniform float speed = 9.0;               // metres per second

void vertex() {
	float t = TIME + INSTANCE_CUSTOM.w;
	vec3 p = MODEL_MATRIX[3].xyz + vec3(0.0, height - mod(t * speed, height), 0.0);
	vec3 to_cam = CAMERA_POSITION_WORLD - p;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	vec3 fwd = cross(right, vec3(0.0, 1.0, 0.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(fwd, 0.0), vec4(p, 1.0));
}

void fragment() {
	float a = (1.0 - abs(UV.x - 0.5) * 2.0) * (1.0 - UV.y) * 0.6;
	ALBEDO = tint.rgb * a;
	ALPHA = a;
}
