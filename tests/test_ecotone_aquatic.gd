extends SceneTree

const Atlas = preload("res://procedural/biomes/regional_biome_atlas.gd")
const Aquatic = preload("res://procedural/biomes/aquatic_habitat.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Habitat = preload("res://procedural/flora/habitat_suitability.gd")
const WaterBalance = preload("res://procedural/hydrology/water_balance.gd")
const Materials = preload("res://procedural/geometry/procedural_material_generator.gd")
const State = preload("res://procedural/flora/flora_state.gd")
const Catalog = State.Catalog
const Species = Catalog.Genome
const Population = State.Population
const SEEDS := [-1252060816, 3, 19, 28491, 63827]

var failures: int


func _initialize() -> void:
	_test_bed_patterns()
	for seed_value: int in SEEDS:
		_test_atlas(seed_value)
		_test_habitats(seed_value)
	print("Água e ecótonos: %d seeds, %d falhas." % [SEEDS.size(), failures])
	quit(int(failures > 0))


func _test_bed_patterns() -> void:
	var image: Image = Materials.bake_bed_patterns()
	_check(image.has_mipmaps() and image.get_data() == Materials.bake_bed_patterns().get_data(), "textura do leito determinística com mipmaps")
	var earlier: Color = image.get_pixel(32, 32)
	for channel: int in range(4):
		var unique: bool = false
		for i: int in range(1, 12):
			unique = unique or absf(image.get_pixel(i * 5, i * 4)[channel] - earlier[channel]) > 0.16
		_check(unique, "canal de leito com textura própria")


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
			if x % 3 == 0 and z % 3 == 0:
				var dominant: int = atlas.region_at(point)
				var selected: int = atlas.select_flora(point, dominant, 0.427, 0.27, 0.62)
				_check(selected == _reference_pick(weights, dominant, 0.427), "sorteio esparso conserva a distribuição")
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
	_test_chunk_interpolation(atlas, boundary)
	print("Seed %d: %d pares observados, %d pontos com três ou mais influências." % [seed_value, pairs.size(), triple])


func _reference_pick(weights: PackedFloat32Array, dominant: int, roll: float) -> int:
	if weights[dominant] >= 0.995:
		return dominant
	var sum: float = 0.0
	var adjusted: PackedFloat32Array = weights.duplicate()
	for id: int in range(adjusted.size()):
		adjusted[id] *= (1.0 - absf(0.62 - Atlas.ENVIRONMENT[id].y) * 0.45) * (1.0 - smoothstep(0.12, 0.50, 0.27) * (0.15 if id == 8 else 0.37))
		sum += adjusted[id]
	var ticket: float = sum * roll
	for id: int in range(adjusted.size()):
		ticket -= adjusted[id]
		if ticket < 0.0:
			return id
	return dominant


func _test_chunk_interpolation(atlas: Atlas, boundary: Vector2) -> void:
	var start: Vector2 = (boundary / 64.0).floor() * 64.0 + Vector2(128.0, 128.0)
	var end: Vector2 = start + Vector2(64.0, 64.0)
	_check(atlas.is_single_ecotone_cell(start, end), "chunk interno ao quadrante do atlas")
	var recipes: Vector3i = atlas.material_regions(start + Vector2(32.0, 32.0))
	var left: Vector3 = atlas.material_weights(start, recipes).lerp(atlas.material_weights(Vector2(start.x, end.y), recipes), 0.37)
	var right: Vector3 = atlas.material_weights(Vector2(end.x, start.y), recipes).lerp(atlas.material_weights(end, recipes), 0.37)
	var direct: Vector3 = atlas.material_weights(start + Vector2(0.62, 0.37) * 64.0, recipes)
	_check(left.lerp(right, 0.62).distance_to(direct) < 0.00001, "interpolação do chunk mantém os pesos globais")


func _test_habitats(seed_value: int) -> void:
	var book := Catalog.new(seed_value, Catalog.FOREST, Catalog.DESERT, true)
	var ice_cover: float = WaterBalance.ice_cover(0.0, -12.0, 90.0 * 86400.0)
	var thaw: float = WaterBalance.ice_cover(ice_cover, 18.0, 90.0 * 86400.0)
	_check(ice_cover > 0.55 and thaw < 0.1, "congelamento e degelo da hidrologia")
	for biome: int in range(Atlas.NAMES.size()):
		var shore: Aquatic.Sample = Aquatic.sample(biome, 0.4, 0.08, true, false, 0.0, 0.05, 15.0, 0.61)
		var underneath: Aquatic.Sample = Aquatic.sample(biome, 14.0, 0.08, true, false, 0.0, 0.05, 15.0, 0.61)
		var frozen: Aquatic.Sample = Aquatic.sample(biome, 0.4, 0.08, true, false, 0.0, 0.05, -5.0, 0.61, ice_cover)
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
	if restored != null:
		_test_aquatic_cycle(plot, restored, key, alga.id)


func _test_aquatic_cycle(dry: Population, wet: Population, key: Vector2i, id: int) -> void:
	var bed: Soil = wet.cells[key].soil
	bed.depth_m = 1.1
	bed.aquatic = Aquatic.sample(bed.biome, bed.depth_m, 0.0, false, true, 0.95, 0.14, bed.temperature * 30.0, 0.71)
	const INITIAL_MASS: float = 0.004
	wet.cells[key].residents[id].biomass = INITIAL_MASS
	dry.cells[key].residents[id].biomass = INITIAL_MASS
	var equal: Population = State.restore(wet.catalog, State.snapshot(wet, key))
	equal.cells[key].soil.aquatic = bed.aquatic
	var wet_growth: bool = false
	for week: int in range(104):
		wet.step(7)
		equal.step(7)
		dry.step(7, 0.15)
		var standing: Population.Cohort = wet.cells[key].residents.get(id)
		var mass: float = standing.biomass if standing != null else 0.0
		wet_growth = wet_growth or mass > INITIAL_MASS
		_check(is_finite(mass) and mass >= 0.0 and bed.nutrients >= 0.0, "biomassa e nutrientes finitos no ciclo aquático")
	var flooded: Population.Cohort = wet.cells[key].residents.get(id)
	var stressed: Population.Cohort = dry.cells[key].residents.get(id)
	print("Ciclo aquático: crescimento %s · biomassa %.6f / %.6f · aptidão %.3f" % [wet_growth,
		flooded.biomass if flooded != null else 0.0, stressed.biomass if stressed != null else 0.0,
		Habitat.score(wet.catalog.by_id[id], bed)])
	_check(wet_growth and flooded != null and (stressed == null or flooded.biomass > stressed.biomass),
			"dois anos de biomassa integrada e resposta à seca")
	_check(State.snapshot(wet, key) == State.snapshot(equal, key), "ciclo ecologico determinístico ao reabrir")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		if failures <= 24:
			printerr(message)
