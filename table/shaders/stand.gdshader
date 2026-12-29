shader_type spatial;
// A painted figure cut out of card, for a unit without a body of its own. It beats its wings by folding towards its middle.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 glow : source_color = vec4(0.0);
uniform vec3 gain = vec3(1.0);
uniform float beat = 0.0; // how far the wings are folded, 0 for people

void vertex() {
	float out_ = smoothstep(0.12, 0.5, abs(UV.x - 0.5));
	VERTEX.x *= 1.0 - out_ * beat * 0.35;
	VERTEX.y -= out_ * beat * 0.22;
}

void fragment() {
	vec4 c = texture(picture, UV);
	ALBEDO = c.rgb * gain + glow.rgb * glow.a;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
