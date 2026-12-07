uniform bool terrain_surface = false;
uniform bool detailed_brush = false;
uniform bool micro_normals = false;
uniform bool slope_projection = false;
uniform bool grass_motion = false;
uniform bool aquatic_motion = false;
uniform vec2 weather_wind = vec2(0.24, 0.13);
uniform float weather_wetness = 0.0;
uniform vec3 seasonal_canopy = vec3(1.0);
uniform vec4 soil_state = vec4(0.0);
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray material_colors : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2DArray material_surfaces : repeat_enable, filter_linear_mipmap;
#ifdef PAINT_TERRAIN
uniform sampler2DArray biome_colors : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D bed_patterns : repeat_enable, filter_linear_mipmap;
instance uniform vec3 biome_style = vec3(-1.0);
const float BIOME_SCALE[12] = { 1.50, 1.00, 1.25, 1.75, 1.00, 1.50, 1.25, 1.25, 2.00, 1.00, 0.75, 1.25 };
#endif
uniform float annual_phase = 0.0;
uniform bool use_material_library = false;
uniform bool low_cost_library = false;
uniform bool blend_world_materials = true;
uniform float material_scale[16];

const float GRASS_SOIL = 0.0;
const float MOSS_SOIL = 1.0;
const float EARTH_SOIL = 2.0;
const float DESERT_SAND = 3.0;
const float STONE = 4.0;
const float BARK = 5.0;
const float LEAVES = 6.0;
const float CACTUS = 8.0;
const float LEAF_LITTER = 9.0;
const float DESERT_GRAVEL = 10.0;
const float MEADOW = 11.0;
const float SLATE = 12.0;
const float SANDSTONE = 13.0;
const float TRAIL = 14.0;
const float PETAL = 15.0;
const float CRYSTAL = 16.0;
const float LUMINOUS_BARK = 17.0;
const float DECIDUOUS_LEAF = 18.0;
const float LUMINOUS_GRASS = 19.0;
const float CRYSTAL_GLASS = 20.0;
const float CRYSTAL_ORE = 21.0;
const float CRYSTAL_GLOW_GLASS = 22.0;
const float AQUATIC_GLOW = 23.0;
uniform float strength = 0.87;
uniform float softness = 0.57;
uniform vec3 warm_tint : source_color = vec3(1.0, 0.95, 0.87);
uniform vec3 cool_tint : source_color = vec3(0.56, 0.71, 0.94);

uniform bool luminous_plant = false;
uniform float night_emission = 0.0;
uniform float regional_snow = 0.0;
varying vec3 pigment;
varying float wash;
varying vec3 terrain_coord;
varying vec3 terrain_normal;
varying vec4 ground_masks;
varying flat float object_kind;
varying flat float object_phase;
varying vec4 biome_surface;
varying vec2 aquatic_bed;

vec3 surface_color(vec2 uv, float layer) {
	return texture(material_colors, vec3(uv * material_scale[int(layer)], layer)).rgb;
}

float season_near(float center) {
	return 1.0 - smoothstep(0.035, 0.235, abs(fract(annual_phase - center + 0.5) - 0.5));
}

vec2 surface_gradient(vec2 uv, float layer) {
	return texture(material_surfaces, vec3(uv * material_scale[int(layer)], layer)).gb - vec2(0.5);
}

vec2 soil_coordinates(vec2 uv, float layer) {
	if (layer == LEAF_LITTER) {
		return uv * 2.0;
	}
	if (layer == EARTH_SOIL) {
		return uv * 4.0 + vec2(0.33, 0.61);
	}
	return uv * (layer == DESERT_SAND ? 2.0 : 3.0);
}

