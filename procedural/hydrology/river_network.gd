extends RefCounted

const ChannelTrace = preload("res://procedural/hydrology/channel_trace.gd")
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
	var link: Watersheds.Link
	var stations := PackedVector2Array()
	var stages := PackedFloat32Array()
	var end_discharge: float = -1.0
	var renderable: bool = true
	var baseflow: float
	var end_baseflow: float
	var infiltrates: bool
	var terminal_basin: int = -1
	var headwater: bool

	func level_at(t: float) -> float:
		return lerpf(stage_a, stage_b, Waterfalls.interpolation(t) if falls else t)


static func form(key: Vector2i, flow: Direction, heights: PackedFloat32Array, accumulation: PackedFloat32Array,
		discharge: PackedFloat32Array, aridity: PackedFloat32Array, side: int,
		links: Array[Watersheds.Link], lake_levels: PackedFloat32Array, height_at: Callable = Callable(), baseflow: PackedFloat32Array = PackedFloat32Array()) -> Array[Reach]:
	var result: Array[Reach] = []
	var tracer := ChannelTrace.new(height_at)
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
			if required_cut <= ChannelTrace.MAX_CUT:
				caps[receiver] = minf(caps[receiver], stages[cell])
	var bends := PackedVector2Array()
	bends.resize(heights.size())
	for cell: int in flow.order:
		# Keep the surveyed node shared across every inlet and outlet.
		var center: Vector2 = position(key, cell, side)
		bends[cell] = center.snapped(Vector2.ONE * ChannelTrace.STEP) if height_at.is_valid() else center
	var connected := PackedByteArray()
	connected.resize(heights.size())
	var basin := PackedInt32Array()
	basin.resize(heights.size())
	basin.fill(-1)
	var remaining_m := PackedFloat32Array()
	remaining_m.resize(heights.size())
	var basin_length: Dictionary[int, float] = {}
	for cell: int in flow.order:
		var receiver: int = flow.downstream[cell]
		if receiver < 0:
			connected[cell] = 1
			continue
		if lake_levels[cell] > -INF:
			connected[cell] = 1
		if not forced[cell] and accumulation[cell] < MIN_DRAINAGE_M2:
			continue
		if not connected[receiver]:
			if _can_infiltrate(cell, side, heights, flow.routed[cell], aridity[cell]):
				connected[cell] = 2
				basin[cell] = cell
				stages[cell] = heights[cell] - 0.20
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
		if cut <= ChannelTrace.MAX_CUT and not suspended and stages[receiver] <= stages[cell]:
			var path: Array = tracer.trace(a, b, piece.stage_a, piece.stage_b)
			if not path.is_empty():
				piece.stations = path[0]
				piece.stages = path[1]
				piece.end_discharge = lerpf(piece.discharge, discharge[receiver], 0.38)
				if not baseflow.is_empty():
					piece.baseflow = baseflow[cell]
					piece.end_baseflow = lerpf(baseflow[cell], baseflow[receiver], 0.38)
				piece.infiltrates = connected[receiver] == 2
				piece.terminal_basin = basin[receiver]
				if piece.terminal_basin >= 0:
					var length_m: float = remaining_m[receiver] + a.distance_to(b)
					basin_length[piece.terminal_basin] = maxf(basin_length.get(piece.terminal_basin, 0.0), length_m)
					if lake_levels[cell] == -INF:
						basin[cell] = piece.terminal_basin
						remaining_m[cell] = length_m
				if piece.infiltrates:
					piece.end_discharge = 0.0
					piece.end_baseflow = 0.0
				connected[cell] = 1
				result.append(piece)
	var supported: Array[Reach] = []
	var starts: Dictionary[Vector2, bool] = {}
	var ends: Dictionary[Vector2, bool] = {}
	var lake_outlets: Dictionary[Vector2, bool] = {}
	for cell: int in flow.order:
		if lake_levels[cell] > -INF:
			lake_outlets[bends[cell]] = true
	for reach: Reach in result:
		if reach.terminal_basin < 0 or basin_length[reach.terminal_basin] >= 26.0:
			supported.append(reach)
			starts[reach.a] = true
			ends[reach.b] = true
	for link: Watersheds.Link in links:
		var cell: int = gate_cell(key, link.point, side)
		var point: Vector2 = bends[cell]
		var stage: float = stages[cell]
		var piece: Reach
		if link.source == key:
			piece = _make(point, link.point, stage, link.level, link.discharge, aridity[cell])
		else:
			piece = _make(link.point, point, link.level, minf(stage, link.level), link.discharge, aridity[cell])
		piece.boundary = true
		piece.link = link
		var path: Array = tracer.trace(piece.a, piece.b, piece.stage_a, piece.stage_b)
		var can_connect: bool = ends.has(point) if link.source == key else starts.has(point) and stage <= link.level
		piece.renderable = not path.is_empty() and can_connect
		if piece.renderable:
			piece.stations = path[0]
			piece.stages = path[1]
			ends[piece.b] = true
		supported.append(piece)
	for reach: Reach in supported:
		reach.headwater = not reach.boundary and not ends.has(reach.a) and not lake_outlets.has(reach.a)
	return supported


static func _can_infiltrate(cell: int, side: int, heights: PackedFloat32Array, routed: float, dry: float) -> bool:
	if routed - heights[cell] < lerpf(0.90, 0.49, dry):
		return false
	for neighbor: int in Direction._neighbors(cell, side):
		if heights[neighbor] < heights[cell] - 0.15:
			return false
	return true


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
	reach.width = clampf(3.8 + sqrt(discharge) * 5.1, 3.8, 11.0)
	reach.depth = clampf(0.33 + sqrt(discharge) * 0.58, 0.33, 1.50)
	reach.discharge = discharge
	reach.aridity = dry
	var slope: float = maxf((reach.stage_a - level_b) / a.distance_to(b), 0.0004)
	var hydraulic_radius: float = reach.width * reach.depth / (reach.width + 2.0 * reach.depth)
	reach.speed = clampf(pow(hydraulic_radius, 0.6667) * sqrt(slope) / 0.055, 0.16, 5.6)
	reach.falls = Waterfalls.qualifies(reach.stage_a - level_b, a.distance_to(b), discharge, dry)
	return reach
