extends VBoxContainer

const Ecology = preload("res://procedural/flora/world_ecology.gd")
const Soil = Ecology.Soil
const State = Ecology.State
const Resources = Ecology.Resources
const Map = preload("res://debug/geography_map.gd")
const Manager = preload("res://world/chunk_manager.gd")
const LAYERS: Array[String] = ["Umidade", "Fertilidade", "Tipo de solo", "Nutrientes",
		"Matéria orgânica", "Produtividade", "Estresse hídrico", "Estresse nutricional"]

var biological: bool
var ecology: Ecology
var stream: Manager
var player: Vector2
var _map := Map.new()
var _layer := OptionButton.new()
var _kind := OptionButton.new()
var _species := OptionButton.new()
var _scenario := OptionButton.new()
var _amount := SpinBox.new()
var _status := Label.new()
var _output := Label.new()
var _plot: Ecology.Population
var _comparison: Ecology.Population
var _experiment_key: Vector2i
var _refresh_at: int
var _global_view: bool
var _atlas: Image
var _atlas_cursor: int


func _ready() -> void:
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_output.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	if biological:
		for title: String in Resources.Profile.LABELS:
			_kind.add_item(title)
		add_child(_kind)
		add_child(_species)
		_amount.min_value = 0.001
		_amount.max_value = 8.0
		_amount.step = 0.001
		_amount.value = 0.075
		_amount.prefix = "Consumo diário "
		add_child(_amount)
	else:
		for title: String in LAYERS:
			_layer.add_item(title)
		add_child(_layer)
		_layer.item_selected.connect(func(_index: int) -> void: _atlas = null)
		var toggle := CheckButton.new()
		toggle.text = "Potencial global"
		toggle.toggled.connect(func(active: bool) -> void:
			_global_view = active
			_atlas = null
			_map.texture = null
			_map.selection = Vector2.INF
			_map.zoom = 1.0
			_refresh_at = 0)
		add_child(toggle)
		for title: String in ["Clima habitual", "Seca", "Excesso de chuva", "Solo pobre", "Reciclagem"]:
			_scenario.add_item(title)
		add_child(_scenario)
	for field: Control in [_layer, _kind, _species, _scenario, _amount]:
		if field.get_parent() == null:
			add_child(field)
			field.hide()
	_map.show_compass = true
	_map.picked.connect(func(_point: Vector2) -> void: _refresh_at = 0)
	add_child(_map)
	add_child(_output)
	_add_action("Copiar área para experimento", _copy_experiment)
	_add_action("Avançar ensaio em 7 dias", _advance_experiment)


func configure(value: Ecology) -> void:
	ecology = value
	_plot = null
	_comparison = null
	_atlas = null
	_map.texture = null
	_map.selection = Vector2.INF
	_status.text = "Dados do mundo · os ensaios usam uma cópia da célula."
	if biological:
		_species.clear()
		_species.add_item("Todas as espécies")
		for plant: Ecology.Population.Genome in ecology.population.catalog.species:
			_species.add_item(plant.name)


