shader_type canvas_item;
render_mode unshaded;

// Pick a landscape in the 4 × 4 sheet. The miniature keeps the subject on
// the left, while the large preview shows the entire landscape.
uniform vec2 cell;
uniform float focus_x = 0.5;
uniform bool miniature = true;
uniform vec2 bounds;

void fragment() {
	vec2 uv = UV;
	if (miniature) {
		uv.x = clamp((uv.x - 0.25) * 1.12 + focus_x, 0.0, 1.0);
		uv.y = min(uv.y * 1.075 + 0.11, 1.0);
	}
	vec3 rgb = texture(TEXTURE, (cell + mix(vec2(0.012), vec2(0.988), uv)) * 0.25).rgb;
	if (miniature) {
		float fade = smoothstep(0.24, 0.57, UV.x);
		rgb = mix(rgb, vec3(0.055, 0.196, 0.267), fade);
		rgb = mix(rgb, vec3(0.032, 0.116, 0.185), smoothstep(0.68, 0.87, UV.y));
	}
	float radius = miniature ? 18.0 : 12.0;
	vec2 offset = abs((UV - 0.5) * bounds) - bounds * 0.5 + radius;
	float edge = length(max(offset, vec2(0.0))) - radius;
	COLOR = vec4(rgb, COLOR.a * (1.0 - smoothstep(-1.0, 0.0, edge)));
}
