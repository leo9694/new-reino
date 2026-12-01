extends RefCounted

const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")

const SURFACE_OFFSET: float = 0.014


class Sample:
	var position: Vector3
	var ground: float
	var margin: float
	var flow := Vector2.ZERO
	var pigment := Color(0, 0, 0, 0)

	func clearance() -> float:
		return position.y - ground


var vertices := PackedVector3Array()
var colors := PackedColorArray()
var flow := PackedVector2Array()
var lake_slots := PackedVector2Array()
var lakes: Array[Depressions.Lake] = []
var wet_ground := PackedFloat32Array()
var flooded := PackedByteArray()
var _rivers: Array[Sample] = []
var _lake_footprints: Array[Riverbed.Surface] = []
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
	_rivers.resize(grid.vertices.size())
	if patch.has_lakes(Vector2i((origin / Settings.CHUNK_SIZE).floor())):
		_lake_footprints.resize(grid.vertices.size())
	wet_ground.resize(grid.vertices.size())
	flooded.resize(grid.vertices.size())


func advance(deadline: int) -> bool:
	var stride: int = _cells + 1
	while _row < stride * 2 - 1 and Time.get_ticks_usec() < deadline:
		if _row < stride:
			_sample_row(_row * stride, stride)
		else:
			var start: int = (_row - stride) * stride
			for x: int in range(_cells):
				var corner: int = start + x
				_emit(corner, corner + 1, corner + stride)
				_emit(corner + 1, corner + stride + 1, corner + stride)
		_row += 1
	return _row == stride * 2 - 1


func _sample_row(start: int, stride: int) -> void:
	for i: int in range(start, start + stride):
		var point: Vector3 = _grid.vertices[i]
		var x: float = _origin.x + point.x
		var z: float = _origin.y + point.z
		var river: Riverbed.Surface = _patch.river_at(x, z)
		if river != null:
			_rivers[i] = _sample(point, river, river.margin)
			wet_ground[i] = smoothstep(-2.2, 0.38, river.margin) * smoothstep(0.001, 0.06, river.discharge)
			flooded[i] = int(river.margin > 0.18 and river.level - point.y > 0.04
					and river.discharge > lerpf(0.003, 0.024, river.aridity))
		if not _lake_footprints.is_empty():
			var lake: Riverbed.Surface = _patch.lake_at(x, z, point.y)
			_lake_footprints[i] = lake
			if lake != null:
				wet_ground[i] = maxf(wet_ground[i], smoothstep(-0.50, 0.38, lake.margin) * 0.80)
				flooded[i] = maxi(flooded[i], int(lake.margin > 0.05 and lake.aridity < 0.82))


func _emit(a: int, b: int, c: int) -> void:
	var ra: Sample = _rivers[a]
	var rb: Sample = _rivers[b]
	var rc: Sample = _rivers[c]
	# The river lookup includes a 3.2 m halo, covering the 2.83 m triangle diagonal.
	if ra != null and rb != null and rc != null and (_submerged(ra) or _submerged(rb) or _submerged(rc)):
		_polygon([ra, rb, rc], -1)
	if _lake_footprints.is_empty() or not (_lake_wet(a) or _lake_wet(b) or _lake_wet(c)):
		return
	var terrain: Array[int] = [a, b, c]
	var emitted: Array[Depressions.Lake] = []
	for index: int in terrain:
		var basin: Riverbed.Surface = _lake_footprints[index]
		if not _lake_wet(index) or emitted.has(basin.lake):
			continue
		emitted.append(basin.lake)
		var slot: int = lakes.find(basin.lake)
		if slot < 0 and lakes.size() < 12:
			slot = lakes.size()
			lakes.append(basin.lake)
		if slot < 0:
			continue
		var lake: Array[Sample] = []
		for point: int in terrain:
			var member: Riverbed.Surface = _lake_footprints[point]
			var belongs: bool = member != null and member.lake == basin.lake
			lake.append(_sample(_grid.vertices[point], basin, 1.0 if belongs else -1.0))
		_polygon(lake, slot)


func _lake_wet(i: int) -> bool:
	var lake: Riverbed.Surface = _lake_footprints[i]
	return lake != null and lake.margin > 0.0


static func _submerged(sample: Sample) -> bool:
	return sample != null and sample.margin > 0.0 and sample.clearance() > 0.0


static func _sample(point: Vector3, water: Riverbed.Surface, margin: float) -> Sample:
	var sample := Sample.new()
	sample.ground = point.y
	sample.position = Vector3(point.x, water.level, point.z)
	sample.margin = margin
	sample.flow = water.flow
	sample.pigment = Color(clampf(water.baseflow * 3.1, 0.0, 1.0), clampf((water.discharge - water.baseflow) * 3.1, 0.0, 1.0), water.aridity,
			[0.35, 0.64, 1.0][water.kind])
	return sample



func _polygon(points: Array[Sample], slot: int) -> void:
	# Clip two independent fields on the actual terrain triangle. The water/ground
	# intersection must never be interpolated from min(margin, clearance).
	var supported: Array[Sample] = _clip(points, true)
	if supported.size() < 3:
		return
	var submerged: Array[Sample] = _clip(supported, false)
	for i: int in range(1, submerged.size() - 1):
		for sample: Sample in [submerged[0], submerged[i], submerged[i + 1]]:
			vertices.append(sample.position + Vector3.UP * SURFACE_OFFSET)
			flow.append(sample.flow)
			lake_slots.append(Vector2(slot + 1, maxf(sample.clearance(), 0.0)))
			colors.append(sample.pigment)


static func _clip(points: Array[Sample], footprint: bool) -> Array[Sample]:
	var result: Array[Sample] = []
	var previous: Sample = points.back()
	var previous_value: float = previous.margin if footprint else previous.clearance()
	for point: Sample in points:
		var value: float = point.margin if footprint else point.clearance()
		if (value > 0.0) != (previous_value > 0.0):
			var t: float = previous_value / (previous_value - value)
			var edge := Sample.new()
			edge.position = previous.position.lerp(point.position, t)
			edge.ground = lerpf(previous.ground, point.ground, t)
			edge.margin = lerpf(previous.margin, point.margin, t)
			edge.flow = previous.flow.lerp(point.flow, t)
			edge.pigment = previous.pigment.lerp(point.pigment, t)
			result.append(edge)
		if value > 0.0:
			result.append(point)
		previous = point
		previous_value = value
	return result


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
