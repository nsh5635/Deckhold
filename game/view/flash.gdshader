shader_type canvas_item;
// Hit flash: 1.0 = solid white silhouette, alpha kept.
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(mix(c.rgb, vec3(1.0), step(0.5, flash)), c.a);
}
