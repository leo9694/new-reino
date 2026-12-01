extends RefCounted
## Generates packed geometry data without nodes, materials or engine physics objects.

const Math = preload("res://core/mathematics/world_math.gd")
const Field = preload("res://procedural/terrain/height_field.gd")

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var tint := PackedFloat32Array()
var collision_heights := PackedFloat32Array()
var indices := PackedInt32Array()
var _samples := PackedFloat32Array()
var _origin: Vector2
var _field: Field
var _cells: int
var _step: float
var _row: int = 0
var _local_vertices: bool
var _carve: Callable


func _init(field: Field, origin: Vector2, cells: int, step: float, topology: PackedInt32Array, local_vertices: bool = false, carve: Callable = Callable()) -> void:
	_field = field
	_origin = origin
	_local_vertices = local_vertices
	_carve = carve
	_cells = cells
	_step = step
	indices = topology
	var vertex_count: int = (cells + 1) * (cells + 1)
	vertices.resize(vertex_count)
	normals.resize(vertex_count)
	tint.resize(vertex_count)
	collision_heights.resize(vertex_count)
	_samples.resize((cells + 3) * (cells + 3))


static func create_indices(cells: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	result.resize(cells * cells * 6)
	var cursor: int = 0
	for z: int in range(cells):
		for x: int in range(cells):
			var corner: int = z * (cells + 1) + x
			var south: int = corner + cells + 1
			result[cursor] = corner
			result[cursor + 1] = corner + 1
			result[cursor + 2] = south
			result[cursor + 3] = corner + 1
			result[cursor + 4] = south + 1
			result[cursor + 5] = south
			cursor += 6
	return result


func advance(budget_usec: int) -> bool:
	var deadline: int = Time.get_ticks_usec() + budget_usec
	var padded: int = _cells + 3
	while _row < padded * 2 - 2:
		if _row < padded:
			_sample_row(_row, padded)
		else:
			_build_row(_row - padded, padded)
		_row += 1
		if Time.get_ticks_usec() >= deadline:
			break
	return _row == padded * 2 - 2


func _sample_row(row: int, stride: int) -> void:
	var z: float = _origin.y + (row - 1) * _step
	for column: int in range(stride):
		var x: float = _origin.x + (column - 1) * _step
		var elevation: float = _field.height(x, z)
		_samples[row * stride + column] = _carve.call(x, z, elevation) if _carve.is_valid() else elevation


func _build_row(row: int, stride: int) -> void:
	var z: float = _origin.y + row * _step
	for column: int in range(_cells + 1):
		var x: float = _origin.x + column * _step
		var at: int = (row + 1) * stride + column + 1
		var vertex: int = row * (_cells + 1) + column
		vertices[vertex] = Vector3(column * _step if _local_vertices else x, _samples[at], row * _step if _local_vertices else z)
		normals[vertex] = Math.surface_normal(_samples[at - 1], _samples[at + 1],
				_samples[at - stride], _samples[at + stride], _step)
		tint[vertex] = _field.tint(x, z)
		collision_heights[vertex] = _samples[at] / _step


# The surrounding ring allows overlays to follow the neighboring terrain at chunk edges.
func lattice_height(x: int, z: int) -> float:
	return _samples[(z + 1) * (_cells + 3) + x + 1]
