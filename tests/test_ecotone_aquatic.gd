extends SceneTree

const Atlas = preload("res://procedural/biomes/regional_biome_atlas.gd")
const Aquatic = preload("res://procedural/biomes/aquatic_habitat.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Habitat = preload("res://procedural/flora/habitat_suitability.gd")
const State = preload("res://procedural/flora/flora_state.gd")
const Catalog = State.Catalog
const Species = Catalog.Genome
const Population = State.Population
const SEEDS := [-1252060816, 3, 19, 28491, 63827]

var failures: int


func _initialize() -> void:
	for seed_value: int in SEEDS:
		_test_atlas(seed_value)
		_test_habitats(seed_value)
	print("Água e ecótonos: %d seeds, %d falhas." % [SEEDS.size(), failures])
	quit(int(failures > 0))


func _test_atlas(seed_value: int) -> void:
	var settings := Atlas.Geography.Settings.new()
	settings.regional_version = Atlas.Seed.REGIONAL_LANDSCAPE_VERSION
	settings.world_seed = seed_value
	var atlas := Atlas.new(settings)
	var triple: int = 0
	var pairs: Dictionary[Vector2i, bool] = {}
	for z: int in range(-27, 28):
		for x: int in range(-27, 28):
			var point := Vector2(x * 1000.0 + 263.0, z * 1000.0 + 143.0)
			var weights: PackedFloat32Array = atlas.influences_at(point)
			var nearby: PackedFloat32Array = atlas.influences_at(point + Vector2(0.03, -0.02))
			var sum: float = 0.0
			var nonzero: int = 0
			var best: Vector3i = atlas.material_regions(point)
			for region: int in range(weights.size()):
				sum += weights[region]
				if weights[region] > 0.14:
					nonzero += 1
				_check(absf(weights[region] - nearby[region]) < 0.0003, "descontinuidade em coordenadas globais")
			var sampled: Vector3 = atlas.material_weights(point, best)
			_check(absf(sum - 1.0) < 0.0001 and absf(sampled.x - weights[best.x]) < 0.0001, "pesos coerentes")
			if nonzero >= 3:
				triple += 1
			if best.y >= 0 and sampled.y >= 0.18 and (atlas.neighbors(best.x) & (1 << best.y)) != 0:
				pairs[Vector2i(mini(best.x, best.y), maxi(best.x, best.y))] = true
	for a: int in range(Atlas.NAMES.size()):
		for b: int in range(a + 1, Atlas.NAMES.size()):
			var width: float = Atlas.boundary_width(a, b)
			_check(width > 0.0 and is_equal_approx(width, Atlas.boundary_width(b, a)), "perfil simétrico de fronteira")
	var boundary: Vector2 = atlas.nearest_boundary(atlas.destinations[0])
	_check(boundary.is_finite() and triple > 0 and pairs.size() >= 8, "fronteiras e encontros múltiplos")
	print("Seed %d: %d pares observados, %d pontos com três ou mais influências." % [seed_value, pairs.size(), triple])


func _test_habitats(seed_value: int) -> void:
	var book := Catalog.new(seed_value, Catalog.FOREST, Catalog.DESERT, true)
	for biome: int in range(Atlas.NAMES.size()):
		var shore: Aquatic.Sample = Aquatic.sample(biome, 0.4, 0.08, true, false, 0.0, 0.05, 15.0, 0.61)
		var underneath: Aquatic.Sample = Aquatic.sample(biome, 14.0, 0.08, true, false, 0.0, 0.05, 15.0, 0.61)
		var frozen: Aquatic.Sample = Aquatic.sample(biome, 0.4, 0.08, true, false, 0.0, 0.05, -5.0, 0.61, 1.0)
		_check(underneath.light < shore.light and underneath.density < shore.density and frozen.light < shore.light,
				"luz por profundidade, turbidez e gelo")
		_check(frozen.water == Aquatic.Water.FROZEN and shore.salinity < 0.1, "gelo interior e salinidade")
	var coast: Aquatic.Sample = Aquatic.sample(3, 3.6, 0.11, false, true, 0.3, 0.26, 21.0, 0.61)
	var ocean: Aquatic.Sample = Aquatic.sample(3, 19.0, 0.11, false, true, 1.0, 0.26, 21.0, 0.61)
	_check(coast.water == Aquatic.Water.COAST and ocean.water == Aquatic.Water.OCEAN and ocean.salinity > coast.salinity,
			"gradiente marinho")
	var alga: Species
	var freshwater: Species
	for plant: Species in book.registry.aquatic:
		if plant.aquatic_traits.y > 0.5 and plant.aquatic_alga:
			alga = plant
		elif plant.aquatic_traits.x > 3.0:
			freshwater = plant
	_check(alga != null and freshwater != null and book.species.size() == 1000, "grupos aquáticos com IDs existentes")
	if alga == null or freshwater == null:
		return
	var key := Vector2i(3, -4)
	var soil := Soil.new()
	soil.biome = alga.biome
	soil.altitude = -48.0
	soil.depth_m = 4.0
	soil.inundated = true
	soil.temperature = alga.temperature.x
	soil.nutrients = 0.71
	soil.water_lake = true
	soil.water_current = 0.14
	soil.activate(Soil.center(key), seed_value)
	soil.aquatic = Aquatic.sample(alga.biome, soil.depth_m, 0.0, false, true, 0.95, 0.14, alga.temperature.x * 30.0, 0.71)
	var salt_fit: float = Habitat.score(alga, soil)
	var fresh_fit: float = Habitat.score(freshwater, soil)
	_check(salt_fit > 0.05 and fresh_fit < 0.001, "saliência da tolerância marinha")
	var plot := Population.new(book)
	plot.add_cell(key, soil, false)
	var cohort := Population.Cohort.new()
	cohort.juveniles = 3.0
	cohort.biomass = 0.18
	plot.cells[key].residents[alga.id] = cohort
	var restored: Population = State.restore(book, State.snapshot(plot, key))
	_check(restored != null and restored.cells[key].residents.has(alga.id)
			and absf(restored.cells[key].soil.water_current - 0.14) < 0.0001, "reabertura de coorte e ambiente")
	soil.inundated = false
	soil.depth_m = 0.0
	_check(Habitat.score(alga, soil) == 0.0 and plot.cells[key].residents.has(alga.id), "seca reduz aptidão e mantém a identidade")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		if failures <= 24:
			printerr(message)
