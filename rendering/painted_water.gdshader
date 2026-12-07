shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, specular_disabled;

uniform sampler2D pattern : filter_linear_mipmap, repeat_enable;
uniform float weather = 1.0;
uniform float groundwater = 0.88;
uniform vec2 world_offset;
uniform float losses = 1.0;
instance uniform vec4 lake_drop_a;
instance uniform vec4 lake_drop_b;
instance uniform vec4 lake_drop_c;
instance uniform vec4 lake_ice_a;
instance uniform vec4 lake_ice_b;
instance uniform vec4 lake_ice_c;
instance uniform vec4 biome_water_nw;
instance uniform vec4 biome_water_ne;
instance uniform vec4 biome_water_sw;
instance uniform vec4 biome_water_se;
instance uniform vec4 biome_water_glow = vec4(0.0);
uniform bool show_water = true;
uniform bool camera_submerged = false;
uniform bool show_falls = true;
uniform bool painted = true;
uniform float sunlight = 1.0;
uniform float rain_ripples = 0.0;
uniform vec3 shallow_water : source_color = vec3(0.26, 0.62, 0.55);
uniform vec3 river_water : source_color = vec3(0.16, 0.47, 0.58);
uniform vec3 lake_water : source_color = vec3(0.20, 0.49, 0.64);
uniform vec3 deep_water : source_color = vec3(0.055, 0.22, 0.40);
uniform vec3 sky_reflection : source_color = vec3(0.59, 0.76, 0.87);
uniform vec3 foam : source_color = vec3(0.87, 0.94, 0.89);

varying vec3 world_point;
varying vec2 current;
varying vec4 water_data;
varying float wet_depth;
varying flat float lake_mask;
varying flat float ice_cover;
varying vec4 biome_water;
varying float water_glow;

void vertex() {
	vec2 tile = clamp(VERTEX.xz * (1.0 / 64.0), vec2(0.0), vec2(1.0));
	biome_water = mix(mix(biome_water_nw, biome_water_ne, tile.x), mix(biome_water_sw, biome_water_se, tile.x), tile.y);
	water_glow = mix(mix(biome_water_glow.x, biome_water_glow.y, tile.x),
			mix(biome_water_glow.z, biome_water_glow.w, tile.x), tile.y);
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_point.xz += world_offset;
	current = UV;
	water_data = COLOR;
	int slot = int(round(UV2.x)) - 1;
	lake_mask = slot >= 0 ? 1.0 : 0.0;
	float supply = COLOR.g * weather + COLOR.r * groundwater - COLOR.b * 0.037 * losses;
	float threshold = mix(0.006, 0.044, COLOR.b);
	float drop = 0.0;
	ice_cover = 0.0;
	if (slot >= 0) {
		if (slot < 4) {
			drop = lake_drop_a[slot];
			ice_cover = lake_ice_a[slot];
		} else if (slot < 8) {
			drop = lake_drop_b[slot - 4];
			ice_cover = lake_ice_b[slot - 4];
		} else {
			drop = lake_drop_c[slot - 8];
			ice_cover = lake_ice_c[slot - 8];
		}
	} else {
		// For a wide channel with fixed slope, Manning gives Q proportional to h^(5/3).
		float ratio = clamp((supply - threshold) / max(COLOR.r + COLOR.g - threshold, 0.004), 0.0, 1.0);
		drop = CUSTOM0.x * (1.0 - pow(ratio, 0.60));
	}
	drop *= CUSTOM0.y;
	float depth = max(UV2.y - drop, 0.0);
	float speed = length(UV);
	float angle_a = dot(world_point.xz, vec2(0.93, 0.52)) - TIME * (1.06 + speed * 0.13);
	float angle_b = dot(world_point.xz, vec2(-0.42, 1.14)) + TIME * 0.84;
	float motion = smoothstep(0.015, 0.28, depth) * (0.018 + min(speed, 4.0) * 0.003 + rain_ripples * 0.009)
			* CUSTOM0.y * (1.0 - biome_water.w * 0.64) * (1.0 - ice_cover * 0.97);
	float wave = (sin(angle_a) + 0.52 * sin(angle_b)) * motion;
	wet_depth = UV2.y - drop + wave;
	VERTEX.y += wave - drop;
	world_point.y += wave - drop;
	vec2 slope = (cos(angle_a) * vec2(0.93, 0.52) + 0.52 * cos(angle_b) * vec2(-0.42, 1.14)) * motion;
	NORMAL = normalize(NORMAL - vec3(slope.x, 0.0, slope.y));
}

