shader_type canvas_item;
// A cut-out picture that breathes and sways, with light from behind; it melts away below, where the picture ends
uniform float now = 0.0;
uniform float seed = 0.0;
uniform vec4 rim : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform vec4 shade : source_color = vec4(1.0); // colours the whole figure
uniform float dim = 0.0; // 1: only an outline before the light
uniform float flash = 0.0;

void fragment() {
	float up = 1.0 - UV.y;
	float t = now * 1.7 + seed;
	vec2 p = UV;
	p.x += (sin(t * 0.8) * 0.010 + sin(t * 1.9 + UV.y * 6.0) * 0.004) * up * up;
	p.y += sin(t) * 0.007 * up;
	p.x = 0.5 + (p.x - 0.5) * (1.0 - 0.008 * sin(t) * smoothstep(0.0, 0.5, up) * smoothstep(1.0, 0.5, up));
	vec4 c = texture(TEXTURE, p);
	vec2 e = vec2(0.011, 0.008);
	float behind = min(texture(TEXTURE, p + vec2(-e.x, -e.y)).a, min(texture(TEXTURE, p + vec2(e.x, -e.y)).a, texture(TEXTURE, p - vec2(0.0, e.y * 1.4)).a));
	float edge = c.a * (1.0 - behind);
	vec3 body = c.rgb * mix(vec3(1.0), shade.rgb, shade.a);
	body = mix(body, body * 0.22 + rim.rgb * 0.05, dim);
	body += rim.rgb * edge * rim.a;
	body = mix(body, vec3(1.0, 0.95, 0.8), flash);
	COLOR = vec4(body, c.a * smoothstep(0.0, 0.16, up) * COLOR.a);
}
