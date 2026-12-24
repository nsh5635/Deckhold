shader_type canvas_item;
// Behind the pictures of the last scene. side 0: sunrise with turning rays; 1: storm over a burning horizon; 2: still dusk
uniform float side = 0.0;
uniform float now = 0.0;
uniform vec2 screen = vec2(440.0, 956.0);
uniform float bolt = 0.0;

float grain(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1.0, 0.0)), f.x), mix(grain(i + vec2(0.0, 1.0)), grain(i + vec2(1.0, 1.0)), f.x), f.y);
}
float cloud(vec2 p) { return noise(p) * 0.5 + noise(p * 2.1 + 3.7) * 0.3 + noise(p * 4.3 + 9.1) * 0.2; }

void fragment() {
	vec2 p = UV * screen / screen.x; // one unit is the width
	float high = screen.y / screen.x;
	vec2 d = p - vec2(0.5, high * 0.46);
	float far = length(d);
	vec3 c;
	if (side < 0.5) {
		float a = atan(d.y, d.x);
		float ray = smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(a * 12.0 + now * 0.25)) * 0.6 + smoothstep(0.3, 0.8, 0.5 + 0.5 * sin(a * 7.0 - now * 0.17)) * 0.4;
		c = mix(vec3(1.0, 0.86, 0.46), vec3(0.80, 0.33, 0.12), smoothstep(0.05, 0.75, far));
		c = mix(c, vec3(0.24, 0.07, 0.17), smoothstep(0.6, 1.25, far));
		c += vec3(0.42, 0.28, 0.10) * ray * smoothstep(0.12, 0.45, far) * smoothstep(1.3, 0.3, far);
		float low = cloud(vec2(p.x * 2.4 + now * 0.05, p.y * 4.0)) - (high - p.y) * 1.1;
		c = mix(c, vec3(0.99, 0.75, 0.45), smoothstep(-0.12, 0.4, low) * 0.7);
	} else if (side < 1.5) {
		float t = p.y / high;
		c = mix(vec3(0.10, 0.08, 0.20), vec3(0.42, 0.17, 0.32), smoothstep(0.0, 0.5, t));
		c = mix(c, vec3(0.95, 0.36, 0.14), smoothstep(0.35, 0.72, t));
		float k = cloud(vec2(p.x * 2.2 - now * 0.07, p.y * 4.2 + now * 0.012));
		c = mix(c, vec3(0.03, 0.02, 0.06), smoothstep(0.42, 0.68, k) * smoothstep(0.85, 0.2, t) * 0.85);
		c += vec3(0.65, 0.70, 1.0) * bolt * smoothstep(0.35, 0.65, k) * smoothstep(0.7, 0.1, t);
	} else {
		c = mix(vec3(0.62, 0.52, 0.40), vec3(0.16, 0.11, 0.18), smoothstep(0.1, 1.1, far));
	}
	COLOR = vec4(c * (1.0 - 0.45 * smoothstep(0.55, 1.35, far)), 1.0);
}
