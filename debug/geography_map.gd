extends Control

signal picked(point: Vector2)

const Soil = preload("res://procedural/flora/soil_resources.gd")
const CARDINALS: Array[String] = ["N", "S", "O", "L"]
const CARDINAL_DIRECTIONS: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]

var texture: Texture2D
var half_extent := Vector2.ONE
var map_origin := Vector2.ZERO
var player: Vector2
var selection := Vector2.INF
var cells: Array[Vector2i] = []
var ecological_center: Vector2i
var show_cells: bool
var show_compass: bool
var zoom: float = 1.0
var _focus := Vector2(0.5, 0.5)


func _ready() -> void:
	clip_contents = true
	custom_minimum_size.y = 265.0
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	tooltip_text = "Clique para selecionar. Use a roda para ampliar ou reduzir."


func _draw() -> void:
	if texture == null:
		return
	var map: Rect2 = _map_rect()
	if not map.has_area():
		return
	draw_texture_rect(texture, map, false)
	if show_cells:
		var cell_size: Vector2 = map.size * Soil.CELL_METERS / (half_extent * 2.0)
		for cell: Vector2i in cells:
			var offset: Vector2i = (ecological_center - cell).abs()
			var near: bool = maxi(offset.x, offset.y) <= 1
			var color := Color("#e0f296a0") if near else Color("#91decea0")
			draw_rect(Rect2(_project(Vector2(cell) * Soil.CELL_METERS), cell_size.max(Vector2.ONE)), color)
	draw_circle(_project(player), 4.5, Color("#fff095"))
	if selection.is_finite():
		draw_arc(_project(selection), 7.0, 0.0, TAU, 20, Color.WHITE, 1.5, true)
	if show_compass:
		_draw_compass(map)


func _draw_compass(map: Rect2) -> void:
	var frame: Rect2 = map.intersection(Rect2(Vector2.ZERO, size).grow(-24.0))
	var font: Font = get_theme_default_font()
	for i: int in range(CARDINALS.size()):
		var direction: Vector2 = CARDINAL_DIRECTIONS[i]
		var position: Vector2 = frame.get_center() + direction * (frame.size * 0.5 + Vector2.ONE * 12.0)
		var width: float = font.get_string_size(CARDINALS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_circle(position, 10.0, Color("#19282cf5"), true, -1.0, true)
		draw_string(font, position + Vector2(-width * 0.5, 5.0), CARDINALS[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#f5f0d9"))


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or texture == null:
		return
	var map: Rect2 = _map_rect()
	if not map.has_point(event.position):
		return
	var ratio: Vector2 = (event.position - map.position) / map.size
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			selection = map_origin + ratio * half_extent * 2.0 - half_extent
			picked.emit(selection)
		MOUSE_BUTTON_WHEEL_UP:
			_focus = ratio
			zoom = minf(zoom * 1.65, 24.0)
		MOUSE_BUTTON_WHEEL_DOWN:
			_focus = ratio
			zoom = maxf(zoom / 1.65, 1.0)
		_:
			return
	queue_redraw()
	accept_event()


func _map_rect() -> Rect2:
	var aspect: Vector2 = half_extent / maxf(half_extent.x, half_extent.y)
	var available: Vector2 = size - Vector2.ONE * 54.0 if show_compass else size
	if minf(available.x, available.y) <= 0.0:
		return Rect2()
	var fit: float = minf(available.x / aspect.x, available.y / aspect.y) * zoom
	var scaled: Vector2 = aspect * fit
	var focus: Vector2 = Vector2(0.5, 0.5) if zoom == 1.0 else _focus
	return Rect2(size * 0.5 - scaled * focus, scaled)


func _project(point: Vector2) -> Vector2:
	var map: Rect2 = _map_rect()
	return map.position + (point - map_origin + half_extent) / (half_extent * 2.0) * map.size
