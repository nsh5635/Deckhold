shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// a card that flies to the table; the two strips with the words of another language lie over it
uniform sampler2D picture : source_color;
uniform sampler2D words : source_color;
uniform vec4 strips = vec4(2.0, 1.0, 2.0, 1.0); // y, high, y, high; in their file they lie one below the other
uniform vec4 tint : source_color = vec4(1.0);
void vertex() { POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(0.0, 0.0, 0.004, 0.0)); }
void fragment() {
	vec4 c = texture(picture, UV);
	float one = step(strips.x, UV.y) * step(UV.y, strips.x + strips.y);
	float two = step(strips.z, UV.y) * step(UV.y, strips.z + strips.w);
	float y = mix(UV.y - strips.x, UV.y - strips.z + strips.y, two) / (strips.y + strips.w);
	c = mix(c, texture(words, vec2(UV.x, y)), max(one, two));
	ALBEDO = c.rgb * tint.rgb;
	ALPHA = c.a * tint.a;
}
