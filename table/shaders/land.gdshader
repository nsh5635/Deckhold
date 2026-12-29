shader_type spatial;
// Lands, castles and everything else that is painted: soft light from all around, one warm lamp.
render_mode specular_disabled, cull_back;
#include "light.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 gain = vec3(1.0); // linear
uniform vec2 repeat = vec2(1.0); // more than once: every other time mirrored, so that no seam shows
uniform vec3 glow : source_color = vec3(0.0);
uniform vec4 still = vec4(0.0); // how far it sways, and round which building nothing moves
uniform float bow = 0.0; // 0 to 1: tall things shrink, so that they do not hide who fights behind them
uniform bool thins = false; // tall things between the eye and the fight are thinned out
global uniform float wind;
global uniform float near_fight;
varying float up;

void vertex() {
	UV *= repeat;
	if (still.x > 0.0) {
		vec3 w = VERTEX;
		float k = smoothstep(0.1, 0.5, w.y) * still.x * smoothstep(still.w, still.w + 0.1, distance(w.xz, still.yz));
		float gust = 0.35 + 0.95 * pow(0.5 + 0.5 * sin(wind * 0.9 - w.x * 1.1 + w.z * 0.4), 2.0); // waves of wind
		VERTEX.x += (sin(wind * 1.9 + w.x * 3.0 + w.z * 2.0) + 0.7) * k * gust;
		VERTEX.z += cos(wind * 1.4 + w.z * 3.0) * k * 0.5;
	}
	VERTEX.y = mix(VERTEX.y, min(VERTEX.y, 0.12 + (VERTEX.y - 0.12) * 0.46), bow);
	up = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	soft = soft_light((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (thins && up > 0.3) {
		float hide = (near_fight + VERTEX.z) * 3.0 * smoothstep(0.3, 0.44, 1.0 - SCREEN_UV.y);
		if (hide > fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))))) discard;
	}
	vec2 at = repeat.x > 1.0 ? 1.0 - abs(mod(UV, 2.0) - 1.0) : UV;
	ALBEDO = textureGrad(picture, at, dFdx(UV), dFdy(UV)).rgb * tint.rgb * to_screen(gain);
	EMISSION = ALBEDO * to_screen(soft) + glow;
}

void light() {
	DIFFUSE_LIGHT += brighter(soft, LAMP * max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION);
}
