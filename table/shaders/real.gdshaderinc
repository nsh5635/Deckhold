// The look of a photo: one pass, real materials, and the candles of the table as true lights worked out here, so that
// they cost no light nodes. KIND: 0 painted model, 1 wooden table, 2 embroidered mat, 3 things on the table
// (colour on the corners), 4 flag, 5 somebody. FILL: how much light comes from where the players sit.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
#if KIND == 4
instance uniform vec4 tint : source_color = vec4(1.0);
#else
uniform vec4 tint : source_color = vec4(1.0);
#endif
uniform vec3 gain = vec3(1.0); // linear
uniform vec3 glow : source_color = vec3(0.0);
uniform vec4 still = vec4(0.0); // how far it sways, and round which building nothing moves
uniform float bow = 0.0; // 0 to 1: tall things shrink, so that they do not hide who fights behind them
uniform bool thins = false; // tall things between the eye and the fight are thinned out
uniform float gritty = 0.0; // 1 for models of stone, earth and wood; 0 for cards
uniform float moss = 0.0; // yellow ground turns into moss
uniform float grey = 0.25; // how much of the painted colour's loudness goes
uniform float bumpy = 1.0;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white; // a photo of rock
uniform float stony = 0.0;
uniform sampler2D ground : source_color, filter_linear_mipmap_anisotropic; // the land's ground as a photo
uniform vec4 lot = vec4(2.0, 2.0, 3.0, 3.0); // where it lies in the picture
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap, hint_default_white;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform float cutout = 0.0;
instance uniform float flash = 0.0;
instance uniform vec4 hurt = vec4(0.0);
uniform float gloss = 0.0; // crystal
uniform float lava = 0.0;
global uniform sampler2D grain : filter_linear_mipmap, repeat_enable; // chance, one dot each
global uniform float wind;
global uniform float near_fight;
global uniform float rich; // 0 on a phone that cannot keep up: no fine grain, candles without a shine
varying vec3 w;
varying vec3 wn;
varying vec3 shown;
varying vec3 base;
varying vec3 alb;
varying vec3 f0;
varying float rough;
const vec3 LAMP = vec3(0.30, 0.30, 0.36); // a dim window, high on the left
const vec3 FLAME = vec3(1.0, 0.60, 0.29);
const vec3 C[6] = {vec3(-1.72, 0.74, 4.3), vec3(-1.5, 0.56, 4.22), vec3(-1.56, 0.44, 4.5), vec3(-1.1, 0.68, -4.55), vec3(1.3, 0.78, -4.6), vec3(-0.95, 0.75, -3.35)};

vec3 lin(vec3 c) { c = max(c, vec3(0.0)); return c * c * (0.7 + 0.3 * c); } // as good as the power 2.2
vec3 film(vec3 x) { x *= 0.92; x = (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14); return pow(clamp(x, 0.0, 1.0), vec3(1.0 / 2.2)); }
float noise(vec2 p) { return texture(grain, p / 256.0).r; }
float five(float x) { float y = x * x; return y * y * x; }

vec3 plain_shade(vec3 n, vec3 l, vec3 a) { return a * max(dot(n, l), 0.0); }

vec3 shade(vec3 n, vec3 v, vec3 l, vec3 a, vec3 s, float r) {
	float nl = max(dot(n, l), 0.0);
	vec3 h = normalize(l + v);
	float q = max(r * r, 0.02), nh = max(dot(n, h), 0.0), d = nh * nh * (q * q - 1.0) + 1.0;
	float fr = five(1.0 - max(dot(v, h), 0.0));
	vec3 spec = (s + (1.0 - s) * fr) * min(q * q / (d * d * 4.0 * mix(0.25, 1.0, q)), 8.0);
	return (a + spec) * nl;
}
vec3 candle(vec3 at, float strong, vec3 n, vec3 v, vec3 a, float r) {
	vec3 to = at - w;
	float d2 = dot(to, to);
	vec3 l = to * inversesqrt(d2);
	return (rich > 0.0 ? shade(n, v, l, a, f0, r) : plain_shade(n, l, a)) * FLAME * (strong * 1.7 / (d2 + 0.35));
}

