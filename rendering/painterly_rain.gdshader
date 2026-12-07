shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec2 wind;
uniform float amount;
uniform float daylight = 1.0;
uniform float snow_fraction = 0.0;
uniform bool submerged = false;
varying float drop_visibility;
varying flat float snowflake;

void vertex() {
	if (submerged) {
		float time = TIME + INSTANCE_CUSTOM.w * 8.0;
		vec2 flow = (transpose(mat3(MODEL_MATRIX)) * vec3(wind.x, 0.0, wind.y)).xz;
		vec3 uvw = fract(INSTANCE_CUSTOM.xyz + vec3(flow.x + 0.008, 0.012, flow.y) * time * 0.14);
		vec3 drift = (uvw - 0.5) * vec3(14.0, 5.0, 14.0);
		float distance_m = length(drift);
		drop_visibility = smoothstep(0.55, 1.8, distance_m) * (1.0 - smoothstep(4.5, 7.0, distance_m));
		VERTEX = VERTEX * vec3(2.6, 0.088, 1.0) + drift;
	} else {
		snowflake = step(INSTANCE_CUSTOM.w + 0.00001, snow_fraction);
		float speed = mix(mix(8.0, 14.0, INSTANCE_CUSTOM.a), mix(0.8, 1.9, INSTANCE_CUSTOM.a), snowflake);
		float time = TIME + INSTANCE_CUSTOM.y * 13.0;
		vec2 local_wind = (transpose(mat3(MODEL_MATRIX)) * vec3(wind.x, 0.0, wind.y)).xz;
		vec2 drop_position = fract(INSTANCE_CUSTOM.xz + time * local_wind * 0.021) * 30.0 - 15.0;
		float y = mod(INSTANCE_CUSTOM.y * 13.0 - time * speed, 13.0) - 6.0;
		vec2 lean = local_wind * VERTEX.y * 0.10;
		if (snowflake > 0.5) {
			VERTEX.xy *= vec2(2.7, 0.092);
			lean = vec2(sin(y * 1.3 + time) * 0.22, cos(y * 2.1 + time) * 0.17);
		}
		drop_visibility = smoothstep(1.6, 4.2, length(vec3(drop_position.x, y, drop_position.y)));
		VERTEX += vec3(drop_position.x + lean.x, y, drop_position.y + lean.y);
	}
}

void fragment() {
	if (submerged) {
		ALBEDO = mix(vec3(0.26, 0.45, 0.52), vec3(0.68, 0.81, 0.66), daylight);
		ALPHA = drop_visibility * (1.0 - smoothstep(0.0, 0.5, length(UV - vec2(0.5)))) * mix(0.12, 0.28, amount);
	} else if (snowflake > 0.5) {
		ALBEDO = mix(vec3(0.48, 0.65, 0.82), vec3(0.94, 0.98, 1.0), daylight);
		ALPHA = drop_visibility * (1.0 - smoothstep(0.12, 0.49, length(UV - vec2(0.5)))) * 0.67;
	} else {
		float stroke = smoothstep(0.0, 0.24, UV.y) * (1.0 - smoothstep(0.57, 1.0, UV.y));
		float edge = 1.0 - smoothstep(0.22, 0.5, abs(UV.x - 0.5));
		ALBEDO = mix(vec3(0.29, 0.39, 0.55), vec3(0.76, 0.88, 0.93), daylight);
		ALPHA = drop_visibility * stroke * edge * mix(0.16, 0.57, amount);
	}
}
