shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D cloud_atlas : filter_linear_mipmap, repeat_disable;
uniform float field_period = 7600.0;
uniform vec2 world_origin;
uniform vec2 low_wind;
uniform vec2 high_wind;
uniform float flex_phase;
uniform vec3 shadow_ink : source_color = vec3(0.56, 0.64, 0.82);
uniform vec3 sky_ink : source_color = vec3(0.74, 0.82, 0.93);
uniform vec3 light_ink : source_color = vec3(1.0, 0.965, 0.875);

varying vec3 world_ray;
varying vec2 cloud_axis;
varying float visibility;
varying float high_layer;

void vertex() {
	high_layer = step(0.5, COLOR.a);
	vec2 wind = mix(low_wind, high_wind, high_layer);
	vec2 camera_flat = CAMERA_POSITION_WORLD.xz;
	float half_period = field_period * 0.5;
	// The camera selects an already-existing periodic copy. Its position cancels in the
	// rendered world coordinate, and copies switch beyond the complete distance fade.
	vec2 center = mod(VERTEX.xz + wind - world_origin - camera_flat + half_period, field_period) - half_period;
	float distance_to_center = length(center);
	visibility = 1.0 - smoothstep(2350.0, 3020.0, distance_to_center);

	float angle = (COLOR.r - 0.5) * 1.38 + 0.22;
	cloud_axis = vec2(cos(angle), sin(angle));
	vec2 across = vec2(-cloud_axis.y, cloud_axis.x);
	vec2 shape = vec2(UV2.x * 2.0 - 1.0, 1.0 - UV2.y * 2.0);
	float width = mix(220.0, 454.0, COLOR.g) * mix(1.0, 1.37, high_layer);
	float depth = width * mix(0.60, 0.86, COLOR.b) * mix(1.0, 0.56, high_layer);
	float flex = sin(flex_phase + CUSTOM0.r * 6.283185) * (6.0 - high_layer * 3.0);
	vec2 offset = cloud_axis * (shape.x * width + flex * shape.y) + across * shape.y * depth;
	float rise = shape.y * depth * mix(0.82, 0.34, high_layer);
	world_ray = vec3(center.x + offset.x, VERTEX.y + rise - CAMERA_POSITION_WORLD.y, center.y + offset.y);
	VERTEX = world_ray + CAMERA_POSITION_WORLD;
}

void fragment() {
	vec3 ray = normalize(world_ray);
	float altitude = ray.y;
	if (visibility <= 0.0 || altitude <= 0.025) {
		discard;
	}
	vec4 stamp = texture(cloud_atlas, UV);
	vec2 slope = stamp.gb * 2.0 - 1.0;
	vec3 sun_direction = vec3(-0.54, 0.59, 0.60);
	vec3 right = vec3(cloud_axis.x, 0.0, cloud_axis.y);
	float diffuse = smoothstep(-0.72, 0.76, slope.y + slope.x * dot(right, sun_direction) * 0.45);
	float belly = 1.0 - smoothstep(0.23, 0.92, UV2.y);
	float light_rim = smoothstep(0.23, 0.70, belly) * pow(max(dot(ray, sun_direction), 0.0), 4.0);
	float lighting = clamp(diffuse * 0.43 + belly * 0.55 + stamp.r * 0.07 + light_rim * 0.12, 0.0, 1.0);
	vec3 pigment = mix(shadow_ink, sky_ink, smoothstep(0.13, 0.56, lighting));
	pigment = mix(pigment, light_ink, smoothstep(0.43, 0.80, lighting));
	pigment = mix(pigment, sky_ink, (1.0 - smoothstep(0.04, 0.34, altitude)) * 0.50);
	ALBEDO = pigment;
	ALPHA = stamp.a * visibility * smoothstep(0.025, 0.19, altitude) * mix(1.0, 0.54, high_layer);
}
