extends VBoxContainer
## The ecological experiment publishes a read-only view around its sampled area.

signal travel_requested(species: Genome, point: Vector2, soil: Soil)

const Gallery = preload("res://debug/botanical_gallery.gd")
const Botanical = preload("res://rendering/botanical_cache.gd")
const State = preload("res://procedural/flora/flora_state.gd")
const PreviewData = preload("res://procedural/flora/flora_preview_data.gd")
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
const GeographyMap = preload("res://debug/genome_distribution_map.gd")
const Ecology = preload("res://procedural/flora/world_ecology.gd")

var stream: Manager
var botanical: Botanical
var _gallery: Gallery
var position_global: Vector2
var world_seed: int
var world_signature: int
var _field: Field
var _catalog: Catalog
var ecology: Ecology
var _geography_map: GeographyMap
var _genera: OptionButton
var _plot: Population
var _center: Vector2i
var _target_day: int
var _running: CheckButton
var _clock_buttons: Array[Button] = []
var _clock_status: Label
var _clock_start_day: int = -1
var _clock_start_metrics: Vector3
var _clock_metrics: Vector3
var _resolution: OptionButton
var _abundance: HSlider
var _map_view: OptionButton
var _map_grid: Array[Label] = []
var _save_status: Label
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
var _next_preview: int


