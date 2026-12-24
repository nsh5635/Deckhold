shader_type spatial;
// Mist that creeps over the swamp.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float seed = 0.0;
global uniform float wind;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9, 78.2))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * vec2(3.4, 2.4) + vec2(wind * 0.10, wind * 0.03) * (1.0 + seed) + seed * 7.0;
	float n = noise(p + noise(p * 1.7 - wind * 0.08) * 1.3) * 0.65 + noise(p * 2.6) * 0.35;
	vec2 e = smoothstep(vec2(0.0), vec2(0.2), UV) * smoothstep(vec2(1.0), vec2(0.8), UV);
	ALBEDO = mix(vec3(0.42, 0.30, 0.62), vec3(0.62, 0.95, 0.78), smoothstep(0.45, 0.85, n) * 0.7);
	ALPHA = smoothstep(0.34, 0.8, n) * e.x * e.y * 0.62;
}
