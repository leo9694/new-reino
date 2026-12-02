extends SceneTree

const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const Genome = preload("res://procedural/flora/plant_genome.gd")
const Habitat = preload("res://procedural/flora/habitat_suitability.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Population = preload("res://procedural/flora/flora_population.gd")
const State = preload("res://procedural/flora/flora_state.gd")
const Life = preload("res://procedural/flora/plant_lifecycle.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Hydrology = preload("res://procedural/hydrology/hydrology_manager.gd")

const SEEDS := [0, 1, -42, 28491, 2147483647]
const SCENARIOS := ["normal", "seca", "excesso de água", "solo pobre", "competição",
		"clareira", "margem de rio", "deserto isolado", "deserto com rio"]
const YEARS := [1, 10, 100]
var _failures: int


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	var totals := PackedFloat64Array()
	totals.resize(SCENARIOS.size() * YEARS.size())
	var biomass := PackedFloat64Array()
	biomass.resize(totals.size())
	var diversity := PackedInt32Array()
	diversity.resize(totals.size())
	for seed_value: int in SEEDS:
		var book := Catalog.new(seed_value)
		_catalog(book)
		for scenario: int in range(SCENARIOS.size()):
			var ecosystem: Population = _scenario(book, scenario)
			var water: float = [1.0, 0.15, 2.4, 1.0, 1.0, 1.0, 1.05, 0.66, 0.86][scenario]
			for horizon: int in range(YEARS.size()):
				var until: int = YEARS[horizon] * 365
				var stride: int = [7, 30, 30][horizon]
				while ecosystem.day < until:
					ecosystem.step(mini(stride, until - ecosystem.day), water)
				var index: int = scenario * YEARS.size() + horizon
				var species: int = _audit(ecosystem, SCENARIOS[scenario])
				diversity[index] += species
				for cell: Population.Cell in ecosystem.cells.values():
					for cohort: Population.Cohort in cell.residents.values():
						totals[index] += cohort.count()
						biomass[index] += cohort.biomass
		_determinism(book)
		_abundance(book)
		_persistence(book)
	_lifecycle()
	_environment()
	for scenario: int in range(SCENARIOS.size()):
		var result: Array[String] = []
		for horizon: int in range(YEARS.size()):
			var index: int = scenario * YEARS.size() + horizon
			result.append("%d anos %.1f indivíduos, %.1f espécies, %.2f biomassa" % [
					YEARS[horizon], totals[index] / SEEDS.size(), float(diversity[index]) / SEEDS.size(), biomass[index] / SEEDS.size()])
		print("%s | %s" % [SCENARIOS[scenario], " | ".join(result)])
	_check(totals[2] > 5.0 and diversity[2] > 8 and diversity[5] < diversity[2] and biomass[5] < biomass[2], "diversidade e resposta à seca ao fim de 100 anos")
	_check(totals[5 * YEARS.size() + 1] > 0.0, "clareiras mantêm fontes de sementes")
	print("Simulador headless | %d cenários, %d ms" % [SCENARIOS.size() * SEEDS.size(), Time.get_ticks_msec() - started])
	print("Flora: %d seeds, %d falhas." % [SEEDS.size(), _failures])
	quit(1 if _failures else 0)


func _catalog(book: Catalog) -> void:
	var copy := Catalog.new(book.world_seed)
	_check(book.species.size() == 200 and book.by_id.size() == 200, "exatamente 200 ids únicos")
	for biome: int in range(2):
		var counts := PackedInt32Array()
		counts.resize(Genome.TYPES.size())
		var ranks := PackedInt32Array()
		ranks.resize(Genome.RARITIES.size())
		for genome: Genome in book.species:
			var other: Genome = copy.by_id.get(genome.id)
			_check(other != null and other.name == genome.name and other.temperature == genome.temperature
					and other.branching == genome.branching, "genoma estável")
			if genome.biome == biome:
				counts[genome.functional_type] += 1
				ranks[genome.rarity] += 1
		_check(counts == PackedInt32Array(Catalog.FOREST if biome == 0 else Catalog.DESERT), "quantidade por família")
		_check(ranks == PackedInt32Array(Catalog.QUOTAS), "quantidade por raridade")


func _scenario(book: Catalog, scenario: int, reverse: bool = false) -> Population:
	var simulation := Population.new(book)
	var positions: Array[Vector2i] = [Vector2i(-1, 0), Vector2i.ZERO, Vector2i.RIGHT, Vector2i(2, 0)]
	if reverse:
		positions.reverse()
	for position: Vector2i in positions:
		var soil := Soil.new()
		soil.desert = 0.94 if scenario >= 7 else 0.08
		soil.temperature = 0.68 if scenario >= 7 else 0.47
		soil.humidity = 0.28 if scenario >= 7 else 0.72
		soil.bank_influence = 0.84 if scenario in [6, 8] else 0.0
		soil.fertility = 0.10 if scenario == 3 else (0.40 if scenario >= 7 else 0.72)
		soil.nutrients = soil.fertility
		soil.water = 0.43 if scenario >= 7 else 0.62
		if scenario in [2, 6, 8] and position.x == 2:
			soil.depth_m = 0.55
			soil.inundated = true
		simulation.add_cell(position, soil, not (scenario == 5 and position == Vector2i.ZERO))
		if scenario == 4:
			for cohort: Population.Cohort in simulation.cells[position].residents.values():
				cohort.adults *= 4.0
				cohort.biomass *= 4.0
			simulation._update_cover(simulation.cells[position])
	return simulation


func _audit(simulation: Population, label: String) -> int:
	var present: Dictionary[int, bool] = {}
	for cell: Population.Cell in simulation.cells.values():
		for value: float in [cell.soil.water, cell.soil.nutrients, cell.soil.organic, cell.soil.cover, cell.soil.shade, cell.soil.space]:
			_check(is_finite(value) and value >= 0.0 and value <= 1.0, "recursos normalizados " + label)
		_check(cell.soil.water <= cell.soil.retention and cell.pressure < 8.0, "limites de suporte " + label)
		for id: int in cell.residents:
			var cohort: Population.Cohort = cell.residents[id]
			for value: float in [cohort.juveniles, cohort.adults, cohort.old, cohort.seeds, cohort.biomass]:
				_check(is_finite(value) and value >= 0.0, "estado populacional " + label)
			var species: Genome = simulation.catalog.by_id[id]
			_check(cell.soil.inundated == (species.functional_type == Genome.Type.AQUATIC), "espécie em substrato incompatível")
			if cohort.count() > 0.12:
				present[id] = true
	return present.size()


func _determinism(book: Catalog) -> void:
	var first: Population = _scenario(book, 5)
	var second: Population = _scenario(book, 5, true)
	for month: int in range(24):
		first.step(30)
		second.step(30)
	for key: Vector2i in first.cells:
		var a: Population.Cell = first.cells[key]
		var b: Population.Cell = second.cells[key]
		_check(a.residents.size() == b.residents.size() and a.soil.water == b.soil.water, "ordem de carregamento")
		for id: int in a.residents:
			var x: Population.Cohort = a.residents[id]
			var y: Population.Cohort = b.residents.get(id)
			_check(y != null and x.count() == y.count() and x.seeds == y.seeds, "determinismo de eventos")


func _abundance(book: Catalog) -> void:
	var experiment: Population = _scenario(book, 0)
	experiment.abundance = 1.0
	for month: int in range(1200 if book.world_seed == 28491 else 120):
		experiment.step(30)
	_audit(experiment, "cobertura potencial de longo prazo")
	for enriched: Population.Cell in experiment.cells.values():
		_check(enriched.soil.cover <= 1.0 and enriched.pressure < 8.0, "cobertura experimental respeita recursos")
	_check(book.species.size() == 200, "abundância preserva o catálogo")


func _persistence(book: Catalog) -> void:
	var plot: Population = _scenario(book, 6)
	plot.abundance = 0.71
	while plot.day < 365:
		plot.advance_toward(365, 0.85, 7)
	var block: Dictionary = State.snapshot(plot, Vector2i.ZERO)
	var path: String = "user://flora_audit_%d_%d.dat" % [OS.get_process_id(), book.world_seed]
	_check(State.save(path, block) == OK, "gravação do experimento")
	var decoded: Dictionary = State.load_snapshot(path)
	var restored: Population = State.restore(book, decoded)
	_check(restored != null, "restauração de snapshot")
	if restored == null:
		return
	_check(State.snapshot(restored, Vector2i.ZERO) == block, "snapshot exato e IDs preservados")
	while plot.day < 1000:
		plot.advance_toward(1000, 1.0, 30)
		restored.advance_toward(1000, 1.0, 30)
	_check(State.snapshot(plot, Vector2i.ZERO) == State.snapshot(restored, Vector2i.ZERO), "retomada determinística em LOD mensal")
	var updated: Dictionary = State.snapshot(restored, Vector2i.ZERO)
	_check(State.save(path, updated) == OK and State.load_snapshot(path) == updated, "substituição do snapshot no disco")
	DirAccess.remove_absolute(path)
	decoded["format"] = -1
	_check(State.restore(book, decoded) == null, "versão incompatível recusada")


func _lifecycle() -> void:
	var species: Genome = Catalog.new(28491).species[0]
	var plant := Life.new()
	plant.advance(species, 0.0, 0.0, 60)
	_check(plant.stage == Life.Stage.SEED and plant.development_days == 0.0, "dormência em solo hostil")
	plant.advance(species, 0.8, 0.7, 6)
	_check(plant.stage == Life.Stage.GERMINATION, "germinação")
	plant.advance(species, 0.8, 0.7, species.maturity_days)
	_check(plant.stage == Life.Stage.ADULT and plant.reproductive, "maturidade e reprodução")
	plant.advance(species, 0.0, 0.0, 600)
	_check(plant.stage == Life.Stage.DEAD, "mortalidade por estresse")
	plant.advance(species, 0.0, 0.0, 60)
	_check(plant.stage == Life.Stage.DECOMPOSITION, "decomposição")


func _environment() -> void:
	var settings := Settings.new()
	var field := Field.new(settings)
	var hydro := Hydrology.new()
	hydro.configure(settings)
	var patch = hydro.patch_for_chunk(Vector2i(-2, 12))
	var soil: Soil = Soil.sample(field, Vector2i(-4, 24), patch)
	_check(is_finite(soil.altitude) and soil.water <= soil.retention and soil.nutrients > 0.0, "amostra da hidrologia real")
	hydro.close()


func _check(value: bool, message: String) -> void:
	if not value:
		_failures += 1
		if _failures <= 20:
			printerr(message)
