shader_type spatial;
render_mode unshaded;

uniform sampler2D face_art : source_color, filter_linear_mipmap, repeat_disable;
uniform float eye_open : hint_range(0.06, 1.05) = 1.0;
varying vec3 head_point;

void vertex() {
	head_point = VERTEX;
}

void fragment() {
	const vec3 skin_color = vec3(0.973, 0.610, 0.440);
	vec2 art_uv = vec2(0.5 + head_point.z / 0.89, 0.46 - head_point.y / 0.88);
	vec2 sample_uv = art_uv;
	float eye_distance = art_uv.y - 0.441;
	if (art_uv.y > 0.293 && art_uv.y < 0.573 && eye_open < 0.999) {
		sample_uv.y = 0.441 + eye_distance / eye_open;
		if (sample_uv.y < 0.293 || sample_uv.y > 0.573) {
			sample_uv.y = 0.125;
		}
	}
	vec3 painted = texture(face_art, sample_uv).rgb;
	float forward = smoothstep(0.12, 0.31, head_point.x);
	float bounds = smoothstep(0.0, 0.06, art_uv.x) * smoothstep(0.0, 0.06, 1.0 - art_uv.x);
	vec3 pigment = mix(skin_color, painted, clamp(forward * bounds, 0.0, 1.0));
	float softness = 0.91 + 0.12 * smoothstep(-0.47, 0.36, head_point.y);
	ALBEDO = pigment * softness + vec3(0.018, 0.011, 0.012);
}
