extends RefCounted

const Balance = preload("res://procedural/hydrology/water_balance.gd")
const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")

const SURFACE_OFFSET: float = 0.012
const SHORE_GRADE: float = 0.78

const CONTACT_BIAS: float = 0.00002

enum Clip { FOOTPRINT, DEPTH, COMPETITOR_BANK, OUTSIDE_COMPETITOR, ABOVE_COMPETITOR, SHORE, CORE }


class Sample:
	var position: Vector3
	var ground: float
	var margin: float
	var design_depth: float
	var competitor_bank: float
	var competitor_depth: float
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

	func _cell_index(point: Vector2) -> int:
		var step_m: float = float(Settings.CHUNK_SIZE) / cells
		var cell := Vector2i((point / step_m).floor())
		cell = cell.clamp(Vector2i.ZERO, Vector2i(cells - 1, cells - 1))
		return cell.y * cells + cell.x

	func _weights(i: int, point: Vector2) -> Vector3:
		var a: Vector3 = vertices[i]
		var b: Vector3 = vertices[i + 1] - a
		var c: Vector3 = vertices[i + 2] - a
		var p := point - Vector2(a.x, a.z)
		var denominator: float = b.x * c.z - b.z * c.x
		var u: float = (p.x * c.z - p.y * c.x) / denominator
		var v: float = (b.x * p.y - b.z * p.x) / denominator
		return Vector3(1.0 - u - v, u, v)

	func _thickness(i: int, weights: Vector3) -> float:
		return slots[i].y * weights.x + slots[i + 1].y * weights.y + slots[i + 2].y * weights.z

	# Reserve the whole wet footprint, including temporary channels at low flow.
	func flooded_at(point: Vector2) -> bool:
		var index: int = _cell_index(point)
		for i: int in range(ranges[index], ranges[index + 1], 3):
			var weights: Vector3 = _weights(i, point)
			if minf(weights.x, minf(weights.y, weights.z)) >= -0.0001 and _thickness(i, weights) > 0.0001:
				return true
		return false

	func depth_at(point: Vector3, rain: float, groundwater: float, evaporation: float) -> float:
		var horizontal := Vector2(point.x, point.z)
		var index: int = _cell_index(horizontal)
		var result: float = 0.0
		for i: int in range(ranges[index], ranges[index + 1], 3):
			var weights: Vector3 = _weights(i, horizontal)
			var w: float = weights.x
			var u: float = weights.y
			var v: float = weights.z
			if minf(w, minf(u, v)) < -0.0001:
				continue
			var nominal: float = vertices[i].y * w + vertices[i + 1].y * u + vertices[i + 2].y * v - SURFACE_OFFSET
			var thickness: float = _thickness(i, weights)
			if point.y < nominal - thickness - 0.07:
				continue
			var slot: int = roundi(slots[i].x) - 1
			var drop: float = 0.0
			if slot >= 0:
				var lake_color: Color = pigments[i]
				if lake_color.b > 0.75 and rain < 0.7 and (
						lake_color.g * rain + lake_color.r * groundwater - lake_color.b * 0.037 * evaporation < 0.015):
					continue
				var motion_scale: float = columns[i * 2 + 1] * w + columns[(i + 1) * 2 + 1] * u + columns[(i + 2) * 2 + 1] * v
				drop = lakes[slot].level_drop() * motion_scale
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
		var depth: float = columns[i * 2]
		return (depth - Balance.channel_depth(depth, (pigment.g + pigment.r) / 3.1, pigment.b, rain, evaporation,
				pigment.r / 3.1, groundwater)) * columns[i * 2 + 1]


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
var bed_depth := PackedFloat32Array()
var bed_current := PackedFloat32Array()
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
	bed_depth.resize(grid.vertices.size())
	bed_current.resize(grid.vertices.size())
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
			if river.margin > 0.0:
				bed_depth[i] = maxf(0.0, river.level - point.y)
				bed_current[i] = smoothstep(0.01, 1.2, river.discharge)

		if not _lake_footprints.is_empty():
			var lake: Riverbed.Surface = _patch.lake_at(x, z, point.y)
			_lake_footprints[i] = lake
			if lake != null:
				var damp: float = minf(lake.margin, lake.lake_footprint)
				wet_ground[i] = maxf(wet_ground[i], smoothstep(-0.50, 0.38, damp) * 0.80)
				if damp > 0.0 and lake.level - point.y > bed_depth[i]:
					bed_depth[i] = lake.level - point.y
					bed_current[i] = 0.0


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
	var sources: Array[Array] = []
	var slots: Array[int] = []
	if river_present:
		var river: Array[Sample] = [ra, rb, rc]
		sources.append(river)
		slots.append(-1)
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
		sources.append(lake)
		slots.append(slot)
	for index: int in range(sources.size()):
		_polygon(sources[index], slots[index], sources, index)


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
	if water.lake != null:
		# A lake reaches its horizontal stage in a short strip at the outer rim.
		# Use full column depth to size this strip, regardless of how low the bed is.
		var depth: float = maxf(water.level - water.lake.bottom, sample.clearance())
		sample.margin *= maxf(SHORE_GRADE, depth / water.lake_rim_width) / SHORE_GRADE
	sample.design_depth = water.depth
	sample.flow = water.flow
	sample.pigment = Color(clampf(water.baseflow * 3.1, 0.0, 1.0), clampf((water.discharge - water.baseflow) * 3.1, 0.0, 1.0), water.aridity,
			[0.35, 0.64, 1.0][water.kind])
	return sample



