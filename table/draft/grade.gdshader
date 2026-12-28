shader_type canvas_item;
// Over the whole fight, under the words: light from the high windows, colour, dark corners, and the short
// black and white picture of a heavy blow.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float now = 0.0;
uniform float hit = 0.0; // 1: black on white, 2: white on black
uniform vec2 centre = vec2(0.5, 0.4);
uniform float rush = 0.0;
uniform float shape = 2.17; // height by width

float noise(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(fract(sin(i * 91.7) * 4375.5), fract(sin((i + 1.0) * 91.7) * 4375.5), f); }

void fragment() {
	vec2 uv = SCREEN_UV, way = (uv - centre) * vec2(1.0, shape);
	float r = length(way);
	vec3 c = textureLod(screen, uv, 0.0).rgb;
	if (rush > 0.01) { // the picture is pulled out from the blow
		for (int i = 1; i < 6; i++) c += textureLod(screen, uv - (uv - centre) * float(i) * 0.013 * rush * smoothstep(0.22, 0.75, r), 0.0).rgb;
		c /= 6.0;
	}
	// what is bright spills over
	vec3 spill = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		vec2 o = vec2(cos(float(i) * 1.047 + 0.4), sin(float(i) * 1.047 + 0.4) / shape);
		spill += max(textureLod(screen, uv + o * 0.018, 4.0).rgb - 0.42, 0.0) + max(textureLod(screen, uv + o * 0.055, 5.5).rgb - 0.36, 0.0);
	}
	c += min(spill, 1.6) * 0.05;
	// beams
	float a = atan(uv.x + 0.25, uv.y + 0.12);
	float beam = smoothstep(0.45, 0.95, noise(a * 16.0 + now * 0.12) * 0.65 + noise(a * 37.0 - now * 0.2) * 0.45);
	c += vec3(1.0, 0.80, 0.50) * beam * 0.20 * smoothstep(0.62, 0.05, uv.y) * smoothstep(1.15, 0.15, uv.x);
	// colour: cool shade, warm light, a little more of both
	c = 1.0 - exp(-c * 1.12 - c * c * 0.32); // never quite white: colours stay in the light
	c = clamp(c * 1.06, 0.0, 1.0);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(l), c, 0.92);
	c *= mix(vec3(0.76, 0.90, 1.12), vec3(1.05, 1.0, 0.95), smoothstep(0.08, 0.6, l));
	c = clamp(c, 0.0, 1.0);
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.55);
	c *= 1.0 - 0.55 * smoothstep(0.42, 1.0, length((uv - vec2(0.5, 0.36)) * vec2(1.0, 1.5)));
	if (hit > 0.5) {
		float wide = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
		float ink = smoothstep(0.34, 0.40, l + 0.10 * noise(atan(way.y, way.x) * 40.0) * smoothstep(0.1, 0.5, r));
		float lines = step(0.80, noise(atan(way.y, way.x) * 46.0 + 7.0)) * smoothstep(0.28, 0.50, r);
		ink = min(ink, 1.0 - lines);
		if (hit > 1.5) ink = 1.0 - ink;
		vec3 bw = mix(vec3(0.015, 0.02, 0.03), vec3(0.97, 0.98, 0.95), ink);
		c = mix(bw, c * 1.3, smoothstep(0.42, 0.62, wide) * smoothstep(0.45, 0.7, max(c.r, max(c.g, c.b))));
	}
	COLOR = vec4(c, 1.0);
}
