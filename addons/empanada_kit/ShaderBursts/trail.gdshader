// File: addons/empanada_kit/ShaderBursts/trail.gdshader
// DOCU: Projectile trails for ShaderBursts: a strip mesh (a QuadMesh subdivided along its width) bent along the same
// arc as projectile.gdshader. UV.x is how far back along the path a vertex sits (0 = at the projectile, 1 = `trail`
// seconds behind), UV.y which edge of the ribbon. The ribbon turns to face the camera, tapers and fades toward its
// tail, and after the projectile lands it shrinks into the target. One instance per projectile, no work per frame.
// Last Updated At: 2026-11-12
// @author Tenkai
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform float now = 0.0;
uniform float flight = 0.25;
uniform float arc = 1.0;
uniform float trail = 0.12;          // seconds of path the ribbon covers
uniform float width = 0.14;          // metres, at the head

varying float fade;

vec3 along(vec3 from, vec3 path, float t) {
	t = clamp(t, 0.0, 1.0);
	return from + path * t + vec3(0.0, arc * 4.0 * t * (1.0 - t), 0.0);
}

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 path = INSTANCE_CUSTOM.xyz;
	float head = (now - INSTANCE_CUSTOM.w) / flight;
	float tt = head - UV.x * trail / flight;
	float alive = step(0.0, head) * step(head, 1.0 + trail / flight);
	vec3 p = along(from, path, tt);
	vec3 tangent = p - along(from, path, tt - 0.05);
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - p);
	vec3 side = cross(length(tangent) > 0.0001 ? normalize(tangent) : vec3(0.0, 1.0, 0.0), to_camera);
	side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	p += side * (UV.y - 0.5) * width * (1.0 - UV.x);
	fade = alive * (1.0 - UV.x) * clamp(1.0 - (head - 1.0) * flight / trail, 0.0, 1.0);
	VERTEX = p * alive;
	MODELVIEW_MATRIX = VIEW_MATRIX;   // VERTEX is already in world space
}

void fragment() {
	if (fade <= 0.01) {
		discard;
	}
	ALBEDO = COLOR.rgb * fade;
}
