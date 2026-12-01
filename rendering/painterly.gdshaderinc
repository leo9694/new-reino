uniform bool terrain_surface = false;
uniform bool detailed_brush = false;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform float strength = 0.87;
uniform float softness = 0.57;
uniform vec3 warm_tint : source_color = vec3(1.0, 0.95, 0.87);
uniform vec3 cool_tint : source_color = vec3(0.56, 0.71, 0.94);

varying vec3 pigment;
varying float wash;

void vertex() {
	pigment = COLOR.rgb;
	wash = 0.28;
	if (terrain_surface) {
		vec2 packed = floor(UV2 * 65535.0 + 0.5);
		vec2 high = floor(packed / 256.0);
		vec2 low = packed - high * 256.0;
		pigment = mix(pigment, vec3(high.x, low.x, high.y) / 255.0, strength);
		wash = low.y / 255.0;
	}
	// Bias crevices and downward-facing surfaces without evaluating noise on the GPU.
	float underside = 1.0 - smoothstep(-0.55, 0.32, NORMAL.y);
	vec3 shaded = mix(pigment, pigment * vec3(0.86, 0.93, 1.06), underside * strength * 0.45);
	pigment = clamp(shaded, 0.0, 1.0);
}

void fragment() {
	vec3 paint = pigment;
	if (detailed_brush && -VERTEX.z < 88.0) {
		float falloff = 1.0 - smoothstep(25.0, 88.0, -VERTEX.z);
		float stroke = (texture(brush, UV).r - 0.5) * strength * falloff;
		vec3 glaze = mix(vec3(0.33, 0.24, 0.31), vec3(0.25, 0.24, 0.28), wash);
		paint *= vec3(1.0) + stroke * glaze;
	}
	ALBEDO = clamp(paint, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float normal_light = dot(NORMAL, LIGHT);
	float wrapped = clamp((normal_light + 0.19) / 1.19, 0.0, 1.0);
	float width = 0.040 + 0.15 * softness;
	float tier = 0.25 * smoothstep(0.17 - width, 0.17 + width, wrapped)
			+ 0.29 * smoothstep(0.45 - width, 0.45 + width, wrapped)
			+ 0.46 * smoothstep(0.74 - width, 0.74 + width, wrapped);
	float illumination = mix(max(normal_light, 0.0), tier, strength * 0.74);
	vec3 ink = mix(cool_tint, vec3(cool_tint.r * 1.18, cool_tint.g * 0.88, cool_tint.b), wash);
	vec3 temperature = mix(ink, warm_tint, smoothstep(0.24, 0.81, wrapped));
	DIFFUSE_LIGHT += LIGHT_COLOR * (illumination * ATTENUATION / PI)
			* mix(vec3(1.0), temperature, strength * 0.60);
}