func _ready() -> void:
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	_biomes = _select(self, ["Todos os biomas"] + Catalog.Atlas.NAMES.slice(0, 2))
	var filters := HBoxContainer.new()
	add_child(filters)
	_families = _select(filters, ["Todas as famílias"] + Catalog.Registry.FAMILIES)
	_rarities = _select(filters, ["Todas as raridades"] + Genome.RARITIES)
	_genera = _select(self, ["Todos os gêneros"])
	_families.item_selected.connect(_filter_genera)
	for filter: OptionButton in [_biomes, _genera, _rarities]:
		filter.item_selected.connect(_filter)
	_species = _select(self, [])
	_species.item_selected.connect(func(_index: int) -> void: _selection_changed())
	_travel = _button(self, "Ir até a espécie selecionada", _travel_to_species)
	_travel.theme_type_variation = &"Primary"
	_travel.disabled = true
	_travel_status = Label.new()
	_travel_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_travel_status.hide()
	add_child(_travel_status)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_info)
	var open := CheckButton.new()
	open.text = "Comparação botânica 3D"
	add_child(open)
	_gallery = Gallery.new()
	_gallery.cache = botanical
	_gallery.hide()
	add_child(_gallery)
	open.toggled.connect(func(enabled: bool) -> void: _gallery.visible = enabled)
	_button(self, "Comparar com espécie do mesmo gênero", _compare_relative)
	var map_toggle := CheckButton.new()
	map_toggle.text = "Distribuição genética mundial"
	add_child(map_toggle)
	_geography_map = GeographyMap.new()
	_geography_map.hide()
	add_child(_geography_map)
	map_toggle.toggled.connect(func(enabled: bool) -> void: _geography_map.visible = enabled)
	add_child(HSeparator.new())
	var scope := Label.new()
	scope.text = "O tempo atualiza a vegetação da área amostrada (96 × 96 m). A idade do exemplar 3D tem um controle próprio."
	scope.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(scope)
	_button(self, "Voltar à flora do mundo", func() -> void:
		_running.set_pressed_no_signal(false)
		if _plot != null:
			_target_day = _plot.day
		stream.set_flora_preview({}, -1)
		_update_clock())
	_button(self, "Amostrar área atual / restaurar", _reset)
	_weather = _select(self, ["Chuva normal", "Seca", "Chuva intensa"])
	_resolution = _select(self, ["Passo diário", "Passo semanal", "Passo mensal"])
	var density := HBoxContainer.new()
	add_child(density)
	var caption := Label.new()
	caption.text = "Abundância potencial"
	density.add_child(caption)
	_abundance = HSlider.new()
	_abundance.max_value = 1.0
	_abundance.step = 0.05
	_abundance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_abundance.value_changed.connect(func(value: float) -> void:
		if _plot != null:
			_plot.abundance = value)
	density.add_child(_abundance)
	var clock := HBoxContainer.new()
	add_child(clock)
	_clock_buttons.append(_button(clock, "+1 dia", _advance_manual.bind(1)))
	_clock_buttons.append(_button(clock, "+1 mês", _advance_manual.bind(30)))
	_clock_buttons.append(_button(clock, "+1 ano", _advance_manual.bind(365)))
	_running = CheckButton.new()
	_running.text = "Rodar"
	_running.toggled.connect(func(enabled: bool) -> void:
		if enabled and _plot != null:
			_begin_clock_comparison()
		elif _plot != null and stream.flora_preview_day >= 0 and _plot.day != stream.flora_preview_day:
			_publish_preview()
		_update_clock())
	clock.add_child(_running)
	_clock_status = Label.new()
	_clock_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_clock_status)
	_update_clock()
	var persistence := HBoxContainer.new()
	add_child(persistence)
	_button(persistence, "Salvar experimento", _save_plot)
	_button(persistence, "Carregar experimento", _load_plot)
	_save_status = Label.new()
	_save_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_save_status)
	_map_view = _select(self, ["Cobertura", "Água no solo", "Fertilidade", "Competição", "Espécie selecionada", "Adequação"])
	_map_view.item_selected.connect(func(_index: int) -> void: _inspect())
	var map := GridContainer.new()
	map.columns = 3
	add_child(map)
	for i: int in range(9):
		var tile := Label.new()
		tile.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(70, 25)
		map.add_child(tile)
		_map_grid.append(tile)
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
		_catalog = ecology.population.catalog if ecology != null else Catalog.new(world_seed)
		_biomes.clear()
		_biomes.add_item("Todos os biomas")
		for region: String in Catalog.Atlas.NAMES.slice(0, Catalog.Atlas.NAMES.size() if _catalog.registry.regional else 2):
			_biomes.add_item(region)
		_gallery.reset_selection()
		_plot = null
		_filter_genera(0)
		_reset()
	if _capture_requested:
		_capture_area()
	if _search != null:
		_update_search()
	if _plot == null or _capture_requested:
		return
	if _running.button_pressed and _target_day <= _plot.day:
		_last_frame += delta
		var days: int = floori(_last_frame * 8.0)
		if days > 0:
			_last_frame -= days / 8.0
			_target_day += days
	if _target_day > _plot.day:
		var deadline: int = Time.get_ticks_usec() + 1200
		var rain: float = [1.0, 0.15, 2.4][_weather.selected]
		while _target_day > _plot.day and Time.get_ticks_usec() < deadline:
			_plot.advance_toward(_target_day, rain, [1, 7, 30][_resolution.selected])
		_inspect()
		if _running.button_pressed or _plot.day < _target_day:
			if Time.get_ticks_msec() >= _next_preview:
				_publish_preview()
		else:
			_publish_preview()


func _reset() -> void:
	_capture_requested = true
	_clock_start_day = -1
	_running.set_pressed_no_signal(false)
	if stream.flora_preview_day >= 0:
		stream.set_flora_preview({}, -1)
	_next_preview = 0
	_status.text = "Aguardando amostra hidrológica da área…"
	_update_clock()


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
	_plot.abundance = _abundance.value
	for key: Vector2i in soils:
		_plot.add_cell(key, soils[key])
	_target_day = 0
	_last_frame = 0.0
	_running.set_pressed_no_signal(false)
	_weather.select(0)
	_capture_requested = false
	_inspect()


func _save_path() -> String:
	return "user://flora_%d_%d.dat" % [world_seed, world_signature]


func _save_plot() -> void:
	if _plot == null or _capture_requested:
		return
	var data: Dictionary = State.snapshot(_plot, _center)
	data["weather"] = _weather.selected
	data["resolution"] = _resolution.selected
	var result: Error = State.save(_save_path(), data)
	_save_status.text = "Experimento salvo no dia %d." % _plot.day if result == OK else "Falha ao salvar o experimento."


