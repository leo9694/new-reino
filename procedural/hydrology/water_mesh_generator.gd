extends RefCounted

const Balance = preload("res://procedural/hydrology/water_balance.gd")
const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")

const SURFACE_OFFSET: float = 0.012
const EDGE_TOLERANCE: float = 0.0001

enum Clip { FOOTPRINT, DEPTH, INSIDE_BASIN, OUTSIDE_BASIN, ABOVE_LAKE }


class Sample:
	var position: Vector3
	var ground: float
	var margin: float
	var design_depth: float
	var basin_margin: float
	var basin_depth: float
	var flow := Vector2.ZERO
	var pigment := Color(0, 0, 0, 0)

	func clearance() -> float:
		return position.y - ground


class Volume:
	var vertices: PackedVector3Array
	var slots: PackedVector2Array
	var pigments: PackedColorArray
	var columns: PackedFloat32Array
	var ranges: PackedInt32Array
	var lakes: Array[Depressions.Lake]
	var cells: int

	func depth_at(point: Vector3, rain: float, groundwater: float, evaporation: float) -> float:
		var step_m: float = float(Settings.CHUNK_SIZE) / cells
		var cell := Vector2i((Vector2(point.x, point.z) / step_m).floor())
		cell = cell.clamp(Vector2i.ZERO, Vector2i(cells - 1, cells - 1))
		var index: int = cell.y * cells + cell.x
		var result: float = 0.0
		for i: int in range(ranges[index], ranges[index + 1], 3):
			if columns[i * 3 + 2] > 0.5:
				continue
			var a: Vector3 = vertices[i]
			var b: Vector3 = vertices[i + 1] - a
			var c: Vector3 = vertices[i + 2] - a
			var p: Vector3 = point - a
			var denominator: float = b.x * c.z - b.z * c.x
			var u: float = (p.x * c.z - p.z * c.x) / denominator
			var v: float = (b.x * p.z - b.z * p.x) / denominator
			var w: float = 1.0 - u - v
			if minf(w, minf(u, v)) < -0.0001:
				continue
			var nominal: float = a.y + b.y * u + c.y * v - SURFACE_OFFSET
			var thickness: float = slots[i].y * w + slots[i + 1].y * u + slots[i + 2].y * v
			if point.y < nominal - thickness - 0.07:
				continue
			var slot: int = roundi(slots[i].x) - 1
			var drop: float = 0.0
			if slot >= 0:
				var lake_color: Color = pigments[i]
				if lake_color.b > 0.75 and rain < 0.7 and (
						lake_color.g * rain + lake_color.r * groundwater - lake_color.b * 0.037 * evaporation < 0.015):
					continue
				drop = lakes[slot].level_drop()
			else:
				var ink: Color = pigments[i] * w + pigments[i + 1] * u + pigments[i + 2] * v
				if not Balance.channel_wet((ink.g + ink.r) / 3.1, ink.b, rain, evaporation, ink.r / 3.1, groundwater):
					continue
				drop = _drop(i, rain, groundwater, evaporation) * w + _drop(i + 1, rain, groundwater, evaporation) * u \
						+ _drop(i + 2, rain, groundwater, evaporation) * v
			result = maxf(result, nominal - drop - point.y)
		return result

	func _drop(i: int, rain: float, groundwater: float, evaporation: float) -> float:
		var pigment: Color = pigments[i]
		var depth: float = columns[i * 3]
		return depth - Balance.channel_depth(depth, (pigment.g + pigment.r) / 3.1, pigment.b, rain, evaporation,
				pigment.r / 3.1, groundwater)


var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var columns := PackedFloat32Array()
var maximum_volume_m3: float
var _cell_ranges := PackedInt32Array()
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
	_cell_ranges.resize(cells * cells + 1)


func advance(deadline: int) -> bool:
	var stride: int = _cells + 1
	while _row < stride * 2 - 1 and Time.get_ticks_usec() < deadline:
		if _row < stride:
			_sample_row(_row * stride, stride)
		else:
			var start: int = (_row - stride) * stride
			var cell_start: int = (_row - stride) * _cells
			for x: int in range(_cells):
				_cell_ranges[cell_start + x] = vertices.size()
				var corner: int = start + x
				_emit(corner, corner + 1, corner + stride)
				_emit(corner + 1, corner + stride + 1, corner + stride)
		_row += 1
	if _row == stride * 2 - 1:
		_cell_ranges[-1] = vertices.size()
		return true
	return false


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
				var damp: float = minf(lake.margin, lake.lake_footprint)
				wet_ground[i] = maxf(wet_ground[i], smoothstep(-0.50, 0.38, damp) * 0.80)
				flooded[i] = maxi(flooded[i], int(damp > 0.05 and lake.aridity < 0.82))


