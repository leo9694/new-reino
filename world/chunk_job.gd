extends RefCounted

const Grid = preload("res://procedural/geometry/height_grid.gd")
const Field = preload("res://procedural/terrain/height_field.gd")
const Style = preload("res://rendering/terrain_style.gd")

const SIZE: int = 64
const CELLS: int = 32
const STEP: float = 2.0

var grid: Grid
var colors := PackedColorArray()
var work_usec: int
var _field: Field
var _amplitude: float
var _cursor: int


func _init(field: Field, key: Vector2i, topology: PackedInt32Array, amplitude: float) -> void:
	_field = field
	_amplitude = amplitude
	grid = Grid.new(field, Vector2(key) * SIZE, CELLS, STEP, topology, true)
	colors.resize(grid.vertices.size())


func advance(deadline: int) -> bool:
	if not grid.advance(maxi(0, deadline - Time.get_ticks_usec())):
		return false
	while _cursor < colors.size() and Time.get_ticks_usec() < deadline:
		colors[_cursor] = Style.ground_color(grid.vertices[_cursor].y, grid.normals[_cursor].y,
				grid.tint[_cursor], _amplitude)
		_cursor += 1
	return _cursor == colors.size()
