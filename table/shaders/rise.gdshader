shader_type canvas_item;
// The painted dragon that comes out of its card: wings, neck, breast and tail move the painting. All four are painted in the
// same pose, so one set of places serves them all; places in parts of the picture's 1536 x 1024
uniform float flap; // turn of the wings
uniform float fold; // how much narrower they are for the moment
uniform vec3 neck; // turn of the neck, then how far the head is pushed
uniform float chest; // breathed in
uniform float sway;
uniform vec3 hue : source_color = vec3(1.0, 0.5, 0.2);
uniform float fire; // light of its own fire on it
uniform float shade; // still dark inside the card
const vec2 WIDE = vec2(1536.0, 1024.0);

vec2 turned(vec2 p, vec2 about, float a) {
	vec2 d = p - about;
	return about + vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
}

void vertex() {
	vec2 p = UV * WIDE;
	float left = smoothstep(0.0, 280.0, 385.0 - p.x) * (1.0 - smoothstep(690.0, 830.0, p.y));
	float right = smoothstep(0.0, 420.0, p.x - 790.0) * (1.0 - smoothstep(630.0, 770.0, p.y));
	float up = smoothstep(580.0, 400.0, p.y) * smoothstep(330.0, 420.0, p.x) * (1.0 - smoothstep(780.0, 930.0, p.x));
	vec2 q = p;
	q = turned(q, vec2(385.0, 490.0), flap * left);
	q.x = 385.0 + (q.x - 385.0) * (1.0 - fold * left);
	q = turned(q, vec2(790.0, 520.0), -flap * right);
	q.x = 790.0 + (q.x - 790.0) * (1.0 - fold * right);
	q = turned(q, vec2(480.0, 600.0), neck.x * up) + neck.yz * up;
	vec2 b = p - vec2(520.0, 620.0);
	q += b * chest * exp(-dot(b, b) / 52000.0);
	q.y += sway * smoothstep(880.0, 1500.0, p.x) * smoothstep(620.0, 760.0, p.y);
	VERTEX += (q - p) / WIDE * vec2(1.5, 1.0);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float d = distance(UV * vec2(1.5, 1.0), vec2(0.78, 0.34));
	float grey = dot(c.rgb, vec3(0.3, 0.55, 0.15));
	c.rgb += hue * fire * (0.25 + grey * 1.6) * exp(-d * d * 5.0);
	c.rgb = mix(c.rgb, c.rgb * hue * 0.5, shade);
	COLOR = vec4(c.rgb, c.a * COLOR.a);
}
