extends VBoxContainer
## A coarse habitat projection and an independent overlay of simulated residents.

const Field = preload("res://procedural/terrain/world_field.gd")
const Ecology = preload("res://procedural/flora/world_ecology.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Habitat = preload("res://procedural/flora/habitat_suitability.gd")
const Population = Ecology.Population
const Registry = Ecology.Catalog.Registry
const Genome = Ecology.Catalog.Genome
const SIDE: int = 32
const UNKNOWN := Color("#233544")
const FOREST := Color("#508351")
const DESERT := Color("#bf905d")
const ECOTYPES := [Color("#83b879"), Color("#dcad52"), Color("#63b8ce")]

var _field: Field
var _ecology: Ecology
var _species: Genome
var _image: Image
var _cursor: int
var _last_refresh: int
var _mode := OptionButton.new()
var _picture := TextureRect.new()
var _legend := Label.new()


func _ready() -> void:
	for title: String in ["Habitat potencial", "População simulada", "Ecótipos potenciais", "Variedades de origem",
			"Raridade no habitat", "Diversidade simulada", "Associação aos biomas", "Biomas"]:
		_mode.add_item(title)
	add_child(_mode)
	_picture.custom_minimum_size = Vector2(160, 180)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_picture)
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_legend)
	_mode.item_selected.connect(func(_index: int) -> void: _restart())
	visibility_changed.connect(_restart)
	_restart()


func configure(field: Field, ecology: Ecology, species: Genome) -> void:
	if field == _field and ecology == _ecology and species == _species:
		return
	_field = field
	_ecology = ecology
	_species = species
	_restart()


func _restart() -> void:
	if not is_node_ready():
		return
	_cursor = 0
	_last_refresh = -1000
	_image = Image.create(SIDE, SIDE, false, Image.FORMAT_RGB8)
	_image.fill(UNKNOWN)
	_picture.texture = null
	set_process(is_visible_in_tree() and _field != null)


func _process(_delta: float) -> void:
	if _mode.selected in [1, 5]:
		if Time.get_ticks_msec() >= _last_refresh + 800:
			_plot_residents()
		return
	if _cursor >= SIDE * SIDE:
		set_process(false)
		return
	var deadline: int = Time.get_ticks_usec() + 450
	while _cursor < SIDE * SIDE and Time.get_ticks_usec() < deadline:
		var pixel := Vector2i(_cursor % SIDE, floori(float(_cursor) / SIDE))
		var point: Vector2 = ((Vector2(pixel) + Vector2.ONE * 0.5) / SIDE * 2.0 - Vector2.ONE) * _field.geography.half_extent
		var soil: Soil = Soil.sample_at(_field, point)
		_image.set_pixelv(pixel, _potential(soil, point))
		_cursor += 1
	if _cursor == SIDE * SIDE:
		_picture.texture = ImageTexture.create_from_image(_image)
		_legend.text = "Norte acima · potencial amostrado em 32 × 32. Água continental depende do mapa hídrico detalhado."
		if _mode.selected == 2:
			_legend.text += " Verde: típico · ocre: xérico · azul: ribeirinho."
		elif _mode.selected == 3:
			_legend.text += " Verde: variedade A · violeta: variedade B."
		elif _mode.selected == 4 and _species != null:
			_legend.text += " %s · frequência regional de origem %.1f%%." % [Genome.RARITIES[_species.rarity],
					Population.RANGE_FREQUENCY[_species.rarity] * 100.0]


func _potential(soil: Soil, point: Vector2) -> Color:
	if _mode.selected == 7:
		return FOREST.lerp(DESERT, soil.desert)
	if _species == null:
		return UNKNOWN
	var fit: float = Habitat.score(_species, soil, false, true)
	if fit <= 0.05:
		return UNKNOWN
	match _mode.selected:
		2:
			return UNKNOWN.lerp(ECOTYPES[Registry.ecotype(soil.desert, soil.bank_influence)], fit)
		3:
			var key := Vector2i((point / Soil.CELL_METERS).floor())
			return UNKNOWN.lerp(Color("#92ba67") if Registry.variety(_species, key) == 0 else Color("#be8fdb"), fit)
		4:
			var key := Vector2i((point / Soil.CELL_METERS).floor())
			return UNKNOWN.lerp(Color("#f0bb65"), fit if Population.regional_presence(_species, key) else fit * 0.22)
		6:
			return UNKNOWN.lerp(FOREST.lerp(DESERT, soil.desert), fit)
	return UNKNOWN.lerp(Color("#b7df79"), fit)


func _plot_residents() -> void:
	_last_refresh = Time.get_ticks_msec()
	_image.fill(UNKNOWN)
	if _ecology != null:
		for key: Vector2i in _ecology.population.cells:
			var cell: Population.Cell = _ecology.population.cells[key]
			var region: Vector2 = Soil.center(key) / _field.geography.half_extent
			var pixel := Vector2i(((region + Vector2.ONE) * SIDE * 0.5).floor())
			if pixel.x < 0 or pixel.y < 0 or pixel.x >= SIDE or pixel.y >= SIDE:
				continue
			var amount: float = cell.residents.size() / 30.0 if _mode.selected == 5 else 0.0
			if _mode.selected == 1 and _species != null:
				var cohort: Population.Cohort = cell.residents.get(_species.id)
				amount = cohort.count() / 3.0 if cohort != null else 0.0
			var color: Color = UNKNOWN.lerp(Color("#d3ed8d"), clampf(amount, 0.0, 1.0)) if amount > 0.0 else Color("#405266")
			if color.g > _image.get_pixelv(pixel).g:
				_image.set_pixelv(pixel, color)
	_picture.texture = ImageTexture.create_from_image(_image)
	_legend.text = "Norte acima · flora das células residentes em memória. Cinza: célula inspecionada; azul escuro: sem amostra."
