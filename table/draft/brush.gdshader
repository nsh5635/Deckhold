shader_type spatial;
// One stroke of a brush in the air: a crescent of black ink with a blade of light in it. Runs along its arc, then
// tears into flakes.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.2, 1.0, 0.7, 1.0);
uniform float age = 0.0; // 0 to 1
uniform float seed = 0.0;
uniform float light = 1.0; // 0: only ink

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.55); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), a = atan(p.y, p.x) / 3.14159; // -1 to 1, the arc lies round 0
	float along = (a + 0.46) / 0.92; // 0 start, 1 end
	float drawn = smoothstep(0.0, 0.22, age) * 1.25;
	if (along < 0.0 || along > 1.0) discard;
	float body = smoothstep(0.0, 0.42, along) * (1.0 - smoothstep(0.80, 1.0, along)) + 0.001; // thin start, full end
	float hair = noise(vec2(along * 4.0 + seed, r * 85.0)); // hairs of the brush
	float rag = noise(vec2(along * 13.0 + seed, r * 13.0));
	float mid = 0.74 - 0.05 * along;
	float off = r - mid;
	float wide = 0.19 * body * (0.65 + 0.7 * rag);
	float ink = 1.0 - smoothstep(wide * 0.55, wide, abs(off + 0.03));
	float dry = smoothstep(0.25, 0.95, along); // the brush runs dry
	ink *= smoothstep(0.30, 0.52, hair + 0.62 - dry * 0.52 - smoothstep(0.25, 1.0, age) * 0.35 - abs(off + 0.03) / wide * 0.25);
	float fade = smoothstep(0.38, 1.0, age);
	ink *= smoothstep(fade * 1.15 - 0.12, fade * 1.15 + 0.06, noise(p * 9.0 + seed) * 0.75 + noise(p * 40.0 + seed) * 0.25);
	ink *= (1.0 - smoothstep(drawn - 0.16, drawn, along));
	float thin = 0.055 * body * (1.0 - smoothstep(0.3, 0.8, age)) + 0.0005;
	float blade = (1.0 - smoothstep(thin * 0.3, thin, abs(off))) * (1.0 - smoothstep(drawn - 0.16, drawn, along)) * light;
	float halo = exp(-abs(off) * 15.0) * body * (1.0 - smoothstep(drawn - 0.16, drawn, along)) * (1.0 - smoothstep(0.15, 0.7, age)) * light;
	vec3 c = mix(vec3(0.012, 0.018, 0.028), tint.rgb, clamp(halo * 0.75, 0.0, 1.0));
	c = mix(c, mix(tint.rgb, vec3(1.0), smoothstep(0.6, 1.0, blade)), blade);
	ALBEDO = c;
	ALPHA = clamp(max(ink * 0.96, max(blade, halo * 0.55)), 0.0, 1.0) * tint.a;
}
