shader_type spatial;
// Every spark is thrown once and then flies by itself: its whole path is worked out here.
// Matrix: 0 = place, 1 = speed, 2 = birth, lowest height, fall; 3 = drag, turn, spin.
// Colour: rgb, strength. Custom: life, size, growth, picture (+10: circles round its place).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
uniform sampler2D sprites : filter_linear;
uniform float now;
varying flat vec4 tint;
varying vec2 at;

void vertex() {
	vec3 from = MODEL_MATRIX[0].xyz, speed = MODEL_MATRIX[1].xyz, when = MODEL_MATRIX[2].xyz, whirl = MODEL_MATRIX[3].xyz;
	float t = now - when.x, life = INSTANCE_CUSTOM.x, kind = INSTANCE_CUSTOM.w;
	if (t < 0.0 || t > life) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float d = whirl.x, k = d > 0.001 ? (1.0 - exp(-d * t)) / d : t;
		vec3 p = from;
		if (kind > 9.0) { // round and round: speed = turns, upward, outward; fall = first radius
			float a = whirl.y + speed.x * t, r = when.z + speed.z * t;
			p += vec3(cos(a) * r, speed.y * k, sin(a) * r);
			kind -= 10.0;
		} else {
			p += speed * k;
			p.y -= d > 0.001 ? when.z / d * (t - k) : 0.5 * when.z * t * t;
		}
		p.y = max(p.y, when.y);
		float turn = whirl.y + whirl.z * t, size = max(INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z * t, 0.0);
		vec2 c = VERTEX.xy, q = vec2(c.x * cos(turn) - c.y * sin(turn), c.x * sin(turn) + c.y * cos(turn));
		vec4 v = VIEW_MATRIX * vec4(p, 1.0);
		v.xy += q * size;
		POSITION = PROJECTION_MATRIX * v;
		at = vec2((c.x * 0.98 + 0.5 + kind) / 4.0, 0.5 - c.y);
		tint = vec4(COLOR.rgb, COLOR.a * min(1.0, (1.0 - t / life) * 2.2));
	}
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = texture(sprites, at).a * tint.a;
}