vec3 grassland(vec2 uv, float moss, float earth, float meadow) {
	vec3 ground = surface_color(uv * 3.0, meadow > 0.98 ? MEADOW : GRASS_SOIL);
	if (meadow > 0.02 && meadow <= 0.98) {
		ground = mix(ground, surface_color(uv * 2.0 + vec2(0.21, 0.62), MEADOW), meadow);
	}
	if (moss > 0.035) {
		ground = mix(ground, surface_color(uv * 3.0 + vec2(0.17, 0.28), MOSS_SOIL), moss);
	}
	if (earth > 0.025) {
		ground = mix(ground, surface_color(soil_coordinates(uv, EARTH_SOIL), EARTH_SOIL), earth);
	}
	return ground;
}

vec3 rock_paint(vec3 position, vec3 axis, float layer) {
	vec3 color = surface_color(position.xz, layer);
	if (slope_projection && axis.y < 0.84) {
		vec3 weight = axis * axis;
		weight /= dot(weight, vec3(1.0));
		vec3 mapped = weight.x * surface_color(position.zy + vec2(0.23, 0.48), layer)
				+ weight.y * color + weight.z * surface_color(position.xy + vec2(0.57, 0.36), layer);
		color = mix(color, mapped, 1.0 - smoothstep(0.59, 0.84, axis.y));
	}
	return color;
}

vec3 terrain_paint(vec3 position, vec3 axis, vec4 masks, float desert, float meadow) {
	float stone = smoothstep(0.16, 0.43, 1.0 - axis.y);
	float lithology = desert > 0.52 ? SANDSTONE : SLATE;
	float trail = masks.w * (1.0 - smoothstep(0.38, 0.67, desert)) * (1.0 - stone);
	if (!blend_world_materials || low_cost_library) {
		float layer = stone > 0.53 ? lithology : (desert > 0.57 ? DESERT_SAND :
				(masks.y > 0.56 ? EARTH_SOIL : (masks.x > 0.54 ? MOSS_SOIL : (meadow > 0.5 ? MEADOW : GRASS_SOIL))));
		if (blend_world_materials && trail > 0.62) {
			layer = TRAIL;
		} else if (blend_world_materials && masks.z > 0.73 && stone < 0.14 && abs(desert - 0.5) > 0.37) {
			layer = desert > 0.5 ? DESERT_GRAVEL : LEAF_LITTER;
		}
		return surface_color(soil_coordinates(position.xz, layer), layer);
	}
	vec3 color = vec3(0.0);
	if (stone < 0.975) {
		if (desert > 0.975) {
			color = surface_color(position.xz * 2.0, DESERT_SAND);
		} else {
			color = grassland(position.xz, masks.x, masks.y * (1.0 - trail), meadow);
			if (desert > 0.025) {
				color = mix(color, surface_color(position.xz * 2.0, DESERT_SAND), desert);
			}
		}
		if (trail > 0.025) {
			color = mix(color, surface_color(position.xz * 3.0, TRAIL), trail);
		}
	}
	if (stone > 0.025) {
		float geology = smoothstep(0.36, 0.65, desert);
		vec3 rock = rock_paint(position * 2.0, axis, geology > 0.98 ? SANDSTONE : SLATE);
		if (geology > 0.02 && geology <= 0.98) {
			rock = mix(rock, rock_paint(position * 2.0, axis, SANDSTONE), geology);
		}
		color = mix(color, rock, stone > 0.975 ? 1.0 : stone);
	}
	return color;
}

vec4 terrain_detail(vec3 coord, vec3 weights) {
	vec3 top = texture(brush, coord.xz).rgb;
	vec4 detail = vec4(top.r, top.g - 0.5, 0.0, top.b - 0.5);
	if (slope_projection && weights.y < 0.92) {
		vec3 side_x = texture(brush, coord.zy + vec2(0.31, 0.63)).rgb;
		vec3 side_z = texture(brush, coord.xy + vec2(0.62, 0.21)).rgb;
		vec3 blend = weights * weights;
		blend /= dot(blend, vec3(1.0));
		vec4 slopes = detail * blend.y
				+ vec4(side_x.r, 0.0, side_x.b - 0.5, side_x.g - 0.5) * blend.x
				+ vec4(side_z.r, side_z.g - 0.5, side_z.b - 0.5, 0.0) * blend.z;
		detail = mix(detail, slopes, 1.0 - smoothstep(0.72, 0.92, weights.y));
	}
	return detail;
}

