shader_type spatial;
// A pillar of light: streaks that run upwards.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float age = 0.0; // 0 to 1
void fragment() {
	float up = 1.0 - UV.y;
	float streaks = 0.5 + 0.5 * sin(UV.x * 75.4 + sin(UV.x * 31.4) * 3.0 + up * 3.0 - age * 26.0);
	float body = smoothstep(0.0, 0.12, age) * smoothstep(1.0, 0.45, age);
	ALBEDO = mix(tint.rgb, vec3(1.0), 0.35 * streaks * (1.0 - up));
	ALPHA = body * (1.0 - up) * (0.35 + 0.65 * streaks) * tint.a;
}
