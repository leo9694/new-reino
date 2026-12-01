extends RefCounted

const Art = preload("res://core/configuration/art_settings.gd")
const GroundMaterial = preload("res://rendering/ground_material.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const Palette = preload("res://rendering/world_palette.gd")

const SIZE: int = Settings.CHUNK_SIZE
const CELLS: int = 32
const STEP: float = 2.0

var grid: Grid
var colors := PackedColorArray()
var uv := PackedVector2Array()
var groups: Dictionary[int, Array] = {}
var work_usec: int
var _flora: Scatter
var _key: Vector2i
var _band: int
var _candidate: int
var _field: Field
var _origin: Vector2
var _amplitude: float
var _cursor: int
var _art: Art


func _init(field: Field, key: Vector2i, topology: PackedInt32Array, amplitude: float, flora: Scatter = null, art: Art = null) -> void:
	_field = field
	_key = key
	_flora = flora
	_art = art
	_amplitude = amplitude
	_origin = Vector2(key) * SIZE
	grid = Grid.new(field, _origin, CELLS, STEP, topology, true)
	colors.resize(grid.vertices.size())
	uv.resize(grid.vertices.size())


func advance(deadline: int) -> bool:
	if not grid.advance(maxi(0, deadline - Time.get_ticks_usec())):
		return false
	while _cursor < colors.size() and Time.get_ticks_usec() < deadline:
		var vertex: Vector3 = grid.vertices[_cursor]
		uv[_cursor] = Vector2(vertex.x, vertex.z) / GroundMaterial.UV_REPEAT_METERS
		var env := _field.climate.sample(_origin.x + vertex.x, _origin.y + vertex.z,
				vertex.y, grid.normals[_cursor].y)
		colors[_cursor] = Palette.ground(env, grid.tint[_cursor], _amplitude, Palette.Overlay.OFF, grid.normals[_cursor], _art)
		_cursor += 1
	if _cursor < colors.size():
		return false
	if _flora == null:
		return true
	return _distribute(deadline)


func _distribute(deadline: int) -> bool:
	while _band < 3 and Time.get_ticks_usec() < deadline:
		var width: int = SIZE >> (3 - _band)
		@warning_ignore("integer_division")
		var cell := Vector2i(_candidate % width, _candidate / width)
		_flora.candidate(_key * width + cell, _band, _key, _field, surface_at, groups)
		_candidate += 1
		if _candidate == width * width:
			_candidate = 0
			_band += 1
	return _band >= 3


func surface_at(point: Vector2) -> Vector2:
	var x: int = clampi(floori(point.x / STEP), 0, CELLS - 1)
	var z: int = clampi(floori(point.y / STEP), 0, CELLS - 1)
	var u: float = clampf(point.x / STEP - x, 0.0, 1.0)
	var v: float = clampf(point.y / STEP - z, 0.0, 1.0)
	var a: int = z * (CELLS + 1) + x
	var b: int = a + 1
	var c: int = a + CELLS + 1
	var d: int = c + 1
	if u + v <= 1.0:
		return _vertex_surface(a) * (1.0 - u - v) + _vertex_surface(b) * u + _vertex_surface(c) * v
	return _vertex_surface(d) * (u + v - 1.0) + _vertex_surface(c) * (1.0 - u) + _vertex_surface(b) * (1.0 - v)


func _vertex_surface(index: int) -> Vector2:
	return Vector2(grid.vertices[index].y, grid.normals[index].y)
