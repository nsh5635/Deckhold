shader_type canvas_item;
// A stream of dragon fire: from the left middle of its square to the right, wider and more torn on its way
render_mode blend_premul_alpha, unshaded;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 hue : source_color = vec3(1.0, 0.45, 0.12);
uniform float clock;
uniform float far; // 0 to 1: how far it reaches
uniform float gone; // 0 to 1: how much has left the mouth already after its end

void fragment() {
	float x = UV.x;
	float y = UV.y * 2.0 - 1.0;
	float wide = 0.07 + 0.70 * pow(x, 0.8);
	vec2 s = vec2(x * 1.15 - clock * 2.6, y / (0.30 + x) * 0.28);
	float n = texture(grain, s).r * 0.62 + texture(grain, s * vec2(2.3, 2.6) + vec2(-clock * 1.5, 0.3)).g * 0.38;
	float curl = (texture(grain, vec2(x * 0.7 - clock * 1.7, 0.6)).r - 0.5) * 0.5 * x;
	float body = 1.0 - abs(y + curl) / wide;
	float ends = smoothstep(far, far - 0.28, x) * smoothstep(gone - 0.24, gone, x + 0.001) * (1.0 - smoothstep(0.80, 1.0, x));
	float v = (body * 1.15 + (n - 0.5) * (0.5 + 1.9 * x)) * ends;
	float heat = smoothstep(0.10, 0.95, v);
	float white = smoothstep(0.45, 1.0, v) * (1.0 - 0.45 * x);
	vec3 light = hue * pow(heat, 1.3) * 1.7 + mix(hue, vec3(1.0), 0.72) * white * 1.1;
	float smoke = smoothstep(0.02, 0.35, v) * 0.5 * ends * x;
	COLOR = vec4(light, max(smoke, heat * 0.75));
}
