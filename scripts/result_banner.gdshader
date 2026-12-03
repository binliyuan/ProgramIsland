shader_type canvas_item;
uniform bool win = true;
void fragment() {
	vec3 edge = vec3(0.10, 0.14, 0.26);
	vec3 center = win ? vec3(0.24, 0.40, 0.94) : vec3(0.34, 0.40, 0.59);
	float glow = 1.0 - pow(abs(UV.x - 0.51) * 1.95, 2.4);
	vec3 paint = mix(edge, center, clamp(glow, 0.0, 1.0));
	float stripe = step(0.62, fract((UV.x * 1280.0 + UV.y * 336.0) / 6.0));
	paint += stripe * 0.025;
	float border = max(step(UV.y, 0.022), step(0.978, UV.y));
	vec3 rim = win ? vec3(0.98, 0.78, 0.28) : vec3(0.64, 0.70, 0.90);
	paint = mix(paint, rim, border * clamp(glow, 0.0, 1.0));
	COLOR = vec4(paint, 0.94);
}
