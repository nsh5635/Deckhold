shader_type spatial;
// Puffs of a dragon's breath and of the ground that burns. Like sparks.gdshader every puff is thrown once and flies by itself;
// it slows down, swells, rises, runs along the ground when it meets it, and is eaten away by noise as it cools.
// Matrix: 0 = place, 1 = speed, 2 = birth, height of the ground, how fast it rises; 3 = drag, turn, number of its own.
// Colour: the people's fire. Custom: life, size, growth, strength.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
uniform sampler2D noise : filter_linear, repeat_enable;
uniform float now;
varying flat vec4 tint; // a = age, 0 to 1
varying flat vec2 own;
varying vec2 at;

void vertex() {
	vec3 from = MODEL_MATRIX[0].xyz, speed = MODEL_MATRIX[1].xyz, when = MODEL_MATRIX[2].xyz, more = MODEL_MATRIX[3].xyz;
	float t = now - when.x, life = INSTANCE_CUSTOM.x;
	if (t < 0.0 || t > life) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		vec3 p = from + speed * (1.0 - exp(-more.x * t)) / more.x + vec3(0.0, when.z * t * t, 0.0);
		p.xz += vec2(sin(t * 7.0 + more.z * 6.0), cos(t * 6.0 + more.z * 9.0)) * 0.05 * t / life;
		float under = max(when.y - p.y, 0.0);
		p.y += under;
		p.xz += vec2(cos(more.y), sin(more.y)) * under * 0.7;
		float size = INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z * t, turn = more.y + (more.z - 0.5) * 3.0 * t;
		vec2 c = VERTEX.xy;
		vec4 v = VIEW_MATRIX * vec4(p, 1.0);
		v.xy += vec2(c.x * cos(turn) - c.y * sin(turn), c.x * sin(turn) + c.y * cos(turn)) * size;
		v.z += size * 0.25;
		POSITION = PROJECTION_MATRIX * v;
		at = c * 2.0;
		tint = vec4(COLOR.rgb, t / life);
		own = vec2(more.z, INSTANCE_CUSTOM.w);
	}
}

void fragment() {
	float k = tint.a, n = texture(noise, at * 0.22 + vec2(own.x * 7.0, own.x * 3.0 - now * 0.25)).r - 0.5;
	float body = 1.0 - length(at) + n * 1.1;
	float heat = clamp(body * 0.8 + (1.0 - k) * 0.75 - 0.35, 0.0, 1.0);
	vec3 deep = tint.rgb * tint.rgb * 0.5, hot = mix(tint.rgb, vec3(1.0), 0.8);
	ALBEDO = mix(mix(deep, tint.rgb * 1.15, smoothstep(0.05, 0.42, heat)), hot * 1.25, smoothstep(0.45, 0.95, heat));
	ALPHA = smoothstep(0.02, 0.5, body - k * k * 0.75) * min(1.0, k * 14.0) * own.y;
}
