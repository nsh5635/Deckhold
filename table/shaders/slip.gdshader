shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// a card that flies to the table; from y to y + high the strip with the words of another language lies over it
uniform sampler2D picture : source_color;
uniform sampler2D words : source_color;
uniform vec2 strip = vec2(2.0, 1.0); // y, high
uniform vec4 tint : source_color = vec4(1.0);
void vertex() { POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(0.0, 0.0, 0.004, 0.0)); }
void fragment() {
	vec4 c = texture(picture, UV);
	vec2 at = vec2(UV.x, (UV.y - strip.x) / strip.y);
	vec4 w = texture(words, at);
	c = mix(c, w, step(0.0, at.y) * step(at.y, 1.0));
	ALBEDO = c.rgb * tint.rgb;
	ALPHA = c.a * tint.a;
}
