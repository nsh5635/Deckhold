shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "light.gdshaderinc"
instance uniform vec4 tint : source_color = vec4(1.0);
global uniform float wind;
void vertex() {
	VERTEX.z += sin(VERTEX.x * 24.0 - wind * 5.0) * VERTEX.x * 0.16;
	VERTEX.y -= VERTEX.x * VERTEX.x * 0.5;
	VERTEX.y *= 1.0 - VERTEX.x * 1.4;
	soft = soft_light(vec3(0.0, 0.4, 1.0));
}
void fragment() {
	ALBEDO = tint.rgb;
	EMISSION = ALBEDO * to_screen(soft + 0.12);
}
void light() { DIFFUSE_LIGHT += brighter(soft, LAMP * max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION); }
