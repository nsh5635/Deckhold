shader_type spatial;
// A shield of magic round somebody: bright at the rim, honeycombed.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
global uniform float wind;
void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	vec2 p = UV * vec2(18.0, 11.0);
	p.x += 0.5 * mod(floor(p.y), 2.0);
	vec2 q = abs(fract(p) - 0.5);
	float net = smoothstep(0.36, 0.48, max(q.x, q.y));
	float wave = 0.4 + 0.6 * pow(0.5 + 0.5 * sin(UV.y * 9.0 - wind * 4.0), 4.0);
	ALBEDO = tint.rgb;
	ALPHA = (rim * 0.75 + net * 0.22 * wave + 0.04) * tint.a;
}
