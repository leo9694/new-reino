shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec2 wind;
uniform float amount;
uniform float daylight = 1.0;
varying float drop_visibility;

void vertex() {
	float speed = mix(8.0, 14.0, INSTANCE_CUSTOM.a);
	float time = TIME + INSTANCE_CUSTOM.y * 13.0;
	vec2 local_wind = (transpose(mat3(MODEL_MATRIX)) * vec3(wind.x, 0.0, wind.y)).xz;
	vec2 drop_position = fract(INSTANCE_CUSTOM.xz + time * local_wind * 0.021) * 30.0 - 15.0;
	float y = mod(INSTANCE_CUSTOM.y * 13.0 - time * speed, 13.0) - 6.0;
	vec2 lean = local_wind * VERTEX.y * 0.10;
	drop_visibility = smoothstep(1.6, 4.2, length(vec3(drop_position.x, y, drop_position.y)));
	VERTEX += vec3(drop_position.x + lean.x, y, drop_position.y + lean.y);
}

void fragment() {
	float stroke = smoothstep(0.0, 0.24, UV.y) * (1.0 - smoothstep(0.57, 1.0, UV.y));
	float edge = 1.0 - smoothstep(0.22, 0.5, abs(UV.x - 0.5));
	ALBEDO = mix(vec3(0.29, 0.39, 0.55), vec3(0.76, 0.88, 0.93), daylight);
	ALPHA = drop_visibility * stroke * edge * mix(0.16, 0.57, amount);
}
