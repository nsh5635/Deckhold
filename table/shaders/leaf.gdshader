shader_type spatial;
// A page of the open book that turns over: UV.x runs from the spine to the edge, `turn` from 0 (lies right) to 1 (lies left)
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float turn = 0.0;
uniform vec2 size = vec2(0.36, 0.9);
varying float lean;
void vertex() {
	float a = turn * PI;
	float bow = 1.15 * sin(a);
	lean = a - bow * (1.0 - UV.x) * (1.0 - turn) * 0.4 + bow * UV.x * (0.5 - turn) * -1.4;
	float r = UV.x * size.x;
	VERTEX = vec3(cos(lean) * r, max(0.0, sin(lean)) * r, (UV.y - 0.5) * size.y);
}
void fragment() {
	vec3 paper = mix(vec3(0.78, 0.68, 0.50), vec3(1.0, 0.93, 0.76), 0.5 + 0.5 * cos(lean * 1.0 - 0.5));
	float row = step(0.7, fract(UV.y * 17.0)) * step(0.14, UV.x) * step(UV.x, 0.86) * step(0.1, UV.y) * step(UV.y, 0.92);
	float word = step(0.16, fract(UV.x * 7.0 + floor(UV.y * 17.0) * 0.37));
	ALBEDO = mix(paper, vec3(0.30, 0.18, 0.12), row * word * 0.6);
}