static func _exclude_lower(parts: Array[Array], other: Array[Sample], bias: float) -> Array[Array]:
	var result: Array[Array] = []
	var origin: Vector3 = other[0].position
	var edge_a: Vector3 = other[1].position - origin
	var edge_b: Vector3 = other[2].position - origin
	var determinant: float = edge_a.x * edge_b.z - edge_a.z * edge_b.x
	for part: Array[Sample] in parts:
		var bank_min: float = INF
		var bank_max: float = -INF
		var depth_min: float = INF
		var depth_max: float = -INF
		for sample: Sample in part:
			var p: Vector3 = sample.position - origin
			var u: float = (p.x * edge_b.z - p.z * edge_b.x) / determinant
			var v: float = (edge_a.x * p.z - edge_a.z * p.x) / determinant
			var w: float = 1.0 - u - v
			var bed_clearance: float = sample.clearance() - bias
			sample.competitor_bank = (other[0].margin * w + other[1].margin * u
					+ other[2].margin * v) * SHORE_GRADE - bed_clearance
			sample.competitor_depth = other[0].clearance() * w + other[1].clearance() * u \
					+ other[2].clearance() * v - bed_clearance
			bank_min = minf(bank_min, sample.competitor_bank)
			bank_max = maxf(bank_max, sample.competitor_bank)
			depth_min = minf(depth_min, sample.competitor_depth)
			depth_max = maxf(depth_max, sample.competitor_depth)
		# A competitor covers this surface only where both limits are higher.
		if bank_max <= 0.0 or depth_max <= 0.0:
			result.append(part)
			continue
		if bank_min > 0.0 and depth_min > 0.0:
			continue
		var outside: Array[Sample] = _clip_field(part, Clip.OUTSIDE_COMPETITOR)
		if outside.size() >= 3:
			result.append(outside)
		var inside: Array[Sample] = _clip_field(part, Clip.COMPETITOR_BANK)
		if inside.size() >= 3:
			var higher: Array[Sample] = _clip_field(inside, Clip.ABOVE_COMPETITOR)
			if higher.size() >= 3:
				result.append(higher)
	return result


func _polygon(points: Array[Sample], slot: int, sources: Array[Array] = [], owner: int = 0) -> void:
	# Keep the nominal stage in the core. Where the mathematical footprint ends
	# before the bank rises, taper the water column down to the actual bed.
	var supported: Array[Sample] = _clip(points, true)
	if supported.size() < 3:
		return
	var submerged: Array[Sample] = _clip(supported, false)
	if submerged.size() < 3:
		return
	var shore: Array[Sample] = _clip_field(submerged, Clip.SHORE)
	if shore.is_empty() and sources.size() < 2:
		_surface(submerged, slot)
		return
	var core: Array[Sample] = submerged if shore.is_empty() else _clip_field(submerged, Clip.CORE)
	var parts: Array[Array] = []
	if core.size() >= 3:
		parts.append(core)
	if shore.size() >= 3:
		var lowered: Array[Sample] = []
		for sample: Sample in shore:
			var edge := Sample.new()
			edge.position = sample.position
			edge.position.y = sample.ground + clampf(sample.margin * SHORE_GRADE, 0.0, maxf(sample.clearance(), 0.0))
			edge.ground = sample.ground
			edge.margin = sample.margin
			edge.design_depth = sample.design_depth
			edge.flow = sample.flow
			edge.pigment = sample.pigment
			lowered.append(edge)
		parts.append(lowered)
	for i: int in range(sources.size()):
		if i != owner and not parts.is_empty():
			# Deterministic ownership for exactly coplanar waters.
			parts = _exclude_lower(parts, sources[i], CONTACT_BIAS if i < owner else -CONTACT_BIAS)
	for part: Array[Sample] in parts:
		_surface(part, slot, sources, owner)


