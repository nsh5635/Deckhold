shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "light.gdshaderinc"
instance uniform vec4 tint : source_color = vec4(1.0);
global uniform float wind;
void vertex() {
	VERTEX.z += sin(VERTEX.x * 17.0 - wind * 5.0) * VERTEX.x * 0.16;
	VERTEX.y -= VERTEX.x * VERTEX.x * 0.3;
	soft = soft_light(vec3(0.0, 0.4, 1.0));
}
void fragment() {
	if (UV.x > 0.78 + abs(UV.y - 0.5) * 0.44) discard; // a swallow's tail
	float hem = step(UV.y, 0.09) + step(0.91, UV.y);
	vec2 q = (UV - vec2(0.36, 0.5)) * vec2(1.6, 1.0); // a crown in the middle
	float crown = step(abs(q.x), 0.2) * step(q.y, 0.17) * step(0.12 - 0.22 * abs(fract(q.x * 5.0) - 0.5) * 2.0 - 0.12, q.y);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.84, 0.42), clamp(hem + crown, 0.0, 1.0));
	EMISSION = ALBEDO * to_screen(soft + 0.12);
}
void light() { DIFFUSE_LIGHT += brighter(soft, LAMP * max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION); }
