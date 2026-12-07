extends SceneTree

const Field = preload("res://procedural/terrain/world_field.gd")
const Atlas = Field.Climate.Atlas
const Ecology = preload("res://procedural/flora/world_ecology.gd")
const Store = preload("res://core/configuration/world_store.gd")
const Balance = preload("res://procedural/hydrology/water_balance.gd")
const Climate = preload("res://procedural/biomes/climate_grid.gd")
const BiomeMaterials = preload("res://procedural/geometry/biome_materials.gd")
const NatureLibrary = preload("res://rendering/nature_library.gd")
const Seeds := [3, 19, 28491, 63827, 930758057, -392, 0, 1, 2, 11, 5871, -2147483648, 2147483647]
const GENERATED_SEEDS: int = 128
var _failures: int


func _initialize() -> void:
	for seed_value: int in Seeds:
		_validate_world(seed_value)
	for serial: int in range(GENERATED_SEEDS):
		_validate_world(int(hash("regional-check-%d" % serial)))
	_validate_snow()
	_validate_store()
	_validate_regional_art()
	_validate_fantasy_costs()
	if OS.get_cmdline_user_args().has("--long-stability"):
		for seed_value: int in [28491, -1252060816, 63827]:
			_audit_isolated_plots(seed_value)
	print("Mundo regional: %d seeds, %d falhas." % [Seeds.size() + GENERATED_SEEDS, _failures])
	quit(int(_failures > 0))


func _validate_regional_art() -> void:
	var tiles: Array[Image] = BiomeMaterials.bake()
	var visions: Dictionary[int, bool] = {}
	for tile: Image in tiles:
		visions[hash(tile.get_data())] = true
	_check(visions.size() == Atlas.NAMES.size() and tiles[0].has_mipmaps(), "doze superfícies distintas com mipmaps")
	var colony: Image = tiles[11]
	var bright: int = 0
	for y: int in range(colony.get_height()):
		for x: int in range(colony.get_width()):
			bright += int(colony.get_pixel(x, y).a > 0.15)
	_check(bright > 0 and bright < colony.get_width() * colony.get_height() / 2.0, "emissão ocupa manchas definidas")
	var bank := NatureLibrary.new()
	_validate_crystals(bank)
	_validate_signature_plants(bank)
	var settings := Field.Settings.new()
	settings.world_seed = -1252060816
	settings.regional_version = Atlas.VERSION
	var original := Field.new(settings)
	settings.regional_version = Field.Seed.REGIONAL_LANDSCAPE_VERSION
	var redesigned := Field.new(settings)
	var swamp: Vector2 = original.climate.atlas.destinations[10]
	var before := Vector2(INF, -INF)
	var after := Vector2(INF, -INF)
	for x: int in range(-12, 13):
		for z: int in range(-12, 13):
			var point: Vector2 = swamp + Vector2(x, z) * 8.0
			var classical_height: float = original.height(point.x, point.y)
			var height: float = redesigned.height(point.x, point.y)
			before = Vector2(minf(before.x, classical_height), maxf(before.y, classical_height))
			after = Vector2(minf(after.x, height), maxf(after.y, height))
	_check(after.y - after.x < (before.y - before.x) * 0.74 and after.x > Field.Geography.SEA_LEVEL,
			"a baixada é plana em escala local e permanece continental")


