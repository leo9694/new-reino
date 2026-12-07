shader_type spatial;
render_mode unshaded, specular_disabled, cull_disabled, fog_disabled, depth_draw_never;
#include "res://rendering/sky_light.gdshaderinc"

uniform vec2 world_offset;
uniform vec3 underwater_haze : source_color = vec3(0.04, 0.11, 0.17);
varying vec2 water_point;

void vertex() {
	water_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + world_offset;
}

void fragment() {
	vec2 wave_position = water_point * 0.064;
	float swell = sin(wave_position.x + wave_position.y * 0.56 + TIME * 0.34);
	float ripples = sin(wave_position.y * 2.2 - wave_position.x * 0.41 - TIME * 0.45 + swell);
	float brush = smoothstep(0.65, 1.0, ripples) * (0.28 + 0.72 * pow(max(swell, 0.0), 2.0));
	float horizon = 1.0 - smoothstep(0.018, 0.29, clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0));
	vec3 deep = mix(vec3(0.035, 0.12, 0.23), vec3(0.13, 0.42, 0.58), daylight);
	vec3 pale = mix(vec3(0.095, 0.17, 0.28), vec3(0.43, 0.68, 0.78), daylight);
	vec3 water_color = mix(deep, pale, max(brush * 0.24, horizon * 0.55));
	vec3 ray = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	float sun = max(dot(ray, sun_direction), 0.0);
	vec3 sky = mix(vec3(0.65, 0.79, 0.89), vec3(1.0, 0.92, 0.77), pow(sun, 12.0) * 0.19 + pow(sun, 70.0) * 0.16);
	ALBEDO = mix(water_color, time_pigment(sky, 0.0), smoothstep(350.0, 2200.0, length(VERTEX)));
	ALPHA = mix(0.50, 1.0, max(horizon * 0.79, smoothstep(32.0, 220.0, length(VERTEX))));
	if (!FRONT_FACING) {
		ALBEDO = mix(deep * 0.65, pale * 0.68, (1.0 - horizon) * (0.55 + brush * 0.34));
		ALBEDO = mix(ALBEDO, underwater_haze, smoothstep(48.0, 150.0, length(VERTEX)));
		ALPHA = mix(0.99, 0.76, (1.0 - horizon) * daylight);
	}
}
