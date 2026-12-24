shader_type canvas_item;
// Metal letters: light above, dark below the middle, and a gleam that runs across
uniform vec4 high : source_color = vec4(1.0);
uniform vec4 low : source_color = vec4(1.0);
uniform float tall = 100.0;
uniform float gleam = -1.0;
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() {
	float y = clamp(at.y / tall, 0.0, 1.0);
	vec3 c = mix(high.rgb, low.rgb, smoothstep(0.1, 0.95, y));
	c *= 1.0 - 0.22 * smoothstep(0.49, 0.52, y) * smoothstep(0.75, 0.52, y);
	c += vec3(0.9) * exp(-pow((at.x + at.y * 0.4 - gleam) / 16.0, 2.0));
	COLOR = vec4(c, texture(TEXTURE, UV).a * COLOR.a);
}
