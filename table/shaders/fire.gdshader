shader_type canvas_item;
// Flames that lick up round the way to the match: drawn behind its picture, added as light.
render_mode blend_add, unshaded;
uniform vec3 low : source_color = vec3(1.0, 0.30, 0.05);
uniform vec3 high : source_color = vec3(1.0, 0.85, 0.40);
uniform vec2 plate = vec2(0.80, 0.42); // half of the plate in this rectangle, as a part of its half
uniform float press = 0.0;
uniform float aspect = 2.2;
uniform float t = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float waves(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.3 + noise(p * 4.3 + 3.0) * 0.15; }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = vec2(p.x * aspect, p.y);
	vec2 half_ = vec2(plate.x * aspect, plate.y);
	q.y += 0.12; // the fire leans upward
	float n = waves(vec2(q.x * 5.5, q.y * 1.8 + t * 1.5));
	float n2 = waves(vec2(q.x * 6.5 + 9.0, q.y * 3.0 + t * 2.3));
	vec2 d = abs(q) - half_ + 0.16;
	float out_ = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - 0.16;
	float up = smoothstep(0.35, -0.5, p.y); // tall above, low below
	float reach = mix(0.05, 0.13, up) * (0.25 + 2.6 * n * n * n * 1.6) * (1.0 + press * 0.5);
	float f = clamp(1.0 - out_ / reach, 0.0, 1.0);
	f *= 0.30 + 0.80 * n2;
	f *= smoothstep(1.0, 0.72, abs(p.x)) * smoothstep(-1.0, -0.6, p.y) * smoothstep(1.0, 0.7, p.y);
	vec3 c = mix(low, high, smoothstep(0.40, 1.05, f));
	for (int i = 0; i < 6; i++) { // sparks that rise from it
		float k = float(i), life = fract(t * (0.32 + 0.1 * hash(vec2(k, 2.0))) + hash(vec2(k, 5.0)));
		float n0 = floor(t * (0.32 + 0.1 * hash(vec2(k, 2.0))) + hash(vec2(k, 5.0)));
		vec2 at = vec2((hash(vec2(k, n0)) * 2.0 - 1.0) * 0.8 * aspect + 0.10 * sin(life * 7.0 + k), mix(-0.1, -1.0, life) * (0.6 + 0.4 * hash(vec2(n0, k))));
		float s = length((vec2(p.x * aspect, p.y) - at) * vec2(1.0, 0.7));
		c += high * exp(-s * s * 2600.0) * 3.0 * sin(life * 3.14);
		f = max(f, exp(-s * s * 2600.0) * sin(life * 3.14));
	}
	COLOR = vec4(c * f * 0.42 * (1.0 + press * 0.6), 1.0);
}
