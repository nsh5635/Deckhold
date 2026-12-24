shader_type spatial;
// A small round picture in a gold ring, seen through everything.
render_mode unshaded, blend_mix, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap;
void fragment() {
	float r = length(UV - 0.5) * 2.0, aa = fwidth(r);
	vec3 c = texture(picture, (UV - 0.5) * 0.98 + 0.5).rgb;
	c = mix(c, vec3(0.96, 0.80, 0.42), smoothstep(0.80 - aa, 0.80 + aa, r));
	c = mix(c, vec3(0.20, 0.10, 0.08), smoothstep(0.94 - aa, 0.94 + aa, r));
	ALBEDO = c;
	ALPHA = smoothstep(1.0, 1.0 - aa * 1.5, r);
}
