shader_type spatial;
// A skin of a whirlwind: streaks of dust that run round it, thin at the edges
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(0.75, 0.9, 0.87, 1.0);
uniform float clock;
uniform float turns = 1.3;
uniform float grown = 1.0; // 0 to 1: how high it stands by now
uniform float seen = 1.0;

void vertex() {
	float h = 1.0 - UV.y;
	VERTEX.x += sin(clock * 3.1 + h * 3.5) * 0.10 * h * h;
	VERTEX.z += cos(clock * 2.3 + h * 2.9) * 0.05 * h * h;
}

void fragment() {
	float h = 1.0 - UV.y;
	float a = texture(grain, vec2(UV.x * 2.0 - clock * turns, UV.y * 1.1 + UV.x + clock * 0.2)).r;
	float b = texture(grain, vec2(UV.x * 4.0 - clock * turns * 1.7, UV.y * 3.0 + UV.x * 2.0)).g;
	float streak = smoothstep(0.46, 0.72, a * 0.62 + b * 0.38);
	float side = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.6);
	ALBEDO = tint.rgb * (0.75 + 0.5 * streak);
	ALPHA = clamp((0.10 + 0.72 * streak) * (0.35 + 0.65 * side) * smoothstep(0.0, 0.06, h) * (1.0 - smoothstep(grown - 0.35, grown, h)) * seen * tint.a, 0.0, 1.0);
}
