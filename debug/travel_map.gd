extends Control

signal travel_requested(point: Vector2)

const Overview = preload("res://procedural/terrain/world_overview.gd")
const Map = preload("res://debug/geography_map.gd")
const Settings = Overview.Settings

var _map := Map.new()
var _legend := Label.new()
var _title := Label.new()
var _worker := Thread.new()
var _recipe: Dictionary = {}
var _requested: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("#101a22d9")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchor_and_offset(SIDE_RIGHT, 0.86, 0.0)
	panel.set_anchor_and_offset(SIDE_BOTTOM, 0.92, 0.0)
	panel.set_anchor_and_offset(SIDE_LEFT, 0.14, 0.0)
	panel.set_anchor_and_offset(SIDE_TOP, 0.08, 0.0)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var contents := VBoxContainer.new()
	margin.add_child(contents)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 21)
	contents.add_child(_title)
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.show_compass = true
	contents.add_child(_map)
	_map.custom_minimum_size.y = 128.0
	_map.tooltip_text = ""
	_map.picked.connect(travel_requested.emit)
	_legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	contents.add_child(_legend)
	hide()
	set_process(false)


func open_map(settings: Settings, point: Vector2) -> void:
	var recipe: Dictionary = settings.recipe()
	if recipe != _recipe:
		_recipe = recipe
		_map.texture = null
	_map.player = point
	_map.half_extent = Vector2(settings.width_km, settings.length_km) * 500.0
	_map.selection = Vector2.INF
	_map.zoom = 1.0
	_title.text = "Mapa do mundo · %d × %d km" % [settings.width_km, settings.length_km]
	_map.queue_redraw()
	_update_legend()
	show()
	set_process(_map.texture == null)


func track(point: Vector2) -> void:
	if _map.player != point:
		_map.player = point
		_map.queue_redraw()


func _process(_delta: float) -> void:
	if _worker.is_started():
		if _worker.is_alive():
			return
		var image: Image = _worker.wait_to_finish()
		if _requested == _recipe:
			_map.texture = ImageTexture.create_from_image(image)
			_map.queue_redraw()
			_update_legend()
			set_process(false)
			return
	if not visible:
		set_process(false)
		return
	_requested = _recipe
	var error: Error = _worker.start(Overview.build_travel_map.bind(Settings.from_recipe(_requested)), Thread.PRIORITY_LOW)
	if error != OK:
		_legend.text = "Falha ao preparar o mapa. Feche e abra novamente."
		set_process(false)


func _update_legend() -> void:
	_legend.text = "Calculando o mapa…" if _map.texture == null else "Ponto amarelo: você   ·   Clique: teleportar   ·   Roda: zoom   ·   M ou Esc: fechar"


func _exit_tree() -> void:
	if _worker.is_started():
		_worker.wait_to_finish()
