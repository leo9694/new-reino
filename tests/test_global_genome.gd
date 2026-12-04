extends SceneTree

const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const State = preload("res://procedural/flora/flora_state.gd")
const Population = preload("res://procedural/flora/flora_population.gd")
const Habitat = preload("res://procedural/flora/habitat_suitability.gd")
const Genome = Catalog.Genome
const Registry = Catalog.Registry
const Seed = Catalog.Seed
const Soil = Population.Soil
const SEEDS := [3, 19, 28491, 63827, 930758057]
var _failed: int


func _initialize() -> void:
	var scale_only: bool = OS.get_cmdline_user_args().has("--scale-only")
	if not scale_only:
		for seed_value: int in SEEDS:
			_world(seed_value)
	_habitat_matrix()
	for size: int in [200, 500, 1000, 2400, 5000, 10000]:
		_scale(size)
	if scale_only:
		print("Escalabilidade genética: %d falhas." % _failed)
	else:
		print("Genética global: %d seeds, %d falhas." % [SEEDS.size(), _failed])
	quit(int(_failed > 0))


func _habitat_matrix() -> void:
	var book := Catalog.new(28491)
	var profiles := {
		"floresta tropical": Vector4(0.78, 0.92, 0.08, 18.0),
		"floresta temperada": Vector4(0.45, 0.74, 0.12, 22.0),
		"floresta baixa": Vector4(0.49, 0.67, 0.17, 10.0),
		"coníferas": Vector4(0.27, 0.68, 0.08, 48.0),
		"savana": Vector4(0.72, 0.43, 0.63, 20.0),
		"pradaria": Vector4(0.54, 0.57, 0.38, 21.0),
		"deserto": Vector4(0.83, 0.22, 0.97, 30.0),
		"pântano": Vector4(0.62, 0.91, 0.09, -4.0),
		"tundra": Vector4(0.11, 0.44, 0.28, 60.0),
		"montanhas": Vector4(0.30, 0.56, 0.30, 135.0),
		"litoral": Vector4(0.52, 0.67, 0.37, 2.0),
		"floresta fantástica": Vector4(0.56, 0.80, 0.04, 20.0),
	}
	for title: String in profiles:
		var environment: Vector4 = profiles[title]
		var soil: Soil = _sample(environment.z)
		soil.temperature = environment.x
		soil.humidity = environment.y
		soil.altitude = environment.w
		soil.inundated = title == "pântano"
		soil.depth_m = 0.50 if soil.inundated else 0.0
		soil.activate(Soil.center(Vector2i.ZERO), book.world_seed)
		var candidates: Array = book.registry.candidates(soil.temperature, soil.desert, soil.inundated)
		var compatible: int
		for plant: Genome in book.species:
			var fit: float = Habitat.score(plant, soil, true)
			if fit >= 0.25:
				_check(plant in candidates and book.by_id[plant.id] == plant, "perfil sintético conserva espécie elegível")
				compatible += 1
		print("Perfil sintético %s · candidatas %d · compatíveis %d" % [title, candidates.size(), compatible])


