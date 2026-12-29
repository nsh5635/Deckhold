shader_type canvas_item;
// A figure of light dust: it rises out of its card, moves as if alive, and streams to its place on the table.
// Every grain works out its own way here. Custom: place in the picture (x, y), two numbers of chance.
render_mode blend_premul_alpha, unshaded;
uniform float now;
uniform float form; // 0-1: the grains leave the card and find their places
uniform float fly; // 0-1: they stream away
uniform vec2 from; // middle of the picture on the card, and its size
uniform vec2 from_box;
uniform vec2 mid; // the same for the figure that has risen
uniform vec2 mid_box;
uniform vec2 goal; // and where it lands
uniform vec2 goal_box;
uniform float grain = 5.0;
uniform bool whole = false; // not the grains but the picture itself, a ghost under them
uniform sampler2D picture : filter_linear;
uniform float ahead = 1.0; // which way it runs
varying vec4 tint;
varying vec2 at;

void vertex() {
	vec2 uv = whole ? UV : INSTANCE_CUSTOM.xy, luck = whole ? vec2(0.3, 0.5) : INSTANCE_CUSTOM.zw, o = uv - 0.5;
	at = VERTEX * 2.0;
	float f = clamp(form * 1.7 - (1.0 - uv.y) * 0.35 - luck.x * 0.35, 0.0, 1.0);
	f = f * f * (3.0 - 2.0 * f);
	float alive = smoothstep(0.5, 1.0, form);
	// it runs: the body rises and sinks, what is far from the middle beats like wings, the hindmost lags behind
	vec2 q = o;
	q.y += alive * (sin(now * 13.0) * 0.025 + sin(now * 13.0 - abs(o.x) * 5.0) * abs(o.x) * 0.22 * smoothstep(0.35, -0.3, o.y));
	q.x += alive * sin(now * 13.0 + o.y * 5.0) * 0.022;
	vec2 stands = mid + q * mid_box;
	if (whole) {
		VERTEX = stands;
		tint = vec4(1.0, 0.86, 0.6, smoothstep(0.55, 0.95, form) * (1.0 - smoothstep(0.0, 0.3, fly)) * 0.8);
	} else {
	vec2 card = from + o * from_box;
	vec2 whirl = vec2(cos(luck.y * 6.28 + f * 4.0), sin(luck.y * 6.28 + f * 4.0)) * sin(f * 3.1416) * 46.0;
	vec2 p = mix(card, stands, f) + whirl;
	float loose = step(0.8, luck.x), away = 0.0; // one of five is torn off by the wind, again and again
	if (loose > 0.5) {
		away = fract(now * (0.9 + luck.y) + luck.y * 7.0);
		p += alive * (1.0 - fly) * away * vec2(-ahead * (60.0 + 70.0 * luck.y), -22.0 + 60.0 * (luck.x - 0.9) * 10.0);
	}
	float k = clamp(fly * 1.55 - luck.y * 0.3 - (0.5 - o.x * ahead) * 0.25, 0.0, 1.0);
	k = k * k * (3.0 - 2.0 * k);
	vec2 lands = goal + o * goal_box, bend = vec2(mix(mid.x, goal.x, 0.35) + ahead * mid_box.x * 0.45, min(mid.y, goal.y) - mid_box.y * 0.35) + o * mid_box * 0.6;
	p = mix(mix(p, bend, k), mix(bend, lands, k), k);
	float glint = 0.75 + 0.25 * sin(now * 9.0 + luck.y * 40.0);
	float size = grain * mix(0.7, 1.25, luck.y) * mix(1.0, 0.62, k) * (0.4 + 0.6 * f);
	VERTEX = p + VERTEX * size * 2.0;
	float gold = 0.22 + 0.4 * sin(f * 3.1416) + 0.35 * k; // the more it moves, the more it is light
	vec3 c = mix(COLOR.rgb * 1.25 + 0.05, vec3(1.0, 0.8, 0.42), clamp(gold, 0.0, 0.9) * (0.45 + 0.4 * luck.x));
	float seen = smoothstep(0.0, 0.12, f) * (1.0 - loose * alive * away) * glint;
	tint = vec4(c, seen);
	}
}

void fragment() {
	if (whole) {
		vec4 c = texture(picture, UV);
		float a = c.a * tint.a;
		COLOR = vec4(c.rgb * tint.rgb * 1.15 * a, a);
	} else {
	float d = dot(at, at);
	float a = max(0.0, 1.0 - d) * tint.a;
	float core = max(0.0, 1.0 - d * 4.0) * tint.a;
	COLOR = vec4(tint.rgb * a + core * 0.12, a * 0.6);
	}
}
