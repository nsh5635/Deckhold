shader_type canvas_item;
// The painted button: a light runs over its gold, its stones glow and small stars flash on it.
uniform float t = 0.0;
uniform float press = 0.0;
uniform vec3 stone : source_color = vec3(1.0, 0.35, 0.2);
uniform vec2 gem = vec2(0.5, 0.1); // the large stone
uniform float gem_size = 0.1;
uniform float aspect = 3.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float top = max(c.r, max(c.g, c.b)), low = min(c.r, min(c.g, c.b));
	float gold = smoothstep(0.30, 0.62, c.g) * smoothstep(0.02, 0.25, c.r - c.b);
	float run = fract(t * 0.30) * 2.6 - 0.8; // one run every 3.3 s
	float band = exp(-pow((UV.x + UV.y * 0.22 - run) * 9.0, 2.0));
	float slow = 0.5 + 0.5 * sin(UV.x * 9.0 - t * 1.8);
	vec3 o = c.rgb * (1.0 + gold * 0.16 * slow);
	o += (vec3(1.0, 0.92, 0.66) * gold * 0.75 + vec3(1.0, 0.8, 0.6) * 0.10) * band;
	float r = length((UV - gem) * vec2(aspect, 1.0)) / gem_size;
	float beat = 0.5 + 0.5 * sin(t * 2.4);
	o += stone * exp(-r * r * 1.2) * (0.18 + 0.42 * beat);
	vec2 cell = UV * vec2(14.0, 14.0 / aspect); // stars on the bright gold
	vec2 id = floor(cell);
	float when = hash(id) * 6.0;
	float life = fract((t + when) / (2.6 + hash(id + 4.0) * 2.5));
	float on = smoothstep(0.0, 0.06, life) * smoothstep(0.20, 0.06, life);
	vec2 s = fract(cell) - 0.3 - 0.4 * vec2(hash(id + 1.0), hash(id + 2.0));
	float star = max(0.0, 1.0 - abs(s.x) * 22.0) * max(0.0, 1.0 - abs(s.y) * 3.2) + max(0.0, 1.0 - abs(s.y) * 22.0) * max(0.0, 1.0 - abs(s.x) * 3.2);
	o += vec3(1.0, 0.97, 0.85) * star * on * step(0.45, hash(id + 6.0)) * 1.1;
	COLOR = vec4(o * (1.0 - 0.12 * press), c.a);
}
