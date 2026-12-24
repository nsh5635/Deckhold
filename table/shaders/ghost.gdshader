shader_type spatial;
// A ghost that rises from the swamp, looks round and fades.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float start = 0.0;
global uniform float wind;
varying float show;
void vertex() {
	float t = fract(wind / 9.0 + start);
	show = smoothstep(0.0, 0.18, t) * smoothstep(0.72, 0.5, t);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 at = MODEL_MATRIX[3].xyz + vec3(sin(wind * 0.9 + start * 9.0) * 0.12, t * 0.42, 0.0);
	vec3 w = at + right * VERTEX.x * (1.0 + 0.05 * sin(wind * 2.0)) + up * VERTEX.y;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0));
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y); // y from the hem up
	p.x += sin(p.y * 7.0 + wind * 2.4) * 0.10 * (1.0 - p.y);
	float wide = p.y > 0.62 ? sqrt(max(0.0, 1.0 - pow((p.y - 0.62) / 0.36, 2.0))) * 0.44 : mix(0.66, 0.44, smoothstep(0.0, 0.62, p.y));
	float hem = 0.10 + 0.07 * sin(p.x * 13.0 + wind * 3.0);
	float body = smoothstep(wide, wide - 0.12, abs(p.x)) * smoothstep(hem, hem + 0.12, p.y);
	float eyes = smoothstep(0.075, 0.05, length((vec2(abs(p.x) - 0.16, p.y - 0.70)) * vec2(1.0, 0.72))) + smoothstep(0.08, 0.055, length((p - vec2(0.0, 0.52)) * vec2(1.0, 0.7)));
	ALBEDO = mix(vec3(0.72, 1.0, 0.88), vec3(0.08, 0.05, 0.16), clamp(eyes, 0.0, 1.0));
	ALPHA = body * show * mix(0.62, 0.95, clamp(eyes, 0.0, 1.0)) * (0.45 + 0.55 * p.y);
}
