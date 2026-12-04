shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled, specular_disabled;
#include "res://rendering/sky_light.gdshaderinc"

uniform sampler3D cloud_grain : filter_linear, repeat_enable;
uniform float field_period = 7600.0;
uniform vec2 world_origin;
uniform vec2 low_wind;
uniform vec2 high_wind;
uniform float flex_phase;
uniform vec3 shadow_ink : source_color = vec3(0.51, 0.61, 0.80);
uniform vec3 sky_ink : source_color = vec3(0.75, 0.83, 0.94);
uniform vec3 light_ink : source_color = vec3(1.0, 0.97, 0.88);
uniform vec3 horizon : source_color = vec3(0.65, 0.79, 0.89);
uniform vec3 middle : source_color = vec3(0.23, 0.64, 0.88);
uniform vec3 zenith : source_color = vec3(0.09, 0.43, 0.78);
uniform vec3 sunwash : source_color = vec3(1.0, 0.92, 0.77);

varying vec3 world_ray;
varying vec3 world_normal;
varying vec3 pigment_space;
varying float visibility;
varying float high_layer;

void vertex() {
	high_layer = step(0.5, COLOR.a);
	vec2 wind = mix(low_wind, high_wind, high_layer);
	vec2 camera_flat = CAMERA_POSITION_WORLD.xz;
	float half_period = field_period * 0.5;
	// All vertices in the volume use the same center so it wraps as one object.
	vec2 center = mod(CUSTOM0.xz + wind - world_origin - camera_flat + half_period, field_period) - half_period;
	visibility = 1.0 - smoothstep(2510.0, 3030.0, length(center));

	float angle = (COLOR.r - 0.5) * 1.38 + 0.22;
	vec2 along = vec2(cos(angle), sin(angle));
	vec2 across = vec2(-along.y, along.x);
	float width = mix(235.0, 431.0, COLOR.g) * mix(1.0, 1.33, high_layer) * mix(0.71, 1.25, weather_cover);
	vec3 dimensions = width * vec3(1.0, mix(0.60, 0.82, COLOR.b) * mix(1.0, 0.56, high_layer),
			mix(0.67, 0.87, COLOR.b));
	float flex = sin(flex_phase + CUSTOM0.a * 6.283185) * mix(9.0, 6.0, high_layer);
	pigment_space = VERTEX * vec3(0.48, 0.51, 0.43) + CUSTOM0.a;

	vec3 body = VERTEX * dimensions;
	vec2 offset = along * (body.x + VERTEX.y * flex) + across * body.z;
	world_ray = vec3(center.x + offset.x, CUSTOM0.y + body.y - CAMERA_POSITION_WORLD.y, center.y + offset.y);
	vec3 n = NORMAL / dimensions;
	vec2 flat_n = along * n.x + across * n.z;
	world_normal = vec3(flat_n.x, n.y, flat_n.y);
	VERTEX = world_ray + CAMERA_POSITION_WORLD;
}

void fragment() {
	if (visibility <= 0.0) {
		discard;
	}
	vec3 ray = normalize(world_ray);
	vec3 normal = normalize(world_normal);
	float facing = clamp(dot(normal, -ray), 0.0, 1.0);
	float brush = texture(cloud_grain, pigment_space).r;
	float sunny_side = dot(normal, sun_direction);
	float light = clamp(0.52 + sunny_side * 0.38 + (brush - 0.5) * 0.35, 0.0, 1.0);
	float bounce = clamp(0.19 + light * 0.84 + (brush - 0.5) * 0.26, 0.0, 1.0);
	vec3 pigment = mix(shadow_ink, sky_ink, bounce);
	pigment = mix(pigment, light_ink, smoothstep(0.35, 0.96, light));
	float rim = (1.0 - smoothstep(0.0, 0.42, facing)) * smoothstep(-0.35, 0.70, sunny_side);
	pigment = mix(pigment, light_ink, rim * 0.39);
	pigment *= mix(1.0, 0.68, smoothstep(0.48, 1.0, weather_cover));
	float altitude = max(ray.y, 0.0);
	float haze = (1.0 - smoothstep(0.02, 0.26, altitude)) * smoothstep(900.0, 2900.0, length(world_ray));
	vec3 air = mix(horizon, middle, smoothstep(0.0, 0.53, altitude));
	air = mix(air, zenith, smoothstep(0.24, 1.0, altitude));
	float sun = max(dot(ray, sun_direction), 0.0);
	air = mix(air, sunwash, pow(sun, 12.0) * 0.19 + pow(sun, 70.0) * 0.16);
	float clear_air = (1.0 - clamp(haze * 0.57 + high_layer * 0.21, 0.0, 0.77)) * visibility;
	ALBEDO = time_pigment(mix(air, pigment, clear_air * mix(0.83, 1.0, smoothstep(0.0, 0.30, facing))), altitude);
}
