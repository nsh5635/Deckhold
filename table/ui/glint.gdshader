shader_type canvas_item;
render_mode blend_add;
// A streak of light that runs over a card now and then, and sparks on its rim

uniform vec4 light : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform vec2 room = vec2(110.0, 154.0);
uniform float corner = 8.0;
uniform float strong = 0.6;
uniform float start = 0.0;

void fragment() {
	vec2 p = UV * room;
	vec2 q = abs(p - room * 0.5) - room * 0.5 + corner;
	float edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner; // below 0 on the card
	float on = smoothstep(0.0, -1.0, edge);
	float way = (UV.x + (1.0 - UV.y) * 0.55) / 1.55;
	float t = fract((TIME + start) / 4.2) * 3.2 - 0.6; // runs for a third of the time
	float far = way - t;
	float streak = exp(-far * far * 260.0) + 0.45 * exp(-(far + 0.12) * (far + 0.12) * 1500.0);
	float rim = smoothstep(-room.x * 0.055, -room.x * 0.02, edge);
	float turn = atan(p.y - room.y * 0.5, p.x - room.x * 0.5);
	float run = pow(0.5 + 0.5 * cos(turn - (TIME + start) * 1.3), 24.0) + pow(0.5 + 0.5 * cos(turn + 3.1416 - (TIME + start) * 1.3), 24.0);
	COLOR = vec4(light.rgb, on * strong * clamp(streak * (0.55 + rim) + run * rim, 0.0, 1.0));
}
