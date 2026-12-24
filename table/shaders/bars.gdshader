shader_type spatial;
// Health: small ribbons that face the eye. Matrix: 0 = place, 1 = width, part that is left, team.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;
varying flat vec3 k;
varying vec2 p;

void vertex() {
	k = MODEL_MATRIX[1].xyz;
	p = VERTEX.xy + 0.5;
	vec4 v = VIEW_MATRIX * vec4(MODEL_MATRIX[0].xyz, 1.0);
	v.xy += VERTEX.xy * vec2(k.x, 0.07) * clamp(-v.z / 9.0, 0.38, 1.0);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 e = min(p, 1.0 - p) / vec2(0.07 / k.x, 1.0);
	vec2 c = max(vec2(0.5) - e, 0.0);
	if (length(c) > 0.5) discard;
	vec3 col = vec3(0.13, 0.08, 0.11);
	if (length(c) < 0.3 && min(e.x, e.y) > 0.16) {
		bool full = p.x < k.y;
		col = full ? (k.z < 0.5 ? vec3(0.25, 0.78, 0.55) : vec3(0.93, 0.42, 0.25)) : vec3(0.3, 0.2, 0.24);
		if (full && p.y > 0.58) col += 0.16;
	}
	ALBEDO = col;
	ALPHA = 0.95;
}
