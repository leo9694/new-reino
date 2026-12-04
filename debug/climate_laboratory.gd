extends VBoxContainer

const Grid = preload("res://procedural/biomes/climate_grid.gd")
const Phenology = preload("res://procedural/flora/plant_phenology.gd")
const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const Map = preload("res://debug/geography_map.gd")

const LAYERS: Array[String] = ["Temperatura", "Umidade", "Chuva", "Ventos", "Evaporação",
		"Regiões", "Eventos", "Orografia", "Produtividade"]
const SCENARIOS: Array[String] = ["Condições do mundo", "Seca", "Chuva intensa", "Onda de calor", "Período frio"]

var grid: Grid
var clock: Grid.Clock
var catalog: Catalog
var player: Vector2
var _weather := Label.new()
var _details := Label.new()
var _layer := OptionButton.new()
var _scenario := OptionButton.new()
var _species := OptionButton.new()
var _map := Map.new()
var _confirm := ConfirmationDialog.new()
var _advance_by: int
var _last_hour: int = -1
var _refresh_at: int


func _ready() -> void:
	_weather.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_weather)
	var shortcuts := HFlowContainer.new()
	add_child(shortcuts)
	_button(shortcuts, "+1 hora climática", func() -> void: _ask(60))
	_button(shortcuts, "+1 dia climático", func() -> void: _ask(Grid.Clock.MINUTES_PER_DAY))
	_button(shortcuts, "+1 estação", func() -> void: _ask(roundi(_year_minutes() * 0.25)))
	_button(shortcuts, "+1 ano climático", func() -> void: _ask(_year_minutes()))
	_confirm.title = "Avançar o relógio global"
	_confirm.dialog_text = "O avanço afeta a flora e a hidrologia do mundo salvo."
	_confirm.confirmed.connect(func() -> void: clock.advance(_advance_by))
	add_child(_confirm)
	for item: String in LAYERS:
		_layer.add_item(item)
	_layer.item_selected.connect(func(_index: int) -> void: _last_hour = -1)
	add_child(_layer)
	_map.show_compass = true
	_map.picked.connect(func(_point: Vector2) -> void: _refresh_at = 0)
	add_child(_map)
	_map.custom_minimum_size.y = 220
	for item: String in SCENARIOS:
		_scenario.add_item(item)
	_scenario.item_selected.connect(func(_index: int) -> void: _refresh_at = 0)
	add_child(_scenario)
	add_child(_species)
	_species.item_selected.connect(func(_index: int) -> void: _refresh_at = 0)
	_button(self, "Restaurar experimento", _reset_experiment)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_details)


func configure(next_grid: Grid, next_clock: Grid.Clock, species: Catalog) -> void:
	grid = next_grid
	clock = next_clock
	catalog = species
	_confirm.hide()
	_advance_by = 0
	_map.half_extent = grid.extent
	_map.selection = Vector2.INF
	_map.zoom = 1.0
	_map.texture = null
	_species.clear()
	for plant: Catalog.Genome in catalog.species:
		_species.add_item(plant.name)
	_reset_experiment()
	_last_hour = -1


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or grid == null or Time.get_ticks_msec() < _refresh_at:
		return
	_refresh_at = Time.get_ticks_msec() + 450
	var current: Grid.Weather = grid.sample(player, clock.minute)
	_weather.text = "%s · %s · %.0f%% do ano\n%s\nGrade %d × %d · última fatia %.2f ms · atraso %d min" % [
			clock.label(), Grid.Seasons.label(current.annual), current.annual * 100.0, _brief(current),
			grid.dimensions.x, grid.dimensions.y, grid.last_usec / 1000.0, maxi(0, clock.minute - grid.minute - 59)]
	if current.event != Grid.Weather.Event.CLEAR:
		_weather.text += "\nEvento no minuto %d · duração %.1f h · alcance %.1f km" % [
				current.event_start, current.event_length / 60.0, current.event_radius / 1000.0]
	_weather.text += "\nBalanço da grade · fontes %.2f · condensação %.2f · transporte líquido %.3f" % [
			grid.balance.x, grid.balance.y, grid.balance.z]
	if _last_hour != grid.minute:
		_draw_map()
		_last_hour = grid.minute
	_map.player = player
	_map.queue_redraw()
	var point: Vector2 = _map.selection if _map.selection.is_finite() else player
	var base: Grid.Weather = grid.sample(point, clock.minute)
	var experiment: Grid.Weather = grid.sample(point, clock.minute)
	var water: float = clampf(0.22 + base.rain_mean * 0.22, 0.06, 0.74)
	match _scenario.selected:
		1:
			experiment.rain = 0.0
			experiment.rain_mean = 0.0
			experiment.moisture = 0.14
			water = 0.04
		2:
			experiment.rain = 3.0
			experiment.rain_mean = 1.3
			experiment.moisture = 0.92
			water = 0.58
		3: experiment.temperature += 14.0
		4: experiment.temperature -= 16.0
	var plant: Catalog.Genome = catalog.species[_species.selected]
	var phase: Vector4 = Phenology.response(plant, experiment, water)
	_details.text = "Inspeção (%.0f, %.0f m)\n%s\n\nEnsaio isolado · %s\n%s\n%s · vigor %.0f%% · flores %.0f%% · frutos %.0f%% · folhas %.0f%%\nForçante hídrica %.2f× · média recente %.2f mm/h" % [
			point.x, point.y, _brief(base), SCENARIOS[_scenario.selected], _brief(experiment), plant.name,
			phase.x * 100.0, phase.y * 100.0, phase.z * 100.0, phase.w * 100.0,
			experiment.rain_factor(), experiment.rain_mean]


