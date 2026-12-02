extends RefCounted
## Deterministic representatives of the cohort, using spatial slots in the cell.

const Population = preload("res://procedural/flora/flora_population.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Genome = preload("res://procedural/flora/plant_genome.gd")
const Seed = preload("res://core/seeds/world_seed.gd")

class Recruit:
	var species: Genome
	var point: Vector2
	var slot: int
	var amount: float
	var age_fraction: float
	var health: float
	var stress: float


static func select_candidate(key: Vector2i, cell: Population.Cell, book: Population.Catalog) -> Recruit:
	if cell.last_day < 3:
		return null
	var best: float = 0.20
	var result: Recruit
	var ids: Array[int] = cell.residents.keys()
	ids.sort()
	for id: int in ids:
		var cohort: Population.Cohort = cell.residents[id]
		var species: Genome = book.by_id[id]
		if not species.functional_type in [Genome.Type.TREE, Genome.Type.SHRUB, Genome.Type.FLOWER,
				Genome.Type.HERB, Genome.Type.SUCCULENT, Genome.Type.EXOTIC]:
			continue
		var weight: float = cohort.juveniles + 0.42 * cohort.adults + 0.18 * cohort.old
		if weight <= best:
			continue
		best = weight
		var rng: RandomNumberGenerator = Seed.generator(id, "recruit_position", key, Seed.FLORA_VERSION)
		result = Recruit.new()
		result.species = species
		result.slot = rng.randi_range(0, 15)
		var patch := Vector2(result.slot % 4, floori(result.slot / 4.0))
		result.point = Vector2(key) * Soil.CELL_METERS + (patch + Vector2(rng.randf_range(0.16, 0.84),
				rng.randf_range(0.16, 0.84))) * (Soil.CELL_METERS / 4.0)
		result.amount = weight
		var mature_fraction: float = float(species.maturity_days) / species.life_days
		var age: float = (cohort.juveniles * mature_fraction * 0.45 + cohort.adults * maxf(mature_fraction, 0.36)
				+ cohort.old * 0.86) / maxf(cohort.count(), 0.001)
		result.age_fraction = clampf(age, 0.01, 0.99)
		result.health = clampf(cohort.biomass / maxf(species.biomass * cohort.count(), 0.02), 0.10, 1.0)
		result.stress = clampf(1.0 - cell.soil.water / maxf(species.water, 0.04), 0.0, 1.0)
	return result
