shader_type canvas_item;
// Letters that go softly from one colour to another, and a gleam that runs across
uniform vec4 high : source_color = vec4(1.0);
uniform vec4 low : source_color = vec4(1.0);
uniform float tall = 100.0;
uniform float gleam = -1.0;
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() {
	float y = clamp(at.y / tall, 0.0, 1.0);
	vec3 c = mix(high.rgb, low.rgb, smoothstep(0.25, 1.0, y));
	c += vec3(0.5) * exp(-pow((at.x + at.y * 0.4 - gleam) / 16.0, 2.0));
	COLOR = vec4(c, texture(TEXTURE, UV).a * COLOR.a);
}
