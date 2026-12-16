extends VBoxContainer

const Field = preload("res://procedural/terrain/world_field.gd")
const Atlas = Field.Climate.Atlas
const Ecology = preload("res://procedural/flora/world_ecology.gd")
const Clock = preload("res://core/time/world_time.gd")
const Atmosphere = preload("res://procedural/biomes/climate_grid.gd")

signal travel_requested(point: Vector2)
var field: Field
var ecology: Ecology
var clock: Clock
var atmosphere: Atmosphere
var _names := OptionButton.new()
var _details := Label.new()
var _visit := Button.new()
var _confirm := ConfirmationDialog.new()
var _season_shift: int
var _refresh_at: int


func _ready() -> void:
	for title: String in Atlas.NAMES:
		_names.add_item(title)
	add_child(_names)
	_names.item_selected.connect(func(_index: int) -> void: _refresh())
	_visit.text = "Viajar para o bioma selecionado"
	_visit.pressed.connect(_travel)
	_visit.theme_type_variation = &"Primary"
	add_child(_visit)
	var time := HBoxContainer.new()
	add_child(time)
	for choice: Vector2i in [Vector2i(8, 0), Vector2i(12, 0), Vector2i(18, 0), Vector2i(23, 0)]:
		var button := Button.new()
		button.text = "%02d:00" % choice.x
		button.pressed.connect(_jump_hour.bind(choice.x))
		time.add_child(button)
	var seasons := OptionButton.new()
	for title: String in ["Selecionar estação", "Primavera", "Verão", "Outono", "Inverno"]:
		seasons.add_item(title)
	seasons.item_selected.connect(func(index: int) -> void:
		if index > 0 and clock != null:
			_choose_season(index - 1)
		seasons.select(0))
	add_child(seasons)
	add_child(_confirm)
	_confirm.confirmed.connect(func() -> void:
		if clock != null:
			clock.advance(_season_shift))
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_details)
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	if now >= _refresh_at:
		_refresh()
		_refresh_at = now + 750


func _refresh() -> void:
	var enabled: bool = field != null and field.climate.atlas != null
	_names.disabled = not enabled
	_visit.disabled = not enabled
	if not enabled:
		_details.text = "Mundo clássico aberto pela lista de saves. Ao abrir o jogo, a versão regional usa a mesma seed."
		return
	var atlas: Atlas = field.climate.atlas
	var id: int = _names.selected
	var point: Vector2 = atlas.destinations[id]
	_visit.disabled = not point.is_finite()
	if not point.is_finite():
		_details.text = "Sem destino terrestre na amostragem regional."
		return
	var height: float = field.height(point.x, point.y)
	var weather: Atmosphere.Weather = atmosphere.sample(point, mini(clock.minute, atmosphere.minute + 59), height)
	var seen: Dictionary[int, bool] = {}
	for cell: Ecology.Population.Cell in ecology.population.cells.values():
		if cell.soil.biome == id:
			for species_id: int in cell.residents:
				seen[species_id] = true
	var compatible: Array = ecology.population.catalog.registry.by_biome.get(id, [])
	_details.text = ("Área terrestre estimada %.1f%% · destino %.0f, %.0f m\n"
		+ "Altitude %.1f m · %.1f °C · umidade %.0f%% · chuva %.2f mm/h\n"
		+ "%d espécies associadas · %d residentes nas células carregadas\nAgenda ecológica %.2f ms") % [
		atlas.area[id] * 100.0, point.x, point.y, height, weather.temperature, weather.moisture * 100.0, weather.rain,
		compatible.size(), seen.size(), ecology.last_usec / 1000.0]


func _travel() -> void:
	if field != null and field.climate.atlas != null:
		var destination: Vector2 = field.climate.atlas.destinations[_names.selected]
		if destination.is_finite():
			travel_requested.emit(destination)


func _jump_hour(hour: int) -> void:
	if clock != null:
		var delta: int = posmod(hour * 60 - clock.minute, Clock.MINUTES_PER_DAY)
		clock.advance(delta)


func _choose_season(season: int) -> void:
	var year: int = clock.days_per_month * clock.months_per_year * Clock.MINUTES_PER_DAY
	var target: int = roundi(year * (float(season) + 0.24) / 4.0)
	_season_shift = posmod(target + 12 * 60 - clock.minute, year)
	_confirm.dialog_text = "Avançar %.1f dias no mundo para chegar à estação escolhida?" % (
			float(_season_shift) / Clock.MINUTES_PER_DAY)
	_confirm.popup_centered()
