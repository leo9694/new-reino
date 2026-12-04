extends SceneTree

const Ecology = preload("res://procedural/flora/world_ecology.gd")
const Soil = Ecology.Soil
const Plot = Ecology.Population
const Resources = Ecology.Resources
const KEY := Vector2i(-1, 2)
const SEEDS: Array[int] = [3, 19, 28491, 63827, 930758057]
var _failures: int


func _initialize() -> void:
	for seed: int in SEEDS:
		_profiles(seed)
		_fluxes(seed)
		_growth_limits(seed)
		_harvest_and_save(seed)
		_seasonal_tissues(seed)
		_long_run(seed)
	print("Solo e recursos: %d seeds, %d falhas." % [SEEDS.size(), _failures])
	quit(int(_failures > 0))


func _profiles(seed: int) -> void:
	var field := Soil.Field.new(Soil.Field.Settings.from_recipe(_recipe(seed)))
	var start: Vector2 = Soil.center(KEY)
	var first: Soil = Soil.sample_at(field, start)
	var repeat: Soil = Soil.sample_at(field, start)
	var nearby: Soil = Soil.sample_at(field, start + Vector2(0.25, 0.25))
	for sample: Soil in [first, repeat, nearby]:
		sample.activate(start, seed)
		var texture: Vector3 = sample.bucket.profile.texture
		_check(absf(texture.x + texture.y + texture.z - 1.0) < 0.00001, "frações de textura", seed)
	_check(first.bucket.profile.capacity == repeat.bucket.profile.capacity
		and first.bucket.profile.texture.distance_to(nearby.bucket.profile.texture) < 0.035,
		"continuidade e determinismo", seed)
	var catalog := Plot.Catalog.new(seed)
	for plant: Plot.Genome in catalog.species:
		var profile: Resources.Profile = Resources.Profile.from_genome(plant)
		_check(profile.shares.size() == Resources.Profile.LABELS.size()
			and Resources.Profile.sum(profile.shares) <= 0.94, "perfil genético", seed)


func _recipe(seed: int) -> Dictionary:
	var settings := Soil.Field.Settings.new()
	settings.world_seed = seed
	return settings.recipe()


func _fluxes(seed: int) -> void:
	var sample: Soil = _soil(seed)
	var reservoir: Soil.Bucket = sample.bucket
	var water: float = reservoir.liquid.x + reservoir.liquid.y
	var nutrients: Vector3 = _total_nutrients(reservoir)
	reservoir.rainfall(3, 220.0, 1.4, 0.6, 26.0)
	reservoir.drink(Vector2(13.0, 9.0))
	reservoir.decompose(200)
	var accounted: float = reservoir.liquid.x + reservoir.liquid.y + reservoir.evaporation +			+ reservoir.transpiration + reservoir.water_export
	_check(absf(accounted - water - reservoir.water_input) < 0.001 and reservoir.transpiration > 0.0
		and reservoir.water_export > 0.0 and reservoir.evaporation > 0.0, "balanço hídrico e drenagem", seed)
	_check(nutrients.distance_to(_total_nutrients(reservoir)) < 0.0002 and reservoir.mineralized.x > 0.0,
		"conservação NPK e reciclagem", seed)
	var wetness: float = reservoir.hydration()
	reservoir.rainfall(80, 0.0, 2.0, 0.0, 32.0)
	_check(reservoir.hydration() < wetness, "estresse sob seca", seed)


func _harvest_and_save(seed: int) -> void:
	var folder: String = "user://soil_resource_test_%d_%d" % [OS.get_process_id(), seed]
	var ecology := Ecology.new(seed, folder)
	ecology.integrated_resources = true
	var plot: Plot = ecology.population
	var plant: Plot.Genome = _grass(plot)
	var cell: Plot.Cell = _plant_cell(plot, seed, plant)
	var kind: Resources.Kind = Resources.Kind.GRASS
	var stock: float = ecology.query_resource(KEY, kind, plant.id)
	var harvested: float = ecology.consume_resource(KEY, kind, 0.35 * stock, plant.id)
	_check(stock > 0.0 and absf(harvested - stock * 0.35) < 0.00001
		and absf(ecology.query_resource(KEY, kind) + harvested - stock) < 0.00001, "consumo parcial", seed)
	var remaining: float = ecology.consume_resource(KEY, kind, stock * 20.0)
	_check(is_equal_approx(remaining + harvested, stock)
		and ecology.consume_resource(KEY, kind, stock) == 0.0, "estoque sem consumo duplicado", seed)
	plot.step(7, 2.0)
	var recovered: float = ecology.query_resource(KEY, kind)
	_check(recovered > 0.0 and recovered < stock, "regeneração gradual", seed)
	var expected: Array = Ecology.State.cell_row(KEY, cell)
	ecology.flush()
	var reopened := Ecology.new(seed, folder)
	reopened.integrated_resources = true
	_check(reopened._load_cell(KEY), "recarga da célula", seed)
	if reopened.population.cells.has(KEY):
		var actual: Array = Ecology.State.cell_row(KEY, reopened.population.cells[KEY])
		_check(expected == actual, "recarga preserva estoques de água, NPK e tecidos", seed)
		var region := Vector2i((Vector2(KEY) / Ecology.REGION_CELLS).floor())
		var aggregate: Dictionary = reopened.region_resources(region, kind)
		_check(aggregate.cells == 1 and is_equal_approx(aggregate.available, recovered * 1024.0),
			"equivalência local e regional", seed)
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _growth_limits(seed: int) -> void:
	var book := Plot.Catalog.new(seed)
	var fertile := Plot.new(book)
	var poor := Plot.new(book)
	var dry := Plot.new(book)
	var plant: Plot.Genome = _grass(fertile)
	for plot: Plot in [fertile, poor, dry]:
		var planted: Plot.Cell = _plant_cell(plot, seed, plant)
		planted.residents[plant.id].biomass = 0.18
		planted.residents[plant.id].adults = 4.0
	var depleted: Soil.Bucket = poor.cells[KEY].soil.bucket
	depleted.minerals = Vector3.ZERO
	depleted.deep_minerals = Vector3.ZERO
	depleted.parent_material = Vector3.ZERO
	depleted.litter = Vector2.ZERO
	dry.cells[KEY].soil.bucket.liquid = Vector2.ZERO
	for week: int in range(4):
		fertile.step(7, 2.0)
		poor.step(7, 2.0)
		dry.step(7, 0.0)
	var rich_stock: float = fertile.cells[KEY].residents[plant.id].biomass
	var poor_stock: float = poor.cells[KEY].residents[plant.id].biomass
	var dry_stock: float = dry.cells[KEY].residents[plant.id].biomass
	_check(rich_stock > poor_stock and rich_stock > dry_stock and dry.cells[KEY].soil.water < fertile.cells[KEY].soil.water,
			"água e nutrientes limitam o crescimento", seed)


