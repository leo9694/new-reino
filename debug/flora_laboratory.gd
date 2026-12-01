extends VBoxContainer
## An isolated experiment around the player. It does not publish into the world.

signal travel_requested(species: Genome, point: Vector2, soil: Soil)

const Locator = preload("res://procedural/flora/flora_locator.gd")
const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const Genome = preload("res://procedural/flora/plant_genome.gd")
const Habitat = preload("res://procedural/flora/habitat_suitability.gd")
const Population = preload("res://procedural/flora/flora_population.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Manager = preload("res://world/chunk_manager.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")

var stream: Manager
var position_global: Vector2
var world_seed: int
var _field: Field
var _catalog: Catalog
var _plot: Population
var _center: Vector2i
var _target_day: int
var _running: CheckButton
var _weather: OptionButton
var _biomes: OptionButton
var _families: OptionButton
var _rarities: OptionButton
var _species: OptionButton
var _travel: Button
var _travel_status: Label
var _search: Locator
var _info: Label
var _status: Label
var _last_frame: float
var _capture_requested: bool


func _ready() -> void:
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	_biomes = _select(self, ["Todos os biomas", "Floresta baixa", "Deserto"])
	var filters := HBoxContainer.new()
	add_child(filters)
	_families = _select(filters, ["Todas as famílias"] + Catalog.FAMILIES)
	_rarities = _select(filters, ["Todas as raridades"] + Genome.RARITIES)
	for filter: OptionButton in [_biomes, _families, _rarities]:
		filter.item_selected.connect(_filter)
	_species = _select(self, [])
	_species.item_selected.connect(func(_index: int) -> void: _selection_changed())
	_travel = _button(self, "Ir até a espécie selecionada", _travel_to_species)
	_travel.disabled = true
	_travel_status = Label.new()
	_travel_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_travel_status.hide()
	add_child(_travel_status)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_info)
	add_child(HSeparator.new())
	_button(self, "Amostrar área atual / restaurar", _reset)
	_weather = _select(self, ["Chuva normal", "Seca", "Chuva intensa"])
	var clock := HBoxContainer.new()
	add_child(clock)
	_button(clock, "+1 dia", _advance.bind(1))
	_button(clock, "+1 mês", _advance.bind(30))
	_button(clock, "+1 ano", _advance.bind(365))
	_running = CheckButton.new()
	_running.text = "Rodar"
	clock.add_child(_running)
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())


func _select(parent: Container, entries: Array) -> OptionButton:
	var picker := OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.fit_to_longest_item = false
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(picker)
	for entry: String in entries:
		picker.add_item(entry)
	return picker


