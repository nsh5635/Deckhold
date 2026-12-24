shader_type spatial;
// One flock: every bat of the MultiMesh flies its own ring round the middle. Custom: angle, radius, height, speed.
render_mode unshaded, cull_disabled;
global uniform float wind;
void vertex() {
	float a = INSTANCE_CUSTOM.x + wind * INSTANCE_CUSTOM.w * 0.5, s = 0.65 + 0.4 * fract(INSTANCE_CUSTOM.x * 7.0);
	float flap = sin(wind * 26.0 + INSTANCE_CUSTOM.x * 9.0) * 0.85, x = abs(VERTEX.x);
	vec3 v = VERTEX;
	if (x > 0.026) { v.x = sign(VERTEX.x) * x * cos(flap); v.y += x * sin(flap); }
	VERTEX = v * s + vec3(cos(a) * INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z + sin(wind * INSTANCE_CUSTOM.w + INSTANCE_CUSTOM.x) * 0.08, sin(a) * INSTANCE_CUSTOM.y * 0.8);
}
void fragment() { ALBEDO = vec3(0.263, 0.149, 0.227); }
