shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec2 wind;
uniform float amount;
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
	ALBEDO = vec3(0.76, 0.88, 0.93);
	ALPHA = drop_visibility * stroke * mix(0.23, 0.57, amount);
}
