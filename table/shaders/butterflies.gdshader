shader_type spatial;
// Glowing butterflies around somebody, all in one draw call: wings, their soft light and little spirits of light are one mesh.
// Custom: where on its way, how far out (below 0 = a spirit, ten more for each kind), how high, speed (below 0 = the other way round). Colour = the wings' or the light's, alpha = size.
// UV2.x: 0 wing, 1 body, 2 light, 3 spirit of light, 4 soul, 5 spark, 6 petal, 7 wind; UV2.y: how far along a ribbon. UV.x of a wing: 0 in the middle, 1 at the edge.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;
global uniform float wind;
uniform float away = 0.0; // 1 = flown off
uniform float dart = 0.0; // 1 = some of them shoot forward
uniform float hurry = 0.0; // how far the spirits are before their time: a blow stirs them
uniform float tail = 1.0; // how much of a tail the lights draw behind them
uniform vec3 ahead = vec3(0.0, 0.0, 1.0);
uniform vec3 staff_low = vec3(0.0); // where a held staff begins and ends, both 0 = none
uniform vec3 staff_top = vec3(0.0);
varying float part;
varying float along;
varying float shown;

vec3 way(float t, vec4 c) {
	float a = c.x + t * c.w + 0.55 * sin(t * 0.53 + c.x * 3.0), r = c.y * (1.0 + 0.2 * sin(t * 0.71 + c.x * 5.0));
	return vec3(cos(a) * r, c.z + 0.065 * sin(t * 1.13 + c.x * 2.0) + 0.03 * sin(t * 2.9 + c.x * 7.0), sin(a) * r);
}

vec3 drift(float t, vec4 c) {
	float a = c.x + t * c.w + 0.8 * sin(t * 0.19 + c.x * 3.0), r = -c.y * (1.0 + 0.3 * sin(t * 0.27 + c.x * 5.0));
	return vec3(cos(a) * r, c.z + 0.17 * sin(t * 0.31 + c.x * 7.0) + 0.05 * sin(t * 0.83 + c.x * 4.0), sin(a) * r);
}

float luck(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 4375.85);
}

