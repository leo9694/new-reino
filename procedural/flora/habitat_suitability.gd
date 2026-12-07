extends RefCounted

const Genome = preload("res://procedural/flora/plant_genome.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Registry = preload("res://procedural/flora/genome_registry.gd")


static func score(species: Genome, soil: Soil, establishment: bool = false, global_habitat: bool = false) -> float:
	var aquatic: bool = species.functional_type == Genome.Type.AQUATIC
	if aquatic != soil.inundated or soil.slope > species.slope_limit:
		return 0.0
	var water_fit: float = 1.0
	if aquatic and soil.aquatic != null and species.aquatic_traits.x > 0.0:
		var traits: Vector4 = species.aquatic_traits
		var water: Soil.Aquatic.Sample = soil.aquatic
		var depth_fit: float = 1.0 - smoothstep(traits.x * 0.69, traits.x, soil.depth_m)
		var salt_fit: float = 1.0 - smoothstep(traits.z * 0.52, traits.z, absf(water.salinity - traits.y))
		var flow_fit: float = 1.0 - smoothstep(traits.w * 0.68, traits.w, water.current)
		var photon_fit: float = smoothstep(0.045, 0.18 + species.light * 0.39, water.light)
		var oxygen_fit: float = smoothstep(0.08, 0.35 if species.aquatic_alga else 0.49, water.oxygen)
		water_fit = depth_fit * salt_fit * flow_fit * photon_fit * oxygen_fit
	elif aquatic and (soil.depth_m < 0.07 or soil.depth_m > 2.4 + species.roots):
		return 0.0
	var inherited: bool = soil.bucket != null or global_habitat
	var aridity: float = absf(soil.desert - float(species.biome))
	var biome_fit: float = 1.0 - smoothstep(0.15 * species.specialization, 0.87 * species.specialization + 0.03, aridity)
	var optimum: float = species.temperature.x
	var need: float = species.water
	if inherited:
		biome_fit = Registry.biome_fit(species, soil.desert)
		if soil.biome >= 0 and species.biome_affinities.size() > soil.biome:
			biome_fit = species.biome_affinities[soil.biome]
			if soil.biome_weights.size() == species.biome_affinities.size():
				biome_fit = 0.0
				for id: int in range(soil.biome_weights.size()):
					biome_fit += soil.biome_weights[id] * species.biome_affinities[id]
		var local_type: int = Registry.ecotype(soil.desert, soil.bank_influence)
		optimum += (species.ancestry.x - 0.5) * 0.025 + (0.018 if local_type == 1 else 0.0)
		need *= lerpf(0.95, 1.05, species.ancestry.y) * (0.94 if local_type == 1 else 1.0)
	var heat: float = 1.0 - smoothstep(species.temperature.y * 0.53, species.temperature.y,
			absf(optimum - soil.temperature))
	if aquatic and soil.aquatic != null:
		var water_temperature: float = clampf(soil.aquatic.temperature / 30.0, 0.0, 1.0)
		var tolerance: float = species.temperature.y + (0.18 if species.aquatic_alga else 0.07)
		heat = 1.0 - smoothstep(tolerance * 0.53, tolerance, absf(optimum - water_temperature))
		biome_fit = maxf(biome_fit, 0.62 if species.aquatic_alga else 0.36)
	var altitude: float = 1.0 - smoothstep(species.altitude_m.y * 0.62, species.altitude_m.y,
			absf(species.altitude_m.x - soil.altitude))
	if aquatic and soil.aquatic != null and soil.aquatic.salinity > 0.43:
		altitude = 1.0
		biome_fit = maxf(biome_fit, 0.80)
	var wet: float = 1.0 if aquatic else smoothstep(0.018, need,
			soil.water + species.drought_resistance * 0.20 + species.roots * soil.bank_influence * 0.15)
	var sun: float = smoothstep(0.08, species.light, 1.0 - soil.shade * (1.0 - species.shade_tolerance))
	var food: float = smoothstep(0.018, species.nutrients, soil.nutrients)
	var room: float = lerpf(0.37 + species.competition * 0.17, 1.0, soil.space)
	var result: float = biome_fit * heat * altitude * wet * sun * food * room * water_fit
	if establishment:
		return establishment_score(result, species, soil)
	return clampf(result, 0.0, 1.0)


static func establishment_score(suitability: float, species: Genome, soil: Soil) -> float:
	var initial_space: float = soil.space * lerpf(0.52 + species.pioneer * 0.48, 1.0, soil.organic)
	return clampf(suitability * initial_space, 0.0, 1.0)
