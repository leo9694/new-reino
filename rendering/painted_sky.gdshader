shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D cloud_tile : filter_linear_mipmap, repeat_enable;
uniform vec2 cloud_offset;
uniform float gust;
uniform vec3 zenith : source_color = vec3(0.15, 0.44, 0.73);
uniform vec3 horizon : source_color = vec3(0.68, 0.82, 0.92);
uniform vec3 cloud_shade : source_color = vec3(0.43, 0.59, 0.76);
uniform vec3 cloud_fill : source_color = vec3(0.76, 0.85, 0.93);
uniform vec3 cloud_glint : source_color = vec3(1.0, 0.968, 0.88);

varying vec3 dome_direction;

void vertex() {
	dome_direction = VERTEX;
}

void fragment() {
	vec3 ray = normalize(dome_direction);
	float up = max(ray.y, 0.0);
	vec3 color = mix(horizon, zenith, pow(up, 0.58));
	vec3 sun_direction = normalize(vec3(-0.645, 0.588, 0.49));
	float warm = pow(max(dot(ray, sun_direction), 0.0), 12.0);
	color = mix(color, cloud_glint, warm * 0.19);
	if (ray.y > 0.012) {
		vec2 plane = ray.xz / (up + 0.56);
		vec2 along = vec2(plane.x * 0.76 - plane.y * 0.65, plane.x * 0.65 + plane.y * 0.76);
		vec2 air = along * vec2(0.24, 0.27);
		vec3 high = texture(cloud_tile, air * vec2(0.80, 1.63) + vec2(0.33 - cloud_offset.y, 0.61)).rgb;
		float veil = smoothstep(0.58, 0.86, high.r) * smoothstep(0.06, 0.36, up) * 0.37;
		color = mix(color, cloud_fill, veil);
		vec2 drift = air + vec2(0.14 - cloud_offset.x, 0.36);
		drift.y += gust * 0.015 * sin(along.x * 2.9 + along.y * 0.61);
		vec3 cloud = texture(cloud_tile, drift).rgb;
		float margin = smoothstep(0.505, 0.605, cloud.r);
		float shade = smoothstep(0.27, 0.67, cloud.g + up * 0.14 - cloud.b * 0.11);
		float rim = smoothstep(0.48, 0.77, cloud.g) * (0.76 + warm * 0.24);
		vec3 brush = mix(cloud_shade, cloud_fill, shade);
		brush = mix(brush, cloud_glint, max(rim, smoothstep(0.60, 0.86, cloud.r) * 0.79));
		color = mix(color, brush, margin * smoothstep(0.025, 0.185, up) * 0.96);
	}
	ALBEDO = color;
	// Draw after opaque terrain, at full coverage within the remaining sky pixels.
	ALPHA = 1.0;
}
