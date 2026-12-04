extends SceneTree

const Ecology = preload("res://procedural/flora/world_ecology.gd")
const Soil = Ecology.Soil
const Population = Ecology.Population
const Seeds := [3, 19, 28491, 63827, 930758057]
const CENTER := Vector2i.ZERO
const NPK_TOLERANCE: float = 0.04
const WATER_TOLERANCE: float = 0.002
var _failures: int


func _initialize() -> void:
	_corrupted_save()
	for seed_value: int in Seeds:
		var catalog := Population.Catalog.new(seed_value)
		var plant: Population.Genome
		for candidate: Population.Genome in catalog.species:
			if candidate.functional_type == Population.Genome.Type.GRASS and candidate.biome == 0:
				plant = candidate
				break
		_seed_transit(seed_value, plant)
		_harvest_tiny_pool(seed_value, catalog, plant)
		_depth_limit(seed_value, plant)
		_consumption(seed_value, catalog, plant)
		_connected_basins(seed_value, catalog, plant)
	print("Ecologia integrada: %d seeds, %d falhas." % [Seeds.size(), _failures])
	quit(int(_failures > 0))


func _corrupted_save() -> void:
	var folder: String = "user://stability2_corrupt_%d" % OS.get_process_id()
	var world := Ecology.new(Seeds[0], folder)
	var path: String = folder.path_join("0_0.dat")
	Ecology.State.save(path, {"format": 999, "payload": "registro incompatível"})
	var damaged: PackedByteArray = FileAccess.get_file_as_bytes(path)
	world.move(Soil.center(CENTER), func(key: Vector2i) -> bool: return key == CENTER)
	world.update(1, 1.0, func(_key: Vector2i) -> Soil: return Soil.new())
	_check(not world.population.cells.has(CENTER) and world.unreadable_count() == 1
			and FileAccess.get_file_as_bytes(path) == damaged,
			Seeds[0], "registro ilegível preservado para recuperação")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)


func _seed_transit(seed_value: int, plant: Population.Genome) -> void:
	var holder: String = "user://stability2_transit_%d_%d" % [OS.get_process_id(), seed_value]
	var source := Ecology.new(seed_value, holder)
	source.integrated_resources = true
	for day: int in range(32, 0, -1):
		source._queue_seeds(CENTER, day, {plant.id: Vector2(2.0, 6.0)})
	_check(source._pending_seed[CENTER].size() <= Ecology.MAX_SEED_DAYS, seed_value, "fila por data limitada")
	source.flush()
	var target := Ecology.new(seed_value, holder)
	target.integrated_resources = true
	_check(not target._load_cell(CENTER), seed_value, "remessa persistida sem fundadores fictícios")
	var soil: Soil = _soil(seed_value, CENTER, plant, 0.50)
	target.population.add_cell(CENTER, soil, false)
	var before: float = soil.bucket.litter.x + soil.bucket.litter.y
	target._receive_seeds(CENTER, 32)
	target._receive_seeds(CENTER, 32)
	var cohort: Population.Cohort = target.population.cells[CENTER].residents.get(plant.id)
	var seeds: float = cohort.seeds if cohort != null else 0.0
	var accounted: float = seeds * Population.SEED_MASS + soil.bucket.litter.x + soil.bucket.litter.y - before
	_check(absf(accounted - 32.0 * 8.0 * Population.SEED_MASS) < 0.00002, seed_value, "conservação da remessa e do excedente")
	_check(cohort != null and is_equal_approx(cohort.seed_strain, 0.75), seed_value, "identidade da remessa")
	for file: String in DirAccess.get_files_at(holder):
		DirAccess.remove_absolute(holder.path_join(file))
	DirAccess.remove_absolute(holder)


func _harvest_tiny_pool(seed_value: int, catalog: Population.Catalog, plant: Population.Genome) -> void:
	var plot := Population.new(catalog)
	var soil: Soil = _soil(seed_value, CENTER, plant, 0.5)
	plot.add_cell(CENTER, soil, false)
	soil.bucket.litter = Vector2(0.000001, 0.000001)
	var cell: Population.Cell = plot.cells[CENTER]
	var first: float = Ecology.Resources.harvest(cell, plot, Ecology.Resources.Kind.ORGANIC, 1.0)
	var second: float = Ecology.Resources.harvest(cell, plot, Ecology.Resources.Kind.ORGANIC, 1.0)
	_check(absf(first - 0.000002) < 0.000000001 and second == 0.0, seed_value, "retiradas sucessivas de matéria orgânica")


func _depth_limit(seed_value: int, plant: Population.Genome) -> void:
	var soil: Soil = _soil(seed_value, CENTER, plant, 0.5)
	var bucket: Soil.Bucket = soil.bucket
	bucket.minerals = Vector3.ZERO
	var reserve: Vector3 = bucket.deep_minerals
	var shallow: float = bucket.uptake(10.0, 0.0)
	var deep: float = bucket.uptake(10.0, 0.75)
	_check(shallow == 0.0 and deep > 0.0 and bucket.deep_minerals.distance_to(
			reserve - Soil.Bucket.NPK * deep) < 0.00001, seed_value, "profundidade limita acesso a NPK")


