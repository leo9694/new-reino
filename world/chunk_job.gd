extends RefCounted

const GroundMaterial = preload("res://rendering/ground_material.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Palette = preload("res://rendering/world_palette.gd")

const SIZE: int = Settings.CHUNK_SIZE
const CELLS: int = 32
const STEP: float = 2.0

var grid: Grid
var colors := PackedColorArray()
var uv := PackedVector2Array()
var work_usec: int
var _field: Field
var _origin: Vector2
var _amplitude: float
var _cursor: int


func _init(field: Field, key: Vector2i, topology: PackedInt32Array, amplitude: float) -> void:
	_field = field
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
		colors[_cursor] = Palette.ground(env, grid.tint[_cursor], _amplitude)
		_cursor += 1
	return _cursor == colors.size()
