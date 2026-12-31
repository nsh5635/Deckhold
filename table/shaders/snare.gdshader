shader_type spatial;
// A net of rope, or a cobweb, thrown over somebody.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float web = 0.0;
uniform float shown = 1.0;
void fragment() {
	vec2 p = UV * vec2(16.0, 9.0);
	vec2 q = abs(fract(vec2(p.x + p.y, p.x - p.y) * 0.5) - 0.5);
	float net = smoothstep(0.41, 0.46, max(q.x, q.y));
	float x = fract(UV.x * 11.0);
	float sag = x * (1.0 - x) * 0.5;
	float rings = abs(fract(UV.y * 9.0 - sag * 1.6) - 0.5);
	float cob = max(smoothstep(0.44, 0.48, abs(x - 0.5)), smoothstep(0.43, 0.475, rings));
	float line = mix(net, cob, web);
	ALBEDO = tint.rgb * (FRONT_FACING ? 1.0 : 0.6);
	ALPHA = line * tint.a * shown * smoothstep(1.0, 0.93, UV.y);
}