func _draw_map() -> void:
	var image := Image.create_empty(grid.dimensions.x, grid.dimensions.y, false, Image.FORMAT_RGB8)
	for y: int in range(grid.dimensions.y):
		for x: int in range(grid.dimensions.x):
			var index: int = y * grid.dimensions.x + x
			var data: Grid.Weather = grid.sample(grid.center(index), clock.minute)
			var amount: float
			match _layer.selected:
				0: amount = inverse_lerp(-8.0, 45.0, data.temperature)
				1: amount = data.moisture
				2: amount = data.rain / 2.5
				3:
					image.set_pixel(x, y, Color.from_hsv(fposmod(data.wind.angle() / TAU, 1.0), 0.65, clampf(data.wind.length() / 14.0, 0.22, 1.0)))
					continue
				4: amount = data.evaporation / 2.0
				5: amount = float(posmod(x + y, 2)) * 0.6 + 0.15
				6:
					image.set_pixel(x, y, Color.from_hsv(float(data.event) / Grid.Weather.EVENT_NAMES.size(), 0.72, maxf(0.12, data.intensity)))
					continue
				7: amount = inverse_lerp(-43.0, 72.0, grid._base[index].z)
				_: amount = data.moisture * smoothstep(2.0, 21.0, data.temperature) * (0.4 + data.daylight_hours / 24.0)
			image.set_pixel(x, y, Color("#293e72").lerp(Color("#f2cb83"), clampf(amount, 0.0, 1.0)))
	_map.texture = ImageTexture.create_from_image(image)


static func _brief(data: Grid.Weather) -> String:
	return "%.1f °C · umidade %.0f%% · nuvens %.0f%%\nChuva %.2f mm/h · evap. %.2f× · dia %.1f h\nVento %.1f m/s para %03.0f° · pressão %.0f%%\n%s (%.0f%%)" % [
			data.temperature, data.moisture * 100.0, data.cloud * 100.0, data.rain, data.evaporation,
			data.daylight_hours, data.wind.length(), fposmod(rad_to_deg(data.wind.angle()) + 90.0, 360.0), data.pressure * 100.0,
			Grid.Weather.EVENT_NAMES[data.event], data.intensity * 100.0]


func _year_minutes() -> int:
	return clock.days_per_month * clock.months_per_year * Grid.Clock.MINUTES_PER_DAY


func _ask(amount: int) -> void:
	_advance_by = amount
	_confirm.popup_centered()


func _reset_experiment() -> void:
	_scenario.select(0)
	_refresh_at = 0


static func _button(parent: Control, text_value: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text_value
	button.pressed.connect(callback)
	parent.add_child(button)
