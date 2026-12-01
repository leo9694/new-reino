shader_type spatial;
render_mode unshaded, cull_disabled, specular_disabled;

uniform sampler2D pattern : filter_linear_mipmap, repeat_enable;
uniform float weather = 1.0;
uniform float groundwater = 0.88;
uniform vec2 world_offset;
uniform float losses = 1.0;
instance uniform vec4 lake_drop_a;
instance uniform vec4 lake_drop_b;
instance uniform vec4 lake_drop_c;
uniform bool show_water = true;
uniform bool show_falls = true;
uniform bool painted = true;
uniform vec3 shallow_water : source_color = vec3(0.26, 0.65, 0.60);
uniform vec3 river_water : source_color = vec3(0.18, 0.47, 0.62);
uniform vec3 lake_water : source_color = vec3(0.20, 0.52, 0.67);
uniform vec3 deep_water : source_color = vec3(0.09, 0.27, 0.51);
uniform vec3 foam : source_color = vec3(0.90, 0.96, 0.90);

varying vec3 world_point;
varying vec2 current;
varying vec4 water_data;
varying float drop;
varying float bed_depth;
varying flat float lake_mask;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_point.xz += world_offset;
	current = UV;
	bed_depth = UV2.y;
	water_data = COLOR;
	int slot = int(round(UV2.x)) - 1;
	lake_mask = slot >= 0 ? 1.0 : 0.0;
	drop = 0.0;
	if (slot >= 0) {
		if (slot < 4) {
			drop = lake_drop_a[slot];
		} else if (slot < 8) {
			drop = lake_drop_b[slot - 4];
		} else {
			drop = lake_drop_c[slot - 8];
		}
	}
	VERTEX.y -= drop;
}

void fragment() {
	bool lake = lake_mask > 0.5;
	float waterfall = show_falls ? smoothstep(0.67, 0.98, water_data.a) : 0.0;
	float supply = water_data.g * weather + water_data.r * groundwater - water_data.b * 0.037 * losses;
	if (!show_water || (!lake && supply < mix(0.006, 0.044, water_data.b))) {
		discard;
	}
	if (lake && (bed_depth <= drop || (water_data.b > 0.75 && supply < 0.015 && weather < 0.7))) {
		discard;
	}
	float speed = length(current);
	vec2 axis = speed > 0.05 ? current / speed : vec2(0.71, 0.71);
	// Flow advects a world-aligned texture. Rotating world coordinates by a varying
	// direction stretches the pattern at bends and becomes worse far from the origin.
	float phase = fract(TIME * 0.071);
	float drift = phase * 2.6 * clamp(speed * 0.21, 0.035, 0.69);
	vec2 uv = world_point.xz * 0.24 - axis * drift;
	uv.y = mix(uv.y, world_point.x * 0.12 - world_point.y * 0.23 - phase * 1.6, waterfall * 0.67);
	float detail = 1.0 - smoothstep(42.0, 106.0, length(VERTEX));
	vec3 wave = vec3(0.5);
	if (detail > 0.01) {
		wave = texture(pattern, uv).rgb;
	}
	float actual_depth = max(bed_depth - drop, 0.0);
	float depth = smoothstep(0.035, 1.47, actual_depth);
	vec3 color = mix(shallow_water, lake ? lake_water : river_water, depth);
	color = mix(color, deep_water, smoothstep(1.02, 2.82, actual_depth) * 0.78);
	float grazing = pow(clamp(1.0 - abs(dot(normalize(VIEW), NORMAL)), 0.0, 1.0), 3.0);
	float streak = smoothstep(0.73, 0.95, wave.x) * smoothstep(0.32, 0.69, wave.y);
	float shoreline = (1.0 - smoothstep(0.045, 0.30, actual_depth)) * smoothstep(0.74, 0.96, wave.y);
	float white = max(shoreline * 0.47, streak * mix(0.15, 0.63, waterfall));
	white = max(white, smoothstep(0.41, 0.90, wave.x) * waterfall * 0.64);
	vec3 sun = mat3(VIEW_MATRIX) * vec3(-0.646, 0.588, 0.487);
	float shine = pow(max(dot(reflect(-sun, NORMAL), normalize(VIEW)), 0.0), 18.0);
	color = mix(color, foam, min(white * detail * smoothstep(0.0, 0.15, phase) * (1.0 - smoothstep(0.86, 1.0, phase)) + grazing * 0.16 + shine * 0.14, 0.89));
	ALBEDO = painted ? color : mix(shallow_water, deep_water, depth);
}
