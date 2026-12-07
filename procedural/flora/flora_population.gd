extends RefCounted
## Population quantities are expected individuals. Space and resource indices are normalized.

const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const Genome = preload("res://procedural/flora/plant_genome.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Habitat = preload("res://procedural/flora/habitat_suitability.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Phenology = preload("res://procedural/flora/plant_phenology.gd")
const ResourceProfile = preload("res://procedural/flora/resource_profile.gd")
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const MIN_POPULATION: float = 0.006
const SEED_MASS: float = 0.004
const COVER_POTENTIAL := [1.75, 2.0, 4.0, 2.5, 3.0, 1.5, 2.0, 1.5, 1.75, 1.5]
const RANGE_FREQUENCY: Array[float] = [0.39, 0.27, 0.14, 0.065, 0.025]


class Cohort:
	var juveniles: float
	var adults: float
	var old: float
	var seeds: float
	var biomass: float
	var last_germination: int = -1
	var tissues := PackedFloat32Array()
	var seed_proposal: float
	var germinated_mass: float
	var strain: int = -1
	var seed_strain: float = -1.0

	func count() -> float:
		return juveniles + adults + old


class Cell:
	var soil: Soil
	var residents: Dictionary[int, Cohort] = {}
	var pressure: float
	var litter: float
	var last_day: int
	var germinated: float
	var deaths: float
	var seeds_produced: float
	var representative_species: int
	var representative_birth: int = -1
	var harvest_pressure: float


var cells: Dictionary[Vector2i, Cell] = {}
var catalog: Catalog
var day: int
var abundance: float
var allow_external_seed: Callable
var _founder_region := Vector2i(2147483647, 2147483647)
var _regional_founders: Array[Genome] = []
var _indexed_regions: Dictionary[Vector2i, Dictionary] = {}
const MAX_INDEXED_REGIONS: int = 32
var last_soil_usec: int
var last_resources_usec: int
var last_founder_usec: int
var last_processed_cohorts: int
var _resource_profiles: Dictionary[int, ResourceProfile] = {}


func _init(book: Catalog) -> void:
	catalog = book


func resource_profile(id: int) -> ResourceProfile:
	if not _resource_profiles.has(id):
		_resource_profiles[id] = ResourceProfile.from_genome(catalog.by_id[id])
	return _resource_profiles[id]


func add_cell(key: Vector2i, soil: Soil, established: bool = true) -> void:
	if cells.has(key):
		return
	var cell := Cell.new()
	cell.soil = soil
	cells[key] = cell
	if not established:
		return
	var region := Vector2i((Vector2(key) / 8.0).floor())
	var started: int = Time.get_ticks_usec()
	var candidates: Array = _founders(region, soil)
	last_founder_usec = Time.get_ticks_usec() - started
	var visitor: Genome
	var visitor_fit: float
	var visitor_sample: float
	for species: Genome in candidates:
		var fit: float = Habitat.score(species, soil, true)
		var sample: float = _founder_at(species, key, fit)
		if sample < 0.0:
			continue
		if soil.biome < 0 and soil.bucket != null and fit * Catalog.Registry.native_fit(species, soil.desert) \
				< 0.25 * Catalog.Registry.biome_fit(species, soil.desert):
			# One additional founder can establish through the shared range. Subsequent
			# immigration still goes through the normal seed bank and competition.
			if fit > visitor_fit:
				visitor = species
				visitor_fit = fit
				visitor_sample = sample
		else:
			_add_founder(cell, species, key, fit, sample)
	if visitor != null:
		_add_founder(cell, visitor, key, visitor_fit, visitor_sample)
	_update_cover(cell)


static func _add_founder(cell: Cell, species: Genome, key: Vector2i, fit: float, sample: float) -> void:
	var cohort := Cohort.new()
	if cell.soil.bucket != null:
		cohort.strain = Catalog.Registry.variety(species, key)
	cohort.adults = fit * (0.75 + sample * 2.5)
	cohort.juveniles = cohort.adults * species.pioneer * 0.63
	cohort.old = cohort.adults * (1.0 - species.pioneer) * 0.18
	cohort.biomass = cohort.adults * species.biomass * fit
	cell.residents[species.id] = cohort


func _founders(region: Vector2i, soil: Soil) -> Array:
	if soil.bucket != null:
		var heat: int = clampi(floori(soil.temperature * Catalog.Registry.TEMPERATURE_BINS), 0, Catalog.Registry.TEMPERATURE_BINS - 1)
		var dry: int = clampi(floori(soil.desert * Catalog.Registry.ARIDITY_BINS), 0, Catalog.Registry.ARIDITY_BINS - 1)
		var bin: int = (heat * Catalog.Registry.ARIDITY_BINS + dry) * 2 + int(soil.inundated)
		bin += (soil.biome + 1) * Catalog.Registry.TEMPERATURE_BINS * Catalog.Registry.ARIDITY_BINS * 2
		var neighbors: int = 0
		for id: int in range(soil.biome_weights.size()):
			if id != soil.biome and soil.biome_weights[id] >= 0.14:
				neighbors |= 1 << id
		bin |= neighbors << 12
		if not _indexed_regions.has(region):
			if _indexed_regions.size() >= MAX_INDEXED_REGIONS:
				_indexed_regions.erase(_indexed_regions.keys()[0])
			_indexed_regions[region] = {}
		var entries: Dictionary = _indexed_regions[region]
		if not entries.has(bin):
			var suitable: Array[Genome] = []
			var candidates: Array = catalog.registry.by_biome.get(soil.biome, []) if soil.biome >= 0 else \
					catalog.registry.candidates(soil.temperature, soil.desert, soil.inundated)
			if soil.biome >= 0 and soil.inundated:
				candidates = catalog.registry.aquatic
			elif neighbors != 0:
				candidates = candidates.duplicate()
				var seen: Dictionary[int, bool] = {}
				for plant: Genome in candidates:
					seen[plant.id] = true
				for id: int in range(soil.biome_weights.size()):
					if (neighbors & (1 << id)) == 0:
						continue
					for plant: Genome in catalog.registry.by_biome.get(id, []):
						if not seen.has(plant.id):
							candidates.append(plant)
							seen[plant.id] = true
			for plant: Genome in candidates:
				if soil.biome >= 0 and ((plant.functional_type == Genome.Type.AQUATIC) != soil.inundated
						or absf(plant.temperature.x - soil.temperature) > plant.temperature.y + 0.16):
					continue
				if _in_range(plant, region):
					suitable.append(plant)
			entries[bin] = suitable
		return entries[bin]
	if region != _founder_region:
		_founder_region = region
		_regional_founders.clear()
		for species: Genome in catalog.species:
			if _in_range(species, region):
				_regional_founders.append(species)
	return _regional_founders


static func founder_roll(species: Genome, key: Vector2i, fit: float) -> float:
	if fit < 0.25 or not regional_presence(species, key):
		return -1.0
	return _founder_at(species, key, fit)


static func regional_presence(species: Genome, key: Vector2i) -> bool:
	var region := Vector2i((Vector2(key) / 8.0).floor())
	return _in_range(species, region)


static func _in_range(species: Genome, region: Vector2i) -> bool:
	var prefix: int = species.founder_range_key
	if prefix < 0:
		prefix = Seed.category_key(species.id, "flora_range", Seed.FLORA_VERSION)
	return Seed.derive_at(prefix, region) <= RANGE_FREQUENCY[species.rarity] * 4294967296.0


static func _founder_at(species: Genome, key: Vector2i, fit: float) -> float:
	if fit < 0.25:
		return -1.0
	var sample: float = _roll(species.id, key, 0, "flora_founder")
	return sample if sample <= fit * 0.76 else -1.0


func advance_toward(target_day: int, rain: float, stride_days: int) -> void:
	var stride: int = clampi(stride_days, 1, 30)
	var next_boundary: int = stride - posmod(day, stride)
	step(mini(target_day - day, next_boundary), rain)


func step(days: int, rain: float = 1.0) -> void:
	if days <= 0:
		return
	var keys: Array[Vector2i] = cells.keys()
	keys.sort()
	var arrivals: Dictionary[Vector2i, Dictionary] = {}
	for key: Vector2i in keys:
		step_cell(key, day, days, rain, arrivals)
	for key: Vector2i in arrivals:
		accept_seeds(key, arrivals[key])
	day += days


func step_cell(key: Vector2i, from_day: int, days: int, rain: float, arrivals: Dictionary[Vector2i, Dictionary]) -> void:
	var cell: Cell = cells[key]
	var ids: Array[int] = cell.residents.keys()
	last_processed_cohorts = ids.size()
	ids.sort()
	if cell.soil.bucket == null:
		cell.soil.refill(days, maxf(rain, 0.0), cell.pressure, cell.litter)
		cell.litter = 0.0
		for id: int in ids:
			advance_cohort(key, cell, catalog.by_id[id], cell.residents[id], days, from_day + days, arrivals)
	else:
		_step_with_reservoirs(key, cell, ids, from_day + days, days, rain, arrivals)
	_update_cover(cell)
	cell.last_day = from_day + days


func _step_with_reservoirs(key: Vector2i, cell: Cell, ids: Array[int], ending: int, days: int,
		rain: float, arrivals: Dictionary[Vector2i, Dictionary]) -> void:
	var started: int = Time.get_ticks_usec()
	cell.soil.step_reservoirs(days, rain)
	var bucket: Soil.Bucket = cell.soil.bucket
	var demand := Vector2.ZERO
	for id: int in ids:
		var plant: Genome = catalog.by_id[id]
		var cohort: Cohort = cell.residents[id]
		var amount: float = (cohort.biomass * 0.76 + cohort.juveniles * 0.04) * days
		amount *= 0.55 + plant.water * lerpf(0.95, 1.05, plant.ancestry.y)
		demand += Vector2(1.0 - plant.roots * 0.70, plant.roots * 0.70) * amount
	var supplied: Vector2 = bucket.drink(demand) if not cell.soil.inundated else demand
	var water_factor: Vector2 = (supplied + Vector2.ONE * 0.0001) / (demand + Vector2.ONE * 0.0001)
	last_soil_usec += Time.get_ticks_usec() - started
	var initial := PackedFloat64Array()
	var growth := PackedFloat64Array()
	initial.resize(ids.size())
	growth.resize(ids.size())
	var total: float = 0.0
	var weighted_roots: float = 0.0
	var organic_input: float = 0.0
	for i: int in range(ids.size()):
		var id: int = ids[i]
		var plant: Genome = catalog.by_id[id]
		var cohort: Cohort = cell.residents[id]
		var availability: float = lerpf(water_factor.x, water_factor.y, plant.roots * 0.70)
		initial[i] = cohort.biomass
		advance_cohort(key, cell, plant, cohort, days, ending, arrivals,
				lerpf(availability, 1.0, plant.drought_resistance * 0.30))
		initial[i] += cohort.germinated_mass
		var next: float = cohort.biomass if cell.residents.has(id) else 0.0
		growth[i] = next - initial[i]
		total += maxf(growth[i], 0.0)
		weighted_roots += maxf(growth[i], 0.0) * plant.roots
	started = Time.get_ticks_usec()
	var fraction: float = bucket.uptake(total, weighted_roots / total) / total if total > 0.0 else 1.0
	for i: int in range(ids.size()):
		var plant: Genome = catalog.by_id[ids[i]]
		var cohort: Cohort = cell.residents.get(ids[i])
		if growth[i] < 0.0:
			var slow: float = 0.68 if plant.functional_type in [Genome.Type.TREE, Genome.Type.SHRUB] else 0.22
			bucket.deposit(-growth[i], slow)
		elif cohort != null:
			cohort.biomass = initial[i] + growth[i] * fraction
	cell.litter = 0.0
	cell.soil.sync_indices()
	last_soil_usec += Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	var hydration: float = bucket.hydration()
	var vigor: float = clampf(cell.soil.nutrients * 0.55 + hydration * 0.45, 0.0, 1.0)
	for id: int in ids:
		var cohort: Cohort = cell.residents.get(id)
		if cohort == null:
			continue
		var plant: Genome = catalog.by_id[id]
		var supplies: ResourceProfile = resource_profile(id)
		if cohort.tissues.is_empty():
			cohort.tissues = supplies.initial(cohort.biomass)
		var maturity: float = cohort.adults / maxf(0.001, cohort.count())
		var cycle: Vector4 = Phenology.response(plant, cell.soil.current_weather, cell.soil.water)
		var production: float = minf(cohort.seed_proposal * lerpf(0.30, 1.0, vigor),
				maxf(0.0, cohort.biomass - ResourceProfile.sum(cohort.tissues)) / SEED_MASS)
		if production > 0.0:
			cohort.biomass -= production * SEED_MASS
			_disperse(key, cell, plant, ending, production, arrivals)
		var decay: float = supplies.advance(cohort.tissues, cohort.biomass, cycle, maturity, vigor, days)
		cohort.biomass = maxf(0.0, cohort.biomass - decay)
		organic_input += decay
	bucket.deposit(organic_input, 0.14)
	cell.soil.sync_indices()
	cell.harvest_pressure *= exp(-days * (0.003 + 0.034 * hydration * cell.soil.fertility))
	last_resources_usec += Time.get_ticks_usec() - started


func accept_seeds(key: Vector2i, births: Dictionary) -> void:
	var cell: Cell = cells[key]
	var integrated: bool = cell.soil.bucket != null
	for id: int in births:
		if not catalog.by_id.has(id):
			continue
		var delivery: Variant = births[id]
		var inherited := Vector2.ZERO
		var incoming: float
		if delivery is Vector2:
			inherited = delivery
			incoming = inherited.x + inherited.y
		else:
			incoming = float(delivery)
			if integrated:
				inherited = Vector2(incoming, 0.0) if Catalog.Registry.variety(catalog.by_id[id], key) == 0 else Vector2(0.0, incoming)
		if not cell.residents.has(id):
			var species: Genome = catalog.by_id[id]
			if Habitat.score(species, cell.soil, true) < 0.15:
				if integrated:
					cell.soil.bucket.deposit(incoming * SEED_MASS, 0.12)
				continue
			cell.residents[id] = Cohort.new()
		var cohort: Cohort = cell.residents[id]
		var bank: float = cohort.seeds + incoming
		if integrated and bank > 0.0:
			var old_strain: float = cohort.seed_strain
			if old_strain < 0.0:
				old_strain = float(cohort.strain if cohort.strain >= 0 else Catalog.Registry.variety(catalog.by_id[id], key))
			cohort.seed_strain = clampf((cohort.seeds * old_strain + inherited.y) / bank, 0.0, 1.0)
		cohort.seeds = minf(bank, 2.0 + cell.soil.space * 4.0)
		if integrated:
			cell.soil.bucket.deposit((bank - cohort.seeds) * SEED_MASS, 0.12)


func advance_cohort(key: Vector2i, cell: Cell, species: Genome, cohort: Cohort, days: int,
		end_day: int, arrivals: Dictionary[Vector2i, Dictionary], water_limit: float = 1.0) -> void:
	var stay: float = Habitat.score(species, cell.soil)
	var establish: float = Habitat.establishment_score(stay, species, cell.soil)
	var cycle: Vector4 = Phenology.response(species, cell.soil.current_weather, cell.soil.water)
	var activity: float = lerpf(0.45, 1.0, cycle.x) * water_limit
	var mature: float = cohort.juveniles * (1.0 - exp(-species.growth * days * activity / species.maturity_days))
	var senesce: float = cohort.adults * (1.0 - exp(-float(days) / (species.life_days * 0.68)))
	var germinate: float = 0.0
	if establish >= 0.15:
		germinate = cohort.seeds * establish * (1.0 - exp(-0.025 * days * activity))
	if germinate >= 0.001:
		cohort.last_germination = end_day
		if cell.soil.bucket != null and (cohort.strain < 0 or cohort.count() < germinate):
			var likelihood: float = cohort.seed_strain
			if likelihood < 0.0:
				likelihood = float(Catalog.Registry.variety(species, key))
			cohort.strain = int(_roll(species.id, key, end_day, "flora_inherit") < likelihood)
	var remaining: float = cohort.seeds - germinate
	cohort.seeds = remaining * exp(-0.003 * days)
	cohort.seed_proposal = 0.0
	cohort.germinated_mass = 0.0
	if cell.soil.bucket != null:
		cohort.germinated_mass = germinate * SEED_MASS
		cohort.biomass += cohort.germinated_mass
		cell.soil.bucket.deposit((remaining - cohort.seeds) * SEED_MASS, 0.12)
	var stress: float = (1.0 - smoothstep(0.09, 0.46, stay)) * 0.012
	stress += (1.0 - water_limit) * (1.0 - species.drought_resistance) * 0.004
	if cell.soil.current_weather != null:
		var temperature: float = cell.soil.current_weather.temperature
		var extreme: float = maxf(smoothstep(39.0, 50.0, temperature), 1.0 - smoothstep(-8.0, 0.0, temperature))
		if temperature < 0.0:
			extreme *= 1.0 - species.frost_tolerance * 0.82
		stress += extreme * (1.0 - species.drought_resistance * 0.7) * 0.012
	var crowding: float = maxf(0.0, cell.pressure - 0.54) * (1.0 - species.competition) * 0.011
	var survival: float = exp(-(stress + crowding) * days)
	var before: float = cohort.count()
	cohort.juveniles = (cohort.juveniles - mature + germinate) * survival
	cohort.adults = (cohort.adults - senesce + mature) * survival
	cohort.old = (cohort.old + senesce) * survival * exp(-float(days) / (species.life_days * 0.23))
	var deaths: float = maxf(0.0, before + germinate - cohort.count())
	cell.germinated += germinate
	cell.deaths += deaths
	cell.litter += deaths * species.biomass * 0.0028
	var target: float = (cohort.adults + 0.76 * cohort.old + 0.34 * cohort.juveniles) * species.biomass * stay
	target *= lerpf(0.92, 1.0, cycle.x)
	if target > cohort.biomass:
		target = lerpf(cohort.biomass, target, water_limit)
	cohort.biomass = lerpf(cohort.biomass, target, 1.0 - exp(-float(days) / maxf(20.0, species.maturity_days * 0.23)))
	if cohort.count() + cohort.seeds < MIN_POPULATION:
		if cell.soil.bucket != null:
			cell.soil.bucket.deposit(cohort.seeds * SEED_MASS, 0.12)
		cell.residents.erase(species.id)
		return
	if cohort.adults <= MIN_POPULATION or establish < 0.15:
		return
	var variation: float = lerpf(0.55, 1.45, _roll(species.id, key, end_day, "flora_seed"))
	var potential: float = 1.0
	if abundance > 0.0:
		var support: float = clampf(cell.soil.fertility * 0.50 + cell.soil.water * 0.68 + cell.soil.space * 0.19, 0.0, 1.0)
		potential = lerpf(1.0, COVER_POTENTIAL[species.functional_type], minf(abundance, 1.0) * support)
	var production: float = cohort.adults * species.reproduction * variation * establish * days * potential / 150.0
	if cell.soil.current_weather != null:
		production *= lerpf(0.70, 1.55, cycle.z) * lerpf(0.78, 1.0, activity)
	if cell.soil.bucket != null:
		cohort.seed_proposal = production * lerpf(0.95, 1.05, species.ancestry.w)
		cohort.seed_proposal *= 0.97 if cohort.strain == 0 else 1.03
	else:
		_disperse(key, cell, species, end_day, production, arrivals)


func _disperse(key: Vector2i, cell: Cell, species: Genome, end_day: int, production: float,
		arrivals: Dictionary[Vector2i, Dictionary]) -> void:
	cell.seeds_produced += production
	var share: float = [0.39, 0.71, 0.075, 0.14, 0.12][species.dispersal]
	var strain: int = -1
	if cell.soil.bucket != null:
		strain = cell.residents[species.id].strain
		if strain < 0:
			strain = Catalog.Registry.variety(species, key)
	var deposited: float = _deposit(arrivals, key, species.id, production * (1.0 - share), strain)
	var direction: int = floori(_roll(species.id, key, end_day, "flora_direction") * DIRECTIONS.size())
	if species.dispersal == Genome.Dispersal.WIND and cell.soil.current_weather != null:
		var wind: Vector2 = cell.soil.current_weather.wind
		if _roll(species.id, key, end_day, "flora_wind") < clampf(wind.length() * 0.08, 0.0, 0.88):
			direction = (0 if wind.x >= 0.0 else 2) if absf(wind.x) >= absf(wind.y) else (1 if wind.y >= 0.0 else 3)
	deposited += _deposit(arrivals, key + DIRECTIONS[direction], species.id, production * share, strain)
	if cell.soil.bucket != null:
		cell.soil.bucket.deposit(maxf(0.0, production - deposited) * SEED_MASS, 0.12)


func _deposit(arrivals: Dictionary[Vector2i, Dictionary], key: Vector2i, species: int, amount: float, strain: int = -1) -> float:
	if amount < 0.00001:
		return 0.0
	if not cells.has(key) and (not allow_external_seed.is_valid() or not allow_external_seed.call(key)):
		return 0.0
	if not arrivals.has(key):
		arrivals[key] = {}
	var entries: Dictionary = arrivals[key]
	if strain < 0:
		entries[species] = float(entries.get(species, 0.0)) + amount
		return amount
	var payload := Vector2(amount, 0.0) if strain == 0 else Vector2(0.0, amount)
	if entries.has(species):
		entries[species] = combine_seeds(entries[species], payload, 0)
	else:
		entries[species] = payload
	return amount


static func seed_channels(payload: Variant, legacy_strain: int) -> Vector2:
	if payload is Vector2:
		return payload if payload.is_finite() and payload.x >= 0.0 and payload.y >= 0.0 else Vector2.ZERO
	if (payload is float or payload is int) and is_finite(float(payload)) and payload >= 0.0:
		return Vector2(float(payload), 0.0) if legacy_strain == 0 else Vector2(0.0, float(payload))
	return Vector2.ZERO


static func combine_seeds(a: Variant, b: Variant, legacy_strain: int) -> Variant:
	var sum: Vector2 = seed_channels(a, legacy_strain) + seed_channels(b, legacy_strain)
	if a is Vector2 or b is Vector2:
		return sum
	return sum.x + sum.y


func _update_cover(cell: Cell) -> void:
	var cover: float
	var canopy: float
	for id: int in cell.residents:
		var cohort: Cohort = cell.residents[id]
		var genome: Genome = catalog.by_id[id]
		cover += cohort.biomass * (0.21 + genome.roots * 0.065)
		if genome.functional_type in [Genome.Type.TREE, Genome.Type.SHRUB, Genome.Type.EXOTIC]:
			canopy += cohort.biomass * 0.12
	var capacity: float = lerpf(2.4, 1.0, cell.soil.desert) * (0.48 + cell.soil.fertility * 0.87)
	cell.pressure = cover / capacity
	cell.soil.cover = clampf(cover / capacity, 0.0, 1.0)
	cell.soil.space = exp(-cell.pressure * 1.6)
	cell.soil.shade = 1.0 - exp(-canopy)


static func _roll(species: int, key: Vector2i, when: int, event: String) -> float:
	var time_seed: int = species ^ (when * 0x45d9f3b)
	return float(Seed.derive(time_seed, event, key, Seed.FLORA_VERSION)) / 4294967296.0
