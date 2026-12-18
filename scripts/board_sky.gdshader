shader_type sky;

// 用两段云层做经度接缝过渡，俯视时让云海渐隐。
uniform sampler2D cloud_atlas : source_color, filter_linear, repeat_disable;
uniform vec4 region = vec4(0., 0., 1., 1.);
uniform vec3 haze : source_color = vec3(0.67, 0.87, 1.0);
uniform vec3 tint : source_color = vec3(1.0);

void sky() {
	vec3 ray = normalize(EYEDIR);
	float longitude = atan(ray.x, ray.z) / PI;
	float latitude = asin(clamp(-ray.y, -1.0, 1.0));
	float phase = fract(longitude * 2.0 + 0.88);
	float y = 0.51 + 0.48 * tanh((latitude - 0.45) * 1.78);
	vec2 uv = vec2(phase * 0.84 + 0.16, y);
	vec3 sky_color = texture(cloud_atlas, region.xy + region.zw * uv).rgb;
	if (phase > 0.81) {
		vec3 next = texture(cloud_atlas, region.xy + region.zw * vec2(uv.x - 0.84, y)).rgb;
		sky_color = mix(sky_color, next, smoothstep(0.81, 1.0, phase));
	}
	float mist = smoothstep(0.87, 1.41, latitude);
	COLOR = mix(sky_color * tint, haze, mist);
}