func _long_run(seed: int) -> void:
	var plot := Plot.new(Plot.Catalog.new(seed))
	var plant: Plot.Genome = _grass(plot)
	var cell: Plot.Cell = _plant_cell(plot, seed, plant)
	var previous: Vector3 = _total_nutrients(cell.soil.bucket) + Soil.Bucket.NPK * (1.0 + 0.4 * Plot.SEED_MASS)
	var years: Array[int] = [1, 10, 100]
	if OS.get_cmdline_user_args().has("--long-stability"):
		years.append_array([500, 1000])
	for year: int in years:
		while plot.day < year * 360:
			plot.step(mini(30, year * 360 - plot.day), 1.35)
		var bucket: Soil.Bucket = cell.soil.bucket
		var biomass: float = 0.0
		var seeds: float = 0.0
		for cohort: Plot.Cohort in cell.residents.values():
			biomass += cohort.biomass
			seeds += cohort.seeds
			_check(Plot.ResourceProfile.sum(cohort.tissues) <= cohort.biomass + 0.00001,
				"tecidos pertencem à biomassa", seed)
		var accounted: Vector3 = _total_nutrients(bucket) + Soil.Bucket.NPK * (biomass + seeds * Plot.SEED_MASS)
		_check(previous.distance_to(accounted) < 0.04, "balanço NPK do ciclo das coortes", seed)
		_check(is_finite(biomass + seeds) and biomass < 9.0 and minf(bucket.liquid.x, bucket.liquid.y) >= 0.0,
			"estabilidade secular", seed)
		if year == years.back():
			print("Solo %d · %d anos · água %.2f mm · biomassa %.4f kg/m² · sementes %.3f" % [
				seed, year, bucket.liquid.x + bucket.liquid.y, biomass, seeds])


func _seasonal_tissues(seed: int) -> void:
	var book := Plot.Catalog.new(seed)
	for plant: Plot.Genome in book.species:
		var profile: Resources.Profile = Resources.Profile.from_genome(plant)
		if profile.shares[Resources.Kind.FRUIT] <= 0.0 or profile.shares[Resources.Kind.FLOWERS] <= 0.0:
			continue
		var mature: PackedFloat32Array = profile.initial(1.0)
		var juvenile: PackedFloat32Array = mature.duplicate()
		profile.advance(mature, 1.0, Vector4.ONE, 1.0, 1.0, 25)
		profile.advance(juvenile, 1.0, Vector4.ONE, 0.0, 1.0, 25)
		var ripe: float = mature[Resources.Kind.FRUIT]
		var losses: float = profile.advance(mature, 1.0, Vector4(1.0, 0.0, 0.0, 0.6), 1.0, 1.0, 30)
		_check(ripe > 0.01 and juvenile[Resources.Kind.FRUIT] == 0.0
				and mature[Resources.Kind.FRUIT] < ripe and losses > 0.0,
			"maturidade, estação e decomposição de frutos", seed)
		return
	_check(false, "espécie com frutos e flores disponível", seed)


func _plant_cell(plot: Plot, seed: int, plant: Plot.Genome) -> Plot.Cell:
	var soil: Soil = _soil(seed)
	soil.temperature = plant.temperature.x
	soil.altitude = plant.altitude_m.x
	plot.add_cell(KEY, soil, false)
	var cell: Plot.Cell = plot.cells[KEY]
	var cohort := Plot.Cohort.new()
	cohort.adults = 2.0
	cohort.seeds = 0.4
	cohort.biomass = 1.0
	cell.residents[plant.id] = cohort
	return cell


func _grass(plot: Plot) -> Plot.Genome:
	for plant: Plot.Genome in plot.catalog.species:
		if plant.biome == 0 and plant.functional_type == Plot.Genome.Type.GRASS:
			return plant
	return null


func _soil(seed: int) -> Soil:
	var result := Soil.new()
	result.water = 0.52
	result.humidity = 0.64
	result.fertility = 0.74
	result.nutrients = 0.74
	result.activate(Soil.center(KEY), seed)
	return result


func _total_nutrients(bucket: Soil.Bucket) -> Vector3:
	return bucket.minerals + bucket.deep_minerals + bucket.parent_material +		+ Soil.Bucket.NPK * (bucket.litter.x + bucket.litter.y)


func _check(value: bool, label: String, seed: int) -> void:
	if not value:
		_failures += 1
		if _failures < 20:
			printerr("Solo seed %d · %s" % [seed, label])
