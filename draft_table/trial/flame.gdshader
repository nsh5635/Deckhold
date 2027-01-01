shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
global uniform float wind;
void vertex() { // stands upright, turns to the eye
	vec3 o = MODEL_MATRIX[3].xyz; vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - o));
	float s = length(MODEL_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(o + r * VERTEX.x * s + vec3(0.0, VERTEX.y * s, 0.0), 1.0);
}
void fragment() {
	float y = 1.0 - UV.y, x = (UV.x - 0.5) * 2.0;
	x += sin(y * 5.0 - wind * 6.0) * 0.10 * y * y;
	float wide = 0.50 * sqrt(clamp(y * 3.2, 0.0, 1.0)) * pow(1.0 - y, 0.62) + 0.001;
	float d = abs(x) / wide;
	float body = smoothstep(1.0, 0.45, d) * smoothstep(0.0, 0.05, y) * smoothstep(1.0, 0.8, y);
	float core = smoothstep(0.9, 0.0, d) * smoothstep(0.12, 0.35, y) * smoothstep(0.85, 0.4, y);
	vec3 c = mix(vec3(1.0, 0.38, 0.06), vec3(1.0, 0.80, 0.42), core) * body * mix(0.35, 1.0, smoothstep(0.05, 0.3, y));
	c += vec3(0.08, 0.16, 0.6) * body * smoothstep(0.25, 0.02, y) * 0.5;
	ALBEDO = c + core * vec3(0.5, 0.42, 0.25);
}
