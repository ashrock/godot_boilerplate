// File: addons/empanada_kit/EffectShaders/wind_streak.gdshader
// DOCU: Gale and flowing-wind lines: long thin ribbons that blow along +x over and over, wave as they go and fade at
// both ends. The ribbon lies along x and turns about it to face the camera. Use a QuadMesh subdivided along its width
// so it can wave (BatchedSprites3D.useShader(shader, strip)); INSTANCE_CUSTOM.w = phase.
// Last Updated At: 2026-11-13
// @author Tenkai
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.85, 0.92, 1.0, 1.0);
uniform float speed = 7.0;               // metres per second
uniform float span = 24.0;               // how far a line travels before it starts again
uniform float wave = 0.25;

varying float life;

void vertex() {
	float t = TIME + INSTANCE_CUSTOM.w;
	float run = mod(t * speed, span);
	life = run / span;
	vec3 p = MODEL_MATRIX[3].xyz + vec3(run - span * 0.5, 0.0, 0.0);
	vec3 along = vec3(1.0, 0.0, 0.0);
	vec3 to_cam = CAMERA_POSITION_WORLD - p;
	vec3 up = normalize(cross(to_cam, along));
	vec3 fwd = cross(along, up);
	float bend = sin(VERTEX.x * 1.6 + t * 4.0) * wave;
	VERTEX.y += bend;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(along, 0.0), vec4(up, 0.0), vec4(fwd, 0.0), vec4(p, 1.0));
}

void fragment() {
	float a = sin(UV.x * 3.1416) * (1.0 - abs(UV.y - 0.5) * 2.0) * sin(life * 3.1416) * 0.55;
	ALBEDO = tint.rgb * a;
	ALPHA = a;
}