func _emit(a: int, b: int, c: int) -> void:
	var ra: Sample = _rivers[a]
	var rb: Sample = _rivers[b]
	var rc: Sample = _rivers[c]
	# The river lookup includes a 3.2 m halo, covering the 2.83 m triangle diagonal.
	var river_present: bool = ra != null and rb != null and rc != null and (_submerged(ra) or _submerged(rb) or _submerged(rc))
	if _lake_footprints.is_empty() or not (_lake_wet(a) or _lake_wet(b) or _lake_wet(c)):
		if river_present:
			_polygon([ra, rb, rc], -1)
		return
	var river_parts: Array[Array] = []
	if river_present:
		var river: Array[Sample] = [ra, rb, rc]
		river_parts.append(river)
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
			var margin: float = -3.2
			if member != null:
				margin = member.lake_footprint if member.lake == basin.lake else -maxf(member.lake_footprint, 0.05)
			lake.append(_sample(_grid.vertices[point], basin, margin))
		_polygon(lake, slot, not river_present)
		if not river_parts.is_empty():
			river_parts = _exclude_basin(river_parts, lake)
	for part: Array[Sample] in river_parts:
		_polygon(part, -1)


func _lake_wet(i: int) -> bool:
	var lake: Riverbed.Surface = _lake_footprints[i]
	return lake != null and lake.margin > 0.0 and lake.lake_footprint > 0.0


static func _submerged(sample: Sample) -> bool:
	return sample != null and sample.margin > 0.0 and sample.clearance() > 0.0


static func _sample(point: Vector3, water: Riverbed.Surface, margin: float) -> Sample:
	var sample := Sample.new()
	sample.ground = point.y
	sample.position = Vector3(point.x, water.level, point.z)
	sample.margin = margin
	sample.design_depth = water.depth
	sample.flow = water.flow
	sample.pigment = Color(clampf(water.baseflow * 3.1, 0.0, 1.0), clampf((water.discharge - water.baseflow) * 3.1, 0.0, 1.0), water.aridity,
			[0.35, 0.64, 1.0][water.kind])
	return sample



static func _exclude_basin(parts: Array[Array], lake: Array[Sample]) -> Array[Array]:
	var result: Array[Array] = []
	var origin: Vector2 = Vector2(lake[0].position.x, lake[0].position.z)
	var edge_a: Vector2 = Vector2(lake[1].position.x, lake[1].position.z) - origin
	var edge_b: Vector2 = Vector2(lake[2].position.x, lake[2].position.z) - origin
	var determinant: float = edge_a.cross(edge_b)
	for part: Array[Sample] in parts:
		for sample: Sample in part:
			# Both liquids are clipped against the same affine footprint and bed fields.
			var p: Vector2 = Vector2(sample.position.x, sample.position.z) - origin
			var u: float = p.cross(edge_b) / determinant
			var v: float = edge_a.cross(p) / determinant
			sample.basin_margin = lake[0].margin * (1.0 - u - v) + lake[1].margin * u + lake[2].margin * v
			sample.basin_depth = lake[0].clearance() * (1.0 - u - v) + lake[1].clearance() * u + lake[2].clearance() * v
		var outside: Array[Sample] = _clip_field(part, Clip.OUTSIDE_BASIN)
		if outside.size() >= 3:
			result.append(outside)
		var inside: Array[Sample] = _clip_field(part, Clip.INSIDE_BASIN)
		if inside.size() >= 3:
			var unflooded: Array[Sample] = _clip_field(inside, Clip.ABOVE_LAKE)
			if unflooded.size() >= 3:
				result.append(unflooded)
	return result


func _polygon(points: Array[Sample], slot: int, close_wall: bool = true) -> void:
	# Clip two independent fields on the actual terrain triangle. The water/ground
	# intersection must never be interpolated from min(margin, clearance).
	var supported: Array[Sample] = _clip(points, true)
	if supported.size() < 3:
		return
	var submerged: Array[Sample] = _clip(supported, false)
	if submerged.size() < 3:
		return
	for i: int in range(1, submerged.size() - 1):
		var a: Sample = submerged[0]
		var b: Sample = submerged[i]
		var c: Sample = submerged[i + 1]
		var normal: Vector3 = (c.position - a.position).cross(b.position - a.position)
		if normal.y <= 0.000001:
			continue
		maximum_volume_m3 += normal.y * (a.clearance() + b.clearance() + c.clearance()) / 6.0
		var surface_normal: Vector3 = Vector3.UP.lerp(normal.normalized(), 0.59).normalized()
		for corner: Sample in [a, b, c]:
			_append_vertex(corner, slot, surface_normal, false, false)
	if not close_wall:
		return
	var a: Sample = submerged.back()
	for b: Sample in submerged:
		if absf(a.margin) < EDGE_TOLERANCE and absf(b.margin) < EDGE_TOLERANCE:
			_append_wall(a, b, slot)
		a = b


