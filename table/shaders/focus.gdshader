shader_type canvas_item;
// What a camera does to the picture: only the mat is sharp, the table around it is not; a little grain, dark corners
uniform sampler2D seen : hint_screen_texture, filter_linear;
uniform vec3 eye;
uniform vec3 corner; // the upper left corner of the picture, seen from the eye, and its two sides
uniform vec3 across;
uniform vec3 down;
uniform float blur = 1.0;
uniform float whole = 1.0; // 0 from nearby, when those who fly stand before the far end of the room and must stay sharp
const vec2 MAT = vec2(2.6, 4.6);

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec3 ray = corner + across * SCREEN_UV.x + down * SCREEN_UV.y;
	float b;
	if (ray.y < -0.001) {
		vec3 at = eye - ray * (eye.y / ray.y);
		float beside = length(max(abs(at.xz) - MAT, vec2(0.0)));
		b = smoothstep(0.5, 4.5, beside);
		if (distance(at, eye) > length(eye)) b = smoothstep(1.2, 7.0, beside) * whole;
	} else {
		b = whole;
	}
	b *= blur * 0.0055 / SCREEN_PIXEL_SIZE.x;
	vec3 c = texture(seen, SCREEN_UV).rgb;
	if (b > 0.4) {
		float s = 1.0;
		for (int i = 0; i < 14; i++) {
			float r = sqrt((float(i) + 0.5) / 14.0), t = float(i) * 2.39996 + hash(FRAGCOORD.xy) * 1.5;
			vec3 q = texture(seen, SCREEN_UV + vec2(cos(t), sin(t)) * r * b * SCREEN_PIXEL_SIZE).rgb;
			float k = 1.0 + 4.0 * pow(max(q.r, q.g), 6.0);
			c += q * k;
			s += k;
		}
		c /= s;
	}
	c *= 1.0 - 0.6 * smoothstep(0.35, 0.85, length((SCREEN_UV - vec2(0.5, 0.42)) * vec2(0.9, 1.0)));
	COLOR = vec4(c + (hash(FRAGCOORD.xy + 7.0) - 0.5) * 0.02, 1.0);
}