// The dark room: a window, warm bounce from the table
vec3 room(vec3 d, float r) {
	vec3 c = mix(vec3(0.075, 0.048, 0.034), vec3(0.05, 0.055, 0.075), smoothstep(-0.3, 0.6, d.y));
	vec3 at = normalize(vec3(-4.4, 5.0, -3.0));
	float k = smoothstep(0.93 - r * 0.8, 0.965 + r * 0.03, dot(d, at));
	c += vec3(0.75, 0.85, 1.1) * k * 2.2 / (1.0 + r * 7.0);
	at = normalize(vec3(4.0, 2.5, 5.0));
	return c + vec3(1.0, 0.55, 0.25) * 0.5 * smoothstep(0.9 - r * 0.8, 0.98, dot(d, at)) / (1.0 + r * 4.0);
}

void vertex() {
#if KIND == 4
	{
		VERTEX.z += sin(VERTEX.x * 17.0 - wind * 5.0) * VERTEX.x * 0.16;
		VERTEX.y -= VERTEX.x * VERTEX.x * 0.3;
		NORMAL = normalize(vec3(-cos(VERTEX.x * 17.0 - wind * 5.0) * VERTEX.x * 2.2, 0.1, 1.0));
	}
#elif KIND == 0
	if (still.x > 0.0) {
		vec3 q = VERTEX;
		float k = smoothstep(0.1, 0.5, q.y) * still.x * smoothstep(still.w, still.w + 0.1, distance(q.xz, still.yz));
		float gust = 0.35 + 0.95 * pow(0.5 + 0.5 * sin(wind * 0.9 - q.x * 1.1 + q.z * 0.4), 2.0); // waves of wind
		VERTEX.x += (sin(wind * 1.9 + q.x * 3.0 + q.z * 2.0) + 0.7) * k * gust;
		VERTEX.z += cos(wind * 1.4 + q.z * 3.0) * k * 0.5;
	}
	VERTEX.y = mix(VERTEX.y, min(VERTEX.y, 0.12 + (VERTEX.y - 0.12) * 0.46), bow);
#endif
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
#if KIND == 0
	if (thins && w.y > 0.3) {
		float hide = (near_fight + VERTEX.z) * 3.0 * smoothstep(0.3, 0.44, 1.0 - SCREEN_UV.y);
		if (hide > fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))))) discard;
	}
#endif
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - w);
	if (dot(n, v) < 0.0) n = -n;
	vec3 fire = vec3(0.0), through = vec3(0.0);
	float glass = 0.0, h = 0.0, metal = 0.0, fuzz = 0.0, wax = 0.0;
	rough = 0.75;
#if KIND == 1
	{
		vec2 at = w.xz / 4.4 + vec2(0.13, 0.31);
		alb = lin(texture(picture, at).rgb);
		vec3 m = texture(relief, at).rgb;
		float big = noise(w.xz * 0.45) * 0.6 + noise(w.xz * 1.7) * 0.4;
		alb *= mix(0.62, 1.2, big);
		alb = mix(alb, vec3(dot(alb, vec3(0.3, 0.6, 0.1))) * vec3(1.05, 0.95, 0.85), 0.12) * vec3(0.88, 0.77, 0.60);
		h = m.r * 0.05 / (3.0 + dot(w - CAMERA_POSITION_WORLD, w - CAMERA_POSITION_WORLD) * 0.03); rough = clamp(m.g * 0.7 + 0.25 + 0.2 * (big - 0.4), 0.4, 1.0);
	}
#elif KIND == 3
	{
		alb = COLOR.rgb; if (UV.x < 0.12 && UV.y < 0.5) alb *= alb * 1.3; // deep glass
		alb = mix(alb, vec3(dot(COLOR.rgb, vec3(0.3, 0.6, 0.1))), 0.15) * 0.8;
		rough = UV.x; metal = UV.y;
		float dirt = noise(w.xz * 23.0 + w.y * 17.0) * 0.6 + noise(w.zy * 61.0 + w.x * 40.0) * 0.4;
		alb *= mix(0.78, 1.08, dirt); rough = clamp(rough + (dirt - 0.5) * mix(0.35, 0.12, metal), 0.08, 1.0);
		h = dirt * mix(0.004, 0.0012, metal);
		for (int i = 0; i < 6; i++) wax += exp(-distance(w, C[i] - vec3(0.0, 0.13, 0.0)) * 7.0);
		wax *= step(0.3, UV.x) * step(UV.x, 0.45) * (1.0 - metal);
		alb *= mix(vec3(1.0), vec3(1.0, 0.66, 0.34), clamp(wax, 0.0, 1.0)); // beeswax
		glass = step(UV.x, 0.12) * (1.0 - metal);
		if (distance(w, vec3(0.05, 0.36, -3.85)) < 0.3 && metal < 0.5) { glass = 1.0; alb = vec3(0.03, 0.22, 0.34); }
		if (glass > 0.5) { rough = 0.06; h = 0.0; }
	}
