// This renderer adds up light in screen colours. To get the true sum of the soft light and the lamp, the sum is
// worked out here in linear light, and the lamp adds only what is missing on the screen.
varying vec3 soft; // linear

const vec3 LAMP = vec3(0.29, 0.207, 0.11);

vec3 to_screen(vec3 c) { return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2)); }
vec3 to_linear(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }

vec3 soft_light(vec3 normal) {
	float k = 0.5 * normalize(normal).y + 0.5;
	return mix(vec3(0.376, 0.254, 0.392), vec3(1.0, 0.896, 0.760), k) * 0.637;
}

// How much brighter `under` gets on the screen
vec3 brighter(vec3 under, vec3 more) { return to_screen(under + more) - to_screen(under); }