func _world(seed_value: int) -> void:
	var book := Catalog.new(seed_value)
	var repeat := Catalog.new(seed_value)
	_check(book.species.size() == 200 and book.by_id.size() == 200, "200 definições únicas")
	var origin_counts: Array = [Catalog.FOREST, Catalog.DESERT]
	for biome: int in range(2):
		for type: int in range(Genome.TYPES.size()):
			for ordinal: int in range(origin_counts[biome][type]):
				var prefix: int = Seed.derive(seed_value, "flora_species", Vector2i(biome, 0), Seed.FLORA_VERSION)
				var id: int = (prefix << 24) | ((biome * Genome.TYPES.size() + type) << 16) | ordinal
				_check(book.by_id.has(id), "SpeciesID legado")
	var shared: int
	var omitted: int
	var soil := _sample(0.0)
	for plant: Genome in book.species:
		_check(plant.ancestry == repeat.by_id[plant.id].ancestry and plant.genus_id == repeat.by_id[plant.id].genus_id,
				"herança determinística")
		var region := Vector2i(-13, 91)
		_check(Seed.derive_at(plant.founder_range_key, region) == Seed.derive(plant.id, "flora_range", region, Seed.FLORA_VERSION),
				"índice conserva a raridade por coordenada")
		_check(plant in book.registry.by_genus[plant.genus_id], "gênero referencia o genoma")
		if plant.biome_affinities[1 - plant.biome] > 0.0:
			shared += 1
			_check(plant in book.registry.by_biome[1 - plant.biome], "biomas compartilham a mesma definição")
		if plant.functional_type == Genome.Type.SUCCULENT:
			_check(plant.biome_affinities[0] == 0.0, "suculenta especialista")
		for aridity: float in [0.0, 0.19, 0.39, 0.61, 0.82, 1.0]:
			soil.desert = aridity
			soil.inundated = plant.functional_type == Genome.Type.AQUATIC
			soil.depth_m = 0.6 if soil.inundated else 0.0
			for temperature: float in [0.19, 0.38, 0.60, 0.82]:
				soil.temperature = temperature
				if Habitat.score(plant, soil, true, true) >= 0.25:
					omitted += int(plant not in book.registry.candidates(temperature, aridity, soil.inundated))
	_check(omitted == 0, "índice conserva todos os fundadores elegíveis")
	_check(shared > 0, "catálogo oferece compartilhamento compatível")
	_inherit(book)
	_ecology(book)
	print("Seed %d · %d famílias · %d gêneros · %d espécies compartilhadas" % [
			seed_value, book.registry.family_traits.size(), book.registry.by_genus.size(), shared])


func _inherit(book: Catalog) -> void:
	var plant: Genome = book.species[0]
	var plot := Population.new(book)
	var key := Vector2i(2, 3)
	var soil: Soil = _sample(0.0)
	soil.temperature = plant.temperature.x
	soil.altitude = plant.altitude_m.x
	soil.activate(Soil.center(key), book.world_seed)
	plot.add_cell(key, soil, false)
	plot.accept_seeds(key, {plant.id: Vector2(0.0, 2.0)})
	var cohort: Population.Cohort = plot.cells[key].residents.get(plant.id)
	_check(cohort != null and cohort.seed_strain == 1.0 and is_equal_approx(cohort.seeds, 2.0), "variedade chega com sementes")
	plot.step(7)
	_check(cohort != null and cohort.strain == 1, "germinação herda a variedade")
	var data: Dictionary = State.snapshot(plot, key)
	var loaded: Population = State.restore(book, data)
	_check(loaded != null and loaded.cells[key].residents[plant.id].strain == 1, "save mantém variedade")
	data.cells[0][5][0].resize(4)
	loaded = State.restore(book, data)
	_check(loaded != null and loaded.cells[key].residents[plant.id].strain == -1, "leitura da coorte legada")
	_check(Registry.individual_id(plant, key, 7, 2) == Registry.individual_id(plant, key, 7, 2)
			and Registry.individual_id(plant, key, 7, 2) != Registry.individual_id(plant, key, 7, 3), "identidade individual")


func _ecology(book: Catalog) -> void:
	var plot := Population.new(book)
	for x: int in range(3):
		var key := Vector2i(x, 0)
		var soil: Soil = _sample(float(x) * 0.5)
		soil.activate(Soil.center(key), book.world_seed)
		plot.add_cell(key, soil)
	for years: int in [1, 10, 100]:
		while plot.day < years * 365:
			plot.advance_toward(years * 365, 0.68 + 0.30 * cos(plot.day * TAU / 365.0), 30)
		var biomass: float
		var count: int
		for cell: Population.Cell in plot.cells.values():
			_check(cell.soil.bucket.liquid.is_finite() and cell.soil.bucket.minerals.is_finite(), "reservatórios finitos")
			for id: int in cell.residents:
				var resident: Population.Cohort = cell.residents[id]
				_check(book.by_id.has(id) and resident.strain in [-1, 0, 1] and resident.count() >= 0.0
						and resident.seeds <= 6.0001 and resident.biomass >= 0.0
						and Population.ResourceProfile.sum(resident.tissues) <= resident.biomass + 0.00001,
						"população e estoque limitados")
				biomass += resident.biomass
				count += 1
		_check(biomass < 1000.0, "sem crescimento ilimitado")
		_check(State.restore(book, State.snapshot(plot, Vector2i.ZERO)) != null, "snapshot ecológico após avanço")
		print("  %d ano(s) · %d coortes · %.3f kg/m² somados" % [years, count, biomass])


