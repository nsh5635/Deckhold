shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	ALBEDO = mix(COLOR.rgb, vec3(1.0), COLOR.a * 0.6);
	ALPHA = COLOR.a * 0.85;
}