func _load_plot() -> void:
	if _catalog == null:
		return
	_restore_plot(State.load_snapshot(_save_path()))


func _restore_plot(data: Dictionary) -> void:
	var restored: Population = State.restore(_catalog, data)
	if restored == null or restored.cells.size() != 9:
		_save_status.text = "Nenhum experimento compatível para este mundo."
		return
	var center: Vector2i = data.center
	for z: int in range(-1, 2):
		for x: int in range(-1, 2):
			if not restored.cells.has(center + Vector2i(x, z)):
				_save_status.text = "A área salva está incompleta."
				return
	_center = center
	_plot = restored
	_target_day = restored.day
	_clock_start_day = -1
	_last_frame = 0.0
	_running.set_pressed_no_signal(false)
	_capture_requested = false
	_abundance.value = restored.abundance
	_weather.select(clampi(int(data.get("weather", 0)), 0, 2))
	_resolution.select(clampi(int(data.get("resolution", 0)), 0, 2))
	_save_status.text = "Experimento carregado no dia %d." % restored.day
	_inspect()
	_publish_preview()


func _publish_preview() -> void:
	_next_preview = Time.get_ticks_msec() + 450
	stream.set_flora_preview(PreviewData.snapshot(_plot), _plot.day)


func _update_map(plant: Genome) -> void:
	if _plot == null:
		return
	for i: int in range(9):
		var cell: Population.Cell = _plot.cells[_center + Vector2i(i % 3 - 1, floori(i / 3.0) - 1)]
		var value: float
		match _map_view.selected:
			0: value = cell.soil.cover
			1: value = cell.soil.water
			2: value = cell.soil.fertility
			3: value = cell.pressure
			4:
				var cohort: Population.Cohort = cell.residents.get(plant.id) if plant != null else null
				value = cohort.count() if cohort != null else 0.0
			5: value = Habitat.score(plant, cell.soil) if plant != null else 0.0
		var label: Label = _map_grid[i]
		label.text = "%s%.1f" % ["• " if i == 4 else "", value] if _map_view.selected == 4 else "%.0f%%" % (value * 100.0)
		label.modulate = Color("#a1bcce").lerp(Color("#dbef81"), clampf(value, 0.0, 1.0))


func _advance_manual(days: int) -> void:
	if _plot == null or _capture_requested:
		return
	if _target_day <= _plot.day:
		_begin_clock_comparison()
	_target_day += days
	_update_clock()


func _begin_clock_comparison() -> void:
	_clock_start_day = _plot.day
	_clock_start_metrics = _clock_metrics


func _update_clock() -> void:
	var ready: bool = _plot != null and not _capture_requested
	for button: Button in _clock_buttons:
		button.disabled = not ready
	_running.disabled = not ready
	if not ready:
		_clock_status.text = "Aguardando a amostra local para iniciar o relógio."
		return
	var progress: String = "Dia %d" % _plot.day
	if _target_day > _plot.day:
		progress += " · avançando até o dia %d…" % _target_day
	elif _running.button_pressed:
		progress += " · rodando"
	if _clock_start_day >= 0 and _plot.day > _clock_start_day:
		var change: Vector3 = _clock_metrics - _clock_start_metrics
		progress += "\nDesde o dia %d: %+.2f plantas esperadas · %+.2f biomassa · %+.1f pp de água no centro" % [
				_clock_start_day, change.x, change.y, change.z * 100.0]
	_clock_status.text = progress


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
		if (_biomes.selected > 0 and plant.biome_affinities[_biomes.selected - 1] <= 0.0
				or _families.selected > 0 and _families.selected - 1 != plant.family_id
				or _genera.get_selected_id() > 0 and _genera.get_selected_id() - 1 != plant.genus_id
				or _rarities.selected > 0 and _rarities.selected - 1 != plant.rarity):
			continue
		_species.add_item(plant.name, i)
	_selection_changed()


