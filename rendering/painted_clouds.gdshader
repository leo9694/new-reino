shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D cloud_atlas : filter_linear_mipmap, repeat_disable;
uniform float flow_phase;
uniform float gust;
uniform vec3 shadow_ink : source_color = vec3(0.56, 0.64, 0.82);
uniform vec3 sky_ink : source_color = vec3(0.74, 0.82, 0.93);
uniform vec3 light_ink : source_color = vec3(1.0, 0.965, 0.875);

varying vec3 world_ray;

void vertex() {
	float flex = (sin(flow_phase + COLOR.r * 6.283) * 0.7 + gust) * 42.0;
	VERTEX.x += flex * (1.0 - UV2.y);
	VERTEX.y += sin(flow_phase * 0.7142857 + COLOR.r * 5.0) * 13.0 * (1.0 - UV2.y);
	world_ray = mat3(MODEL_MATRIX) * VERTEX;
}

void fragment() {
	vec4 stamp = texture(cloud_atlas, UV);
	vec3 ray = normalize(world_ray);
	float altitude = ray.y;
	vec2 slope = stamp.gb * 2.0 - 1.0;
	vec3 sun_direction = vec3(-0.54, 0.59, 0.60);
	vec3 right = normalize(vec3(ray.z, 0.001, -ray.x));
	float diffuse = smoothstep(-0.72, 0.76, slope.y + slope.x * dot(right, sun_direction) * 0.45);
	float belly = 1.0 - smoothstep(0.23, 0.92, UV2.y);
	float light_rim = smoothstep(0.23, 0.70, belly) * pow(max(dot(ray, sun_direction), 0.0), 4.0);
	float lighting = clamp(diffuse * 0.43 + belly * 0.55 + stamp.r * 0.07 + light_rim * 0.12, 0.0, 1.0);
	vec3 pigment = mix(shadow_ink, sky_ink, smoothstep(0.13, 0.56, lighting));
	pigment = mix(pigment, light_ink, smoothstep(0.43, 0.80, lighting));
	pigment = mix(pigment, sky_ink, (1.0 - smoothstep(0.04, 0.34, altitude)) * 0.50);
	ALBEDO = pigment;
	ALPHA = stamp.a * smoothstep(0.018, 0.205, altitude);
}
