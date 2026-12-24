shader_type spatial;
// A flock: every bird of the MultiMesh flies its own ring, beats its wings, glides, and leans into the turn.
// Custom: angle, radius, height, speed (radians a second, below 0 = the other way round). Colour = the bird's.
render_mode unshaded, cull_disabled, shadows_disabled;
global uniform float wind;
void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float a = seed + wind * INSTANCE_CUSTOM.w, r = INSTANCE_CUSTOM.y * (1.0 + 0.16 * sin(wind * 0.37 + seed * 3.0));
	float work = smoothstep(-0.25, 0.35, sin(wind * 0.9 + seed * 5.0)); // beats for a while, then glides
	float flap = mix(0.12 + 0.06 * sin(wind * 3.0), sin(wind * (17.0 + 3.0 * fract(seed * 3.7)) + seed * 9.0) * 0.8 + 0.1, work);
	float x = abs(VERTEX.x) - 0.012;
	vec3 v = VERTEX;
	if (x > 0.0) { v.x = sign(VERTEX.x) * (0.012 + x * cos(flap)); v.y += x * sin(flap) * (1.0 + x * 3.0); }
	float way = sign(INSTANCE_CUSTOM.w), lean = -0.38 * way;
	v.xy = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * v.xy;
	vec3 out_ = vec3(cos(a), 0.0, sin(a)), ahead = vec3(-sin(a), 0.0, cos(a)) * way;
	vec3 side = cross(vec3(0.0, 1.0, 0.0), ahead);
	VERTEX = side * v.x + vec3(0.0, v.y, 0.0) + ahead * v.z + out_ * r * vec3(1.0, 1.0, 0.7)
		+ vec3(0.0, INSTANCE_CUSTOM.z + 0.07 * sin(wind * 0.8 + seed * 2.0), 0.0);
	COLOR.rgb *= 0.72 + 0.4 * smoothstep(-0.2, 0.6, flap) * step(0.0, x) + 0.1;
}
void fragment() { ALBEDO = COLOR.rgb; }