void vertex() {
	pigment = COLOR.rgb;
	wash = 0.28;
	object_kind = UV.x;
	object_phase = fract(UV.y + MODEL_MATRIX[0].z * 0.71);
	terrain_coord = VERTEX;
	terrain_normal = NORMAL;
	if (aquatic_motion) {
		float bend = sin(TIME * 1.17 + INSTANCE_CUSTOM.b * 6.283185);
		vec2 aquatic_current = INSTANCE_CUSTOM.rg * 2.0 - 1.0;
		vec3 drift = vec3(aquatic_current.x, 0.0, aquatic_current.y);
		vec2 local_flow = vec2(dot(drift, normalize(MODEL_MATRIX[0].xyz)), dot(drift, normalize(MODEL_MATRIX[2].xyz)));
		VERTEX.xz += local_flow * (0.14 + bend * 0.12) * min(2.2, VERTEX.y * VERTEX.y);
	}
	if (grass_motion) {
		vec3 center = MODEL_MATRIX[3].xyz;
		float distance_m = length(center.xz - CAMERA_POSITION_WORLD.xz);
		float fade = 1.0 - smoothstep(32.0, 49.0, distance_m);
		if (COLOR.a < 0.65) {
			fade *= 1.0 - smoothstep(11.0, 24.0, distance_m);
		}
		float height = max(VERTEX.y, 0.0);
		float bend = sin(TIME * 1.65 + dot(center.xz, vec2(0.19634954, 0.29452431)));
		VERTEX.xz += weather_wind * bend * height * height;
		VERTEX *= fade;
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.47));
	}
	if (terrain_surface) {
		biome_surface = CUSTOM0;
		aquatic_bed = CUSTOM1.rg;
		terrain_coord = vec3(UV.x, VERTEX.y * 0.0625, UV.y);
		terrain_normal = NORMAL;
		vec2 packed = floor(UV2 * 65535.0 + 0.5);
		vec2 high = floor(packed / 256.0);
		vec2 low = packed - high * 256.0;
		pigment = mix(pigment, vec3(high.x, low.x, high.y) / 255.0, strength);
		wash = low.y / 255.0;
		float masks = floor(COLOR.a * 255.0 + 0.5);
		ground_masks = vec4(floor(masks / 64.0), floor(mod(masks, 64.0) / 16.0),
				floor(mod(masks, 16.0) / 4.0), mod(masks, 4.0)) / 3.0;
	}
	// Bias crevices and downward-facing surfaces without evaluating noise on the GPU.
	float underside = 1.0 - smoothstep(-0.55, 0.32, NORMAL.y);
	vec3 shaded = mix(pigment, pigment * vec3(0.86, 0.93, 1.06), underside * strength * 0.45);
	pigment = clamp(shaded, 0.0, 1.0);
}

