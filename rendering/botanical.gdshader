shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2DArray tissue_masks : filter_linear_mipmap, repeat_enable;
uniform bool textured = false;
uniform bool silhouette = false;
uniform float bark_roughness : hint_range(0.0, 1.0) = 0.82;
uniform vec4 tissue_tint[11];
uniform float seasonal_foliage = 1.0;
uniform float emission_strength = 0.0;

varying flat float tissue;
varying vec3 object_point;
varying vec3 object_normal;

void vertex() {
	tissue = UV.x;
	object_point = VERTEX;
	object_normal = NORMAL;
}

void fragment() {
	int layer = int(round(tissue));
	if (layer == 0 && seasonal_foliage < 0.99) {
		float patch = sin(object_point.x * 14.0 + object_point.y * 11.0) * cos(object_point.z * 16.0 - object_point.y * 9.0);
		if (patch > seasonal_foliage) {
			discard;
		}
	}
	vec3 paint = COLOR.rgb;
	if (textured) {
		vec3 axis = abs(normalize(object_normal));
		vec2 pattern_uv = mix(object_point.zy, object_point.xy, smoothstep(-0.31, 0.31, axis.z - axis.x));
		pattern_uv = mix(pattern_uv, object_point.xz, smoothstep(0.38, 0.91, axis.y)) * 1.6;
		if (UV2.x >= 0.0) {
			pattern_uv = clamp(UV2, vec2(0.003), vec2(0.997));
		}
		vec3 mask = texture(tissue_masks, vec3(pattern_uv, tissue)).rgb;
		paint *= 0.73 + mask.r * 0.43;
		paint = mix(paint, paint * vec3(0.83, 0.91, 1.12), mask.b * 0.35);
		paint = mix(paint, paint * vec3(1.26, 1.16, 0.94), mask.g * 0.52);
	}
	paint *= tissue_tint[layer].rgb;
	ALBEDO = silhouette ? vec3(0.065, 0.073, 0.087) : clamp(paint, 0.0, 1.0);
	if (!silhouette && emission_strength > 0.0 && (layer == 0 || layer == 4 || layer == 5 || layer == 10)) {
		float vein = pow(0.5 + 0.5 * sin(object_point.x * 18.0 + object_point.y * 24.0), 8.0);
		EMISSION = vec3(0.23, 0.75, 1.0) * emission_strength * (layer == 0 ? vein * 0.34 : 0.75);
	}
	ROUGHNESS = bark_roughness;
	SPECULAR = 0.0;
}

void light() {
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.17) / 1.17, 0.0, 1.0);
	float bands = smoothstep(0.18, 0.43, wrap) * 0.38 + smoothstep(0.56, 0.82, wrap) * 0.62;
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(vec3(0.68, 0.80, 1.0), vec3(1.0, 0.93, 0.78), bands)
			* (bands * ATTENUATION / PI);
}
