shader_type canvas_item;
// The screen grows dark, but for a few round-cornered windows: where the next thing is to be done.
uniform vec2 size = vec2(440.0, 956.0);
uniform vec4 windows[6]; // middle, half of its width and height, in dots of the control
uniform int many = 0;
uniform float dark = 0.0;

void fragment() {
	vec2 p = UV * size;
	float away = 1000.0;
	for (int i = 0; i < many; i++) {
		vec2 q = abs(p - windows[i].xy) - windows[i].zw + 16.0;
		away = min(away, length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 16.0);
	}
	float rim = smoothstep(5.0, 1.0, abs(away)) * dark;
	COLOR = vec4(vec3(0.95, 0.78, 0.42) * rim * 0.8, max(smoothstep(-2.0, 10.0, away) * dark, rim * 0.8));
}
