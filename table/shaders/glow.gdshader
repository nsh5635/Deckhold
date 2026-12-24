shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D picture : source_color;
uniform float strength = 0.42;
void fragment() {
	ALBEDO = texture(picture, UV).rgb;
	ALPHA = strength;
}