// who would pass before the face dips under it
vec3 spare_face(vec3 p, vec3 eye) {
	float far = max(length(eye.xz), 0.001);
	vec2 to = eye.xz / far;
	float near = dot(p.xz, to), seen = p.y - near * (eye.y - 0.87) / far;
	float over = smoothstep(0.21, 0.1, abs(p.x * to.y - p.z * to.x)) * smoothstep(0.0, 0.1, near) * smoothstep(1.1, 1.02, seen);
	p.y -= over * max(0.0, seen - 0.7);
	return p;
}

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float kind = c.y < 0.0 ? 3.0 + floor(-c.y / 10.0) : 0.0;
	if (c.y < 0.0) { c.y += 10.0 * (kind - 3.0); }
	float seed = c.x, size = COLOR.a * 0.5 * (1.0 - away);
	part = UV2.x;
	along = UV2.y;
	mat4 home = inverse(MODEL_MATRIX);
	vec3 eye = (home * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 right = normalize((home * vec4(INV_VIEW_MATRIX[0].xyz, 0.0)).xyz), up = normalize((home * vec4(INV_VIEW_MATRIX[1].xyz, 0.0)).xyz);
	if (abs(kind - (part > 2.5 ? part : 0.0)) > 0.5) { // each is either a butterfly or one kind of spirit
		VERTEX = vec3(0.0);
		shown = 0.0;
	} else if (part > 6.5) { // a breath of wind runs round her
		float a = c.x + (wind + hurry) * c.w * 7.0 + UV2.y * 2.1 * sign(c.w);
		VERTEX = vec3(cos(a) * -c.y, c.z + 0.05 * sin(a * 2.0 + c.x) + 0.12 * sin(wind * 0.4 + c.x) + VERTEX.x * 0.014 * COLOR.a, sin(a) * -c.y);
		vec3 along_ = vec3(-sin(a), 0.0, cos(a)); // where it turns back it is seen from its end: it fades there
		shown = sin(PI * UV2.y) * (0.2 + 0.35 * dart) * (1.0 - away) * smoothstep(0.12, 0.75, abs(dot(along_, right)));
	} else if (part > 5.5) { // a petal falls, swaying and turning
		float own = fract(seed * 2.37), fall = fract(wind * (0.075 + 0.04 * fract(seed * 5.1)) + own), a = c.x + wind * c.w + 0.6 * sin(wind * 0.8 + seed);
		vec2 v = VERTEX.xy * COLOR.a;
		float turn = wind * (1.3 + own) + seed, lean = 0.9 * sin(wind * 1.7 + seed * 3.0);
		vec3 q = vec3(v.x * cos(lean), v.x * sin(lean) + 0.35 * abs(v.x), v.y);
		q = vec3(q.x * cos(turn) - q.z * sin(turn), q.y, q.x * sin(turn) + q.z * cos(turn));
		q.yz = mat2(vec2(0.77, 0.64), vec2(-0.64, 0.77)) * q.yz;
		VERTEX = vec3(cos(a) * -c.y, 1.25 - 1.22 * fall, sin(a) * -c.y) + q;
		shown = smoothstep(0.0, 0.1, fall) * smoothstep(1.0, 0.93, fall) * (1.0 - away);
	} else if (part > 4.5) { // a spark jumps for a moment, somewhere else each time
		float beat = wind * (1.5 + fract(seed * 3.3)) + seed, k = mod(floor(beat), 97.0), since = fract(beat);
		float on = step(luck(vec2(k, seed)), mix(0.45, 1.0, dart)) * step(since, 0.3) * step(0.25, luck(vec2(floor(since * 24.0), k)));
		float r1 = luck(vec2(k + 3.0, seed)), r2 = luck(vec2(k + 7.0, seed)), r3 = luck(vec2(k + 11.0, seed)), r4 = luck(vec2(k + 13.0, seed));
		float a = TAU * r1, h = 0.1 + 0.8 * r2, r = 0.13 + 0.14 * smoothstep(0.7, 0.1, h), b = a + 1.5 * (r3 - 0.5), g = clamp(h + 0.5 * (r4 - 0.5), 0.05, 0.92);
		vec3 from = vec3(cos(a) * r, h, sin(a) * r), to = vec3(cos(b), 0.0, sin(b)) * (0.14 + 0.14 * smoothstep(0.7, 0.1, g)) + vec3(0.0, g, 0.0);
		if (distance(staff_low, staff_top) > 0.01 && fract(seed * 4.77) < 0.55) { // on the staff, mostly at its head; a blow sends it ahead
			from = mix(staff_low, staff_top, 1.0 - 0.75 * r2 * r2);
			to = mix(staff_low, staff_top, clamp(1.0 - 0.75 * r2 * r2 + (r4 < 0.5 ? -0.32 : 0.12), 0.0, 1.06)) + (vec3(r1, r3, r4) - 0.5) * 0.14;
			if (dart > 0.4 && r3 > 0.35) { from = staff_top; to = staff_top + ahead * (0.45 + 0.35 * r1) + (vec3(r1, r4, r2) - vec3(0.5, 0.75, 0.5)) * 0.4; }
		}
		float at = UV2.y * 14.0, tick = floor(since * 24.0) * 9.0, coarse = floor(at * 0.5) + tick, fine = floor(at + 0.5) + tick;
		vec3 big = mix(vec3(luck(vec2(coarse, k)), luck(vec2(coarse + 31.0, k)), luck(vec2(coarse + 57.0, k))), vec3(luck(vec2(coarse + 1.0, k)), luck(vec2(coarse + 32.0, k)), luck(vec2(coarse + 58.0, k))), fract(at * 0.5));
		vec3 jag = ((big - 0.5) * 0.1 + (vec3(luck(vec2(fine, seed)), luck(vec2(fine + 31.0, seed)), luck(vec2(fine + 57.0, seed))) - 0.5) * 0.035) * sin(PI * clamp(UV2.y, 0.0, 1.0));
		vec3 run = to - from;
		vec2 v = vec2(dot(run, right), dot(run, up)) + vec2(0.0001, 0.0);
		float seen = length(v);
		v /= seen;
		VERTEX = mix(from, to, UV2.y) + jag + (right * v.y - up * v.x) * VERTEX.x * 0.013 * (1.0 + 0.6 * dart) * (1.0 - 0.6 * UV2.y) * smoothstep(0.0, 0.12, seen);
		shown = on * (1.0 - away);
	} else if (part > 3.5) { // a soul floats: its tail follows the way its head has gone
		float t = wind * 1.0 + hurry - max(UV2.y, 0.0) * 2.6, far = max(length(eye.xz), 0.001);
		vec3 p = drift(t, c), goes = drift(t + 0.1, c) - p;
		vec2 to = eye.xz / far, v = vec2(dot(goes, right), dot(goes, up)) + vec2(0.0001, 0.0);
		v /= length(v);
		float wide = 0.05 * COLOR.a * (1.0 - 0.5 * smoothstep(0.04, 0.22, UV2.y) - 0.4 * smoothstep(0.2, 1.0, UV2.y)), near = dot(p.xz, to), face = p.y - near * (eye.y - 0.87) / far - 0.87;
		float over = smoothstep(0.17, 0.08, length(vec2(p.x * to.y - p.z * to.x, face))) * step(0.0, near);
		float across_ = length(vec2(dot(goes, right), dot(goes, up))) / max(length(goes), 0.00001); // a tail seen from its end would fold: it fades
		p += UV2.y < -0.5 ? (right * VERTEX.x + up * VERTEX.y) * COLOR.a : (right * v.y - up * v.x) * (VERTEX.x * wide + 0.022 * UV2.y * sin(UV2.y * 7.0 - wind * 2.2 + seed));
		VERTEX = p;
		shown = (0.72 + 0.28 * sin(wind * 0.9 + seed * 11.0)) * (1.0 - 0.9 * over) * (1.0 - away) * (UV2.y < -0.5 ? 1.0 : smoothstep(1.0, 0.05, UV2.y) * smoothstep(0.0, 0.05, UV2.y) * smoothstep(0.35, 0.8, across_));
	} else if (part > 2.5) { // a spirit drifts on a slow way of its own, up and down and round her
		float t = wind + hurry, far = max(length(eye.xz), 0.001);
		vec3 p = drift(t, c), goes = drift(t + 0.1, c) - p;
		vec2 to = eye.xz / far, v = vec2(dot(goes, right), dot(goes, up)) + vec2(0.0001, 0.0);
		v /= length(v);
		float near = dot(p.xz, to), face = p.y - near * (eye.y - 0.87) / far - 0.87;
		float over = smoothstep(0.15, 0.07, length(vec2(p.x * to.y - p.z * to.x, face))) * step(0.0, near);
		shown = (0.8 + 0.2 * sin(wind * 1.3 + seed * 11.0)) * (1.0 - 0.9 * over) * (1.0 - away);
		vec3 ahead_ = right * v.x + up * v.y, beside = right * v.y - up * v.x;
		VERTEX = p + (beside * VERTEX.x - ahead_ * VERTEX.y) * COLOR.a;
	} else {
		vec3 p = way(wind, c), heading = normalize(way(wind + 0.06, c) - p + vec3(0.0001, 0.0, 0.0));
		float goes = dart * step(fract(seed * 7.31), 0.45);
		vec3 there = ahead * (1.0 + 0.25 * fract(seed * 3.1)) + vec3(0.0, 0.62 + 0.25 * fract(seed * 5.7), 0.0) + cross(vec3(0.0, 1.0, 0.0), ahead) * (fract(seed * 9.1) - 0.5) * 0.4;
		p = mix(spare_face(p, eye), there, goes);
		heading = normalize(mix(heading, ahead, goes * 0.9));
		shown = smoothstep(0.28, 0.55, distance(p, eye) / abs(PROJECTION_MATRIX[1][1])); // one that would fill the picture fades
		p = p * vec3(1.0 + away, 1.0, 1.0 + away) + vec3(0.0, away * 0.55, 0.0);
		if (part > 1.5) {
			VERTEX = p + (right * VERTEX.x + up * VERTEX.y) * size;
		} else {
			float work = smoothstep(-0.45, 0.1, sin(wind * 1.1 + seed * 5.0)); // beats, then a short glide
			float beat = sin(wind * (21.0 + 6.0 * fract(seed * 3.7)) + seed * 9.0);
			float flap = mix(0.42 + 0.08 * sin(wind * 4.0 + seed), 0.45 + 0.78 * beat, work);
			vec3 v = VERTEX;
			if (part < 0.5) { v = vec3(v.x * cos(flap), abs(v.x) * sin(flap), v.z); }
			v.yz = mat2(vec2(cos(0.7), -sin(0.7)), vec2(sin(0.7), cos(0.7))) * v.yz; // the head is up, so the wings are seen
			vec3 flat_ = normalize(vec3(heading.x, heading.y * 0.35, heading.z)), side = normalize(cross(vec3(0.0, 1.0, 0.0), flat_));
			VERTEX = p + (side * v.x + cross(flat_, side) * v.y + flat_ * v.z) * size + vec3(0.0, -0.012 * beat * work, 0.0);
			COLOR.rgb *= 0.86 + 0.2 * smoothstep(-0.3, 1.0, flap);
		}
	}
}

