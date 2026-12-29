shader_type spatial;
// The face of the god of victory, made of light: it comes out of its eyes and goes as smoke
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, depth_test_disabled;
uniform sampler2D picture : source_color, filter_linear, repeat_disable;
uniform float seen = 0.0; // 0 to 1
uniform float gone = 0.0; // 0 to 1, how far it has blown away
void vertex() {
	mat4 turned = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * turned;
}
void fragment() {
	vec2 u = UV;
	float low = smoothstep(0.35, 1.0, u.y);
	u.x += sin(u.y * 13.0 + TIME * 1.3) * 0.008 * low + sin(u.y * 9.0 + TIME) * 0.05 * gone;
	u.y += gone * 0.05 * sin(u.x * 11.0 + TIME * 0.7);
	float far = distance(UV, vec2(0.5, 0.38));
	float open = smoothstep(far - 0.1, far + 0.25, seen * 1.0);
	ALBEDO = texture(picture, u).rgb;
	ALPHA = open * seen * (1.0 - gone) * (1.0 - smoothstep(0.62, 0.92, UV.y));
}
