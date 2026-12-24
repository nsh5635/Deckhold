shader_type canvas_item;
// Ten crystals that fill with light, one after the other.
uniform vec2 size = vec2(370.0, 30.0);
uniform float mana = 0.0;
uniform float flash[10]; // 1 when a crystal has just been filled, then less and less
uniform float need = 0.0; // what the chosen card costs
varying vec2 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// a crystal lying on its side: a box with pointed ends
float gem(vec2 p, vec2 b) { p = abs(p); return max(p.y - b.y, (p.x - b.x) * 0.8 + p.y * 0.62); }

void vertex() { at = UV; }
void fragment() {
	vec2 p = at * size;
	float wide = size.x / 10.0;
	int i = int(clamp(floor(p.x / wide), 0.0, 9.0));
	vec2 q = vec2(p.x - (float(i) + 0.5) * wide, p.y - size.y * 0.5);
	vec2 b = vec2(wide * 0.5 + 1.0, size.y * 0.5 - 11.0);
	float d = gem(q, b);
	float part = clamp(mana - float(i), 0.0, 1.0);
	float full = step(0.999, part);
	float rich = smoothstep(9.95, 10.0, mana);
	float f = flash[i];
	float fx = (q.x + b.x) / (2.0 * b.x); // 0..1 along the crystal
	float surge = noise(vec2(p.x * 0.09 - TIME * 1.7, p.y * 0.14 + TIME * 0.5)) * 0.6 + noise(vec2(p.x * 0.21 - TIME * 3.0, p.y * 0.3)) * 0.4;
	vec3 deep = mix(vec3(0.05, 0.20, 0.62), vec3(0.72, 0.36, 0.05), rich);
	vec3 mid = mix(vec3(0.16, 0.56, 1.0), vec3(1.0, 0.70, 0.20), rich);
	vec3 hot = mix(vec3(0.70, 0.96, 1.0), vec3(1.0, 0.96, 0.72), rich);
	vec3 light = mix(deep, mid, smoothstep(0.15, 0.6, surge));
	light = mix(light, hot, smoothstep(0.7, 1.0, surge));
	// facets: bright above, dark below, a cut line in the middle
	float facet = q.y < -b.y * 0.28 ? 1.32 : q.y > b.y * 0.34 ? 0.66 : 1.0;
	float ends = smoothstep(b.x - 7.0, b.x - 8.0, abs(q.x) + abs(q.y) * 0.4);
	facet *= mix(q.x < 0.0 ? 1.25 : 0.8, 1.0, ends);
	float edge_x = part * (1.0 + 0.1) - 0.03 + sin(q.y * 0.7 + TIME * 6.0) * 0.025;
	float filled = part <= 0.0 ? 0.0 : mix(smoothstep(edge_x + 0.03, edge_x - 0.03, fx), 1.0, full);
	vec3 empty = vec3(0.10, 0.075, 0.17) * facet;
	vec3 c = mix(empty, light * facet * mix(0.72, 1.12, full), filled);
	c += hot * (1.0 - full) * step(0.02, part) * exp(-abs(fx - edge_x) * 22.0) * 0.9; // the front of the light
	c += vec3(1.0) * smoothstep(1.3, 0.0, abs(q.y + b.y * 0.62)) * step(abs(q.x), b.x - 9.0) * (0.12 + 0.5 * filled); // gloss
	float sweep = fract(TIME * 0.28 - float(i) * 0.05);
	c += hot * full * smoothstep(0.09, 0.0, abs(fx + q.y * 0.02 - sweep * 2.2)) * 0.55;
	c += hot * f * 1.2;
	float solid = smoothstep(0.6, -0.6, d + 1.2);
	float rim = smoothstep(1.3, 0.2, abs(d + 1.6));
	vec3 gold = mix(vec3(0.46, 0.35, 0.24), vec3(0.98, 0.82, 0.45), full);
	if (need > 0.0 && float(i) < need) gold = mana >= need ? vec3(0.62, 1.0, 0.84) : vec3(1.0, 0.52, 0.38);
	c = mix(c, gold, rim * 0.9);
	float halo = exp(-max(d, 0.0) * 0.34) * (full * (0.38 + 0.12 * sin(TIME * 3.0 + float(i) * 0.7)) + f * 0.9 + rich * 0.2);
	float ring = smoothstep(2.6, 0.0, abs(length(q * vec2(0.7, 1.0)) - (1.0 - f) * 24.0)) * f;
	vec3 out_c = mid * 1.1 + hot * f * 0.5;
	float a = max(solid, clamp(halo + ring, 0.0, 1.0));
	COLOR = vec4(mix(out_c, c, solid), a);
}
