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
	var strain: int
	var genetic_tint := Color.WHITE
	var individual_id: int


static func select_candidate(key: Vector2i, cell: Population.Cell, book: Population.Catalog) -> Recruit:
	var id: int = representative_species(cell, book)
	if id < 0:
		return null
	var living: Population.Cohort = cell.residents[id]
	return _recruit(key, cell, book.by_id[id], living, representative_birth(cell, book.by_id[id], living))


static func representative_species(cell: Population.Cell, book: Population.Catalog) -> int:
	if cell.last_day < 3 or cell.germinated < 0.005:
		return -1
	if cell.representative_birth >= 0:
		var id: int = cell.representative_species
		var living: Population.Cohort = cell.residents.get(id)
		if living != null and living.count() > 0.08:
			var plant: Genome = book.by_id[id]
			if cell.last_day - cell.representative_birth < plant.life_days \
					and ((plant.functional_type == Genome.Type.AQUATIC) == cell.soil.inundated):
				return id
	var best: float = 0.20
	var winner: int = -1
	var ids: Array[int] = cell.residents.keys()
	ids.sort()
	for id: int in ids:
		var cohort: Population.Cohort = cell.residents[id]
		var species: Genome = book.by_id[id]
		if (species.functional_type == Genome.Type.AQUATIC) != cell.soil.inundated:
			continue
		if cohort.last_germination < 0 or cell.last_day - cohort.last_germination >= species.life_days:
			continue
		if not species.functional_type in [Genome.Type.TREE, Genome.Type.SHRUB, Genome.Type.FLOWER,
				Genome.Type.HERB, Genome.Type.SUCCULENT, Genome.Type.EXOTIC, Genome.Type.AQUATIC]:
			continue
		var weight: float = cohort.juveniles + 0.42 * cohort.adults + 0.18 * cohort.old
		if weight <= best:
			continue
		best = weight
		winner = id
	return winner


static func representative_birth(cell: Population.Cell, plant: Genome, living: Population.Cohort) -> int:
	if (cell.representative_species == plant.id and cell.representative_birth >= 0 and living.count() > 0.08
			and cell.last_day - cell.representative_birth < plant.life_days):
		return cell.representative_birth
	return living.last_germination


static func _recruit(key: Vector2i, cell: Population.Cell, plant: Genome, cohort: Population.Cohort, born: int) -> Recruit:
	var rng: RandomNumberGenerator = Seed.generator(plant.id ^ (born * 7919), "recruit_position", key, Seed.FLORA_VERSION)
	var result := Recruit.new()
	result.species = plant
	result.born = born
	result.slot = rng.randi_range(0, 15)
	if cell.soil.bucket != null:
		result.individual_id = Registry.individual_id(plant, key, born, result.slot)
		var local_type: int = Registry.ecotype(cell.soil.desert, cell.soil.bank_influence)
		result.strain = cohort.strain if cohort.strain >= 0 else Registry.variety(plant, key)
		result.genetic_scale = Registry.phenotype_scale(plant, local_type, result.individual_id)
		result.genetic_tint = Registry.phenotype_tint(local_type, result.strain)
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
	else:
		result.season.y = 0.0
		result.season.z = 0.0
	result.seasonal_tint = Phenology.canopy_tint(cell.soil.current_weather)
	return result
