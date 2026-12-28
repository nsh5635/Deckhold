shader_type spatial;
// Drawn over everything solid and under all effects: paints the picture in small strokes, blurs what is far from
// the fight, and lets the far table sink into a dark hall.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D hall : source_color, filter_linear_mipmap, repeat_disable;
uniform float sharp_at = 4.9; // how far the fight is
uniform float now = 0.0;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }

float away(vec2 uv, mat4 inv) {
	float d = texture(depth, uv).r;
	vec4 p = inv * vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
	return -p.z / p.w;
}

// of four quarters round the point the calmest one is taken: edges stay, inside them everything becomes a stroke
vec3 strokes(vec2 uv, vec2 px) {
	vec3 best = vec3(0.0); float least = 9.0;
	for (int q = 0; q < 4; q++) {
		vec2 s = vec2(q < 2 ? 1.0 : -1.0, q % 2 == 0 ? 1.0 : -1.0) * px;
		vec3 a = textureLod(screen, uv, 0.0).rgb, b = textureLod(screen, uv + s * vec2(2.0, 0.5), 0.0).rgb;
		vec3 c = textureLod(screen, uv + s * vec2(0.5, 2.0), 0.0).rgb, d = textureLod(screen, uv + s * vec2(2.0, 2.0), 0.0).rgb;
		vec3 m = (a + b + c + d) * 0.25;
		vec3 v = (a - m) * (a - m) + (b - m) * (b - m) + (c - m) * (c - m) + (d - m) * (d - m);
		float k = v.r + v.g + v.b;
		if (k < least) { least = k; best = m; }
	}
	return best;
}

void fragment() {
	float z = away(SCREEN_UV, INV_PROJECTION_MATRIX);
	float far = smoothstep(sharp_at + 0.9, sharp_at + 4.2, z), close = smoothstep(sharp_at - 1.1, sharp_at - 2.4, z);
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 c = strokes(SCREEN_UV, px * 1.3);
	float blur = max(far * 4.2, close * 3.4);
	if (blur > 0.05) {
		vec3 soft = vec3(0.0); // eight places hide the squares of the small pictures
		float r = exp2(blur) * 0.9;
		for (int i = 0; i < 8; i++) { float a = float(i) * 0.785; soft += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a)) * px * r, blur * 0.8).rgb; }
		c = mix(c, soft / 8.0, min(1.0, blur));
	}
	vec3 dusk = texture(hall, vec2(SCREEN_UV.x * 0.8 + 0.1, SCREEN_UV.y * 1.25 + 0.02)).rgb;
	float sink = smoothstep(sharp_at + 1.2, sharp_at + 5.0, z) * smoothstep(0.42, 0.08, SCREEN_UV.y);
	c = mix(c, c * vec3(0.42, 0.45, 0.72) + vec3(0.012, 0.018, 0.045), far * 0.75);
	ALBEDO = mix(c, dusk * 1.15, sink * 0.94);
}