void fragment() {
	vec3 c = COLOR.rgb;
	float a = 1.0, glow = 0.0; // light only adds
	if (part > 3.5) {
		float across = abs(UV.x * 2.0 - 1.0);
		if (part > 6.5) {
			a = pow(max(0.0, 1.0 - across), 1.5);
			c *= a;
		} else if (part > 5.5) {
			vec2 q = UV * 2.0 - 1.0;
			float edge = abs(q.x) / max(0.02, 0.85 * sqrt(max(0.0, 1.0 - q.y * q.y)) * (0.75 + 0.25 * q.y));
			a = smoothstep(1.0, 0.8, edge) * step(abs(q.y), 0.99);
			c = mix(c * 0.86, vec3(1.0, 0.96, 0.97), 0.55 * smoothstep(-0.9, 0.9, q.y)) * a;
		} else if (part > 4.5) {
			float heart = smoothstep(0.28, 0.1, across), light = pow(max(0.0, 1.0 - across), 2.0);
			c = mix(c * light, vec3(0.93, 0.98, 1.0), heart);
			a = max(heart, light * 0.5);
		} else {
			bool head = along < -0.5;
			float ball = max(0.0, 1.0 - length(UV * 2.0 - 1.0)), light = head ? pow(ball, 1.5) : pow(max(0.0, 1.0 - across), 1.4) * 0.8, heart = head ? smoothstep(0.4, 0.95, ball) : 0.0;
			c = mix(c * light, vec3(1.0), heart * 0.75);
			a = light * 0.72;
		}
	} else if (part > 1.5) {
		float d = max(0.0, 1.0 - length(UV - 0.5) * 2.0);
		if (part > 2.5) { // a bright heart, its light around, a short tail behind
			vec2 q = vec2(UV.x * 2.0 - 1.0, UV.y * 3.0 - 1.0);
			float ball = max(0.0, 1.0 - length(q)), behind = max(0.0, 1.0 - abs(q.x) * 3.5) * smoothstep(1.7, 0.0, q.y) * step(0.0, q.y);
			float light = min(1.0, pow(ball, 1.7) * 1.7 + behind * tail * 0.35), heart = pow(smoothstep(0.62, 1.0, ball), 1.3);
			c = pow(c, vec3(1.6)) * light;
			c += (vec3(1.0) - c) * heart * 0.9;
			glow = max(light * 0.88, heart); // laid over, not only added: its colour stays on bright ground
		} else {
			c = vec3(0.16, 0.5, 0.17) * d * d;
		}
		a = glow;
	} else if (part > 0.5) {
		c = vec3(0.13, 0.3, 0.1);
	} else {
		float vein = smoothstep(0.4, 0.5, abs(fract(UV.y * 5.0) - 0.5)) * smoothstep(0.2, 0.6, UV.x);
		c = mix(c + vec3(0.22, 0.12, 0.2) * smoothstep(0.75, 0.0, UV.x), c * 0.72, vein * 0.35);
		c = mix(c * 1.12, vec3(0.93, 1.0, 0.72), 0.22); // light enough before a green wood
		c = mix(c, vec3(0.1, 0.4, 0.13), smoothstep(0.84, 1.0, UV.x) * 0.8);
	}
	ALBEDO = c * shown;
	ALPHA = a * shown;
}
