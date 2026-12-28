shader_type spatial;
// Flakes of ink and splinters of light that fly from a blow. Place, speed and time as in shaders/sparks.gdshader.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float now = 0.0;
varying vec4 paint;
void vertex() {
	float t = now - INSTANCE_CUSTOM.x, life = INSTANCE_CUSTOM.y, k = t / life;
	vec3 at = MODEL_MATRIX[3].xyz, v = MODEL_MATRIX[0].xyz;
	float drag = 2.6, turn = MODEL_MATRIX[1].x + t * MODEL_MATRIX[1].y;
	vec3 p = at + v * (1.0 - exp(-drag * t)) / drag - vec3(0.0, INSTANCE_CUSTOM.w * t * t, 0.0);
	vec3 run = v * exp(-drag * t) - vec3(0.0, 2.0 * INSTANCE_CUSTOM.w * t, 0.0);
	vec4 e = VIEW_MATRIX * vec4(p, 1.0);
	vec2 way = normalize((VIEW_MATRIX * vec4(run, 0.0)).xy + 0.0001);
	float size = INSTANCE_CUSTOM.z * (k >= 0.0 && k < 1.0 ? pow(1.0 - k, 0.6) : 0.0);
	vec2 q = VERTEX.xy * vec2(size * (1.0 + 0.55 * length(run)), size * (0.45 + 0.4 * abs(sin(turn))));
	e.xy += way * q.x + vec2(-way.y, way.x) * q.y;
	POSITION = PROJECTION_MATRIX * e;
	paint = COLOR;
}
void fragment() { ALBEDO = paint.rgb; ALPHA = paint.a; }
