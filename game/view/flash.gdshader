shader_type canvas_item;
// Hit flash: 1.0 = solid palette-white silhouette, alpha kept.
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	// f5f5eb = master68 #42 (no pure white outside the palette)
	COLOR = vec4(mix(c.rgb, vec3(0.9608, 0.9608, 0.9216), step(0.5, flash)), c.a);
}