func _process(_delta: float) -> void:
	if ecology == null or not is_visible_in_tree():
		return
	if _global_view and not biological:
		_build_atlas_slice()
	if Time.get_ticks_msec() < _refresh_at:
		return
	_refresh_at = Time.get_ticks_msec() + 700
	var observed: Vector2 = _map.selection if _map.selection.is_finite() else player
	var key := Vector2i((observed / Soil.CELL_METERS).floor())
	_map.player = player
	if not _global_view:
		_draw_local_map()
	_map.queue_redraw()
	var cell: Ecology.Population.Cell = ecology.population.cells.get(key)
	if cell == null or cell.soil.bucket == null:
		_output.text = "Área fora das células residentes. Explore a região para inspecionar os estoques reais."
		return
	if biological:
		var kind: Resources.Kind = _kind.selected as Resources.Kind
		var region := Vector2i((Vector2(key) / Ecology.REGION_CELLS).floor())
		var species: int = _species_id()
		var aggregate: Dictionary = ecology.region_resources(region, kind, species)
		var unit: String = "sementes esperadas" if kind == Resources.Kind.SEEDS else "kg secos/m²"
		_output.text = "Célula %s · %.4f %s\nRegião 256 m • %d/%d células • %.2f %s" % [
			key, ecology.query_resource(key, kind, species), unit, aggregate.cells, aggregate.possible,
			aggregate.available, "sementes esperadas" if kind == Resources.Kind.SEEDS else "kg secos"]
		if species != 0:
			var food: Dictionary = ecology.population.resource_profile(species).food_profile(int(kind) as Resources.Profile.Kind)
			_output.text += "\nEnergia %.1f MJ/kg · digestibilidade %.0f%% · altura %.2f m · fibras %.0f%%" % [
					food.digestible_mj_kg, food.digestibility * 100.0, food.height, food.fiber * 100.0]
		if cell.representative_birth >= 0 and ecology.population.catalog.by_id.has(cell.representative_species):
			var representative: int = cell.representative_species
			_output.text += "\nExemplar %s (dia %d) · parcela estimada %.4f" % [
					ecology.population.catalog.by_id[representative].name, cell.representative_birth,
					ecology.individual_resource(key, representative, cell.representative_birth, kind)]
	else:
		var bucket: Soil.Bucket = cell.soil.bucket
		var profile: Soil.Profile = bucket.profile
		var minerals: Vector3 = bucket.minerals + bucket.deep_minerals
		_output.text = "%s · %.2f m · %.1f °C\nAreia %.0f%% · argila %.0f%% · silte %.0f%%\nÁgua %.1f / %.1f mm · fertilidade %.0f%%\nN %.2f · P %.2f · K %.2f g/m² · matéria orgânica %.3f kg/m²\nDrenagem e excesso acumulados %.1f mm · absorção %.1f mm" % [
			Soil.Profile.LABELS[profile.kind], profile.depth, bucket.temperature, profile.texture.x * 100.0,
			profile.texture.y * 100.0, profile.texture.z * 100.0, bucket.liquid.x + bucket.liquid.y,
			profile.capacity.x + profile.capacity.y, cell.soil.fertility * 100.0, minerals.x, minerals.y,
			minerals.z, bucket.litter.x + bucket.litter.y, bucket.water_export, bucket.transpiration]


func _draw_local_map() -> void:
	var center := Vector2i((player / Soil.CELL_METERS).floor())
	# GeographyMap uses a global centered extent. Place the tile by adopting a local display origin.
	var image := Image.create_empty(9, 9, false, Image.FORMAT_RGB8)
	for y: int in range(9):
		for x: int in range(9):
			var cell: Ecology.Population.Cell = ecology.population.cells.get(center + Vector2i(x - 4, y - 4))
			var color := Color("#253443")
			if cell != null and cell.soil.bucket != null:
				color = _resource_color(cell.soil, cell, false)
			image.set_pixel(x, y, color)
	_map.half_extent = Vector2.ONE * Soil.CELL_METERS * 4.5
	_map.map_origin = Soil.center(center)
	_map.texture = ImageTexture.create_from_image(image)


func _build_atlas_slice() -> void:
	if stream == null or stream.field == null:
		return
	if _atlas == null:
		_atlas = Image.create_empty(32, 32, false, Image.FORMAT_RGB8)
		_atlas_cursor = 0
	if _atlas_cursor >= 1024:
		return
	var extent: Vector2 = stream.field.geography.half_extent
	for index: int in range(_atlas_cursor, mini(_atlas_cursor + 12, 1024)):
		var pixel := Vector2i(index % 32, floori(index / 32.0))
		var point: Vector2 = ((Vector2(pixel) + Vector2.ONE * 0.5) / 16.0 - Vector2.ONE) * extent
		var soil: Soil = Soil.sample_at(stream.field, point)
		soil.activate(point, ecology.population.catalog.world_seed)
		_atlas.set_pixelv(pixel, _resource_color(soil, null, true))
	_atlas_cursor += 12
	if _atlas_cursor >= 1024:
		_map.map_origin = Vector2.ZERO
		_map.half_extent = extent
		_map.texture = ImageTexture.create_from_image(_atlas)