func _filter_genera(_index: int) -> void:
	_genera.clear()
	_genera.add_item("Todos os gêneros", 0)
	var ids: Array[int] = _catalog.registry.by_genus.keys()
	ids.sort()
	for id: int in ids:
		if _families.selected == 0 or floori(float(id) / Catalog.Registry.GENERA.size()) == _families.selected - 1:
			_genera.add_item(Catalog.Registry.genus_name(id), id + 1)
	_filter(0)


func _compare_relative() -> void:
	if _species.selected < 0:
		return
	var plant: Genome = _catalog.species[_species.get_selected_id()]
	for relative: Genome in _catalog.registry.by_genus[plant.genus_id]:
		if relative != plant:
			_gallery.show()
			_gallery.compare_relative(relative)
			return
	_travel_status.text = "Este gênero tem uma espécie no catálogo atual."
	_travel_status.show()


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
		_clock_metrics = Vector3(count, biomass, soil.water)
		_status.text = "Experimento isolado • %d espécies no catálogo\nDia %d de %d • 9 células de 32 m\n%.1f plantas esperadas • %d espécies • %.2f biomassa\nCentro: água %.0f%% • fertilidade %.0f%% • cobertura %.0f%%" % [
				_catalog.species.size(), _plot.day, _target_day, count, diversity.size(), biomass,
				soil.water * 100.0, soil.fertility * 100.0, soil.cover * 100.0]
	_update_clock()
	if _species.selected < 0:
		_info.text = "Nenhuma espécie corresponde aos filtros."
		_gallery.select_plant(null, stream.art)
		_geography_map.configure(_field, ecology, null)
		_update_map(null)
		return
	var genome: Genome = _catalog.species[_species.get_selected_id()]
	_gallery.select_plant(genome, stream.art)
	_geography_map.configure(_field, ecology, genome)
	_update_map(genome)
	var fit: String = ""
	if _plot != null:
		for offset: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
			var cell: Population.Cell = _plot.cells[_center + offset]
			fit += " %.0f%%" % (Habitat.score(genome, cell.soil) * 100.0)
	_info.text = "%s · %s\n%s • %.2f–%.2f m • maturidade em %d dias\nÁgua %.0f%% • luz %.0f%% • nutrientes %.0f%%\nAdequação no centro / norte / oeste / sul / leste:%s" % [
			genome.family, Genome.RARITIES[genome.rarity], Genome.TYPES[genome.functional_type],
			genome.height_m.x, genome.height_m.y, genome.maturity_days, genome.water * 100.0,
			genome.light * 100.0, genome.nutrients * 100.0, fit]
	var traits: Vector4 = _catalog.registry.genus_traits[genome.genus_id]
	var family: Vector4 = _catalog.registry.family_traits[genome.family_id]
	_info.text += "\n%s · espécie %d\nLinhagem (térmica, hídrica, porte, dispersão)\nFamília %s\nGênero %s\nEspécie %s\nAfinidade florestal %.0f%% · deserto %.0f%%\nEcótipos típico, xérico e ribeirinho · variedades A/B" % [
			Catalog.Registry.genus_name(genome.genus_id), genome.id, str(family.snapped(Vector4.ONE * 0.01)),
			str(traits.snapped(Vector4.ONE * 0.01)), str(genome.ancestry.snapped(Vector4.ONE * 0.01)),
			genome.biome_affinities[0] * 100.0, genome.biome_affinities[1] * 100.0]
	var supply: Population.ResourceProfile = ecology.population.resource_profile(genome.id) if ecology != null \
			else Population.ResourceProfile.from_genome(genome)
	var resources: PackedStringArray = []
	for kind: int in range(supply.shares.size()):
		if supply.shares[kind] > 0.0:
			resources.append("%s %.0f%%" % [Population.ResourceProfile.LABELS[kind], supply.shares[kind] * 100.0])
	_info.text += "\nPotencial por tecido · %s" % " · ".join(resources)
