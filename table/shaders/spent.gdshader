shader_type canvas_item;
// The face of a magic card while its own magic eats it up. map: see tools/cast_maps.py. COLOR: how light a piece is, and its alpha
uniform sampler2D map : filter_linear;
uniform sampler2D face : filter_linear_mipmap;
uniform int kind; // 0 fire, 1 ice, 2 lightning, 3 earth, 4 wind, 5 light
uniform float torn; // 0 to 1: how far down it is torn or has cracked
uniform float t; // 0 to about 1.1: how far the change has come, as in the red of the map
uniform float clock;
uniform vec4 hue : source_color = vec4(1.0);
uniform vec3 flame = vec3(1.3, 0.52, 0.13); // the colour of fire
uniform bool fuel; // paints only what feeds the flames: red heat, green smoke

float line(float x, float w) { return exp(-(x / w) * (x / w)); }

void fragment() {
	vec4 own = COLOR;
	vec3 m = texture(map, UV).rgb;
	float age = t - m.r;
	vec4 c = texture(face, UV);
	float a = c.a;
	vec3 rgb = c.rgb;
	float heat = 0.0;
	float smoke = 0.0;
	float grey = dot(rgb, vec3(0.3, 0.55, 0.15));
	if (kind == 0) {
		rgb *= 1.0 - smoothstep(-0.20, -0.05, age) * vec3(0.10, 0.24, 0.45);
		rgb *= 1.0 - smoothstep(-0.085, -0.012, age) * vec3(0.45, 0.66, 0.82);
		rgb = mix(rgb, vec3(0.13, 0.115, 0.11) * (0.5 + m.g), smoothstep(-0.02, 0.02, age));
		rgb *= 1.0 + 0.4 * line(age + 0.028, 0.018);
		float edge = line(age - 0.004 - 0.02 * (m.g - 0.5), 0.0085) * (0.6 + 0.9 * m.g);
		float crawl = smoothstep(0.62, 0.8, fract(m.g * 1.7 + m.b + clock * 0.55)) * step(0.01, age) * exp(-max(age, 0.0) * 7.0);
		float g = edge * 1.2 + crawl * 0.6;
		rgb += flame * g + vec3(0.3, 0.3, 0.2) * edge * edge;
		float leaf = 0.11 + 0.3 * m.b;
		a *= 1.0 - smoothstep(0.0, 0.03, age - leaf);
		heat = line(age - 0.012, 0.02) + 0.3 * smoothstep(0.0, 0.04, age) * (1.0 - smoothstep(0.08, 0.2, age));
		smoke = 0.25 * smoothstep(0.05, 0.1, age);
	} else if (kind == 1) {
		float k = smoothstep(0.0, 0.14, age);
		vec3 ice = (grey * 0.5 + rgb * 0.5) * vec3(0.72, 0.93, 1.06) + vec3(0.10, 0.20, 0.28) * (0.3 + m.b);
		ice += vec3(0.45, 0.55, 0.60) * m.b * m.b;
		rgb = mix(rgb, ice, k);
		rgb += vec3(0.55, 0.85, 1.0) * line(age - 0.03, 0.03) * 0.9;
		float crack = m.g * smoothstep(0.0, 0.12, torn * 1.25 - distance(UV, vec2(0.56, 0.42)));
		rgb = rgb * (1.0 - 0.3 * crack) + vec3(0.75, 0.92, 1.0) * crack * 0.75;
		smoke = 0.3 * line(age, 0.05);
	} else if (kind == 2) {
		float on = step(UV.y, torn * 1.05);
		rgb *= 1.0 - smoothstep(-0.16, 0.0, age) * vec3(0.72, 0.68, 0.5);
		a *= 1.0 - smoothstep(0.0, 0.04, age);
		float seam = m.b * on;
		float g = line(age + 0.01, 0.02) * (0.5 + 1.2 * m.g) + seam * (0.7 + 0.4 * sin(clock * 71.0 + UV.y * 30.0));
		rgb += vec3(0.55, 0.68, 1.5) * g + vec3(0.6) * g * g * 0.6;
		smoke = 0.3 * line(age, 0.03);
	} else if (kind == 3) {
		float k = smoothstep(0.0, 0.07, age);
		vec3 stone = vec3(0.60, 0.49, 0.37) * (0.35 + 1.0 * m.b) * (0.45 + 0.85 * sqrt(grey));
		float crack = m.g * torn;
		stone *= 1.0 - 0.85 * crack;
		rgb = mix(rgb, stone, k) + vec3(1.0, 0.62, 0.25) * line(age - 0.02, 0.02) * 0.55;
	} else if (kind == 4) {
		rgb = mix(rgb, vec3(grey), 0.12 * torn);
		rgb += vec3(0.35, 0.33, 0.28) * m.g * torn;
	} else {
		float hot = smoothstep(-0.34, -0.01, age);
		rgb = mix(rgb * (1.0 + 0.3 * torn) + hue.rgb * 0.10 * torn, hue.rgb * (0.5 + 0.7 * grey), hot * 0.75);
		float edge = line(age + 0.015, 0.022) * (0.7 + 0.7 * m.g);
		rgb += (hue.rgb * 0.9 + 0.35) * edge;
		vec2 d2 = min(UV, 1.0 - UV) * vec2(176.0, 246.0);
		rgb += hue.rgb * exp(-min(d2.x, d2.y) / 6.0) * torn * 0.6;
		a *= 1.0 - smoothstep(-0.01, 0.02, age);
		heat = line(age + 0.01, 0.03) * smoothstep(0.35, 0.6, m.b + 0.15);
	}
	if (fuel) {
		COLOR = vec4(heat * c.a, smoke * c.a, 0.0, 1.0);
	} else {
		COLOR = vec4(rgb * own.rgb, a * own.a);
	}
}
