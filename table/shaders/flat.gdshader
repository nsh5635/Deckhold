shader_type spatial;
// A rounded sheet lying on the table: empty places, name strips, the hem of a land, aiming rings.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec2 size = vec2(1.0);
uniform float corner = 0.05;
uniform vec4 fill : source_color = vec4(0.0);
uniform vec4 edge : source_color = vec4(1.0);
uniform float line = 0.02;
uniform float dash = 0.0; // length of a dash, 0 = a whole line
uniform float nearer = 0.0; // moved this part of the way to the eye: looks the same, but nothing hides it
varying vec2 p;

void vertex() {
	p = (UV - 0.5) * size;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	VERTEX = mix(VERTEX, eye, nearer);
}

void fragment() {
	vec2 half_size = size * 0.5;
	vec2 q = abs(p) - half_size + corner;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	float aa = fwidth(d);
	float on_line = smoothstep(aa, 0.0, abs(d + line * 0.5) - line * 0.5);
	if (dash > 0.0) {
		float along = q.x > q.y ? p.y : p.x;
		on_line *= step(fract(along / dash / 1.8 + 0.25), 0.555);
	}
	vec4 c = mix(vec4(fill.rgb, fill.a * smoothstep(aa, 0.0, d)), edge, on_line * edge.a);
	ALBEDO = c.rgb;
	ALPHA = mix(fill.a * smoothstep(aa, 0.0, d), 1.0, on_line * edge.a);
}
