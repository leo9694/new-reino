extends RefCounted
## Deterministic representatives of the cohort, using spatial slots in the cell.

const Population = preload("res://procedural/flora/flora_population.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Genome = preload("res://procedural/flora/plant_genome.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Phenology = preload("res://procedural/flora/plant_phenology.gd")
const Registry = preload("res://procedural/flora/genome_registry.gd")

class Recruit:
	var species: Genome
	var point: Vector2
	var slot: int
	var born: int
	var amount: float
	var age_fraction: float
	var health: float
	var stress: float
	var season := Vector4.ONE
	var seasonal_tint := Color.WHITE
	var genetic_scale: float = 1.0
	var genetic_tint := Color.WHITE
	var individual_id: int


static func select_candidate(key: Vector2i, cell: Population.Cell, book: Population.Catalog) -> Recruit:
	if cell.last_day < 3 or cell.germinated < 0.005:
		return null
	if cell.representative_birth >= 0:
		var id: int = cell.representative_species
		var living: Population.Cohort = cell.residents.get(id)
		if living != null and living.count() > 0.08:
			var plant: Genome = book.by_id[id]
			if cell.last_day - cell.representative_birth < plant.life_days:
				return _recruit(key, cell, plant, living, cell.representative_birth)
	var best: float = 0.20
	var winner: int
	var ids: Array[int] = cell.residents.keys()
	ids.sort()
	for id: int in ids:
		var cohort: Population.Cohort = cell.residents[id]
		var species: Genome = book.by_id[id]
		if cohort.last_germination < 0 or cell.last_day - cohort.last_germination >= species.life_days:
			continue
		if not species.functional_type in [Genome.Type.TREE, Genome.Type.SHRUB, Genome.Type.FLOWER,
				Genome.Type.HERB, Genome.Type.SUCCULENT, Genome.Type.EXOTIC]:
			continue
		var weight: float = cohort.juveniles + 0.42 * cohort.adults + 0.18 * cohort.old
		if weight <= best:
			continue
		best = weight
		winner = id
	if best <= 0.20:
		return null
	return _recruit(key, cell, book.by_id[winner], cell.residents[winner], cell.residents[winner].last_germination)


static func _recruit(key: Vector2i, cell: Population.Cell, plant: Genome, cohort: Population.Cohort, born: int) -> Recruit:
	var rng: RandomNumberGenerator = Seed.generator(plant.id ^ (born * 7919), "recruit_position", key, Seed.FLORA_VERSION)
	var result := Recruit.new()
	result.species = plant
	result.born = born
	result.slot = rng.randi_range(0, 15)
	if cell.soil.bucket != null:
		result.individual_id = Registry.individual_id(plant, key, born, result.slot)
		var local_type: int = Registry.ecotype(cell.soil.desert, cell.soil.bank_influence)
		var strain: int = cohort.strain if cohort.strain >= 0 else Registry.variety(plant, key)
		result.genetic_scale = lerpf(0.91, 1.09, float(result.individual_id & 255) / 255.0)
		result.genetic_scale *= (0.94 if local_type == 1 else 1.0) * lerpf(0.98, 1.02, plant.ancestry.z)
		result.genetic_tint = Color(1.05, 1.0, 0.91) if local_type == 1 else Color(0.94, 1.02, 1.05)
		result.genetic_tint = Color.WHITE.lerp(result.genetic_tint, 0.45 + float(strain) * 0.45)
	var patch := Vector2(result.slot % 4, floori(result.slot / 4.0))
	result.point = Vector2(key) * Soil.CELL_METERS + (patch + Vector2(rng.randf_range(0.16, 0.84),
			rng.randf_range(0.16, 0.84))) * (Soil.CELL_METERS / 4.0)
	result.amount = cohort.count()
	result.age_fraction = clampf(float(cell.last_day - born) / plant.life_days, 0.0, 1.0)
	result.health = clampf(cohort.biomass / maxf(plant.biomass * cohort.count(), 0.02), 0.10, 1.0)
	result.stress = clampf(1.0 - cell.soil.water / maxf(plant.water, 0.04), 0.0, 1.0)
	result.season = Phenology.response(plant, cell.soil.current_weather, cell.soil.water, rng.randf_range(-0.08, 0.08))
	if not cohort.tissues.is_empty():
		var scale: float = maxf(cohort.biomass, 0.001)
		var flower: float = cohort.tissues[Population.ResourceProfile.Kind.FLOWERS] / scale
		var fruit: float = cohort.tissues[Population.ResourceProfile.Kind.FRUIT] / scale
		result.season.y *= smoothstep(0.0, 0.028, flower)
		result.season.z *= smoothstep(0.0, 0.040, fruit)
	result.seasonal_tint = Phenology.canopy_tint(cell.soil.current_weather)
	return result
