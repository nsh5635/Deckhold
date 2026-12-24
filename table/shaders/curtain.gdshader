shader_type spatial;
// Light that stands round a land like a low wall: whose it is, and a high one while it changes hands.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 0.5;
global uniform float wind;
void fragment() {
	float rays = 0.62 + 0.24 * sin(UV.x * 61.0 + wind * 1.3) + 0.2 * sin(UV.x * 23.0 - wind * 0.9);
	float rise = 1.0 - UV.y;
	ALBEDO = tint.rgb * rays;
	ALPHA = strength * (1.0 - rise) * (1.0 - rise) * smoothstep(0.0, 0.02, UV.y);
}