void fragment() {
	vec3 paint = pigment;
	if (use_material_library && terrain_surface && (detailed_brush || low_cost_library) && -VERTEX.z < 77.0) {
		float falloff = 1.0 - smoothstep(19.0, 77.0, -VERTEX.z);
		vec3 axis = abs(normalize(terrain_normal));
		float macro = texture(brush, terrain_coord.xz * 0.125).r;
		float meadow = smoothstep(0.39, 0.63, macro + (1.0 - ground_masks.x) * 0.13);
		vec3 surface = terrain_paint(terrain_coord, axis, ground_masks, wash, meadow);
		float accent = smoothstep(0.22, 0.91, ground_masks.z)
				* smoothstep(0.05, 0.41, abs(wash - 0.5)) * smoothstep(0.83, 0.96, axis.y) * (1.0 - ground_masks.w)
				* (1.0 - smoothstep(15.0, 58.0, -VERTEX.z));
		float accent_layer = wash > 0.5 ? DESERT_GRAVEL : LEAF_LITTER;
		vec2 accent_uv = terrain_coord.xz * (wash > 0.5 ? 3.0 : 2.0);
		if (blend_world_materials && !low_cost_library && accent > 0.035) {
			surface = mix(surface, surface_color(accent_uv, accent_layer), accent * 0.79);
		}
		float near_detail = 1.0 - smoothstep(9.0, 41.0, -VERTEX.z);
		float influence = mix(0.54 + near_detail * 0.14, 0.59, wash);
		paint = mix(paint, surface, strength * falloff * (low_cost_library ? 0.27 : influence));
		if (micro_normals && -VERTEX.z < 48.0) {
			float layer = wash > 0.57 ? DESERT_SAND : (ground_masks.y > 0.6 ? EARTH_SOIL : (ground_masks.x > 0.55 ? MOSS_SOIL : GRASS_SOIL));
			vec2 uv = soil_coordinates(terrain_coord.xz, layer);
			vec3 gradient = vec3(0.0);
			if (axis.y < 0.71 && slope_projection) {
				vec3 p = terrain_coord * 2.0;
				vec2 side_x = surface_gradient(p.zy + vec2(0.23, 0.48), wash > 0.52 ? SANDSTONE : SLATE);
				vec2 side_z = surface_gradient(p.xy + vec2(0.57, 0.36), wash > 0.52 ? SANDSTONE : SLATE);
				vec2 top = surface_gradient(p.xz, wash > 0.52 ? SANDSTONE : SLATE);
				vec3 weight = axis * axis;
				weight /= dot(weight, vec3(1.0));
				gradient = weight.x * vec3(0.0, side_x.y, side_x.x) + weight.y * vec3(top.x, 0.0, top.y)
						+ weight.z * vec3(side_z.x, side_z.y, 0.0);
			} else {
				vec2 detail = blend_world_materials && accent > 0.61 ? surface_gradient(accent_uv, accent_layer) : surface_gradient(uv, layer);
				gradient = vec3(detail.x, 0.0, detail.y);
			}
			gradient = mat3(VIEW_MATRIX) * gradient;
			NORMAL = normalize(NORMAL + (gradient - NORMAL * dot(NORMAL, gradient)) * falloff * 0.22);
		}
	} else if (!use_material_library && detailed_brush && -VERTEX.z < 66.0) {
		float falloff = 1.0 - smoothstep(19.0, 66.0, -VERTEX.z);
		vec4 sample_data = terrain_detail(terrain_coord, abs(normalize(terrain_normal)));
		float stroke = (sample_data.r - 0.5) * strength * falloff;
		vec3 glaze = mix(vec3(0.57, 0.32, 0.45), vec3(0.47, 0.41, 0.34), wash);
		paint *= vec3(1.0) + stroke * glaze;
		if (micro_normals) {
			vec3 gradient = mat3(VIEW_MATRIX) * sample_data.gba;
			NORMAL = normalize(NORMAL + (gradient - NORMAL * dot(NORMAL, gradient)) * falloff * 0.26);
		}
	}
	if (terrain_surface && soil_state.w > 0.0) {
		float near_soil = 1.0 - smoothstep(12.0, 39.0, -VERTEX.z);
		float exposed = 0.45 + ground_masks.y * 0.55;
		vec3 glaze = vec3(1.0) + vec3(0.18, 0.0, -0.17) * soil_state.z * exposed;
		glaze *= 1.0 - soil_state.x * 0.18 - soil_state.y * 0.11;
		paint *= mix(vec3(1.0), glaze, near_soil * soil_state.w);
	}
#ifdef PAINT_TERRAIN
	const bool crystal = false;
#else
	bool crystal = object_kind == CRYSTAL || object_kind == CRYSTAL_GLASS || object_kind == CRYSTAL_ORE || object_kind == CRYSTAL_GLOW_GLASS;
#endif
#ifdef PAINT_CRYSTAL_GLASS
	ALPHA = 1.0;
#endif
	if (use_material_library && !terrain_surface && object_kind >= 0.0 && !crystal && -VERTEX.z < 37.0) {
		float layer = object_kind == LUMINOUS_BARK ? BARK : floor(object_kind + 0.5);
		if (object_kind == DECIDUOUS_LEAF || object_kind == LUMINOUS_GRASS || object_kind == AQUATIC_GLOW) {
			layer = LEAVES;
		}
		vec3 axis = abs(normalize(terrain_normal));
		bool mineral = layer == STONE || layer == SLATE || layer == SANDSTONE;
		vec3 p = terrain_coord * (mineral ? 0.49 : (layer == PETAL ? 4.0 : 0.69));
		vec2 offset = vec2(object_phase, object_phase * 0.47);
		vec3 color;
		if (layer == BARK || layer == CACTUS) {
			vec2 bark_uv = vec2(atan(p.z, p.x) * 0.15915494, p.y * 0.67);
			color = surface_color(bark_uv + offset, layer);
		} else {
			vec3 top = surface_color(p.xz + offset, layer);
			vec2 side = mix(p.zy, p.xy + vec2(0.36, 0.0), smoothstep(-0.26, 0.26, axis.z - axis.x));
			color = mix(surface_color(side + offset, layer), top, smoothstep(0.25, 0.82, axis.y));
		}
		float detail_fade = 1.0 - smoothstep(15.0, 37.0, -VERTEX.z);
		float coverage = mineral ? 0.49 : (layer == PETAL ? 0.23 : 0.54);
		vec3 glazed = mineral ? color * (0.77 + paint * 0.49) : paint * (0.65 + color * 0.53);
		if (layer == LEAVES || layer == BARK || layer == CACTUS) {
			glazed = mix(glazed, color, 0.54);
		}
		paint = mix(paint, glazed, coverage * detail_fade * strength);
	}
	if (grass_motion) {
		vec3 up = VIEW_MATRIX[1].xyz;
		vec3 face_normal = dot(NORMAL, up) < 0.0 ? -NORMAL : NORMAL;
		NORMAL = normalize(mix(face_normal, up, 0.35));
	}
	if (grass_motion || object_kind == LEAVES || object_kind == CACTUS || object_kind == PETAL) {
		float green = smoothstep(0.015, 0.14, pigment.g - pigment.r);
		float weight = grass_motion ? 1.0 : (object_kind == PETAL ? mix(0.17, 0.68, green) :
				(object_kind == CACTUS ? 0.28 : mix(0.36, 0.90, object_phase)));
		paint *= mix(vec3(1.0), seasonal_canopy, weight);
	}
	if (object_kind == DECIDUOUS_LEAF && !terrain_surface) {
		float shade = max(pigment.r, max(pigment.g, pigment.b));
		vec3 leaf = vec3(0.47, 0.80, 0.29) * shade;
		leaf = mix(leaf, vec3(0.21, 0.55, 0.24) * shade, season_near(0.38));
		leaf = mix(leaf, vec3(1.00, 0.46, 0.22) * shade, season_near(0.62));
		leaf = mix(leaf, vec3(0.50, 0.55, 0.57) * shade, season_near(0.88));
		paint = mix(paint, leaf, 0.82);
	}
	ALBEDO = clamp(paint * (1.0 - weather_wetness * 0.21), 0.0, 1.0);
	if (regional_snow > 0.0) {
		float snow_mask = smoothstep(0.22, 0.72, wash + regional_snow * 0.52);
		float exposed = smoothstep(0.35, 0.86, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
		ALBEDO = mix(ALBEDO, vec3(0.76, 0.86, 0.94), snow_mask * exposed * regional_snow);
	}
#ifdef PAINT_TERRAIN
	if (aquatic_bed.x > 0.015) {
		float silt = max(0.0, 1.0 - abs(aquatic_bed.y - 0.25) * 4.0);
		float gravel = max(0.0, 1.0 - abs(aquatic_bed.y - 0.50) * 4.0);
		float organic = max(0.0, 1.0 - abs(aquatic_bed.y - 0.75) * 4.0);
		float mineral = smoothstep(0.73, 1.0, aquatic_bed.y);
		float stony = max(gravel, mineral);
		float submerged = smoothstep(0.015, 0.85, aquatic_bed.x);
		float lit = exp(-aquatic_bed.x * (0.079 + silt * 0.18));
		vec2 bed_uv = terrain_coord.xz * 1.34;
		vec3 sand = vec3(0.74, 0.67, 0.50);
		float bed_detail = 1.0 - smoothstep(17.0, 46.0, -VERTEX.z);
		vec4 patterns = vec4(0.5);
		if (use_material_library && -VERTEX.z < 46.0) {
			sand = surface_color(bed_uv, aquatic_bed.y > 0.48 ? SLATE : (aquatic_bed.y > 0.11 ? EARTH_SOIL : DESERT_SAND));
			patterns = texture(bed_patterns, bed_uv * 0.25);
		}
		vec3 pigment_bed = mix(sand, vec3(0.29, 0.43, 0.48), stony * 0.42);
		pigment_bed = mix(pigment_bed, ALBEDO * (0.79 + wash * 0.20), 0.60 + silt * 0.18);
		float relief = dot(patterns.rgb - 0.5, vec3((1.0 - silt - stony - organic) * 0.19, silt * 0.32, stony * 0.38));
		pigment_bed = pigment_bed * (1.0 + relief * bed_detail);
		pigment_bed = mix(pigment_bed, vec3(0.20, 0.39, 0.26), patterns.a * (organic * 0.42 + gravel * lit * 0.18) * bed_detail);
		float streak = sin(dot(bed_uv, vec2(2.9, 3.6)) + TIME * 0.52 + 1.7 * sin(bed_uv.y * 2.3 - TIME * 0.39));
		float caustic = smoothstep(0.86, 1.0, streak) * lit * (1.0 - silt) * (1.0 - smoothstep(15.0, 43.0, -VERTEX.z));
		ALBEDO = mix(ALBEDO, pigment_bed * (0.47 + 0.53 * lit) + vec3(0.10, 0.17, 0.13) * caustic, submerged * 0.79);
	}
	if (biome_style.x >= 0.0 && use_material_library && -VERTEX.z < 90.0) {
		float fade = 1.0 - smoothstep(29.0, 90.0, -VERTEX.z);
		float slope = smoothstep(0.76, 0.99, abs(normalize(terrain_normal)).y);
		vec3 material_sum = vec3(0.0);
		float coverage = 0.0;
		for (int slot = 0; slot < 3; slot++) {
			float recipe = biome_style[slot];
			float weight = biome_surface[slot];
			if (recipe < 0.0 || weight < 0.008) {
				continue;
			}
			vec2 uv = terrain_coord.xz * BIOME_SCALE[int(recipe)];
			vec4 patch = texture(biome_colors, vec3(uv, recipe));
			if (recipe == 5.0) {
				patch.rgb = mix(patch.rgb, surface_color(uv * 2.0, LEAF_LITTER), season_near(0.66) * 0.58);
			}
			if (recipe == 11.0) {
				float colony = texture(biome_colors, vec3(uv * 0.25 + vec2(0.27, 0.61), recipe)).a;
				EMISSION += vec3(0.13, 0.67, 0.77) * patch.a * smoothstep(0.11, 0.56, colony)
						* fade * slope * weight * (0.06 + night_emission * 0.94);
			}
			material_sum += patch.rgb * weight;
			coverage += weight;
		}
		float dry_face = 1.0 - smoothstep(0.03, 1.2, aquatic_bed.x);
		ALBEDO = mix(ALBEDO, material_sum / max(0.001, coverage) * (1.0 - biome_surface.w * 0.37), fade * slope * coverage * 0.69 * dry_face);
	}
#endif
	if (crystal && !terrain_surface) {
		vec3 g = terrain_coord;
		float seed = object_phase * 7.0;
		float lace = 0.0;
		if (-VERTEX.z < 70.0) {
			float fade = 1.0 - smoothstep(26.0, 70.0, -VERTEX.z);
			float knot = sin(dot(g, vec3(4.8, 5.4, 3.1)) + seed);
			float line = sin(dot(g, vec3(9.1, -4.1, 6.8)) + knot * 1.7 + seed);
			float fault = sin(dot(g, vec3(-4.5, 7.2, 10.8)) - knot * 1.23);
			lace = max(smoothstep(0.93, 1.0, line) * smoothstep(-0.61, 0.62, fault),
					smoothstep(0.955, 1.0, fault) * smoothstep(-0.25, 0.75, knot) * 0.64) * fade;
		}
		float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
		float glass = object_kind == CRYSTAL_GLASS || object_kind == CRYSTAL_GLOW_GLASS ? 1.0 : 0.0;
		float ore = object_kind == CRYSTAL_ORE ? 1.0 : 0.0;
		float heart = (0.5 + 0.5 * sin(g.y * 3.2 + seed)) * 0.28;
		vec3 sheen = mix(pigment, vec3(0.92, 0.97, 1.0), 0.67);
		ALBEDO = mix(ALBEDO, pigment, 0.58 + glass * 0.28);
		ALBEDO *= 1.0 + heart * glass - lace * ore * 0.39;
		ALBEDO = mix(ALBEDO, sheen, (lace * (0.28 + glass * 0.34) + edge * edge * (0.15 + glass * 0.32)) * (1.0 - ore * 0.72));
		EMISSION = pigment * (0.035 + glass * (heart + edge * 0.09));
		if (luminous_plant || object_kind == CRYSTAL_GLOW_GLASS) {
			EMISSION += mix(pigment, sheen, lace * 0.48) * (0.21 + heart + lace * 0.83 + edge * 0.12) * night_emission;
		}
#ifdef PAINT_CRYSTAL_GLASS
		float transmission = (1.0 - smoothstep(18.0, 43.0, -VERTEX.z)) * (1.0 - edge * edge) * (1.0 - lace);
		ALPHA = 1.0 - glass * transmission * 0.23;
#endif
	}
	if (luminous_plant && night_emission > 0.0 && !crystal) {
		float organ_glow = object_kind == PETAL ? 0.86 : 0.0;
		vec3 glow_color = vec3(0.27, 0.77, 1.0);
		if (object_kind == PETAL) {
			glow_color = mix(glow_color, normalize(max(pigment, vec3(0.01))), 0.82);
			float face = abs(dot(normalize(NORMAL), normalize(VIEW_MATRIX[1].xyz)));
			organ_glow *= mix(0.68, 1.0, smoothstep(0.10, 0.93, face));
		}
		if (object_kind == LEAVES) {
			float pigment_mask = texture(brush, terrain_coord.xz * 0.43 + vec2(0.19, 0.37)).r;
			organ_glow = 0.055 + smoothstep(0.38, 0.81, pigment_mask) * 0.16;
		}
		if (object_kind == LUMINOUS_BARK) {
			float vein = sin(atan(terrain_coord.z, terrain_coord.x) * 3.0 + terrain_coord.y * 2.6);
			organ_glow = smoothstep(0.82, 0.985, vein) * (0.12 + 0.25 * smoothstep(0.0, 1.35, terrain_coord.y));
		}
		EMISSION = glow_color * organ_glow * night_emission;
	}
	if (grass_motion && object_kind == LUMINOUS_GRASS && night_emission > 0.0) {
		float tip = smoothstep(0.16, 0.43, terrain_coord.y);
		vec3 accent = mix(vec3(0.17, 0.92, 0.68), vec3(0.68, 0.40, 1.0), smoothstep(-0.05, 0.16, pigment.b - pigment.g));
		EMISSION = accent * tip * night_emission * 0.64;
	}
	if (aquatic_motion && object_kind == AQUATIC_GLOW) {
		float tip = smoothstep(0.02, 0.58, terrain_coord.y);
		EMISSION = mix(vec3(0.13, 0.77, 0.69), vec3(0.51, 0.38, 0.93), object_phase)
				* (0.11 + tip * 0.63) * (0.20 + night_emission * 0.80);
	}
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
