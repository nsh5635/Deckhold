shader_type spatial;
// The moon a blade draws in the air: white at its edge, coloured within, thin where it began.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;
uniform vec4 tint : source_color = vec4(1.0);
uniform float open = 1.0;
uniform float fade = 1.0;

void fragment() {
	float edge = pow(UV.y, 1.35), rim = smoothstep(0.72, 0.95, UV.y);
	float shown = smoothstep(open * 1.15, open * 1.15 - 0.15, UV.x) * mix(0.35, 1.0, UV.x) * smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.94, UV.x);
	float streak = 0.75 + 0.25 * sin(UV.y * 38.0 + UV.x * 5.0);
	float k = edge * shown * fade;
	vec3 c = mix(tint.rgb, vec3(1.0, 0.97, 0.86), rim);
	ALBEDO = c * k * streak * (1.15 + rim);
	ALPHA = k * 0.2;
}
