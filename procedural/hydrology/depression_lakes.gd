extends RefCounted

const Direction = preload("res://procedural/hydrology/flow_direction.gd")
const MIN_DEPTH: float = 0.32
const MIN_CELLS: int = 5
const MAX_CELLS: int = 450


class Lake:
	var ice_cover: float
	var cells := PackedInt32Array()
	var spill: int
	var bottom: float
	var level: float
	var area_m2: float
	var capacity_m3: float
	var aridity: float
	var volume_m3: float
	var inflow_m3s: float
	var evaporation_m3s: float
	var infiltration_m3s: float
	var overflow_m3s: float
	var downstream_lake: int = -1

	func draw_capillary(requested_m3: float) -> float:
		var available: float = maxf(0.0, volume_m3 - capacity_m3 * 0.12) * (1.0 - ice_cover)
		var delivered: float = clampf(requested_m3, 0.0, available)
		volume_m3 -= delivered
		return delivered

	func level_drop() -> float:
		var fraction: float = clampf(volume_m3 / maxf(capacity_m3, 0.001), 0.0, 1.0)
		return (level - bottom) * (1.0 - sqrt(fraction))


static func terminal(heights: PackedFloat32Array, side: int, step_m: float, center: int,
		aridity: PackedFloat32Array) -> Lake:
	var lake := Lake.new()
	lake.bottom = heights[center]
	lake.level = lake.bottom + 1.65
	lake.spill = center
	lake.cells.append(center)
	var seen := PackedByteArray()
	seen.resize(heights.size())
	seen[center] = 1
	var cursor: int = 0
	var dry: float
	while cursor < lake.cells.size():
		var cell: int = lake.cells[cursor]
		@warning_ignore("integer_division")
		var point := Vector2i(cell % side, cell / side)
		if point.x == 0 or point.y == 0 or point.x == side - 1 or point.y == side - 1 or cursor > MAX_CELLS:
			return null
		lake.capacity_m3 += (lake.level - heights[cell]) * step_m * step_m
		dry += aridity[cell]
		for neighbor: int in Direction._neighbors(cell, side):
			if not seen[neighbor] and heights[neighbor] < lake.level:
				lake.cells.append(neighbor)
				seen[neighbor] = 1
		cursor += 1
	if lake.cells.size() < MIN_CELLS:
		return null
	lake.area_m2 = step_m * step_m * lake.cells.size()
	lake.aridity = dry / lake.cells.size()
	return lake


static func find(heights: PackedFloat32Array, flow: Direction, side: int, step_m: float,
		aridity: PackedFloat32Array, wetland: bool = false) -> Array[Lake]:
	var result: Array[Lake] = []
	var seen := PackedByteArray()
	seen.resize(heights.size())
	var minimum: float = 0.24 if wetland else MIN_DEPTH
	var capacity_limit: int = 640 if wetland else MAX_CELLS
	for seed_cell: int in flow.order:
		var level: float = flow.routed[seed_cell]
		if seen[seed_cell] or level - heights[seed_cell] < minimum:
			continue
		var lake := Lake.new()
		lake.level = level
		lake.bottom = heights[seed_cell]
		lake.spill = seed_cell
		lake.cells.append(seed_cell)
		seen[seed_cell] = 1
		var cursor: int = 0
		var dry: float = 0.0
		var touches_border: bool = false
		while cursor < lake.cells.size():
			var cell: int = lake.cells[cursor]
			@warning_ignore("integer_division")
			var coordinate := Vector2i(cell % side, cell / side)
			touches_border = touches_border or coordinate.x == 0 or coordinate.y == 0 or coordinate.x == side - 1 or coordinate.y == side - 1
			lake.bottom = minf(lake.bottom, heights[cell])
			lake.capacity_m3 += (lake.level - heights[cell]) * step_m * step_m
			dry += aridity[cell]
			for neighbor: int in Direction._neighbors(cell, side):
				if not seen[neighbor] and absf(flow.routed[neighbor] - level) < 0.025 and level - heights[neighbor] >= minimum:
					seen[neighbor] = 1
					lake.cells.append(neighbor)
			cursor += 1
		if not touches_border and lake.cells.size() >= MIN_CELLS and lake.cells.size() <= capacity_limit:
			lake.area_m2 = step_m * step_m * lake.cells.size()
			lake.aridity = dry / lake.cells.size()
			var spill: int = lake.spill
			while flow.downstream[spill] >= 0 and lake.cells.has(spill):
				spill = flow.downstream[spill]
			lake.spill = spill
			result.append(lake)
	return result