#elif KIND == 5
	{ // somebody
		vec4 c = texture(color_map, UV);
		if (c.a < cutout) discard;
		vec3 o = texture(orm_map, UV).rgb, b = texture(normal_map, UV).xyz * 2.0 - 1.0;
		vec3 nv = normalize(TANGENT * b.x + BINORMAL * b.y + NORMAL * sqrt(max(0.0, 1.0 - dot(b.xy, b.xy))));
		n = normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz);
		alb = lin(c.rgb * tint.rgb); alb = mix(alb, vec3(dot(alb, vec3(0.3, 0.6, 0.1))), 0.12);
		rough = clamp(o.g, 0.25, 1.0); metal = o.b;
	}
#elif KIND == 4
	{
		if (UV.x > 0.78 + abs(UV.y - 0.5) * 0.44) discard;
		float gold = step(UV.y, 0.09) + step(0.91, UV.y);
		vec2 q = (UV - vec2(0.36, 0.5)) * vec2(1.6, 1.0);
		gold = clamp(gold + step(abs(q.x), 0.2) * step(q.y, 0.17) * step(0.0 - 0.22 * abs(fract(q.x * 5.0) - 0.5) * 2.0, q.y), 0.0, 1.0);
		alb = mix(lin(tint.rgb) * 0.55, vec3(0.50, 0.32, 0.10), gold);
		h = (sin(UV.x * 300.0) + sin(UV.y * 190.0)) * 0.0006; fuzz = 0.3 * (1.0 - gold); rough = mix(0.95, 0.45, gold);
	}
#else
	{
		vec3 p = texture(picture, UV).rgb * tint.rgb;
		float lum = dot(p, vec3(0.3, 0.6, 0.1));
#if KIND == 2
		{
			float gold = smoothstep(0.06, 0.26, p.r - p.b) * smoothstep(0.25, 0.5, lum);
			vec2 t = w.xz * 210.0;
			float weave = sin(t.x + sin(t.y * 0.5)) * sin(t.y) * 0.5 + 0.5;
			float worn = noise(w.xz * 1.3) * 0.6 + noise(w.xz * 5.0) * 0.4;
			alb = mix(lin(mix(p, vec3(lum), 0.15)) * mix(0.25, 0.62, worn) * vec3(0.7, 1.15, 0.6), vec3(0.66, 0.42, 0.13) * (0.45 + 0.75 * lum), gold);
			h = gold * 0.006 + weave * mix(0.0012, 0.0016, gold) + noise(w.xz * 90.0) * 0.0015;
			metal = gold * 0.85; rough = mix(0.95, 0.42, gold); fuzz = 0.55 * (1.0 - gold);
		}
#else
		{
			vec2 in_lot = (UV - lot.xy) / (lot.zw - lot.xy);
			vec2 rim = min(in_lot, 1.0 - in_lot);
			float photo = smoothstep(0.0, 0.025, min(rim.x, rim.y));
			p = mix(p, vec3(lum), grey);
			if (stony * rich > 0.0) { // a photo of rock over the painted stones, from three sides
				vec3 q = abs(n); q /= q.x + q.y + q.z;
				float rock = texture(detail, w.zy * 1.1).r * q.x + texture(detail, w.xz * 1.1).r * q.y + texture(detail, w.xy * 1.1).r * q.z;
				p *= mix(1.0, rock * 2.0, stony * 0.7 * (1.0 - photo)); h += rock * 0.006 * stony * (1.0 - photo);
			}
			vec3 real = texture(ground, in_lot).rgb;
			p = mix(p, real, photo); lum = mix(lum, dot(real, vec3(0.3, 0.6, 0.1)), photo);
			alb = lin(p) * 0.78;
			float yellow = moss * smoothstep(0.16, 0.34, p.r - p.b) * smoothstep(0.3, 0.45, lum) * step(w.y, 1.25);
			alb = mix(alb, vec3(0.050, 0.085, 0.022) * (0.5 + lum), yellow);
			float grit = 0.72;
			if (gritty * rich > 0.0) grit = noise(w.xz * 70.0 + w.y * 53.0) * 0.5 + noise(w.zx * 170.0 - w.y * 140.0) * 0.5;
			h += yellow * grit * 0.02;
			alb *= mix(0.78, 1.12, grit);
			h += (lum * 0.016 + grit * 0.0035) * bumpy;
			rough = clamp(0.95 - lum * 0.3 - 0.12 * grit, 0.45, 1.0);
			float ice = gloss * smoothstep(0.16, 0.3, w.y);
			rough = mix(rough, 0.13, ice); h = mix(h, lum * 0.004, ice);
			fire = lava * smoothstep(0.42, 0.80, p.r - p.b) * lin(vec3(p.r, p.g * 0.62, p.b * 0.3)) * 2.6;
			through = ice * alb * 0.55 * (0.35 + 0.65 * smoothstep(0.2, 1.3, w.y));
		}
#endif
	}