void fragment() {
	bool lake = lake_mask > 0.5;
	if (!FRONT_FACING && !camera_submerged) {
		discard;
	}
	float waterfall = show_falls ? smoothstep(0.67, 0.98, water_data.a) : 0.0;
	float supply = water_data.g * weather + water_data.r * groundwater - water_data.b * 0.037 * losses;
	if (!show_water || wet_depth <= 0.004 || (!lake && supply < mix(0.006, 0.044, water_data.b))) {
		discard;
	}
	if (lake && water_data.b > 0.75 && supply < 0.015 && weather < 0.7) {
		discard;
	}

	float speed = length(current);
	vec2 axis = speed > 0.05 ? current / speed : vec2(0.71, 0.71);
	float phase = fract(TIME * 0.071);
	float drift = phase * 1.6 * clamp(speed * 0.21, 0.035, 0.69);
	vec2 uv = world_point.xz * 0.28 - axis * drift;
	uv.y = mix(uv.y, dot(world_point.xz, vec2(0.11, 0.07)) - world_point.y * 0.21 - phase * 1.6, waterfall * 0.48);
	float detail = 1.0 - smoothstep(40.0, 102.0, length(VERTEX));
	vec3 wash = vec3(0.5);
	if (detail > 0.01) {
		wash = texture(pattern, uv).rgb;
	}
	vec3 view_dir = normalize(VIEW);
	float facing = clamp(abs(dot(view_dir, NORMAL)), 0.0, 1.0);
	float reflection = 0.026 + 0.43 * pow(1.0 - facing, 4.0);
	float optical_depth = wet_depth / max(facing, 0.31);

	float absorption = 1.0 - exp(-optical_depth * 1.53);
	float depth_color = smoothstep(0.09, 1.05, optical_depth);
	vec3 color = mix(shallow_water, lake ? lake_water : river_water, depth_color);
	color = mix(color, biome_water.rgb, biome_water.w);
	color = mix(color, deep_water, smoothstep(0.80, 2.8, optical_depth) * 0.87);
	color = mix(color, sky_reflection * (0.94 + wash.g * 0.095), reflection);
	float stroke = smoothstep(0.67, 0.98, wash.x) * smoothstep(0.28, 0.73, wash.y);
	float satin = (wash.g - 0.5) * 0.14 * detail;
	color += satin * (0.44 + absorption * 0.56);
	float shore = smoothstep(0.015, 0.075, wet_depth) * (1.0 - smoothstep(0.09, 0.23, wet_depth));
	float white = max(shore * smoothstep(0.62, 0.91, wash.y) * 0.36, stroke * mix(0.13, 0.53, waterfall));
	white = max(white, smoothstep(0.43, 0.93, wash.x) * waterfall * 0.53);
	white *= detail * smoothstep(0.0, 0.13, phase) * (1.0 - smoothstep(0.88, 1.0, phase));
	vec3 sun = mat3(VIEW_MATRIX) * vec3(-0.646, 0.588, 0.487);
	float shine = pow(max(dot(reflect(-sun, NORMAL), view_dir), 0.0), 25.0) * 0.17;
	ALBEDO = painted ? mix(color, foam, min(white + shine, 0.86)) : mix(shallow_water, deep_water, depth_color);
	float edge = smoothstep(0.004, 0.095, wet_depth);
	ALPHA = clamp(max(absorption + reflection * (1.0 - absorption), white * 0.83 + shine), 0.04, 0.985) * edge;
	if (!FRONT_FACING) {
		ALBEDO = mix(deep_water, sky_reflection, facing * 0.72 + wash.g * 0.11);
		ALPHA = mix(0.96, 0.66, facing) * edge;
	}
	ALBEDO *= mix(vec3(0.29, 0.36, 0.55), vec3(1.0), sunlight);
	if (painted && FRONT_FACING && water_glow > 0.01) {
		float shimmer = max(stroke, shore * 0.50);
		float glow = water_glow * (0.045 + (1.0 - sunlight) * (0.25 + shimmer * detail * 0.62));
		ALBEDO += vec3(0.045, 0.73, 0.81) * glow;
	}
	if (ice_cover > 0.0) {
		vec2 ice_uv = world_point.xz * 0.12;
		vec2 grain = vec2(0.5);
		if (detail > 0.01) {
			grain = texture(pattern, ice_uv).gb;
		}
		float veins = (1.0 - smoothstep(0.012, 0.062, abs(grain.x - grain.y * 0.52 - 0.24))) * detail;
		vec3 ice = mix(vec3(0.31, 0.54, 0.69), vec3(0.66, 0.80, 0.88), clamp(veins * 0.48 + grain.y * 0.37, 0.0, 1.0));
		ALBEDO = mix(ALBEDO, ice * mix(0.50, 1.0, sunlight) * (FRONT_FACING ? 1.0 : 0.75), ice_cover * 0.94);
		ALPHA = mix(ALPHA, 0.97 * edge, ice_cover);
	}
}
