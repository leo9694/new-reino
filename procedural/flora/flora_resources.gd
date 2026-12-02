extends RefCounted
## Resource values are normalized units derived from actual cohorts.

const Population = preload("res://procedural/flora/flora_population.gd")
const Genome = preload("res://procedural/flora/plant_genome.gd")
enum Kind { EDIBLE, LEAVES, GRASS, FRUIT, SEEDS, NECTAR, WOOD, ROOTS, FLOWERS, ORGANIC }


static func available(cell: Population.Cell, book: Population.Catalog, kind: Kind) -> float:
	if kind == Kind.ORGANIC:
		return cell.soil.organic
	var total: float = 0.0
	for id: int in cell.residents:
		total += _stock(cell.residents[id], book.by_id[id], kind)
	return total


static func consume(cell: Population.Cell, book: Population.Catalog, kind: Kind, requested: float) -> float:
	if not is_finite(requested) or requested <= 0.0:
		return 0.0
	if kind == Kind.ORGANIC:
		var amount: float = minf(requested, cell.soil.organic)
		cell.soil.organic -= amount
		return amount
	var remaining: float = requested
	var ids: Array[int] = cell.residents.keys()
	ids.sort()
	for id: int in ids:
		var cohort: Population.Cohort = cell.residents[id]
		var stock: float = _stock(cohort, book.by_id[id], kind)
		var amount: float = minf(stock, remaining)
		if amount <= 0.0:
			continue
		if kind == Kind.SEEDS:
			cohort.seeds -= amount
		else:
			var fraction: float = amount / stock
			cohort.biomass *= 1.0 - fraction * _biomass_share(cohort, book.by_id[id], kind)
			if kind in [Kind.WOOD, Kind.ROOTS]:
				cohort.adults *= 1.0 - fraction
				cohort.old *= 1.0 - fraction
				cohort.juveniles *= 1.0 - fraction
		remaining -= amount
		if remaining <= 0.0:
			break
	return requested - remaining


static func _stock(cohort: Population.Cohort, plant: Genome, kind: Kind) -> float:
	return cohort.seeds if kind == Kind.SEEDS else cohort.biomass * _biomass_share(cohort, plant, kind)


static func _biomass_share(cohort: Population.Cohort, plant: Genome, kind: Kind) -> float:
	var adult: float = cohort.adults / maxf(cohort.count(), 0.001)
	match kind:
		Kind.EDIBLE: return 0.38 if plant.functional_type in [Genome.Type.GRASS, Genome.Type.HERB, Genome.Type.SHRUB] else 0.12
		Kind.LEAVES: return plant.visual.foliage * 0.40
		Kind.GRASS: return 0.64 if plant.functional_type == Genome.Type.GRASS else 0.0
		Kind.FRUIT: return adult * 0.18 if Genome.Visual.Organ.FRUIT in plant.visual.organs else 0.0
		Kind.NECTAR, Kind.FLOWERS: return adult * 0.12 if Genome.Visual.Organ.PETAL in plant.visual.organs else 0.0
		Kind.WOOD: return adult * 0.58 if Genome.Visual.Organ.BARK in plant.visual.organs else 0.0
		Kind.ROOTS: return clampf(plant.roots * 0.28, 0.0, 0.40)
		_: return 0.0
