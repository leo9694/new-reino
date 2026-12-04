shader_type spatial;
render_mode unshaded, specular_disabled, cull_disabled;

uniform vec2 world_offset;
uniform float daylight = 1.0;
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
	ALBEDO = mix(deep, pale, max(brush * 0.24, horizon * 0.55));
}
