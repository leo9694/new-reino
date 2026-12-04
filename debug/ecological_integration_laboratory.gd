extends VBoxContainer
## Read-only sampler of resident ecological cells. History is local to the inspector.

const Ecology = preload("res://procedural/flora/world_ecology.gd")
const Soil = Ecology.Soil
const Population = Ecology.Population
const SAMPLE_INTERVAL_MS: int = 800
const MAX_SAMPLES: int = 6

var player: Vector2
var ecology: Ecology
var _pinned: CheckButton
var _details := Label.new()
var _history := Label.new()
var _samples: Array[Vector4] = []
var _cell := Vector2i.MAX
var _next_sample: int


func _ready() -> void:
	_pinned = CheckButton.new()
	_pinned.text = "Fixar célula observada"
	_pinned.toggled.connect(func(_active: bool) -> void: _next_sample = 0)
	add_child(_pinned)
	for label: Label in [_details, _history]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
	visibility_changed.connect(_visibility)
	_visibility()


func configure(world: Ecology) -> void:
	ecology = world
	_cell = Vector2i.MAX
	_samples.clear()
	_next_sample = 0
	_details.text = ""
	_history.text = ""


func _visibility() -> void:
	set_process(is_visible_in_tree())
	_next_sample = 0


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	if ecology == null or now < _next_sample:
		return
	_next_sample = now + SAMPLE_INTERVAL_MS
	var standing_in := Vector2i((player / Soil.CELL_METERS).floor())
	if _cell == Vector2i.MAX or (not _pinned.button_pressed and standing_in != _cell):
		_cell = standing_in
		_samples.clear()
	var cell: Population.Cell = ecology.population.cells.get(_cell)
	if cell == null or cell.soil.bucket == null:
		_details.text = "Célula %s fora da janela de simulação. Aproxime-se para inspecionar." % _cell
		if ecology.unreadable_count() > 0:
			_details.text += "\n%d registro(s) ilegível(is) preservado(s) na janela atual." % ecology.unreadable_count()
		_history.text = ""
		return
	_sample(cell)


func _sample(cell: Population.Cell) -> void:
	var bucket: Soil.Bucket = cell.soil.bucket
	var water: float = bucket.liquid.x + bucket.liquid.y
	var nutrients: Vector3 = bucket.minerals + bucket.deep_minerals
	var biomass: float = 0.0
	var roots: float = 0.0
	var largest: float = 0.0
	var dominant: String = ""
	for id: int in cell.residents:
		var cohort: Population.Cohort = cell.residents[id]
		biomass += cohort.biomass
		roots += Ecology.Resources.stock(cell, ecology.population, Ecology.Resources.Kind.ROOTS, id)
		if cohort.biomass > largest:
			largest = cohort.biomass
			var plant: Population.Genome = ecology.population.catalog.by_id[id]
			dominant = "%s · %s" % [plant.name, Population.Catalog.Registry.genus_name(plant.genus_id)]
	var rain: float = cell.soil.current_weather.rain if cell.soil.current_weather != null else 0.0
	var temperature: float = cell.soil.current_weather.temperature if cell.soil.current_weather != null else bucket.temperature
	var humidity: float = cell.soil.current_weather.moisture if cell.soil.current_weather != null else cell.soil.humidity
	_details.text = ("Célula %s · dia ecológico %d\n%.1f °C · chuva %.2f mm/h · umidade %.0f%%\n"
		+ "Água %.1f mm · hidratação %.0f%% · fertilidade %.0f%%\nN %.2f · P %.2f · K %.2f g/m²\n"
		+ "Matéria orgânica %.3f kg/m² · N reciclado %.2f g/m²\n%d coortes · biomassa %.3f · raízes %.3f kg/m²\n"
		+ "Germinação %.2f · mortes %.2f · sementes produzidas %.2f\n%s") % [
			_cell, cell.last_day, temperature, rain, humidity * 100.0, water, bucket.hydration() * 100.0,
			cell.soil.fertility * 100.0, nutrients.x, nutrients.y, nutrients.z, bucket.litter.x + bucket.litter.y,
			bucket.mineralized.x, cell.residents.size(), biomass, roots, cell.germinated, cell.deaths, cell.seeds_produced, dominant]
	var values := Vector4(cell.last_day, water, biomass, cell.soil.fertility)
	if _samples.is_empty() or values != _samples.back():
		_samples.append(values)
		if _samples.size() > MAX_SAMPLES:
			_samples.pop_front()
	var lines: PackedStringArray = []
	for row: Vector4 in _samples:
		lines.append("Dia %.0f · água %.1f mm · biomassa %.3f · fertilidade %.0f%%" % [row.x, row.y, row.z, row.w * 100.0])
	_history.text = "Histórico observado\n" + "\n".join(lines)
