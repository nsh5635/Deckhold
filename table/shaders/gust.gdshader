shader_type spatial;
// A breath of wind that can be seen: a thin white ribbon that runs along its curl and is gone.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float start = 0.0; // each ribbon at its own time
global uniform float wind;
void fragment() {
	float t = fract(wind / 6.5 + start) * 3.2 - 0.4;
	float along = smoothstep(t - 0.62, t - 0.12, UV.x) * smoothstep(t, t - 0.05, UV.x);
	ALBEDO = vec3(1.0, 0.99, 0.94);
	ALPHA = along * (1.0 - pow(abs(UV.y * 2.0 - 1.0), 2.0)) * 0.55 * smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.86, UV.x);
}
