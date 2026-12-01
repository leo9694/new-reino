uniform bool terrain_surface = false;
uniform bool detailed_brush = false;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform float strength = 0.87;
uniform float softness = 0.57;
uniform vec3 warm_tint : source_color = vec3(1.0, 0.95, 0.87);
uniform vec3 cool_tint : source_color = vec3(0.56, 0.71, 0.94);

varying vec3 pigment;
varying float wash;
varying vec2 brush_uv;

void vertex() {
	pigment = COLOR.rgb;
	wash = 0.28;
	brush_uv = UV;
	if (terrain_surface) {
		vec2 packed = floor(UV2 * 65535.0 + 0.5);
		vec2 high = floor(packed / 256.0);
		vec2 low = packed - high * 256.0;
		pigment = mix(pigment, vec3(high.x, low.x, high.y) / 255.0, strength);
		wash = low.y / 255.0;
	} else if (detailed_brush) {
		brush_uv = vec2(dot(VERTEX.xz, vec2(0.52, 0.31)), VERTEX.y * 0.42 + VERTEX.z * 0.26);
	}
	// Bias crevices and downward-facing surfaces without evaluating noise on the GPU.
	float underside = 1.0 - smoothstep(-0.55, 0.32, NORMAL.y);
	vec3 shaded = mix(pigment, pigment * vec3(0.77, 0.89, 1.10), underside * strength * 0.68);
	pigment = clamp(shaded, 0.0, 1.0);
}

void fragment() {
	vec3 paint = pigment;
	float grain = 1.0;
	if (detailed_brush && (terrain_surface || -VERTEX.z < 34.0)) {
		float falloff = terrain_surface ? 1.0 : (1.0 - smoothstep(19.0, 34.0, -VERTEX.z)) * 0.78;
		float stroke = (texture(brush, brush_uv).r - 0.5) * falloff;
		float glaze = smoothstep(-0.13, 0.16, stroke) - 0.5;
		grain = 1.0 + (stroke * 0.17 + glaze * 0.085) * strength;
		paint *= mix(vec3(0.96, 1.0, 1.055), vec3(1.045, 1.02, 0.975), glaze + 0.5);
	}
	ALBEDO = clamp(paint * grain, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float normal_light = dot(NORMAL, LIGHT);
	float wrapped = clamp((normal_light + 0.19) / 1.19, 0.0, 1.0);
	float width = 0.025 + 0.15 * softness;
	float tier = 0.25 * smoothstep(0.17 - width, 0.17 + width, wrapped)
			+ 0.29 * smoothstep(0.45 - width, 0.45 + width, wrapped)
			+ 0.46 * smoothstep(0.74 - width, 0.74 + width, wrapped);
	float illumination = mix(max(normal_light, 0.0), tier, strength * 0.82);
	vec3 ink = mix(cool_tint, vec3(cool_tint.r * 1.18, cool_tint.g * 0.88, cool_tint.b), wash);
	vec3 temperature = mix(ink, warm_tint, smoothstep(0.24, 0.81, wrapped));
	DIFFUSE_LIGHT += LIGHT_COLOR * (illumination * ATTENUATION / PI)
			* mix(vec3(1.0), temperature, strength * 0.60);
}
