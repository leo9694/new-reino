uniform vec3 sun_direction = vec3(-0.54, 0.59, 0.60);
uniform float daylight = 1.0;
uniform float twilight = 0.0;
uniform float weather_cover = 0.0;

vec3 time_pigment(vec3 color, float altitude) {
	color = mix(color, vec3(0.52, 0.61, 0.71), smoothstep(0.42, 0.95, weather_cover) * 0.76);
	vec3 night = mix(vec3(0.18, 0.25, 0.43), vec3(0.075, 0.12, 0.28), smoothstep(0.0, 0.85, altitude));
	vec3 dusk = vec3(0.79, 0.38, 0.29) * twilight * (1.0 - smoothstep(0.0, 0.42, altitude));
	return clamp(mix(night + color * 0.13, color, daylight) + dusk * 0.37, vec3(0.0), vec3(1.0));
}