func _button(parent: Container, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _process(delta: float) -> void:
	if stream.field == null:
		return
	if _field != stream.field:
		_field = stream.field
		_catalog = Catalog.new(world_seed)
		_plot = null
		_filter(0)
		_reset()
	if _capture_requested:
		_capture_area()
	if _search != null:
		_update_search()
	if _plot == null:
		return
	if _running.button_pressed and _target_day <= _plot.day:
		_last_frame += delta
		var days: int = floori(_last_frame * 8.0)
		if days > 0:
			_last_frame -= days / 8.0
			_advance(days)
	if _target_day > _plot.day:
		var deadline: int = Time.get_ticks_usec() + 1200
		var rain: float = [1.0, 0.15, 2.4][_weather.selected]
		while _target_day > _plot.day and Time.get_ticks_usec() < deadline:
			_plot.step(1, rain)
		_inspect()


func _reset() -> void:
	_capture_requested = true
	_status.text = "Aguardando amostra hidrológica da área…"


func _capture_area() -> void:
	var center := Vector2i((position_global / Soil.CELL_METERS).floor())
	var soils: Dictionary[Vector2i, Soil] = {}
	var patches: Dictionary[Vector2i, Riverbed] = {}
	for z: int in range(-1, 2):
		for x: int in range(-1, 2):
			var key: Vector2i = center + Vector2i(x, z)
			var chunk := Vector2i((Soil.center(key) / Settings.CHUNK_SIZE).floor())
			if not patches.has(chunk):
				var patch: Riverbed = stream.hydrology.patch_for_chunk(chunk)
				if patch == null:
					return
				patches[chunk] = patch
			soils[key] = Soil.sample(_field, key, patches[chunk])
	_center = center
	_plot = Population.new(_catalog)
	for key: Vector2i in soils:
		_plot.add_cell(key, soils[key])
	_target_day = 0
	_last_frame = 0.0
	_running.button_pressed = false
	_weather.select(0)
	_capture_requested = false
	_inspect()


func _advance(days: int) -> void:
	if _plot != null:
		_target_day += days


func _selection_changed() -> void:
	_search = null
	_travel_status.hide()
	_inspect()


func _filter(_index: int) -> void:
	_species.clear()
	if _catalog == null:
		return
	for i: int in range(_catalog.species.size()):
		var plant: Genome = _catalog.species[i]
		if (_biomes.selected > 0 and _biomes.selected - 1 != plant.biome
				or _families.selected > 0 and _families.selected - 1 != plant.functional_type
				or _rarities.selected > 0 and _rarities.selected - 1 != plant.rarity):
			continue
		_species.add_item(plant.name, i)
	_selection_changed()


func _population_target() -> Vector2:
	if _plot == null or _capture_requested or _species.selected < 0:
		return Vector2.INF
	var genome: Genome = _catalog.species[_species.get_selected_id()]
	var keys: Array[Vector2i] = _plot.cells.keys()
	keys.sort()
	var nearest: Vector2 = Vector2.INF
	var best: float = INF
	for key: Vector2i in keys:
		var cell: Population.Cell = _plot.cells[key]
		var cohort: Population.Cohort = cell.residents.get(genome.id)
		if cohort == null or cohort.count() <= 0.12:
			continue
		var point: Vector2 = Soil.center(key)
		var gap: float = position_global.distance_squared_to(point)
		if gap < best:
			best = gap
			nearest = point
	return nearest


func _travel_to_species() -> void:
	if _search != null or _catalog == null or _species.selected < 0:
		return
	var plant: Genome = _catalog.species[_species.get_selected_id()]
	var point: Vector2 = _population_target()
	if point.is_finite():
		var key := Vector2i((point / Soil.CELL_METERS).floor())
		_visit(plant, point, _plot.cells[key].soil, true)
		return
	var excluded: Dictionary[Vector2i, Population.Cell] = _plot.cells if _plot != null else {}
	_search = Locator.new(plant, _field, stream.hydrology, position_global, excluded)
	_travel_status.text = "Buscando um habitat compatível para %s…" % plant.name
	_travel_status.show()
	_inspect()


func _update_search() -> void:
	_search.advance()
	if not _search.finished:
		return
	var found: Locator = _search
	_search = null
	_inspect()
	if found.soil == null:
		_travel_status.text = "Nenhum habitat compatível encontrado na busca regional."
		return
	_visit(found.species, found.point, found.soil, found.natural_population)


func _visit(plant: Genome, point: Vector2, soil: Soil, local_population: bool) -> void:
	_travel_status.text = "%s · %s · X %.0f, Z %.0f" % [
			plant.name, "população simulada" if local_population else "exemplar em habitat compatível", point.x, point.y]
	_travel_status.show()
	travel_requested.emit(plant, point, soil)


func _inspect() -> void:
	_travel.disabled = _species.selected < 0 or _search != null
	_travel.tooltip_text = "Visitar a população local ou buscar um habitat para inspecionar um exemplar."
	if _plot != null:
		var soil: Soil = _plot.cells[_center].soil
		var diversity: Dictionary[int, bool] = {}
		var biomass: float
		var count: float
		for cell: Population.Cell in _plot.cells.values():
			for id: int in cell.residents:
				var cohort: Population.Cohort = cell.residents[id]
				biomass += cohort.biomass
				count += cohort.count()
				if cohort.count() > 0.12:
					diversity[id] = true
		_status.text = "Experimento isolado • %d espécies no catálogo\nDia %d de %d • 9 células de 32 m\n%.1f plantas esperadas • %d espécies • %.2f biomassa\nCentro: água %.0f%% • fertilidade %.0f%% • cobertura %.0f%%" % [
				_catalog.species.size(), _plot.day, _target_day, count, diversity.size(), biomass,
				soil.water * 100.0, soil.fertility * 100.0, soil.cover * 100.0]
	if _species.selected < 0:
		_info.text = "Nenhuma espécie corresponde aos filtros."
		return
	var genome: Genome = _catalog.species[_species.get_selected_id()]
	var fit: String = ""
	if _plot != null:
		for offset: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
			var cell: Population.Cell = _plot.cells[_center + offset]
			fit += " %.0f%%" % (Habitat.score(genome, cell.soil) * 100.0)
	_info.text = "%s · %s\n%s • %.2f–%.2f m • maturidade em %d dias\nÁgua %.0f%% • luz %.0f%% • nutrientes %.0f%%\nAdequação no centro / norte / oeste / sul / leste:%s" % [
			genome.family, Genome.RARITIES[genome.rarity], Genome.TYPES[genome.functional_type],
			genome.height_m.x, genome.height_m.y, genome.maturity_days, genome.water * 100.0,
			genome.light * 100.0, genome.nutrients * 100.0, fit]
