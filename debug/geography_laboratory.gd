extends VBoxContainer

signal load_requested(id: String)
signal restart_requested
signal travel_requested(point: Vector2)

const Overview = preload("res://procedural/terrain/world_overview.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Store = preload("res://core/configuration/world_store.gd")
const Map = preload("res://debug/geography_map.gd")
const Ecology = preload("res://procedural/flora/world_ecology.gd")
const Manager = preload("res://world/chunk_manager.gd")

var store: Store
var stream: Manager
var ecology: Ecology
var settings: Settings
var player: Vector2
var _worker := Thread.new()
var _requested: Dictionary = {}
var _atlas: Overview
var _textures: Array[ImageTexture] = []
var _saves := OptionButton.new()
var _layers := OptionButton.new()
var _map := Map.new()
var _status := Label.new()
var _point_status := Label.new()
var _confirmation := ConfirmationDialog.new()
var _next_refresh: int


func _ready() -> void:
	add_child(_saves)
	_button("Carregar mundo salvo", func() -> void:
		if _saves.selected > 0:
			load_requested.emit(_saves.get_selected_metadata()))
	_button("Atualizar lista de mundos", refresh_saves)
	_button("Reiniciar com a mesma seed", func() -> void:
		if store != null:
			_confirmation.popup_centered())
	_confirmation.title = "Reiniciar mundo"
	_confirmation.dialog_text = "Criar um mundo regional de 12 biomas com a mesma seed? O save atual ficará na lista."
	_confirmation.confirmed.connect(func() -> void: restart_requested.emit())
	add_child(_confirmation)
	add_child(_status)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for title: String in Overview.TITLES:
		_layers.add_item(title)
	_layers.item_selected.connect(_layer_changed)
	add_child(_layers)
	_map.show_compass = true
	add_child(_map)
	_map.picked.connect(_inspect)
	add_child(_point_status)
	_point_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var travel: Button = _button("Ir até o ponto no mapa", func() -> void:
		if _map.selection.is_finite():
			travel_requested.emit(_map.selection))
	move_child(_layers, 0)
	move_child(_map, 1)
	move_child(_point_status, 2)
	move_child(travel, 3)
	refresh_saves()


func configure(next: Settings, next_ecology: Ecology) -> void:
	settings = next
	ecology = next_ecology
	_map.selection = Vector2.INF
	_map.zoom = 1.0
	_point_status.text = ""
	if not _requested.is_empty() and _requested != settings.recipe():
		_map.texture = null
		_textures.clear()
		_atlas = null
	refresh_saves()


func refresh_saves() -> void:
	_saves.clear()
	_saves.add_item("Mundos salvos")
	if store == null:
		return
	for record: Dictionary in store.list_worlds():
		var size: Vector2i = record.recipe.get("size", Vector2i.ZERO)
		var edition: String = "Regional" if record.recipe.get("regional", 0) > 0 else "Clássico"
		_saves.add_item("%s · %d · %d × %d km · %s" % [
			edition, record.recipe.get("seed", 0), size.x, size.y, record.id.left(8)])
		var i: int = _saves.item_count - 1
		_saves.set_item_metadata(i, record.id)
		_saves.set_item_disabled(i, record.versions != Store.versions())
		if settings != null and settings.world_id == record.id:
			_saves.select(i)


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or settings == null:
		return
	if _worker.is_started() and not _worker.is_alive():
		var result: Overview = _worker.wait_to_finish()
		if _requested == settings.recipe():
			_atlas = result
			for image: Image in result.maps:
				_textures.append(ImageTexture.create_from_image(image))
			_map.half_extent = stream.field.geography.half_extent
			_layer_changed(_layers.selected)
			_next_refresh = 0
	if not _worker.is_started() and _atlas == null:
		_requested = settings.recipe()
		_worker.start(Overview.build.bind(Settings.from_recipe(_requested)), Thread.PRIORITY_LOW)
	if Time.get_ticks_msec() < _next_refresh:
		return
	_next_refresh = Time.get_ticks_msec() + 350
	_map.player = player
	_map.cells = ecology.population.cells.keys()
	_map.ecological_center = ecology.center
	_map.queue_redraw()
	var geographic_area: String = "Calculando mapa…"
	if _atlas != null:
		geographic_area = "Terra ≈ %.0f km² · oceano ≈ %.0f km²" % [_atlas.area_land_km2, _atlas.area_sea_km2]
	var height: float = stream.field.height(player.x, player.y)
	var biome: String = Manager.Field.Climate.label(stream.field.climate.desert_weight(player.x, player.y))
	if height < Overview.Field.Geography.SEA_LEVEL:
		biome = "Oceano"
	var regional := Vector2i((player / Overview.Field.Geography.ECO_METERS).floor())
	_status.text = "Seed %d · %d × %d km\nWorldID %s\nGeografia v%d · Paisagem v%d · Flora v%d · Água v%d\n%s\n" % [
			settings.world_seed, settings.width_km, settings.length_km, settings.world_id if not settings.world_id.is_empty() else "sessão",
			Store.Seed.WORLD_GEOGRAPHY_VERSION, Store.Seed.LANDSCAPE_VERSION, Store.Seed.FLORA_VERSION,
			Store.Seed.HYDROLOGY_VERSION, geographic_area]
	_status.text += "%s · região ecológica %s\nX %.0f · Z %.0f · %d chunks · %d células\nRAM Godot %.1f MiB · geração %.1f ms" % [
			biome, regional, player.x, player.y, stream.chunks.size(), ecology.population.cells.size(),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, stream.last_build_ms]


func _inspect(point: Vector2) -> void:
	var field: Overview.Field = stream.field
	var basins := Overview.Basins.new(field, settings)
	_point_status.text = "X %.0f · Z %.0f · altura %.1f m · bacia de saída %s" % [
			point.x, point.y, field.height(point.x, point.y), basins.basin_at(point)]


func _layer_changed(index: int) -> void:
	if not _textures.is_empty():
		_map.texture = _textures[index]
	_map.show_cells = index == 7
	_map.queue_redraw()


func _button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	add_child(button)
	return button


func _exit_tree() -> void:
	if _worker.is_started():
		_worker.wait_to_finish()
