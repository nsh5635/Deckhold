shader_type spatial;
// Light painted into the air: flashes, cuts, magic circles.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D picture : source_color;
uniform vec4 tint : source_color = vec4(1.0);
uniform float soft = 0.0; // 1: fades to nothing before the edge of the picture
uniform float core = 0.0; // how white it is where it is brightest
void vertex() { POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(0.0, 0.0, 0.012, 0.0)); }
void fragment() {
	vec4 c = texture(picture, UV);
	float k = c.a * max(c.r, max(c.g, c.b));
	k *= mix(1.0, smoothstep(1.0, 0.45, length(UV - 0.5) * 2.0), soft);
	ALBEDO = mix(tint.rgb, vec3(1.0), core * k * k);
	ALPHA = k * tint.a;
}