#endif
	// relief from the height, without tangents
	vec3 px = dFdx(w), py = dFdy(w);
	vec3 r1 = cross(py, n), r2 = cross(n, px);
	float det = dot(px, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	n = normalize(abs(det) * n - g + n * 1e-9);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	f0 = mix(vec3(0.04), alb, metal);
	vec3 a = alb * (1.0 - metal);
	vec3 up = mix(vec3(0.095, 0.058, 0.040), vec3(0.085, 0.085, 0.105), n.y * 0.5 + 0.5);
	float low = mix(0.45, 1.0, smoothstep(0.0, 0.35, w.y + (KIND == 1 || KIND == 2 ? 1.0 : 0.0))); // darker near the ground
	vec3 sum = a * up * low * 1.5;
	float fr = five(1.0 - max(dot(n, v), 0.0));
	sum += (f0 + (max(vec3(1.0 - rough), f0) - f0) * fr) * room(reflect(-v, n), rough * rough) * (1.0 + metal) * low;
	sum += fuzz * alb * (1.0 - max(dot(n, v), 0.0)) * (1.0 - max(dot(n, v), 0.0)) * 0.4;
	// Flames that stand close together are one light for whoever is far enough away
	vec3 a_ = rich > 0.0 ? a : a + f0 * 0.3;
	if (w.z < 2.9) {
		sum += candle(vec3(-1.59, 0.58, 4.34), 3.0, n, v, a_, rough);
	} else {
		for (int i = 0; i < 3; i++) sum += candle(C[i], 1.0, n, v, a_, rough);
	}
	if (w.z > -1.8) {
		sum += candle(vec3(-1.03, 0.72, -3.85), 2.6, n, v, a_, rough);
	} else {
		sum += candle(C[3], 1.5, n, v, a_, rough) + candle(C[5], 1.1, n, v, a_, rough);
	}
	sum += candle(C[4], 1.5, n, v, a_, rough);
	// a faint light from where the players sit, so that whoever fights has a face
	sum += a * vec3(0.30, 0.25, 0.20) * max(dot(n, normalize(vec3(0.15, 0.55, 1.0))), 0.0) * FILL;
	sum += wax * vec3(1.0, 0.42, 0.10) * 0.55 * alb;
	if (glass > 0.5) { // light that went through the bottle leaves on the other side
		vec3 out_ = vec3(0.0);
		for (int i = 0; i < 6; i++) { vec3 to = C[i] - w; out_ += FLAME * (0.25 + pow(max(dot(-n, normalize(to)), 0.0), 1.5) * 2.2) / (dot(to, to) + 0.5); }
		float face = max(dot(n, v), 0.0);
		sum += pow(alb, vec3(1.7)) * (out_ * 1.0 + room(-v, 0.5) * 1.2) * mix(0.35, 1.0, face);
	}
	sum += fire + through;
	sum = mix(sum, hurt.rgb * (0.35 + dot(sum, vec3(0.3, 0.6, 0.1)) * 0.9), hurt.a * 0.7);
	sum = mix(sum, vec3(1.0, 0.95, 0.84), flash);
	sum *= mix(1.0, 0.22, smoothstep(4.5, 11.0, length(w.xz - vec2(0.0, 0.6)))); // the room falls into the dark
	sum = sum * (KIND == 0 ? gain : vec3(1.0)) + lin(glow);
	ALBEDO = vec3(0.0); ROUGHNESS = 1.0; SPECULAR = 0.0;
	base = sum;
	shown = film(sum);
	EMISSION = shown;
}

// What the window adds, after the film
void light() {
	if (ATTENUATION > 0.004) { // not in the shadow
		vec3 l = shade(NORMAL, VIEW, LIGHT, alb * (1.0 - step(0.3, f0.r)), f0, rough) * LAMP * ATTENUATION;
		SPECULAR_LIGHT += film(base + l) - shown;
	}
}