func _consumption(seed_value: int, catalog: Population.Catalog, plant: Population.Genome) -> void:
	var start := Population.new(catalog)
	start.add_cell(CENTER, _soil(seed_value, CENTER, plant, 0.83), false)
	var founder := Population.Cohort.new()
	founder.adults = 3.0
	founder.biomass = 0.70
	founder.seeds = 1.0
	start.cells[CENTER].residents[plant.id] = founder
	var snapshot: Dictionary = Ecology.State.snapshot(start, CENTER)
	var totals: Array[float] = []
	for fraction: float in [0.04, 1.0]:
		var world := Ecology.new(seed_value)
		world.population = Ecology.State.restore(catalog, snapshot)
		var before: Vector3 = _nutrients(world.population)
		var collected: float = 0.0
		for week: int in range(16):
			world.population.step(7, 3.5)
			var stock: float = world.query_resource(CENTER, Ecology.Resources.Kind.GRASS, plant.id)
			collected += world.consume_resource(CENTER, Ecology.Resources.Kind.GRASS, stock * fraction, plant.id)
		var remaining: float = world.query_resource(CENTER, Ecology.Resources.Kind.GRASS, plant.id)
		var total: Vector3 = _nutrients(world.population) + Soil.Bucket.NPK * collected
		_check(collected > 0.0 and before.distance_to(total) < NPK_TOLERANCE, seed_value, "coleta exporta NPK uma vez")
		for week: int in range(4):
			world.population.step(7, 3.5)
		var regenerated: float = world.query_resource(CENTER, Ecology.Resources.Kind.GRASS, plant.id)
		print("Consumo seed %d · retirada %.0f%% · coletado %.3f · restante %.3f · após quatro semanas %.3f kg/m²" % [
			seed_value, fraction * 100.0, collected, remaining, regenerated])
		totals.append(remaining)
	_check(totals[0] > totals[1], seed_value, "coleta moderada preserva estoque em uso repetido")


func _connected_basins(seed_value: int, catalog: Population.Catalog, plant: Population.Genome) -> void:
	var plot := Population.new(catalog)
	for x: int in range(3):
		var key := Vector2i(x, 0)
		var soil: Soil = _soil(seed_value, key, plant, 0.35 + x * 0.20)
		plot.add_cell(key, soil, false)
	var founder := Population.Cohort.new()
	founder.adults = 3.0
	founder.biomass = 0.70
	founder.seeds = 1.0
	plot.cells[CENTER].residents[plant.id] = founder
	var start: Vector3 = _nutrients(plot)
	var first: Soil.Bucket = plot.cells[CENTER].soil.bucket
	var initial_water: float = first.liquid.x + first.liquid.y
	var weather := Soil.Weather.new()
	weather.temperature = 25.0
	weather.evaporation = 0.9
	weather.rain = 1.1
	weather.rain_mean = 1.1
	for cell: Population.Cell in plot.cells.values():
		cell.soil.current_weather = weather
	for iteration: int in range(8):
		plot.step(7)
	var wet: float = first.hydration()
	weather.rain = 0.0
	weather.rain_mean = 0.0
	weather.evaporation = 2.4
	for iteration: int in range(16):
		plot.step(7)
	var dry: float = first.hydration()
	weather.rain = 1.1
	weather.rain_mean = 1.1
	weather.evaporation = 0.9
	for iteration: int in range(8):
		plot.step(7)
	var recovery: float = first.hydration()
	_check(wet > dry and recovery > dry, seed_value, "chuva, seca e recuperação em células conectadas")
	for cell: Population.Cell in plot.cells.values():
		cell.soil.current_weather = null
	var immigrant: bool = plot.cells[Vector2i.RIGHT].residents.has(plant.id)
	var horizons: Array[int] = [1, 10, 100]
	if OS.get_cmdline_user_args().has("--long-stability"):
		horizons.append_array([500, 1000])
	for years: int in horizons:
		while plot.day < years * 360:
			var rain: float = 1.45 + 0.60 * cos(plot.day * TAU / 360.0)
			plot.advance_toward(years * 360, rain, 30)
		immigrant = immigrant or plot.cells[Vector2i.RIGHT].residents.has(plant.id)
		var water: float = first.liquid.x + first.liquid.y + first.evaporation + first.transpiration + first.water_export
		var nutrients: Vector3 = _nutrients(plot)
		_check(absf(water - initial_water - first.water_input) < WATER_TOLERANCE, seed_value, "água acumulada")
		_check(nutrients.is_finite() and nutrients.distance_to(start) < NPK_TOLERANCE, seed_value, "NPK entre células e coortes")
		if years == horizons.back():
			print("Integração seed %d · %d anos · coortes %d/%d/%d · migração %s · erro NPK %.5f · erro água %.7f" % [
				seed_value, years, plot.cells[CENTER].residents.size(), plot.cells[Vector2i.RIGHT].residents.size(),
				plot.cells[Vector2i.RIGHT * 2].residents.size(), immigrant, nutrients.distance_to(start),
				absf(water - initial_water - first.water_input)])


func _soil(seed_value: int, key: Vector2i, plant: Population.Genome, humidity: float) -> Soil:
	var soil := Soil.new()
	soil.humidity = humidity
	soil.temperature = plant.temperature.x
	soil.altitude = plant.altitude_m.x
	soil.water = 0.44
	soil.activate(Soil.center(key), seed_value)
	return soil


func _nutrients(plot: Population) -> Vector3:
	var result := Vector3.ZERO
	for cell: Population.Cell in plot.cells.values():
		var bucket: Soil.Bucket = cell.soil.bucket
		var organic: float = bucket.litter.x + bucket.litter.y
		for cohort: Population.Cohort in cell.residents.values():
			organic += cohort.biomass + cohort.seeds * Population.SEED_MASS
			if Population.ResourceProfile.sum(cohort.tissues) > cohort.biomass + 0.00001:
				_failures += 1
		result += bucket.minerals + bucket.deep_minerals + bucket.parent_material + Soil.Bucket.NPK * organic
	return result


func _check(ok: bool, seed_value: int, description: String) -> void:
	if not ok:
		_failures += 1
		printerr("Integração seed %d · %s" % [seed_value, description])
