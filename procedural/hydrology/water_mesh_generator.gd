extends RefCounted

const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")


class Sample:
	var position: Vector3
	var distance: float
	var flow := Vector2.ZERO
	var lake_index: int = -1
	var pigment := Color(0, 0, 0, 0)

	func between(other: Sample) -> Sample:
		var t: float = distance / (distance - other.distance)
		var result := Sample.new()
		result.position = position.lerp(other.position, t)
		result.lake_index = lake_index if distance > 0.0 else other.lake_index
		if distance < 0.0 and pigment.a == 0.0:
			result.position.y = other.position.y
			result.flow = other.flow
			result.pigment = other.pigment
		elif other.distance < 0.0 and other.pigment.a == 0.0:
			result.position.y = position.y
			result.flow = flow
			result.pigment = pigment
		else:
			result.flow = flow.lerp(other.flow, t)
			result.pigment = pigment.lerp(other.pigment, t)
		return result


var vertices := PackedVector3Array()
var colors := PackedColorArray()
var flow := PackedVector2Array()
var lake_slots := PackedVector2Array()
var lakes: Array[Depressions.Lake] = []
var wet_ground := PackedFloat32Array()
var flooded := PackedByteArray()
var _samples: Array[Sample] = []
var _row: int
var _cells: int
var _grid: Grid
var _patch: Riverbed
var _origin: Vector2


func _init(grid: Grid, patch: Riverbed, origin: Vector2, cells: int) -> void:
	_grid = grid
	_patch = patch
	_origin = origin
	_cells = cells
	_samples.resize(grid.vertices.size())
	wet_ground.resize(grid.vertices.size())
	flooded.resize(grid.vertices.size())


func advance(deadline: int) -> bool:
	var stride: int = _cells + 1
	while _row < stride * 2 - 1 and Time.get_ticks_usec() < deadline:
		if _row < stride:
			for x: int in range(stride):
				var i: int = _row * stride + x
				var point: Vector3 = _grid.vertices[i]
				var sample := Sample.new()
				sample.position = point
				var water: Riverbed.Surface = _patch.channel(_origin.x + point.x, _origin.y + point.z, point.y)
				sample.distance = -2.2
				if water != null:
					sample.position.y = water.level + 0.018
					var clearance: float = water.level - point.y
					sample.distance = minf(water.margin, clearance * 4.5)
					if water.margin > -2.3:
						wet_ground[i] = smoothstep(-2.2, 0.38, water.margin) * smoothstep(0.001, 0.06, water.discharge)
					flooded[i] = int(sample.distance > 0.18 and water.discharge > lerpf(0.003, 0.024, water.aridity))
					sample.flow = water.flow
					if water.lake != null:
						sample.lake_index = lakes.find(water.lake)
						if sample.lake_index < 0 and lakes.size() < 12:
							sample.lake_index = lakes.size()
							lakes.append(water.lake)
					sample.pigment = Color(clampf(minf(clearance, maxf(0.0, water.margin) * 1.6) / 3.0, 0.0, 1.0), clampf(water.discharge * 3.1, 0.0, 1.0),
							water.aridity, [0.35, 0.64, 1.0][water.kind])
				_samples[i] = sample
		else:
			var start: int = (_row - stride) * stride
			for x: int in range(_cells):
				var corner: int = start + x
				_clip(_samples[corner], _samples[corner + 1], _samples[corner + stride])
				_clip(_samples[corner + 1], _samples[corner + stride + 1], _samples[corner + stride])
		_row += 1
	return _row == stride * 2 - 1


func _clip(a: Sample, b: Sample, c: Sample) -> void:
	if a.distance <= 0.0 and b.distance <= 0.0 and c.distance <= 0.0:
		return
	var polygon: Array[Sample] = []
	var previous: Sample = c
	for point: Sample in [a, b, c]:
		if (point.distance > 0.0) != (previous.distance > 0.0):
			polygon.append(previous.between(point))
		if point.distance > 0.0:
			polygon.append(point)
		previous = point
	for i: int in range(1, polygon.size() - 1):
		for sample: Sample in [polygon[0], polygon[i], polygon[i + 1]]:
			vertices.append(sample.position)
			flow.append(sample.flow)
			lake_slots.append(Vector2(sample.lake_index + 1, 0.0))
			colors.append(sample.pigment)


func mesh() -> ArrayMesh:
	if vertices.is_empty():
		return null
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = flow
	arrays[Mesh.ARRAY_TEX_UV2] = lake_slots
	var geometry := ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return geometry
