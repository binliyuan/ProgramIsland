shader_type canvas_item;

// Match the two trail edges to the same height and thickness at panel seams.
uniform vec2 entry = vec2(0.51, 0.59);
uniform vec2 exit = vec2(0.51, 0.59);

float align_trail(float y, vec2 edges) {
	vec2 seam = vec2(0.51, 0.59);
	if (y < seam.x) {
		return y * edges.x / seam.x;
	}
	if (y > seam.y) {
		return mix(edges.y, 1.0, (y - seam.y) / (1.0 - seam.y));
	}
	return mix(edges.x, edges.y, (y - seam.x) / (seam.y - seam.x));
}

void fragment() {
	float enter_weight = 1.0 - smoothstep(0.0, 0.16, UV.x);
	float exit_weight = smoothstep(0.84, 1.0, UV.x);
	float y = mix(UV.y, align_trail(UV.y, entry), enter_weight);
	y = mix(y, align_trail(UV.y, exit), exit_weight);
	COLOR = texture(TEXTURE, vec2(UV.x, y));
}
