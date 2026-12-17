// File: addons/empanada_kit/ShaderBursts/projectile.gdshader
// DOCU: Projectiles for ShaderBursts: start at the instance origin, travel the path INSTANCE_CUSTOM.xyz over `flight`
// seconds from their spawn time (INSTANCE_CUSTOM.w) along an arc, then vanish. The instance basis must be identity.
// Last Updated At: 2026-11-12
// @author Tenkai
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform float now = 0.0;
uniform float flight = 0.25;
uniform float arc = 1.0;

void vertex() {
	float t = (now - INSTANCE_CUSTOM.w) / flight;
	float alive = step(0.0, t) * step(t, 1.0);
	vec3 travel = INSTANCE_CUSTOM.xyz * clamp(t, 0.0, 1.0) + vec3(0.0, arc * 4.0 * t * (1.0 - t), 0.0);
	VERTEX = VERTEX * alive + travel * alive;
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
