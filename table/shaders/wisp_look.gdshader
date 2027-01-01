shader_type canvas_item;
// Fire and smoke of wisp_flow as they are seen
render_mode blend_premul_alpha, unshaded;
uniform vec4 glow : source_color = vec4(1.0, 0.5, 0.15, 1.0);
uniform vec4 mist : source_color = vec4(0.3, 0.28, 0.27, 1.0);
uniform bool soot; // the light of fire: deep orange, yellow, white
uniform float seen = 1.0;

void fragment() {
	vec2 v = texture(TEXTURE, UV).rg;
	float a = v.r * 1.25;
	vec3 light = soot ? vec3(pow(a, 1.45) * 2.0, pow(a, 2.4) * 1.15, pow(a, 4.2) * 0.6) : glow.rgb * pow(a, 1.4) * 1.5 + vec3(pow(a, 3.2) * 0.8);
	float s = (1.0 - exp(-v.g * 1.5)) * mist.a;
	COLOR = vec4(light + mist.rgb * s, s) * seen;
}
