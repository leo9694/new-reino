extends VBoxContainer

signal track_requested(point: Vector2)

const Clock = preload("res://core/time/world_time.gd")
const Ecology = preload("res://procedural/flora/world_ecology.gd")

var clock: Clock
var ecology: Ecology
var _status: Label
var _population: Label
var _speed: SpinBox
var _day_length: SpinBox
var _radius: SpinBox
var _month_days: SpinBox
var _year_months: SpinBox
var _plants: OptionButton
var _candidates: Array[Ecology.Recruits.Recruit] = []
var _visible_recruits: Callable
var _pause: CheckBox
var _confirmation: ConfirmationDialog
var _request: Callable
var _refresh_in: float


func _ready() -> void:
	_status = _label()
	_pause = CheckBox.new()
	_pause.text = "Pausar o tempo global"
	_pause.toggled.connect(func(paused: bool) -> void:
		if clock != null:
			clock.paused = paused)
	add_child(_pause)
	_day_length = _number("Minutos reais por dia", 1.0, 1440.0, 0.5)
	_speed = _number("Velocidade do tempo ×", 1.0, 600.0, 1.0)
	_radius = _number("Raio ecológico em células de 32 m", 1.0, 3.0, 1.0)
	_month_days = _number("Dias por mês", 1, 100, 1)
	_year_months = _number("Meses por ano", 1, 24, 1)
	_button(self, "Aplicar relógio e área", func() -> void: _confirm(
		"Aplicar o ritmo do relógio ao mundo atual?", _apply_settings))
	var jumps := HFlowContainer.new()
	add_child(jumps)
	_button(jumps, "+1 hora", _jump.bind(60))
	_button(jumps, "+1 dia", _jump.bind(1440))
	_button(jumps, "+1 mês", func() -> void: _jump(clock.days_per_month * Clock.MINUTES_PER_DAY))
	_button(jumps, "+1 ano", func() -> void: _jump(clock.days_per_month * clock.months_per_year * Clock.MINUTES_PER_DAY))
	_plants = OptionButton.new()
	_plants.add_item("Plantas vivas próximas")
	add_child(_plants)
	_button(self, "Acompanhar planta selecionada", _track)
	_population = _label()
	_confirmation = ConfirmationDialog.new()
	_confirmation.title = "Alterar o tempo do mundo"
	_confirmation.confirmed.connect(func() -> void:
		if _request.is_valid():
			_request.call()
		_request = Callable())
	add_child(_confirmation)


func configure(next_clock: Clock, next_ecology: Ecology, visible_recruits: Callable) -> void:
	clock = next_clock
	ecology = next_ecology
	_visible_recruits = visible_recruits
	_confirmation.hide()
	_request = Callable()
	_candidates.clear()
	_plants.select(0)
	_sync(_speed, clock.speed)
	_sync(_day_length, clock.seconds_per_day / 60.0)
	_sync(_radius, ecology.radius)
	_sync(_month_days, clock.days_per_month)
	_sync(_year_months, clock.months_per_year)
	_pause.set_pressed_no_signal(clock.paused)
	_refresh_in = 0.0


func _process(delta: float) -> void:
	if clock == null or not is_visible_in_tree():
		return
	_refresh_in -= delta
	if _refresh_in > 0.0:
		return
	_refresh_in = 0.30
	_status.text = "%s\nIdade do mundo: %d dias · velocidade ×%.0f\nEcologia mundial · última atualização no dia %d" % [
			clock.label(), clock.day(), clock.speed, ecology.last_update_day]
	var near: int = 0
	var middle: int = 0
	var distant: int = 0
	for key: Vector2i in ecology.population.cells:
		var gap: int = ecology._distance(key)
		if gap <= Ecology.NEAR_RADIUS:
			near += 1
		elif gap <= ecology.radius:
			middle += 1
		else:
			distant += 1
	_population.text = "%d próximas · %d intermediárias · %d em cache\n%d descarregamentos nesta sessão · %.2f ms na última fatia" % [
			near, middle, distant, ecology.unloaded, ecology.last_usec / 1000.0]
	if not _plants.get_popup().visible:
		_refresh_plants()
	var cell: Ecology.Population.Cell = ecology.population.cells.get(ecology.center)
	if cell == null:
		return
	_population.text += "\n\nCélula atual · cobertura %.0f%% · água %.0f%%\nGerminações %.1f · perdas %.1f · sementes produzidas %.1f" % [
			cell.soil.cover * 100.0, cell.soil.water * 100.0, cell.germinated, cell.deaths, cell.seeds_produced]
	var kinds := [Ecology.Resources.Kind.EDIBLE, Ecology.Resources.Kind.FRUIT, Ecology.Resources.Kind.SEEDS, Ecology.Resources.Kind.WOOD]
	var stock := PackedStringArray()
	for kind: Ecology.Resources.Kind in kinds:
		stock.append("%.2f" % ecology.query_resource(ecology.center, kind))
	_population.text += "\nComestível %s · frutos %s · sementes %s · madeira %s" % Array(stock)
	var species: Array[int] = cell.residents.keys()
	species.sort_custom(func(a: int, b: int) -> bool: return cell.residents[a].count() > cell.residents[b].count())
	for i: int in range(mini(8, species.size())):
		var id: int = species[i]
		var cohort: Ecology.Population.Cohort = cell.residents[id]
		_population.text += "\n%s · %.2f plantas · %.2f biomassa" % [ecology.population.catalog.by_id[id].name,
				cohort.count(), cohort.biomass]


func _apply_settings() -> void:
	_speed.apply()
	_day_length.apply()
	_radius.apply()
	_month_days.apply()
	_year_months.apply()
	clock.speed = _speed.value
	clock.seconds_per_day = _day_length.value * 60.0
	clock.days_per_month = int(_month_days.value)
	clock.months_per_year = int(_year_months.value)
	ecology.radius = int(_radius.value)


func _refresh_plants() -> void:
	var point: Vector2 = _candidates[_plants.selected - 1].point if _plants.selected > 0 else Vector2.INF
	_candidates = _visible_recruits.call()
	_plants.clear()
	_plants.add_item("Plantas vivas próximas")
	for i: int in range(_candidates.size()):
		var plant: Ecology.Recruits.Recruit = _candidates[i]
		_plants.add_item("%s · X %.0f, Z %.0f" % [plant.species.name, plant.point.x, plant.point.y])
		if plant.point == point:
			_plants.select(i + 1)


func _track() -> void:
	var point: Vector2 = _candidates[_plants.selected - 1].point if _plants.selected > 0 else Vector2.INF
	track_requested.emit(point)


static func _sync(input: SpinBox, value: float) -> void:
	input.value = value
	input.get_line_edit().text = str(input.value)


func _jump(minutes: int) -> void:
	if clock != null:
		_confirm("Avançar %d minutos no mundo? A flora recuperará os dias em lotes." % minutes,
				func() -> void: clock.advance(minutes))


func _confirm(message: String, action: Callable) -> void:
	if clock == null:
		return
	_request = action
	_confirmation.dialog_text = message
	_confirmation.popup_centered()


func _label() -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label


func _number(title: String, low: float, high: float, step: float) -> SpinBox:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var input := SpinBox.new()
	input.min_value = low
	input.max_value = high
	input.step = step
	row.add_child(input)
	add_child(row)
	return input


func _button(parent: Control, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