func _validate_crystals(bank: NatureLibrary) -> void:
	var crystals: int = NatureLibrary.Scatter.Kind.CRYSTAL
	var recipes: int = NatureLibrary.Scatter.Crystals.RECIPES_PER_BIOME
	for biome: int in range(Atlas.NAMES.size()):
		var shapes: Dictionary[int, bool] = {}
		var colors: Dictionary[int, bool] = {}
		var profiles: Dictionary[int, bool] = {}
		var groups: Dictionary[int, bool] = {}
		var found: Dictionary[int, bool] = {}
		for province: int in range(4):
			for rarity: int in [0, 8, 60]:
				found[NatureLibrary.Scatter.crystal_variant(biome, province, rarity, 0.62, 0.25)] = true
		for recipe: int in range(recipes):
			var variant: int = biome * recipes + recipe
			var detailed: ArrayMesh = bank.mesh_for(crystals, 0, variant)
			var medium: ArrayMesh = bank.mesh_for(crystals, 1, variant)
			var distant: ArrayMesh = bank.mesh_for(crystals, 2, variant)
			var sides: PackedVector3Array = detailed.get_faces()
			var context: String = "%d/%d" % [biome, recipe]
			_check(detailed == bank.mesh_for(crystals, 0, variant) and sides.size() <= 1100
					and distant.get_faces().size() < medium.get_faces().size()
					and medium.get_faces().size() < sides.size(), "custo e reuso do cristal " + context)
			for i: int in range(0, sides.size(), 3):
				_check((sides[i + 1] - sides[i]).cross(sides[i + 2] - sides[i]).length_squared() > 1e-9,
						"faceta mineral sem degeneração " + context)
			shapes[NatureLibrary.Scatter.Crystals.SHAPES[recipe]] = true
			profiles[NatureLibrary.Scatter.Crystals.PROFILES[recipe]] = true
			groups[NatureLibrary.Scatter.Crystals.GROUPS[recipe]] = true
			colors[hash(NatureLibrary.Scatter.Crystals.palette(biome, recipe))] = true
		_check(found.size() == recipes and colors.size() == recipes and shapes.size() == 4
				and profiles.size() == 3 and groups.size() == 3, "diversidade mineral em " + Atlas.NAMES[biome])
	print("Cristais: %d receitas verificadas em três LODs." % (Atlas.NAMES.size() * recipes))


func _validate_signature_plants(bank: NatureLibrary) -> void:
	var forms: int = NatureLibrary.Scatter.Signature.FORMS_PER_BIOME
	for biome: int in range(Atlas.NAMES.size()):
		for kind: int in [NatureLibrary.Scatter.Kind.SIGNATURE_MID, NatureLibrary.Scatter.Kind.SIGNATURE_GROUND]:
			var silhouettes: Dictionary[AABB, bool] = {}
			for form: int in range(forms):
				var variant: int = biome * forms + form
				var detailed: ArrayMesh = bank.mesh_for(kind, 0, variant)
				var reduced: ArrayMesh = bank.mesh_for(kind, 2, variant)
				var bounds: AABB = detailed.get_aabb()
				var sides: PackedVector3Array = detailed.get_faces()
				_check(bounds.size.y > 0.10 and sides.size() <= 1800 and reduced.get_faces().size() < sides.size(),
						"silhueta e orçamento da assinatura %d/%d/%d" % [biome, kind, form])
				for i: int in range(0, sides.size(), 3):
					_check((sides[i + 1] - sides[i]).cross(sides[i + 2] - sides[i]).length_squared() > 1e-11,
							"triângulo válido da assinatura %d/%d/%d" % [biome, kind, form])
				silhouettes[bounds] = true
			_check(silhouettes.size() == forms, "formas próprias em " + Atlas.NAMES[biome])
	var observed: Dictionary[int, bool] = {}
	for sample_id: int in range(256):
		observed[NatureLibrary.Scatter.signature_form(0.55, sample_id * 7121)] = true
	_check(observed.size() == forms and NatureLibrary.Scatter.signature_form(0.06, 0)
			!= NatureLibrary.Scatter.signature_form(0.97, 0), "habitat altera a flora dominante e permite diversidade local")
	print("Flora assinatura: %d receitas regionais de sub-bosque e solo verificadas em dois LODs." % (Atlas.NAMES.size() * forms * 2))


