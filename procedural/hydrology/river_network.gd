extends RefCounted

const Direction = preload("res://procedural/hydrology/flow_direction.gd")
const Watersheds = preload("res://procedural/hydrology/watershed_generator.gd")
const Waterfalls = preload("res://procedural/hydrology/waterfall_generator.gd")
const CHUNK_SIZE: int = 64
const MIN_DRAINAGE_M2: float = 5504.0


class Reach:
	var a: Vector2
	var b: Vector2
	var stage_a: float
	var stage_b: float
	var width: float
	var depth: float
	var discharge: float
	var aridity: float
	var speed: float
	var falls: bool
	var boundary: bool

	func level_at(t: float) -> float:
		return lerpf(stage_a, stage_b, Waterfalls.interpolation(t) if falls else t)


static func form(key: Vector2i, flow: Direction, heights: PackedFloat32Array, accumulation: PackedFloat32Array,
		discharge: PackedFloat32Array, aridity: PackedFloat32Array, side: int,
		links: Array[Watersheds.Link], lake_levels: PackedFloat32Array) -> Array[Reach]:
	var result: Array[Reach] = []
	var forced := PackedByteArray()
	forced.resize(heights.size())
	var stages := PackedFloat32Array()
	stages.resize(heights.size())
	var minimum := PackedFloat32Array()
	minimum.resize(heights.size())
	var caps := PackedFloat32Array()
	caps.resize(heights.size())
	caps.fill(INF)
	var outlet_level: float = -INF
	for link: Watersheds.Link in links:
		if link.source == key:
			outlet_level = link.level
			continue
		var current: int = gate_cell(key, link.point, side)
		while current >= 0:
			forced[current] = 1
			caps[current] = minf(caps[current], link.level)
			current = flow.downstream[current]
	for cell: int in flow.order:
		var receiver: int = flow.downstream[cell]
		var floor_level: float = minimum[receiver] if receiver >= 0 else outlet_level
		minimum[cell] = maxf(floor_level, lake_levels[cell])
	# Send a ceiling downhill from actual stream beds. A small downstream hump is
	# carved through instead of holding the preceding reaches at the hump's height.
	for i: int in range(flow.order.size() - 1, -1, -1):
		var cell: int = flow.order[i]
		var receiver: int = flow.downstream[cell]
		var preferred: float = heights[cell] - 0.27
		if lake_levels[cell] > -INF:
			preferred = lake_levels[cell]
		if receiver < 0 and outlet_level > -INF:
			preferred = outlet_level
		stages[cell] = maxf(minimum[cell], minf(preferred, caps[cell]))
		if receiver >= 0 and (forced[cell] or accumulation[cell] >= MIN_DRAINAGE_M2):
			var required_cut: float = maxf(heights[cell], heights[receiver]) - stages[cell]
			if required_cut <= 8.0:
				caps[receiver] = minf(caps[receiver], stages[cell])
	var preferred_inlet := PackedInt32Array()
	preferred_inlet.resize(heights.size())
	preferred_inlet.fill(-1)
	for cell: int in flow.order:
		var target: int = flow.downstream[cell]
		if target >= 0 and (preferred_inlet[target] < 0 or accumulation[cell] > accumulation[preferred_inlet[target]]):
			preferred_inlet[target] = cell
	var bends := PackedVector2Array()
	bends.resize(heights.size())
	for cell: int in flow.order:
		var receiver: int = flow.downstream[cell]
		var center: Vector2 = position(key, cell, side)
		var previous: int = preferred_inlet[cell]
		@warning_ignore("integer_division")
		var row: int = cell / side
		var column: int = cell % side
		if previous >= 0 and receiver >= 0 and row > 0 and row < side - 1 and column > 0 and column < side - 1:
			center = center.lerp((position(key, previous, side) + position(key, receiver, side)) * 0.5, 0.46)
		bends[cell] = center
	for cell: int in flow.order:
		var receiver: int = flow.downstream[cell]
		if receiver < 0 or (not forced[cell] and accumulation[cell] < MIN_DRAINAGE_M2):
			continue
		if lake_levels[cell] > -INF and lake_levels[receiver] > -INF:
			continue
		var a: Vector2 = bends[cell]
		var b: Vector2 = bends[receiver]
		var amount: float = discharge[cell]
		var piece: Reach = _make(a, b, stages[cell], stages[receiver], amount, aridity[cell])
		# Full catchment approximation can run through a lake or ridge. A capped cut keeps the terrain sane.
		var cut: float = maxf(heights[cell] - stages[cell], heights[receiver] - stages[receiver])
		var suspended: bool = (lake_levels[cell] == -INF and stages[cell] - heights[cell] > 0.9) or (
				lake_levels[receiver] == -INF and stages[receiver] - heights[receiver] > 0.9)
		if cut <= 8.0 and not suspended and stages[receiver] <= stages[cell]:
			result.append(piece)
	for link: Watersheds.Link in links:
		var cell: int = gate_cell(key, link.point, side)
		var point: Vector2 = position(key, cell, side)
		var stage: float = stages[cell]
		var piece: Reach
		if link.source == key:
			piece = _make(point, link.point, stage, link.level, link.discharge, aridity[cell])
		else:
			piece = _make(link.point, point, link.level, minf(stage, link.level), link.discharge, aridity[cell])
		piece.boundary = true
		result.append(piece)
	return result


static func position(key: Vector2i, index: int, side: int) -> Vector2:
	@warning_ignore("integer_division")
	var cell := Vector2(index % side, index / side)
	return Vector2(key) * Watersheds.REGION_METERS + (cell + Vector2(0.5, 0.5)) * Watersheds.REGION_METERS / side


static func gate_cell(key: Vector2i, point: Vector2, side: int) -> int:
	var local: Vector2 = point - Vector2(key) * Watersheds.REGION_METERS
	var cell := Vector2i((local * side / Watersheds.REGION_METERS).floor())
	cell = cell.clamp(Vector2i.ZERO, Vector2i(side - 1, side - 1))
	return cell.y * side + cell.x


static func _make(a: Vector2, b: Vector2, level_a: float, level_b: float, discharge: float, dry: float) -> Reach:
	var reach := Reach.new()
	reach.a = a
	reach.b = b
	reach.stage_a = maxf(level_a, level_b)
	reach.stage_b = level_b
	reach.width = clampf(1.9 + sqrt(discharge) * 6.3, 1.9, 11.0)
	reach.depth = clampf(0.33 + sqrt(discharge) * 0.58, 0.33, 1.50)
	reach.discharge = discharge
	reach.aridity = dry
	var slope: float = maxf((reach.stage_a - level_b) / a.distance_to(b), 0.0004)
	var hydraulic_radius: float = reach.width * reach.depth / (reach.width + 2.0 * reach.depth)
	reach.speed = clampf(pow(hydraulic_radius, 0.6667) * sqrt(slope) / 0.055, 0.16, 5.6)
	reach.falls = Waterfalls.qualifies(reach.stage_a - level_b, a.distance_to(b), discharge, dry)
	return reach
