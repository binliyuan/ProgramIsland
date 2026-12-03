shader_type spatial;

uniform vec4 pigment : source_color = vec4(0.20, 0.30, 0.62, 1.0);
uniform vec4 highlight : source_color = vec4(0.43, 0.62, 0.96, 1.0);
uniform float highlight_strength : hint_range(0.0, 1.0) = 0.32;

void fragment() {
	float curve = 0.29 + 0.10 * cos(UV.x * 6.2831853);
	float band = exp(-pow((UV.y - curve) * 8.0, 2.0));
	float sheen = 0.42 + 0.58 * pow(0.5 + 0.5 * cos(UV.x * 6.2831853), 2.0);
	ALBEDO = mix(pigment.rgb, highlight.rgb, band * sheen * highlight_strength);
	ROUGHNESS = 0.36 + UV.y * 0.08;
	SPECULAR = 0.34;
}
