extends Control

const Relief = preload("res://procedural/terrain/local_map_relief.gd")
const Clock = preload("res://core/time/world_time.gd")
const WorldMap = preload("res://debug/geography_map.gd")
const Water = preload("res://procedural/hydrology/minimap_water.gd")
const SPAN: float = 1000.0
const TILE_METERS: int = Relief.TILE_METERS
const BATCH: int = 4
const CACHE_LIMIT: int = 36
const WIDTH: float = 210.0
const MAP := Rect2(17.0, 17.0, 176.0, 176.0)
const INK := Color("#f5f0d9")
const BORDER := Color("#687f78")

var _water := Water.new()
var _water_refresh_at: int
var _water_center := Vector2.INF
var _clock: Clock
var _recipe: Dictionary = {}
var _wanted: Array[Vector2i] = []
var _tiles: Dictionary[Vector2i, ImageTexture] = {}
var _recent: Array[Vector2i] = []
var _images: Dictionary[Vector2i, Image] = {}
var _worker := Thread.new()
var _revision: int
var _working_revision: int
var _player := Vector2.ZERO
var _direction := Vector2.UP
var _window := Rect2i()
var _retry_at: int
var _panel := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -WIDTH - 16.0
	offset_right = -16.0
	offset_top = 16.0
	offset_bottom = 246.0
	_panel.bg_color = Color("#19282cef")
	_panel.border_color = BORDER
	_panel.set_border_width_all(1)
	_panel.set_corner_radius_all(8)
	visibility_changed.connect(_wake)
	set_process(false)


var _atlas: Relief.Field.Climate.Atlas


func configure(settings: Relief.Field.Settings, clock: Clock, atlas: Relief.Field.Climate.Atlas = null) -> void:
	_atlas = atlas
	_water = Water.new()
	_water_refresh_at = 0
	_water_center = Vector2.INF
	if _clock != clock:
		if _clock != null:
			_clock.minute_changed.disconnect(_clock_changed)
		_clock = clock
		_clock.minute_changed.connect(_clock_changed)
	var recipe: Dictionary = settings.recipe()
	if recipe != _recipe:
		_recipe = recipe
		_revision += 1
		_tiles.clear()
		_recent.clear()
		_images.clear()
		_wanted.clear()
		_window = Rect2i()
		_wake()
	queue_redraw()


func refresh_water(hydrology: Water.Hydro) -> void:
	var now: int = Time.get_ticks_msec()
	if now < _water_refresh_at and _water_center.distance_squared_to(_player) < 96.0 * 96.0:
		return
	_water_refresh_at = now + 800
	_water_center = _player
	var coverage: float = SPAN + 192.0
	_water.refresh(hydrology, Rect2(_player - Vector2.ONE * coverage * 0.5, Vector2.ONE * coverage))
	queue_redraw()


func track(point: Vector2, direction: Vector2) -> void:
	if _player == point and _direction == direction and _window.has_area():
		return
	_player = point
	_direction = direction
	var minimum := Vector2i(((point - Vector2.ONE * SPAN * 0.5) / TILE_METERS).floor())
	var maximum := Vector2i(((point + Vector2.ONE * SPAN * 0.5) / TILE_METERS).floor())
	var window := Rect2i(minimum, maximum - minimum + Vector2i.ONE)
	if window != _window:
		_window = window
		_wake()
		_wanted.clear()
		for z: int in range(minimum.y, maximum.y + 1):
			for x: int in range(minimum.x, maximum.x + 1):
				_wanted.append(Vector2i(x, z))
		var center: Vector2 = point / TILE_METERS
		_wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return (Vector2(a) + Vector2.ONE * 0.5).distance_squared_to(center) < (Vector2(b) + Vector2.ONE * 0.5).distance_squared_to(center))
		for key: Vector2i in _wanted:
			if _tiles.has(key):
				_recent.erase(key)
				_recent.append(key)
	queue_redraw()