func _validate_fantasy_costs() -> void:
	const Catalog = Ecology.Population.Catalog
	const Genome = Ecology.Population.Genome
	var checked: int = 0
	for seed_value: int in [28491, -1252060816, 63827]:
		var book := Catalog.new(seed_value, Catalog.FOREST, Catalog.DESERT, true)
		for biome: int in [4, 11]:
			for ordinal: int in range(80):
				var index: int = 200 + (biome - 2) * 80 + ordinal
				var plant: Genome = book.species[index]
				var kind: int = plant.functional_type
				var query: bool = kind in [Genome.Type.TREE, Genome.Type.FLOWER]
				query = query or (kind == Genome.Type.HERB if biome == 4 else kind == Genome.Type.EXOTIC)
				if not query:
					continue
				var base: Genome = book._genome(0, kind, (biome - 1) * 80 + ordinal, plant.rarity)
				if biome == 4:
					_check(is_equal_approx(plant.nutrients, base.nutrients * 1.15)
							and is_equal_approx(plant.biomass, base.biomass * 1.5), "custo dos tecidos em plantas gigantes")
				else:
					_check(plant.light_emission > 0.0 and is_equal_approx(plant.nutrients, base.nutrients * 1.18)
							and is_equal_approx(plant.reproduction, base.reproduction * 0.87), "custo da emissão na definição ecológica")
				checked += 1
	_check(checked > 100, "cobertura de custos dos traços fantásticos")
	print("Flora fantástica: custos dos traços verificados em %d genomas." % checked)


func _validate_world(seed_value: int) -> void:
	var settings := Field.Settings.new()
	settings.world_seed = seed_value
	var legacy: Field.Settings = Field.Settings.from_recipe(settings.recipe())
	_check(legacy.regional_version == 0, "receita clássica")
	settings.regional_version = Field.Seed.REGIONAL_LANDSCAPE_VERSION
	var reopened: Field.Settings = Field.Settings.from_recipe(settings.recipe())
	_check(reopened != null and reopened.recipe() == settings.recipe(), "receita regional restaura a seed")
	var field := Field.new(reopened)
	var atlas: Atlas = field.climate.atlas
	for biome: int in range(Atlas.NAMES.size()):
		var p: Vector2 = atlas.destinations[biome]
		_check(p.is_finite() and atlas.region_at(p) == biome and field.height(p.x, p.y) > Field.Geography.SEA_LEVEL,
			"destino terrestre na seed %d, bioma %s" % [seed_value, Atlas.NAMES[biome]])
	if seed_value != 28491:
		return
	var catalog := Ecology.Catalog.new(seed_value, Ecology.Catalog.FOREST, Ecology.Catalog.DESERT, true)
	var legacy_book := Ecology.Catalog.new(seed_value)
	_check(catalog.by_id.size() == 1000 and catalog.species.size() == 1000, "espécies únicas")
	print("Catálogo regional · %d espécies · %d famílias · %d gêneros." % [
		catalog.by_id.size(), catalog.registry.family_traits.size(), catalog.registry.by_genus.size()])
	for plant: Ecology.Catalog.Genome in legacy_book.species:
		_check(catalog.by_id.has(plant.id), "ID legado preservado")
	for biome: int in range(Atlas.NAMES.size()):
		var point: Vector2 = atlas.destinations[biome]
		var key := Vector2i((point / Ecology.Soil.CELL_METERS).floor())
		var soil: Ecology.Soil = Ecology.Soil.sample(field, key)
		soil.activate(Ecology.Soil.center(key), seed_value)
		var plot := Ecology.Population.new(catalog)
		plot.add_cell(key, soil)
		plot.step(7, 1.4)
		var restored: Ecology.Population = Ecology.State.restore(catalog, Ecology.State.snapshot(plot, key))
		_check(restored != null and restored.cells[key].soil.biome == biome, "estado ecológico regional preservado")