func _scale(size: int) -> void:
	var book := Catalog.new(28491, [], [])
	book.registry.maximum_species = size
	var memory: int = OS.get_static_memory_usage()
	var started: int = Time.get_ticks_usec()
	for index: int in range(size):
		var plant: Genome = book._genome(index % 2, (index >> 1) % 10, floori(index / 20.0), index % 5)
		plant.id = book.registry.species_id(index)
		if book.registry.register(plant):
			book.species.append(plant)
	var create: int = Time.get_ticks_usec() - started
	memory = OS.get_static_memory_usage() - memory
	_check(book.by_id.size() == size, "catálogo sintético completo")
	started = Time.get_ticks_usec()
	var hits: int
	for index: int in range(2048):
		var plant: Genome = book.by_id[book.species[index % size].id]
		hits += book.registry.candidates(float(index % 8) / 8.0, float(index % 16) / 16.0,
				plant.functional_type == Genome.Type.AQUATIC).size()
	var query: float = (Time.get_ticks_usec() - started) / 2048.0
	var regional := Population.new(book)
	var local_soil: Soil = _sample(0.5)
	local_soil.activate(Soil.center(Vector2i.ZERO), book.world_seed)
	var cold: int = Time.get_ticks_usec()
	for index: int in range(32):
		regional._founders(Vector2i(index, 0), local_soil)
	var cold_usec: float = (Time.get_ticks_usec() - cold) / 32.0
	var warm: int = Time.get_ticks_usec()
	for index: int in range(128):
		regional._founders(Vector2i(index % 32, 0), local_soil)
	var warm_usec: float = (Time.get_ticks_usec() - warm) / 128.0
	var step_costs: Array[int] = []
	for diversity: int in [4, 24]:
		var plot := Population.new(book)
		var soil: Soil = _sample(0.0)
		soil.activate(Soil.center(Vector2i.ZERO), book.world_seed)
		plot.add_cell(Vector2i.ZERO, soil, false)
		var cell: Population.Cell = plot.cells[Vector2i.ZERO]
		for index: int in range(diversity):
			var cohort := Population.Cohort.new()
			cohort.adults = 1.0
			cohort.biomass = 0.75
			cell.residents[book.species[index].id] = cohort
		started = Time.get_ticks_usec()
		for iteration: int in range(32):
			plot.step(1)
		step_costs.append(roundi((Time.get_ticks_usec() - started) / 32.0))
	print("Escala %d · criação %.2f ms · memória +%.2f MiB · consulta %.2f µs · candidatos %.1f · seleção fria/quente %.1f/%.1f µs · 4/24 coortes %d/%d µs" % [
			size, create / 1000.0, memory / 1048576.0, query, hits / 2048.0, cold_usec, warm_usec, step_costs[0], step_costs[1]])


func _sample(aridity: float) -> Soil:
	var soil := Soil.new()
	soil.desert = aridity
	soil.water = lerpf(0.65, 0.28, aridity)
	soil.humidity = lerpf(0.78, 0.24, aridity)
	soil.temperature = lerpf(0.48, 0.70, aridity)
	soil.slope = 0.03
	soil.altitude = 15.0
	return soil


func _check(condition: bool, note: String) -> void:
	if not condition:
		_failed += 1
		push_error(note)