static func _motion_scale(sample: Sample, sources: Array[Array], owner: int) -> float:
	var result: float = 1.0
	for i: int in range(sources.size()):
		if i == owner:
			continue
		var other: Array[Sample] = sources[i]
		var origin: Vector3 = other[0].position
		var first: Vector3 = other[1].position - origin
		var second: Vector3 = other[2].position - origin
		var p: Vector3 = sample.position - origin
		var determinant: float = first.x * second.z - first.z * second.x
		var u: float = (p.x * second.z - p.z * second.x) / determinant
		var v: float = (first.x * p.z - first.z * p.x) / determinant
		var w: float = 1.0 - u - v
		var bank: float = (other[0].margin * w + other[1].margin * u + other[2].margin * v) * SHORE_GRADE
		var stage: float = origin.y + first.y * u + second.y * v - sample.ground
		var other_depth: float = minf(bank, stage)
		if other_depth > 0.004:
			# Both sides retain a common stage where their surfaces meet. The
			# independent level changes and ripples return away from the contact.
			result = minf(result, smoothstep(0.002, 0.30, absf(sample.clearance() - other_depth)))
	return result


func _surface(submerged: Array[Sample], slot: int, sources: Array[Array] = [], owner: int = 0) -> void:
	for i: int in range(1, submerged.size() - 1):
		var a: Sample = submerged[0]
		var b: Sample = submerged[i]
		var c: Sample = submerged[i + 1]
		var pa: Vector3 = a.position
		var pb: Vector3 = b.position
		var pc: Vector3 = c.position
		var normal: Vector3 = (pc - pa).cross(pb - pa)
		if normal.y <= 0.000001:
			continue
		var depth_sum: float = (pa.y - a.ground) + (pb.y - b.ground) + (pc.y - c.ground)
		if depth_sum <= 0.00001:
			continue
		maximum_volume_m3 += normal.y * depth_sum / 6.0
		var surface_normal: Vector3 = Vector3.UP.lerp(normal.normalized(), 0.59).normalized()
		_append_vertex(a, pa, slot, surface_normal, _motion_scale(a, sources, owner))
		_append_vertex(b, pb, slot, surface_normal, _motion_scale(b, sources, owner))
		_append_vertex(c, pc, slot, surface_normal, _motion_scale(c, sources, owner))


func _append_vertex(sample: Sample, point: Vector3, slot: int, normal: Vector3, motion_scale: float) -> void:
	vertices.append(point + Vector3.UP * SURFACE_OFFSET)
	normals.append(normal)
	flow.append(sample.flow)
	lake_slots.append(Vector2(slot + 1, maxf(point.y - sample.ground, 0.0)))
	colors.append(sample.pigment)
	columns.append(sample.design_depth)
	columns.append(motion_scale)


static func _clip(points: Array[Sample], footprint: bool) -> Array[Sample]:
	return _clip_field(points, Clip.FOOTPRINT if footprint else Clip.DEPTH)


static func _field(sample: Sample, mode: Clip) -> float:
	match mode:
		Clip.FOOTPRINT: return sample.margin
		Clip.DEPTH: return sample.clearance()
		Clip.COMPETITOR_BANK: return sample.competitor_bank
		Clip.OUTSIDE_COMPETITOR: return -sample.competitor_bank
		Clip.ABOVE_COMPETITOR: return -sample.competitor_depth
		Clip.SHORE: return sample.clearance() - sample.margin * SHORE_GRADE
		_: return sample.margin * SHORE_GRADE - sample.clearance()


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
			edge.competitor_bank = lerpf(previous.competitor_bank, point.competitor_bank, t)
			edge.competitor_depth = lerpf(previous.competitor_depth, point.competitor_depth, t)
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
	var format: int = Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
	return geometry
