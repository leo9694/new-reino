extends RefCounted

const Genome = preload("res://procedural/flora/plant_genome.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")


static func score(species: Genome, soil: Soil, establishment: bool = false) -> float:
	var aquatic: bool = species.functional_type == Genome.Type.AQUATIC
	if aquatic != soil.inundated or soil.slope > species.slope_limit:
		return 0.0
	if aquatic and (soil.depth_m < 0.07 or soil.depth_m > 2.4 + species.roots):
		return 0.0
	var aridity: float = absf(soil.desert - float(species.biome))
	var biome_fit: float = 1.0 - smoothstep(0.15 * species.specialization, 0.87 * species.specialization + 0.03, aridity)
	var heat: float = 1.0 - smoothstep(species.temperature.y * 0.53, species.temperature.y,
			absf(species.temperature.x - soil.temperature))
	var altitude: float = 1.0 - smoothstep(species.altitude_m.y * 0.62, species.altitude_m.y,
			absf(species.altitude_m.x - soil.altitude))
	var wet: float = 1.0 if aquatic else smoothstep(0.018, species.water,
			soil.water + species.drought_resistance * 0.20 + species.roots * soil.bank_influence * 0.15)
	var sun: float = smoothstep(0.08, species.light, 1.0 - soil.shade * (1.0 - species.shade_tolerance))
	var food: float = smoothstep(0.018, species.nutrients, soil.nutrients)
	var room: float = lerpf(0.37 + species.competition * 0.17, 1.0, soil.space)
	var result: float = biome_fit * heat * altitude * wet * sun * food * room
	if establishment:
		result *= soil.space * lerpf(0.52 + species.pioneer * 0.48, 1.0, soil.organic)
	return clampf(result, 0.0, 1.0)
