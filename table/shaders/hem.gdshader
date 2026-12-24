shader_type spatial;
// The frame of a land: a wide band in its owner's colour, gold on both sides, lights that run round it.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec2 size = vec2(1.0);
uniform float corner = 0.09;
uniform vec4 band : source_color = vec4(1.0);
uniform vec4 trim : source_color = vec4(0.94, 0.78, 0.36, 1.0);
uniform float shine = 0.0;
uniform float run = 0.0; // 0 = nobody's land
uniform vec4 taker : source_color = vec4(0.0); // who is taking it
uniform float taken = 0.0; // how much of the way round
global uniform float wind;
const float WIDE = 0.062;
varying vec2 p;
void vertex() { p = (UV - 0.5) * size; }
void fragment() {
	vec2 q = abs(p) - size * 0.5 + corner;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	float aa = fwidth(d);
	float around = atan(p.x, p.y) / TAU + 0.5;
	float in_band = smoothstep(aa, -aa, d) * smoothstep(-WIDE - aa, -WIDE + aa, d);
	float lines = smoothstep(aa, -aa, abs(d + 0.007) - 0.007) + smoothstep(aa, -aa, abs(d + WIDE - 0.004) - 0.005);
	float spark = pow(max(0.0, 1.0 - abs(fract(around * 2.0 - wind * 0.16) - 0.5) * 7.0), 2.0) * run;
	vec4 own = mix(band, taker, taker.a * step(around, taken));
	vec3 c = mix(own.rgb * (0.8 + 0.5 * shine), trim.rgb, clamp(lines, 0.0, 1.0) * max(run, 0.35));
	c += vec3(1.0, 0.95, 0.75) * spark * 0.8;
	float inside = exp(min(0.0, d + WIDE) * 13.0) * step(d, -WIDE) * (0.4 + 0.3 * shine) * run; // a soft glow on the land
	ALBEDO = mix(own.rgb * 1.15, c, step(-WIDE - aa, d));
	ALPHA = clamp(max(in_band * band.a, clamp(lines, 0.0, 1.0) * band.a), 0.0, 1.0) + inside * band.a;
}