func _audit_isolated_plots(seed_value: int) -> void:
	var settings := Field.Settings.new()
	settings.world_seed = seed_value
	settings.regional_version = Field.Seed.REGIONAL_LANDSCAPE_VERSION
	var field := Field.new(settings)
	var atmosphere := Climate.new(settings)
	var catalog := Ecology.Catalog.new(settings.world_seed, Ecology.Catalog.FOREST, Ecology.Catalog.DESERT, true)
	var population := Ecology.Population.new(catalog)
	var cells: Array[Vector2i] = []
	var initial_counts := PackedInt32Array()
	const DAYS_PER_STEP: int = 30
	const MIDPOINT_DAY: int = 15
	const CENTURY_STEPS: int = 1200
	for point: Vector2 in field.climate.atlas.destinations:
		var key := Vector2i((point / Ecology.Soil.CELL_METERS).floor())
		var soil: Ecology.Soil = Ecology.Soil.sample(field, key)
		soil.activate(Ecology.Soil.center(key), settings.world_seed)
		population.add_cell(key, soil)
		cells.append(key)
		initial_counts.append(population.cells[key].residents.size())
	for turn: int in range(CENTURY_STEPS):
		var instant: int = (turn * DAYS_PER_STEP + MIDPOINT_DAY) * Climate.Clock.MINUTES_PER_DAY + 720
		for key: Vector2i in cells:
			var soil: Ecology.Soil = population.cells[key].soil
			soil.current_weather = atmosphere.sample(Ecology.Soil.center(key), instant, soil.altitude)
		population.step(DAYS_PER_STEP)
	for index: int in range(cells.size()):
		var cell: Ecology.Population.Cell = population.cells[cells[index]]
		var bucket: Ecology.Soil.Bucket = cell.soil.bucket
		_check(bucket.snow_mm >= 0.0 and bucket.snow_mm <= Ecology.Soil.Bucket.MAX_SNOW_WATER_MM
				and is_equal_approx(bucket.snow_input, bucket.snow_mm + bucket.snow_melt + bucket.snow_export),
				"balanço sazonal em " + Atlas.NAMES[index])
		_check(bucket.liquid.is_finite() and bucket.liquid == bucket.liquid.max(Vector2.ZERO)
				and bucket.minerals.is_finite() and bucket.minerals == bucket.minerals.max(Vector3.ZERO),
				"reservas válidas em " + Atlas.NAMES[index])
		var restored: Ecology.Population = Ecology.State.restore(catalog, Ecology.State.snapshot(population, cells[index]))
		_check(restored != null and restored.cells[cells[index]].soil.bucket.snapshot() == bucket.snapshot(),
				"estoques regionais persistem após um século em " + Atlas.NAMES[index])
		print("Seed %d · %s · coortes %d → %d · neve %.1f mm · cobertura %.1f%%" % [seed_value, Atlas.NAMES[index],
			initial_counts[index], cell.residents.size(), bucket.snow_mm, cell.soil.cover * 100.0])


func _validate_snow() -> void:
	var soil := Ecology.Soil.new()
	soil.activate(Vector2.ZERO, 28491)
	var bucket: Ecology.Soil.Bucket = soil.bucket
	var frozen: float = bucket.seasonal_precipitation(30.0, -7.0, 2)
	_check(is_zero_approx(frozen) and is_equal_approx(bucket.snow_mm, 30.0), "nevasca acumula sem chuva duplicada")
	var melted: float = bucket.seasonal_precipitation(4.0, 6.0, 4)
	_check(is_equal_approx(melted + bucket.snow_mm, 34.0) and bucket.snow_mm > 0.0, "degelo conserva massa")
	var cold_rain: float = bucket.seasonal_precipitation(4000.0, -10.0, 600)
	_check(is_zero_approx(cold_rain) and bucket.snow_mm <= Ecology.Soil.Bucket.MAX_SNOW_WATER_MM
			and is_equal_approx(bucket.snow_input, bucket.snow_mm + bucket.snow_melt + bucket.snow_export),
			"a neve perene satura e contabiliza o excesso sem gerar chuva")
	var resumed := Ecology.Soil.Bucket.new(bucket.profile, 0.0, 0.0, 0.0)
	_check(resumed.restore(bucket.snapshot()) and is_equal_approx(resumed.snow_export, bucket.snow_export),
			"a exportação de neve sobrevive à recarga")
	_check(Balance.ice_cover(Balance.ice_cover(0.0, -10.0, 144000.0), 8.0, 144000.0) == 0.0, "gelo derrete")
	var lake := Ecology.Soil.Riverbed.Depressions.Lake.new()
	lake.capacity_m3 = 10.0
	lake.volume_m3 = 8.0
	var delivered: float = lake.draw_capillary(2.0)
	var before: float = bucket.water_input
	const CUBIC_METRES_PER_MM: float = Ecology.Soil.CELL_METERS * Ecology.Soil.CELL_METERS / 1000.0
	bucket.rainfall(1, 0.0, 1.0, 1.0, 12.0, delivered / CUBIC_METRES_PER_MM)
	_check(is_equal_approx(lake.volume_m3 + (bucket.water_input - before) * CUBIC_METRES_PER_MM, 8.0),
			"transferência volumétrica do lago para a margem")


