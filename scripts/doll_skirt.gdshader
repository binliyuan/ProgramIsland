shader_type spatial;
uniform sampler2D twill : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D whale_emblem : source_color, filter_linear_mipmap, repeat_disable;

uniform vec3 main_cloth : source_color = vec3(0.18, 0.22, 0.42);
uniform vec3 piping : source_color = vec3(0.86, 0.63, 0.34);
uniform vec3 apron : source_color = vec3(0.98, 0.91, 0.83);

void fragment() {
	float front_distance = abs(fract(UV.x + 0.5) - 0.5);
	float apron_width = mix(0.075, 0.051, UV.y);
	float panel = 1.0 - smoothstep(apron_width - 0.005, apron_width, front_distance);
	panel *= smoothstep(0.02, 0.08, UV.y);
	float edge = smoothstep(0.02, 0.036, UV.y) * (1.0 - smoothstep(0.073, 0.087, UV.y));
	float seam = smoothstep(apron_width - 0.008, apron_width - 0.005, front_distance) *
		(1.0 - smoothstep(apron_width, apron_width + 0.005, front_distance));
	vec3 woven = texture(twill, UV * vec2(2.8, 1.4)).rgb;
	vec3 blue_cloth = mix(main_cloth, woven, 0.48);
	float seam_fold = sin(UV.x * 81.681409) * (1.0 - UV.y);
	vec3 fabric = mix(blue_cloth * (1.0 + seam_fold * 0.07), apron, panel);
	vec2 emblem_uv = vec2((fract(UV.x + 0.5) - 0.5) / 0.096 + 0.5, (0.52 - UV.y) / 0.31);
	vec4 whale = texture(whale_emblem, emblem_uv);
	if (emblem_uv.x >= 0.0 && emblem_uv.x <= 1.0 && emblem_uv.y >= 0.0 && emblem_uv.y <= 1.0) {
		fabric = mix(fabric, whale.rgb, whale.a * panel);
	}
	ALBEDO = mix(fabric, piping, max(edge * (1.0 - panel), seam * smoothstep(0.07, 0.10, UV.y)));
	ROUGHNESS = 0.76;
}
