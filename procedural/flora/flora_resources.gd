extends RefCounted
## Resource values are normalized units derived from actual cohorts.

const Population = preload("res://procedural/flora/flora_population.gd")
const Genome = preload("res://procedural/flora/plant_genome.gd")
const Profile = preload("res://procedural/flora/resource_profile.gd")
enum Kind { EDIBLE, LEAVES, GRASS, FRUIT, SEEDS, NECTAR, WOOD, ROOTS, FLOWERS, ORGANIC,
	HERBS, POLLEN, TUBERS, BARK, RESIN, FIBER, SUCCULENT }


static func stock(cell: Population.Cell, plot: Population, kind: Kind, species: int = 0) -> float:
	if int(kind) < 0 or int(kind) >= Profile.LABELS.size():
		return 0.0
	if cell.soil.bucket == null:
		return available(cell, plot.catalog, kind) if species == 0 else 0.0
	if kind == Kind.ORGANIC:
		return cell.soil.bucket.litter.x + cell.soil.bucket.litter.y if species == 0 else 0.0
	var total: float = 0.0
	if species != 0:
		var cohort: Population.Cohort = cell.residents.get(species)
		return _tissue_stock(cohort, plot.resource_profile(species), kind) if cohort != null else 0.0
	for id: int in cell.residents:
		total += _tissue_stock(cell.residents[id], plot.resource_profile(id), kind)
	return total


static func harvest(cell: Population.Cell, plot: Population, kind: Kind, amount: float, species: int = 0) -> float:
	if not is_finite(amount) or amount <= 0.0 or int(kind) < 0 or int(kind) >= Profile.LABELS.size():
		return 0.0
	if cell.soil.bucket == null:
		return consume(cell, plot.catalog, kind, amount) if species == 0 else 0.0
	if kind == Kind.ORGANIC:
		if species != 0:
			return 0.0
		var pool: Vector2 = cell.soil.bucket.litter
		var stocked: float = pool.x + pool.y
		if stocked <= 0.0:
			return 0.0
		var removed: float = minf(amount, stocked)
		cell.soil.bucket.litter = pool * (1.0 - removed / stocked)
		cell.soil.sync_indices()
		return removed
	var remaining: float = amount
	var ids: Array[int] = cell.residents.keys()
	ids.sort()
	for id: int in ids:
		if species != 0 and id != species:
			continue
		var cohort: Population.Cohort = cell.residents[id]
		if kind == Kind.SEEDS:
			var seed_count: float = minf(remaining, cohort.seeds)
			cohort.seeds -= seed_count
			remaining -= seed_count
		else:
			var profile: Profile = plot.resource_profile(id)
			if cohort.tissues.is_empty():
				cohort.tissues = profile.initial(cohort.biomass)
			if kind == Kind.EDIBLE:
				for tissue: int in Profile.FOOD:
					remaining -= _take_tissue(cohort, tissue, remaining)
			else:
				remaining -= _take_tissue(cohort, kind, remaining)
		if remaining <= 0.0:
			break
	return amount - remaining


static func _tissue_stock(cohort: Population.Cohort, profile: Profile, kind: Kind) -> float:
	if kind == Kind.SEEDS:
		return cohort.seeds
	var existing: bool = not cohort.tissues.is_empty()
	if kind == Kind.EDIBLE:
		var total: float = 0.0
		for tissue: int in Profile.FOOD:
			total += cohort.tissues[tissue] if existing else profile.initial_stock(cohort.biomass, tissue)
		return total
	return cohort.tissues[kind] if existing else profile.initial_stock(cohort.biomass, int(kind))


static func _take_tissue(cohort: Population.Cohort, tissue: int, requested: float) -> float:
	var initial: float = cohort.tissues[tissue]
	var removed: float = minf(initial, requested)
	cohort.tissues[tissue] = initial - removed
	cohort.biomass = maxf(0.0, cohort.biomass - removed)
	if tissue in Profile.STRUCTURAL and initial > 0.0:
		var survives: float = 1.0 - 0.46 * removed / initial
		cohort.adults *= survives
		cohort.old *= survives
		cohort.juveniles *= survives
	return removed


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
