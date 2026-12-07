extends SceneTree

const Ecology = preload("res://procedural/flora/world_ecology.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const State = preload("res://procedural/flora/flora_state.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const ClimateGrid = preload("res://procedural/biomes/climate_grid.gd")
const Phenology = preload("res://procedural/flora/plant_phenology.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const LONG_SEEDS: Array[int] = [3, 19, 28491, 63827, 930758057]

var _field := Field.new(Settings.new())


func _initialize() -> void:
	var folder: String = "user://flora_world_audit_%d" % OS.get_process_id()
	var ecology := Ecology.new(28491, folder)
	var first := Vector2i.ZERO
	ecology.move(Soil.center(first))
	for slice: int in range(400):
		ecology.update(36, 1.0, _soil)
		if ecology.population.cells.size() == 49 and ecology.population.cells[first].last_day == 36:
			break
	var cell: Ecology.Population.Cell = ecology.population.cells[first]
	var saved: Array = State.cell_row(first, cell)
	var individual: Array = [cell.representative_species, cell.representative_birth]
	var good: bool = cell.last_day == 36 and ecology.population.cells.size() == 49
	if not good:
		printerr("Preparação inicial: dia %d, %d células" % [cell.last_day, ecology.population.cells.size()])
	ecology.flush()
	for step: int in range(1, 4):
		ecology.move(Soil.center(Vector2i(step * 50, -step * 50)))
		for frame: int in range(100):
			ecology.update(36, 1.0, _soil)
		good = good and ecology.population.cells.size() <= Ecology.MAX_CACHED
	var evicted: bool = not ecology.population.cells.has(first) and ecology.unloaded > 0
	if not evicted:
		printerr("Célula inicial ainda residente. Descarregadas: %d" % ecology.unloaded)
	good = good and evicted
	ecology = Ecology.new(28491, folder)
	ecology.move(Soil.center(first))
	# Compare the persisted snapshot before update applies any pending seed arrivals.
	if not ecology._load_cell(first):
		printerr("Não foi possível recarregar a célula inicial.")
		quit(1)
		return
	cell = ecology.population.cells[first]
	var restored: bool = cell.last_day == 36 and State.cell_row(first, cell) == saved
	if not restored:
		printerr("Célula restaurada diverge no dia %d." % cell.last_day)
	good = good and restored
	good = good and [cell.representative_species, cell.representative_birth] == individual
	# Per-frame slices are wall-clock limited. Assert eventual catch-up with
	# the production budget, and leave latency measurement to the benchmark.
	for frame: int in range(2200):
		ecology.update(1000, 1.0, _soil)
		if cell.last_day == 1000:
			break
	var caught_up: bool = cell.last_day == 1000 and not ecology.visual_state().is_empty()
	if not caught_up:
		printerr("Recuperação temporal parou no dia %d." % cell.last_day)
	good = good and caught_up
	var projection: Dictionary = ecology.visual_state()
	ecology.changed = true
	ecology.begin_visual_projection()
	var waited: bool = not ecology.advance_visual_projection(0)
	for slice: int in range(256):
		if ecology.advance_visual_projection(100):
			break
	good = good and waited and not ecology.projection_active and ecology.projected_rows == projection
	var stock: float = ecology.query_resource(first, Ecology.Resources.Kind.ORGANIC)
	var consumed: float = ecology.consume_resource(first, Ecology.Resources.Kind.ORGANIC, stock + 1.0)
	good = good and is_equal_approx(consumed, stock) and ecology.query_resource(first, Ecology.Resources.Kind.ORGANIC) == 0.0
	good = good and _check_new_position(ecology, first)
	var dispersed: bool = _check_unloaded_seed_delivery(folder)
	if not dispersed:
		printerr("A dispersão perdeu ou duplicou sementes em célula descarregada.")
	good = good and dispersed
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	var failures: int = int(not good) + int(not _check_seasonal_cover()) + _check_long_evolution()
	for seed_value: int in [28491, 63827, -1252060816]:
		failures += int(not _check_rare_regional_reload(seed_value))
	print("Ecologia do mundo: %d seeds, %d falhas." % [LONG_SEEDS.size(), failures])
	quit(int(failures > 0))


func _soil(key: Vector2i) -> Soil:
	return Soil.sample(_field, key)


func _check_rare_regional_reload(seed_value: int) -> bool:
	var folder: String = "user://regional_rare_%d_%d" % [OS.get_process_id(), seed_value]
	var ecology := Ecology.new(seed_value, folder, true)
	var settings := Settings.new()
	settings.world_seed = seed_value
	settings.regional_version = Field.Seed.REGIONAL_LANDSCAPE_VERSION
	var field := Field.new(settings)
	var key := Vector2i((field.climate.atlas.destinations[11] / Soil.CELL_METERS).floor())
	var species: Ecology.Population.Genome
	for plant: Ecology.Population.Genome in ecology.population.catalog.species:
		if plant.light_emission > 0.0 and plant.rarity >= Ecology.Population.Genome.Rarity.RARE:
			species = plant
			break
	if species == null:
		printerr("Catálogo sem espécie rara emissiva na seed ", seed_value)
		return false
	var soil: Soil = Soil.sample(field, key)
	soil.activate(Soil.center(key), seed_value)
	ecology.population.add_cell(key, soil, false)
	var cell: Ecology.Population.Cell = ecology.population.cells[key]
	var cohort := Ecology.Population.Cohort.new()
	cohort.adults = 1.0
	cohort.biomass = species.biomass
	cohort.strain = Ecology.Recruits.Registry.variety(species, key)
	cohort.seed_strain = cohort.strain
	cell.residents[species.id] = cohort
	cell.last_day = 365
	var saved: bool = ecology._save_cell(key)
	var reopened := Ecology.new(seed_value, folder, true)
	var good: bool = saved and reopened._load_cell(key)
	if good:
		var copy: Ecology.Population.Cell = reopened.population.cells[key]
		var genome: Ecology.Population.Genome = reopened.population.catalog.by_id[species.id]
		good = copy.last_day == 365 and copy.residents.has(species.id) and copy.soil.biome == 11 \
				and copy.residents[species.id].strain == cohort.strain and copy.residents[species.id].seed_strain == cohort.seed_strain \
				and genome.visual.signature == species.visual.signature and genome.visual.form == species.visual.form
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	if not good:
		printerr("Recarga regional da variedade rara na seed ", seed_value)
	return good


func _check_seasonal_cover() -> bool:
	var ecology := Ecology.new(28491)
	var key := Vector2i.ZERO
	ecology.move(Soil.center(key))
	var soil := Soil.new()
	ecology.population.add_cell(key, soil, false)
	var cell: Ecology.Population.Cell = ecology.population.cells[key]
	cell.last_day = 90
	var book: Ecology.Population.Catalog = ecology.population.catalog
	var tree: int = book.species[0].id
	for plant: Ecology.Population.Genome in book.species:
		if plant.functional_type == Ecology.Population.Genome.Type.TREE:
			tree = plant.id
			break
	var cohort := Ecology.Population.Cohort.new()
	cohort.adults = 1.4
	cell.residents[tree] = cohort
	var high: float = ecology.visual_state()[key][Scatter.Kind.TREE].x
	cohort.adults = 0.2
	var low: float = ecology.visual_state()[key][Scatter.Kind.TREE].x
	var flowers: float = ecology.visual_state()[key][Scatter.Kind.FLOWER].x
	var plot_flowers: float = Ecology.Preview.cell_state(book, cell)[Scatter.Kind.FLOWER].x
	soil.inundated = true
	cell.last_day = 1
	var submerged: float = ecology.visual_state()[key][Scatter.Kind.TREE].x
	var weather := ClimateGrid.Weather.new()
	weather.moisture = 0.55
	weather.annual = 0.10
	var spring: Color = Phenology.canopy_tint(weather)
	weather.annual = 0.61
	var fall: Color = Phenology.canopy_tint(weather)
	weather.annual = 0.87
	var winter: Color = Phenology.canopy_tint(weather)
	weather.moisture = 0.15
	var drought: Color = Phenology.canopy_tint(weather)
	var good: bool = high > low and low >= 0.85 and high - low < 0.12 and is_equal_approx(flowers, 0.84)
	good = good and submerged == 0.0 and plot_flowers == 0.0
	good = good and spring.g > fall.g and fall.r > spring.r and winter.b > fall.b and drought.b < winter.b
	print("Cobertura sazonal | árvores %.1f%% → %.1f%% · flores nativas %.1f%% · inundado %.1f%%" % [
			high * 100.0, low * 100.0, flowers * 100.0, submerged * 100.0])
	if not good:
		printerr("Cobertura de flora ou diferenciação da paleta sazonal fora dos limites.")
	return good


func _check_unloaded_seed_delivery(folder: String) -> bool:
	var key := Vector2i(49, 51)
	var ecology := Ecology.new(28491, folder)
	var species: int = ecology.population.catalog.species[0].id
	ecology.move(Soil.center(Vector2i.ZERO), func(destination: Vector2i) -> bool: return destination == key)
	var arrivals: Dictionary[Vector2i, Dictionary] = {}
	ecology.population._deposit(arrivals, key, species, 1.0)
	ecology.population._deposit(arrivals, key + Vector2i.ONE, species, 1.0)
	if arrivals.size() != 1 or not arrivals.has(key):
		return false
	ecology._queue_seeds(key, 4, arrivals[key])
	ecology.flush()
	var good: bool = not ecology.population.cells.has(key) and not ecology._pending_seed.has(key)
	ecology = Ecology.new(28491, folder)
	ecology._queue_seeds(key, 4, {species: 2.0})
	ecology.flush()
	ecology = Ecology.new(28491, folder)
	if ecology._load_cell(key):
		return false
	good = good and is_equal_approx(float(ecology._pending_seed.get(key, {}).get(4, {}).get(species, -1)), 3.0)
	var soil := Soil.new()
	soil.space = 1.0
	ecology.population.add_cell(key, soil, false)
	var cell: Ecology.Population.Cell = ecology.population.cells[key]
	cell.residents[species] = Ecology.Population.Cohort.new()
	ecology._receive_seeds(key, 4)
	ecology._receive_seeds(key, 4)
	cell.last_day = 4
	var cohort: Ecology.Population.Cohort = cell.residents.get(species)
	good = good and cohort != null and is_equal_approx(cohort.seeds, 3.0)
	ecology.flush()
	ecology = Ecology.new(28491, folder)
	ecology._queue_seeds(key, 5, {species: 0.5})
	ecology.flush()
	ecology = Ecology.new(28491, folder)
	if not ecology._load_cell(key):
		return false
	ecology._receive_seeds(key, 5)
	ecology._receive_seeds(key, 5)
	return good and is_equal_approx(ecology.population.cells[key].residents[species].seeds, 3.5)


func _check_long_evolution() -> int:
	var failures: int = 0
	for seed: int in LONG_SEEDS:
		var settings := Settings.new()
		settings.world_seed = seed
		_field = Field.new(settings)
		var ecology := Ecology.new(seed)
		var atmosphere := ClimateGrid.new(settings)
		ecology.weather_for_cell = func(point: Vector2, soil: Soil, day: int, _days: int) -> ClimateGrid.Weather:
			return atmosphere.sample(point, day * 1440 + 900, soil.altitude, soil.shade, soil.bank_influence)
		ecology.radius = Ecology.NEAR_RADIUS
		ecology.move(Soil.center(Vector2i(-3, -1)))
		for day: int in [360, 3600, 36000]:
			var min_day: int = 0
			for frame: int in range(5600):
				ecology.update(day, 1.0, _soil)
				if ecology.population.cells.size() != 9:
					continue
				min_day = day
				for cell: Ecology.Population.Cell in ecology.population.cells.values():
					min_day = mini(min_day, cell.last_day)
				if min_day == day:
					break
			var valid: bool = min_day == day and ecology.recruits().size() <= 9
			for cell: Ecology.Population.Cell in ecology.population.cells.values():
				valid = valid and cell.soil.water >= 0.0 and cell.soil.water <= 1.0
				for cohort: Ecology.Population.Cohort in cell.residents.values():
					for quantity: float in [cohort.juveniles, cohort.adults, cohort.old, cohort.seeds, cohort.biomass]:
						valid = valid and is_finite(quantity) and quantity >= 0.0
			if not valid:
				failures += 1
				printerr("Ecologia do mundo fora dos limites na seed %d, dia %d (alcançou %d)." % [seed, day, min_day])
	return failures


func _check_new_position(ecology: Ecology, key: Vector2i) -> bool:
	var cell := Ecology.Population.Cell.new()
	cell.soil = _soil(key)
	cell.last_day = 37
	var seedling := Ecology.Population.Cohort.new()
	seedling.juveniles = 1.0
	var book: Ecology.Population.Catalog = ecology.population.catalog
	cell.residents[book.species[0].id] = seedling
	if Ecology.Recruits.select_candidate(key, cell, book) != null:
		return false
	cell.germinated = 1.0
	if Ecology.Recruits.select_candidate(key, cell, book) != null:
		return false
	seedling.last_germination = cell.last_day
	var first: Ecology.Recruits.Recruit = Ecology.Recruits.select_candidate(key, cell, book)
	if first == null:
		return false
	cell.representative_species = first.species.id
	cell.representative_birth = first.born
	cell.last_day += 30
	var repeated: Ecology.Recruits.Recruit = Ecology.Recruits.select_candidate(key, cell, book)
	return (first != null and repeated != null and first.point == repeated.point
			and first.species.id == repeated.species.id and repeated.age_fraction > first.age_fraction
			and Vector2i((first.point / Soil.CELL_METERS).floor()) == key)