func _append_wall(a: Sample, b: Sample, slot: int) -> void:
	if maxf(a.clearance(), b.clearance()) < 0.025 or _on_chunk_edge(a.position, b.position):
		return
	var direction: Vector3 = b.position - a.position
	var outward := Vector3(direction.z, 0.0, -direction.x)
	if outward.length_squared() < 0.000001:
		return
	outward = outward.normalized()
	if a.clearance() >= 0.001:
		_append_vertex(a, slot, outward, true, false)
		_append_vertex(a, slot, outward, true, true)
		_append_vertex(b, slot, outward, true, false)
	if b.clearance() >= 0.001:
		_append_vertex(b, slot, outward, true, false)
		_append_vertex(a, slot, outward, true, true)
		_append_vertex(b, slot, outward, true, true)


static func _on_chunk_edge(a: Vector3, b: Vector3) -> bool:
	var size: float = Settings.CHUNK_SIZE
	return (maxf(absf(a.x), absf(b.x)) < EDGE_TOLERANCE or maxf(absf(a.x - size), absf(b.x - size)) < EDGE_TOLERANCE
			or maxf(absf(a.z), absf(b.z)) < EDGE_TOLERANCE or maxf(absf(a.z - size), absf(b.z - size)) < EDGE_TOLERANCE)


func _append_vertex(sample: Sample, slot: int, normal: Vector3, wall: bool, bottom: bool) -> void:
	var elevation: float = sample.ground + 0.002 if bottom else sample.position.y + SURFACE_OFFSET
	vertices.append(Vector3(sample.position.x, elevation, sample.position.z))
	normals.append(normal)
	flow.append(sample.flow)
	lake_slots.append(Vector2(slot + 1, maxf(sample.clearance(), 0.0)))
	colors.append(sample.pigment)
	columns.append(sample.design_depth)
	columns.append(1.0 if bottom else 0.0)
	columns.append(1.0 if wall else 0.0)


static func _clip(points: Array[Sample], footprint: bool) -> Array[Sample]:
	return _clip_field(points, Clip.FOOTPRINT if footprint else Clip.DEPTH)


static func _field(sample: Sample, mode: Clip) -> float:
	match mode:
		Clip.FOOTPRINT: return sample.margin
		Clip.DEPTH: return sample.clearance()
		Clip.INSIDE_BASIN: return sample.basin_margin
		Clip.OUTSIDE_BASIN: return -sample.basin_margin
		_: return -sample.basin_depth


static func _clip_field(points: Array[Sample], mode: Clip) -> Array[Sample]:
	var result: Array[Sample] = []
	var previous: Sample = points.back()
	var previous_value: float = _field(previous, mode)
	for point: Sample in points:
		var value: float = _field(point, mode)
		if (value > 0.0) != (previous_value > 0.0):
			var t: float = previous_value / (previous_value - value)
			var edge := Sample.new()
			edge.position = previous.position.lerp(point.position, t)
			edge.ground = lerpf(previous.ground, point.ground, t)
			edge.margin = lerpf(previous.margin, point.margin, t)
			edge.design_depth = lerpf(previous.design_depth, point.design_depth, t)
			edge.basin_margin = lerpf(previous.basin_margin, point.basin_margin, t)
			edge.basin_depth = lerpf(previous.basin_depth, point.basin_depth, t)
			edge.flow = previous.flow.lerp(point.flow, t)
			edge.pigment = previous.pigment.lerp(point.pigment, t)
			result.append(edge)
		if value > 0.0:
			result.append(point)
		previous = point
		previous_value = value
	return result


func volume() -> Volume:
	var shape := Volume.new()
	shape.vertices = vertices
	shape.slots = lake_slots
	shape.pigments = colors
	shape.columns = columns
	shape.ranges = _cell_ranges
	shape.lakes = lakes
	shape.cells = _cells
	return shape


func mesh() -> ArrayMesh:
	if vertices.is_empty():
		return null

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = flow
	arrays[Mesh.ARRAY_TEX_UV2] = lake_slots
	arrays[Mesh.ARRAY_CUSTOM0] = columns
	var geometry := ArrayMesh.new()
	var format: int = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
	return geometry