func _resource_color(soil: Soil, cell: Ecology.Population.Cell, potential: bool) -> Color:
	var fraction: float = soil.bucket.hydration()
	if biological:
		fraction = Resources.stock(cell, ecology.population, _kind.selected as Resources.Kind, _species_id())
		fraction = 1.0 - exp(-fraction)
	else:
		match _layer.selected:
			1: fraction = soil.fertility
			2: return Color.from_hsv(float(soil.bucket.profile.kind) / Soil.Profile.LABELS.size(), 0.58, 0.71)
			3: fraction = soil.nutrients
			4: fraction = soil.organic
			5: fraction = soil.fertility * (soil.humidity if potential else soil.cover)
			6: fraction = 1.0 - fraction
			7: fraction = 1.0 - soil.nutrients
	return Color("#26365d").lerp(Color("#c9da84"), clampf(fraction, 0.0, 1.0))


func _copy_experiment() -> void:
	var point: Vector2 = _map.selection if _map.selection.is_finite() else player
	_experiment_key = Vector2i((point / Soil.CELL_METERS).floor())
	var source: Ecology.Population.Cell = ecology.population.cells.get(_experiment_key)
	if source == null or source.soil.bucket == null:
		_status.text = "Escolha uma célula residente para iniciar o ensaio."
		return
	var record := {"format": State.FORMAT, "flora": Ecology.Seed.FLORA_VERSION, "center": _experiment_key,
			"seed": ecology.population.catalog.world_seed, "day": source.last_day, "cells": [State.cell_row(_experiment_key, source)]}
	_plot = State.restore(ecology.population.catalog, record.duplicate(true))
	_comparison = State.restore(ecology.population.catalog, record.duplicate(true))
	_status.text = "Cópia isolada pronta · dia %d." % source.last_day


func _advance_experiment() -> void:
	if _plot == null or _comparison == null:
		_status.text = "Copie uma célula primeiro."
		return
	var cell: Ecology.Population.Cell = _plot.cells[_experiment_key]
	var reference: Ecology.Population.Cell = _comparison.cells[_experiment_key]
	var rain: float = [1.0, 0.0, 4.0, 1.0, 1.0][_scenario.selected] if not biological else 1.0
	var removed: float = 0.0
	if not biological and _scenario.selected == 3:
		cell.soil.bucket.minerals *= 0.25
		cell.soil.bucket.deep_minerals *= 0.25
	elif not biological and _scenario.selected == 4:
		cell.soil.bucket.deposit(0.25, 0.22)
	for day: int in range(7):
		if biological:
			if ecology.weather_for_cell.is_valid():
				var point: Vector2 = Soil.center(_experiment_key)
				cell.soil.current_weather = ecology.weather_for_cell.call(point, cell.soil, _plot.day + 1, 1)
				reference.soil.current_weather = ecology.weather_for_cell.call(point, reference.soil, _comparison.day + 1, 1)
			removed += Resources.harvest(cell, _plot, _kind.selected as Resources.Kind, _amount.value, _species_id())
		_plot.step(1, rain)
		_comparison.step(1, 1.0)
	_status.text = "Ensaio dia %d · consumo %.4f · fertilidade %.0f%% / controle %.0f%%\nÁgua %.1f mm · NPK reciclado %s g/m²" % [
		_plot.day, removed, cell.soil.fertility * 100.0, reference.soil.fertility * 100.0,
		cell.soil.bucket.liquid.x + cell.soil.bucket.liquid.y, str(cell.soil.bucket.mineralized.snapped(Vector3.ONE * 0.01))]


func _species_id() -> int:
	return ecology.population.catalog.species[_species.selected - 1].id if _species.selected > 0 else 0


func _add_action(title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	add_child(button)
