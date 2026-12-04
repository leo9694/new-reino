extends RefCounted
## Compact, read-only projection of living cohorts for the local world preview.

const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const Population = preload("res://procedural/flora/flora_population.gd")
const Genome = preload("res://procedural/flora/plant_genome.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")

# One row per rendered plant category: probability, height, width, soil moisture.
const RATES := [0.80, 0.82, 0.85, 0.68, 0.52, 0.86, 0.0, 0.0, 0.70, 0.0, 0.65, 0.65]
# Minimum share of native scatter retained by the live view. The isolated plot uses its raw counts.
const NATIVE_COVER := [0.86, 0.82, 0.88, 0.77, 0.83, 0.84, 0.0, 0.0, 0.82, 0.0, 0.85, 0.85]


static func snapshot(plot: Population) -> Dictionary[Vector2i, PackedVector4Array]:
	var result: Dictionary[Vector2i, PackedVector4Array] = {}
	for key: Vector2i in plot.cells:
		var cell: Population.Cell = plot.cells[key]
		result[key] = cell_state(plot.catalog, cell)
	return result


static func cell_state(book: Catalog, cell: Population.Cell, keep_native_cover: bool = false) -> PackedVector4Array:
	var totals := PackedVector3Array()
	totals.resize(RATES.size())
	for id: int in cell.residents:
		var plant: Genome = book.by_id[id]
		var cohort: Population.Cohort = cell.residents[id]
		var living: float = cohort.count()
		if living <= 0.0:
			continue
		var stages := Vector3(living, cohort.juveniles, cohort.old)
		for kind: int in _categories(plant):
			totals[kind] += stages
	var rows := PackedVector4Array()
	rows.resize(RATES.size())
	var wetness: float = smoothstep(0.12, 0.67, cell.soil.water / maxf(cell.soil.retention, 0.01))
	for kind: int in range(rows.size()):
		var cohort: Vector3 = totals[kind]
		var juvenile: float = cohort.y / maxf(cohort.x, 0.001)
		var aged: float = cohort.z / maxf(cohort.x, 0.001)
		var chance: float = 1.0 - exp(-cohort.x * RATES[kind])
		var height: float = 1.0 - juvenile * 0.46 - aged * 0.09
		var width: float = 1.0 - juvenile * 0.33 - aged * 0.16
		if keep_native_cover:
			chance = 0.0 if cell.soil.inundated else lerpf(NATIVE_COVER[kind], 1.0, chance)
			if kind in [Scatter.Kind.GRASS, Scatter.Kind.DRY, Scatter.Kind.FERN, Scatter.Kind.SHRUB]:
				chance *= 1.0 - cell.harvest_pressure * 0.74
			height = lerpf(1.0, height, 0.6)
			width = lerpf(1.0, width, 0.6)
		rows[kind] = Vector4(chance, height, width, wetness)
	return rows

static func _categories(plant: Genome) -> Array[int]:
	match plant.functional_type:
		Genome.Type.TREE: return [Scatter.Kind.TREE]
		Genome.Type.SHRUB, Genome.Type.EXOTIC: return [Scatter.Kind.SHRUB, Scatter.Kind.DRY]
		Genome.Type.GRASS: return [Scatter.Kind.GRASS, Scatter.Kind.DRY]
		Genome.Type.FLOWER: return [Scatter.Kind.FLOWER]
		Genome.Type.HERB, Genome.Type.VINE, Genome.Type.MOSS: return [Scatter.Kind.FERN]
		Genome.Type.SUCCULENT: return [Scatter.Kind.CACTUS, Scatter.Kind.AGAVE, Scatter.Kind.PADDLE_CACTUS]
		_: return []