func _validate_store() -> void:
	var folder: String = "user://regional_world_test_%d" % OS.get_process_id()
	var worlds := Store.new(folder)
	var settings := Field.Settings.new()
	var before: String = worlds.create(settings)
	var saved := {"clock": {"minute": 1980}, "position": Vector2(20, 35), "flying": false,
		"heading": 0.5, "altitude": 87.0, "water": {"old": true}, "climate": {"old": true}}
	_check(worlds.world_for_startup() == null, "sem save ativo, a cena usa a receita padrão")
	_check(worlds.save_runtime(before, saved) == OK and worlds.select_world(before) == OK, "mundo clássico ativo")
	settings.regional_version = Field.Seed.REGIONAL_LANDSCAPE_VERSION
	var after: String = worlds.create(settings)
	_check(not before.is_empty() and not after.is_empty() and before != after, "WorldIDs separados")
	var legacy: Field.Settings = worlds.open(before)
	var regional: Field.Settings = worlds.open(after)
	_check(legacy != null and regional != null and legacy.regional_version == 0
			and regional.regional_version == Field.Seed.REGIONAL_LANDSCAPE_VERSION and regional.world_seed == legacy.world_seed,
			"mundos clássico e regional persistem lado a lado")
	var startup: Field.Settings = worlds.world_for_startup()
	_check(startup != null and startup.regional_version == Field.Seed.REGIONAL_LANDSCAPE_VERSION and startup.recipe() == regional.recipe(),
			"a abertura escolhe a receita regional com a mesma seed e tamanho")
	var converted_id: String = startup.world_id if startup != null else ""
	_check(not converted_id.is_empty() and converted_id != before and converted_id != after,
			"a abertura prepara uma cópia própria para este save")
	var promoted: Dictionary = worlds.load_runtime(converted_id)
	_check(promoted.get("clock") == saved.clock and promoted.get("position") == saved.position
			and promoted.get("heading") == saved.heading and not promoted.has("altitude")
			and not promoted.has("water") and not promoted.has("climate"), "dados transferíveis da partida")
	_check(worlds.load_runtime(before) == saved and worlds.open(before).regional_version == 0,
			"receita e dados originais ficam intactos")
	startup = worlds.world_for_startup()
	_check(startup != null and startup.world_id == converted_id and worlds.list_worlds().size() == 3,
			"a próxima abertura reutiliza o mesmo WorldID regional")
	_check(worlds.select_world(after) == OK and worlds.world_for_startup().world_id == after,
			"um mundo regional ativo abre normalmente")
	settings.regional_version = Atlas.VERSION
	var previous_layout: String = worlds.create(settings)
	_check(worlds.select_world(previous_layout) == OK, "receita regional anterior ativa")
	var upgraded: Field.Settings = worlds.world_for_startup()
	_check(upgraded != null and upgraded.regional_version == Field.Seed.REGIONAL_LANDSCAPE_VERSION
			and upgraded.world_id != previous_layout and upgraded.world_seed == settings.world_seed
			and worlds.open(previous_layout).regional_version == Atlas.VERSION, "atualização preserva a receita regional anterior")
	for id: String in [before, after, converted_id, previous_layout, upgraded.world_id if upgraded != null else ""]:
		if id.is_empty():
			continue
		for file: String in DirAccess.get_files_at(worlds.path_for(id)):
			DirAccess.remove_absolute(worlds.path_for(id).path_join(file))
		DirAccess.remove_absolute(worlds.path_for(id))
	DirAccess.remove_absolute(folder.path_join("active.dat"))
	DirAccess.remove_absolute(folder)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr(message)
