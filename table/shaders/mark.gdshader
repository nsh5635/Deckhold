shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D picture : source_color;
uniform vec4 tint : source_color = vec4(1.0);
void vertex() { POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(0.0, 0.0, 0.004, 0.0)); }
void fragment() {
	vec4 c = texture(picture, UV);
	ALBEDO = c.rgb * tint.rgb;
	ALPHA = c.a * tint.a;
}
