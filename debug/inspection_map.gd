extends Control

const Palette = preload("res://rendering/world_palette.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Job = preload("res://world/chunk_job.gd")

const PIXELS: int = 64
const SPAN: float = 512.0

var _field: Field
var _image: Image
var _texture: ImageTexture
var _origin: Vector2
var _row: int
var _overlay: Palette.Overlay
var _amplitude: float
var _player: Vector2
var _loaded: Array[Vector2i]
var _frame_width: float


func _ready() -> void:
	custom_minimum_size = Vector2(250, 232)
	set_process(false)


func request(field: Field, center: Vector2, overlay: Palette.Overlay, amplitude: float) -> void:
	_field = field
	_origin = center - Vector2.ONE * SPAN * 0.5
	_overlay = overlay
	_amplitude = amplitude
	_image = Image.create_empty(PIXELS, PIXELS, false, Image.FORMAT_RGB8)
	_texture = null
	_row = 0
	set_process(true)
	queue_redraw()


func track(player: Vector2, active: Array[Vector2i]) -> void:
	if not is_visible_in_tree():
		return
	_player = player
	_loaded = active
	queue_redraw()


func _process(_delta: float) -> void:
	var deadline: int = Time.get_ticks_usec() + 1050
	while _row < PIXELS and Time.get_ticks_usec() < deadline:
		for col: int in range(PIXELS):
			var point: Vector2 = _origin + Vector2(col + 0.5, _row + 0.5) * SPAN / PIXELS
			var y: float = 0.0
			var up: float = 1.0
			if _overlay in [Palette.Overlay.ALTITUDE, Palette.Overlay.TEMPERATURE, Palette.Overlay.GROWTH, Palette.Overlay.ROCK]:
				y = _field.height(point.x, point.y)
			if _overlay in [Palette.Overlay.GROWTH, Palette.Overlay.ROCK]:
				var dx: float = _field.height(point.x + 2.0, point.y) - y
				var dz: float = _field.height(point.x, point.y + 2.0) - y
				up = Vector3(dx, 2.0, dz).normalized().y
			_image.set_pixel(col, _row, Palette.ground(_field.climate.sample(point.x, point.y, y, up), 0.5,
					_amplitude, _overlay))
		_row += 1
	if _row == PIXELS:
		_texture = ImageTexture.create_from_image(_image)
		_image = null
		set_process(false)
		queue_redraw()


func _draw() -> void:
	_frame_width = minf(size.x, size.y)
	var rect := Rect2(Vector2.ZERO, Vector2.ONE * _frame_width)
	draw_rect(rect, Color("#263941"))
	if _texture == null:
		return
	draw_texture_rect(_texture, rect, false)
	for key: Vector2i in _loaded:
		var from: Vector2 = _project(Vector2(key) * Job.SIZE)
		var extent: Vector2 = Vector2.ONE * (Job.SIZE / SPAN * _frame_width)
		var cell: Rect2 = Rect2(from, extent).intersection(rect)
		if cell.has_area():
			draw_rect(cell, Color("#eef8ec80"), false, 1.0)
	var mark: Vector2 = _project(_player)
	if rect.has_point(mark):
		draw_circle(mark, 6.0, Color("#17272f"))
		draw_circle(mark, 3.7, Color("#fff7cb"))


func _project(point: Vector2) -> Vector2:
	return (point - _origin) * (_frame_width / SPAN)