func _process(_delta: float) -> void:
	if _worker.is_started() and not _worker.is_alive():
		var completed: Dictionary[Vector2i, Image] = _worker.wait_to_finish()
		if _working_revision == _revision:
			_images = completed
	if not visible:
		return
	if not _images.is_empty():
		var key: Vector2i = _images.keys()[0]
		if _window.has_point(key):
			_tiles[key] = ImageTexture.create_from_image(_images[key])
			_recent.append(key)
			if _recent.size() > CACHE_LIMIT:
				_tiles.erase(_recent.pop_front())
			queue_redraw()
		_images.erase(key)
	if _worker.is_started() or not _images.is_empty() or Time.get_ticks_msec() < _retry_at:
		return
	var pending: Array[Vector2i] = []
	for key: Vector2i in _wanted:
		if not _tiles.has(key):
			pending.append(key)
			if pending.size() == BATCH:
				break
	if not pending.is_empty():
		_working_revision = _revision
		if _worker.start(Relief.bake.bind(Relief.Field.Settings.from_recipe(_recipe), pending, _atlas), Thread.PRIORITY_LOW) != OK:
			_retry_at = Time.get_ticks_msec() + 1000
	else:
		set_process(false)


func _draw() -> void:
	draw_style_box(_panel, Rect2(Vector2.ZERO, size))
	draw_rect(MAP, Color("#233942"))
	var window := Rect2(_player - Vector2.ONE * SPAN * 0.5, Vector2.ONE * SPAN)
	var scale_to_map: float = MAP.size.x / SPAN
	for key: Vector2i in _wanted:
		var texture: ImageTexture = _tiles.get(key)
		if texture == null:
			continue
		var tile := Rect2(Vector2(key) * TILE_METERS, Vector2.ONE * TILE_METERS)
		var visible_part: Rect2 = tile.intersection(window)
		if visible_part.has_area():
			var destination := Rect2(MAP.position + (visible_part.position - window.position) * scale_to_map,
					visible_part.size * scale_to_map)
			var source := Rect2((visible_part.position - tile.position) / Relief.STEP, visible_part.size / Relief.STEP)
			draw_texture_rect_region(texture, destination, source)
	_draw_water(window, scale_to_map)
	draw_rect(MAP, BORDER, false, 1.0)
	_draw_heading()
	for i: int in range(WorldMap.CARDINALS.size()):
		var direction: Vector2 = WorldMap.CARDINAL_DIRECTIONS[i]
		_text(WorldMap.CARDINALS[i], MAP.get_center() + direction * 96.0 + Vector2(0.0, 4.0), 12)
	_text("1 km", Vector2(35.0, 221.0), 12)
	if _clock != null:
		_text(_clock.time_label(), Vector2(105.0, 224.0), 18)


func _draw_water(window: Rect2, scale_to_map: float) -> void:
	var offset: Vector2 = MAP.position - window.position * scale_to_map
	for lake: Rect2 in _water.lakes:
		var part: Rect2 = lake.intersection(window)
		if part.has_area():
			draw_rect(Rect2(offset + part.position * scale_to_map, part.size * scale_to_map), Water.COLOR)
	var lines := PackedVector2Array()
	for i: int in range(0, _water.rivers.size(), 2):
		var a: Vector2 = _water.rivers[i]
		var b: Vector2 = _water.rivers[i + 1]
		if window.has_point(a) and window.has_point(b):
			lines.append(offset + a * scale_to_map)
			lines.append(offset + b * scale_to_map)
		else:
			for point: Vector2 in Water.clip_segment(a, b, window):
				lines.append(offset + point * scale_to_map)
	if not lines.is_empty():
		draw_multiline(lines, Water.COLOR)


func _draw_heading() -> void:
	var center: Vector2 = MAP.get_center()
	var forward: Vector2 = _direction.normalized() if not _direction.is_zero_approx() else Vector2.UP
	var across := Vector2(-forward.y, forward.x)
	var points := PackedVector2Array([center + forward * 8.0, center - forward * 5.0 + across * 5.0,
			center - forward * 2.0, center - forward * 5.0 - across * 5.0])
	draw_circle(center, 8.5, Color("#1d2a31d9"))
	draw_colored_polygon(points, Color("#ffda88"))


func _text(value: String, center: Vector2, font_size: int) -> void:
	var font: Font = get_theme_default_font()
	var width: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, center - Vector2(width * 0.5, 0.0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)


func _clock_changed(_before: int, _now: int) -> void:
	queue_redraw()


func _wake() -> void:
	if DisplayServer.get_name() != "headless":
		set_process(true)


func _exit_tree() -> void:
	if _worker.is_started():
		_worker.wait_to_finish()
