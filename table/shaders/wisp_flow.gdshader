shader_type canvas_item;
// One step of fire and smoke that rise and curl: takes its own last picture, moves it on, lets it cool. Red heat, green smoke
render_mode blend_disabled, unshaded;
uniform sampler2D last : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear, repeat_enable;
uniform float dt;
uniform float clock;
uniform float rise = 0.55; // of the height, in a second
uniform float cool = 1.6;
uniform float fade = 0.9;

void fragment() {
	vec2 q = UV * vec2(1.0, 1.27);
	vec2 g = texture(grain, q * 1.5 + vec2(0.0, clock * 0.42)).rg - 0.5;
	vec2 h = texture(grain, q * 3.7 + vec2(0.37, clock * 0.8)).gr - 0.5;
	vec2 was = texture(last, UV).rg;
	float lift = rise * (0.22 + 1.1 * was.r + 0.25 * was.g);
	vec2 from = UV + dt * (vec2(0.0, lift) + (g * 1.25 + h * 0.8) * (0.25 + was.r));
	vec2 p = TEXTURE_PIXEL_SIZE;
	vec2 v = texture(last, from).rg * 0.72 + 0.07 * (texture(last, from + vec2(p.x, 0.0)).rg + texture(last, from - vec2(p.x, 0.0)).rg
		+ texture(last, from + vec2(0.0, p.y)).rg + texture(last, from - vec2(0.0, p.y)).rg);
	v.r -= dt * cool * (0.30 + 0.75 * v.r);
	v.g -= dt * fade * (0.06 + 0.8 * v.g);
	float rim = smoothstep(0.0, 0.07, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	COLOR = vec4(max(v, 0.0) * rim, 0.0, 1.0);
}
