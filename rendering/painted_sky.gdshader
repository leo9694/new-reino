shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 zenith : source_color = vec3(0.09, 0.43, 0.78);
uniform vec3 middle : source_color = vec3(0.23, 0.64, 0.88);
uniform vec3 horizon : source_color = vec3(0.65, 0.79, 0.89);
uniform vec3 sunwash : source_color = vec3(1.0, 0.92, 0.77);

varying vec3 dome_direction;

void vertex() {
	dome_direction = VERTEX;
}

void fragment() {
	vec3 ray = normalize(dome_direction);
	float height = max(ray.y, 0.0);
	vec3 color = mix(horizon, middle, smoothstep(0.0, 0.53, height));
	color = mix(color, zenith, smoothstep(0.24, 1.0, height));
	vec3 sun_direction = vec3(-0.54, 0.59, 0.60);
	float light = max(dot(ray, sun_direction), 0.0);
	color = mix(color, sunwash, pow(light, 12.0) * 0.19 + pow(light, 70.0) * 0.16);
	ALBEDO = color;
	ALPHA = 1.0;
}
