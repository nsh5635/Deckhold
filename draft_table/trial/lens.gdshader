shader_type canvas_item;
uniform sampler2D seen : hint_screen_texture, filter_linear;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() { // tilt: only the middle band is sharp; grain; dark corners
	float y = SCREEN_UV.y;
	float b = smoothstep(0.225, 0.05, y) * 4.5 + smoothstep(0.55, 0.74, y) * 5.0;
	vec3 c = vec3(0.0); float s = 0.0;
	int many = b > 0.4 ? 28 : 1;
	for (int i = 0; i < many; i++) {
		float r = sqrt((float(i) + 0.5) / 28.0), t = float(i) * 2.39996;
		vec3 q = texture(seen, SCREEN_UV + vec2(cos(t), sin(t)) * r * b * SCREEN_PIXEL_SIZE).rgb;
		float k = 1.0 + 5.0 * pow(max(q.r, q.g), 6.0);
		c += q * k; s += k;
	}
	c /= s;
	vec2 m = (SCREEN_UV - vec2(0.5, 0.38)) * vec2(0.9, 1.0);
	c *= 1.0 - 0.75 * smoothstep(0.25, 0.75, length(m));
	c += (hash(FRAGCOORD.xy) - 0.5) * 0.028;
	COLOR = vec4(c, 1.0);
}
