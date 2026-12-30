shader_type spatial;
// Her own skin: as shaders/unit.gdshader, but a shadow is softer on face, neck and chest (red channel of orm.webp)
render_mode cull_disabled;
#include "res://shaders/light.gdshaderinc"

#ifndef PAINTED
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap, hint_default_white; // roughness in green, metal in blue
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
#endif
uniform vec4 tint : source_color = vec4(1.0);
uniform float mirror = 1.35;
uniform float cutout = 0.0;
instance uniform float flash = 0.0; // white, at the moment of a hit
instance uniform vec4 hurt = vec4(0.0); // the colour that stays a little longer, and how strong
varying vec3 base; // linear, what is seen without the lamp
varying vec3 skin;
varying vec3 shine;
varying float rough;
varying float gentle; // her own: part of a shadow that is left out on face, neck and chest (red channel of her roughness picture)
uniform vec3 lamp_from = vec3(-4.4, 7.0, 1.6); // as in main.gd
uniform float calm = 0.3; // less light on skin that faces up, so that shoulders keep their colour

float spot(vec3 d, vec3 at, float wide, float blur) {
	float edge = cos(wide), soft_edge = 0.06 + blur * 0.9;
	return smoothstep(edge - soft_edge, edge + soft_edge * 0.4, dot(d, normalize(at))) / (1.0 + blur * 9.0);
}

vec3 room(vec3 d, float blur) {
	vec3 c = mix(vec3(0.672, 0.527, 0.413), d.y < 0.0 ? vec3(0.147, 0.080, 0.051) : vec3(0.814, 0.761, 0.745), min(1.0, abs(d.y) * mix(2.2, 1.0, blur)));
	c += vec3(1.0, 0.75, 0.41) * 7.0 * spot(d, vec3(-5.0, 6.0, 3.0), 0.28, blur);
	c += vec3(0.72, 0.6, 1.0) * 3.0 * spot(d, vec3(6.0, 4.0, 2.0), 0.3, blur);
	return c + vec3(1.0, 0.7, 0.35) * 3.5 * spot(d, vec3(1.0, 4.0, -7.0), 0.3, blur);
}

void vertex() {
	soft = soft_light((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
#ifdef PAINTED
	vec4 orm = vec4(1.0, UV.x, UV.y, 1.0);
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 color = COLOR.rgb * mix(tint.rgb, vec3(1.0), orm.b);
#else
	vec4 c = texture(color_map, UV);
	if (c.a < cutout) discard;
	vec4 orm = texture(orm_map, UV);
	vec3 bump = texture(normal_map, UV).xyz * 2.0 - 1.0;
	NORMAL = normalize(TANGENT * bump.x + BINORMAL * bump.y + NORMAL * sqrt(max(0.0, 1.0 - dot(bump.xy, bump.xy))));
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 color = to_linear(c.rgb * tint.rgb);
#endif
	rough = orm.g;
	gentle = 1.0 - orm.r;
	color *= 1.0 - calm * gentle / 0.7 * smoothstep(0.15, 0.85, up.y);
	skin = color * (1.0 - orm.b);
	float cloth = (1.0 - orm.b) * (1.0 - clamp(gentle / 0.7, 0.0, 1.0)); // dress and hair: the warm room would turn deep green and black to brown
	skin *= 1.0 + 0.55 * cloth * (1.0 - smoothstep(0.06, 0.3, dot(color, vec3(0.3, 0.6, 0.1)))); // pale cloth is bright enough
	skin *= mix(vec3(1.0), vec3(0.88, 1.0, 1.17), cloth); // and white stays ivory, black stays black
	shine = mix(vec3(0.04 * (1.0 - 0.95 * cloth)), color, orm.b);
	vec3 back = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	base = skin * (soft_light(up) + room(up, 1.0) * mirror) + shine * room(back, rough * rough) * mirror * mix(1.0, 0.8, rough);
	// this renderer takes the shadow off after light(): what the shadow shall not take is given here
	base += skin * LAMP * max(dot(normalize(up), normalize(lamp_from)), 0.0) * gentle;
	base = mix(base, hurt.rgb * (0.35 + dot(base, vec3(0.3, 0.6, 0.1)) * 0.9), hurt.a);
	base = mix(base, vec3(1.0, 0.95, 0.84), flash);
	ALBEDO = vec3(0.0);
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	EMISSION = to_screen(base);
}

void light() {
	float lit = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * (1.0 - gentle);
	float a = max(rough * rough, 0.03), h = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), d = h * h * (a * a - 1.0) + 1.0;
	SPECULAR_LIGHT += brighter(base, (skin + shine * min(a * a / (d * d * 4.0 * mix(0.3, 1.0, a)), 4.0)) * LAMP * lit);
}
