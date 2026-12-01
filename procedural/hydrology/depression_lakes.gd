extends RefCounted

const Direction = preload("res://procedural/hydrology/flow_direction.gd")
const MIN_DEPTH: float = 0.32
const MIN_CELLS: int = 5
const MAX_CELLS: int = 450


class Lake:
	var cells := PackedInt32Array()
	var spill: int
	var bottom: float
	var level: float
	var area_m2: float
	var capacity_m3: float
	var aridity: float


static func find(heights: PackedFloat32Array, flow: Direction, side: int, step_m: float,
		aridity: PackedFloat32Array) -> Array[Lake]:
	var result: Array[Lake] = []
	var seen := PackedByteArray()
	seen.resize(heights.size())
	for seed_cell: int in flow.order:
		var level: float = flow.routed[seed_cell]
		if seen[seed_cell] or level - heights[seed_cell] < MIN_DEPTH:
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
				if not seen[neighbor] and absf(flow.routed[neighbor] - level) < 0.025 and level - heights[neighbor] >= MIN_DEPTH:
					seen[neighbor] = 1
					lake.cells.append(neighbor)
			cursor += 1
		if not touches_border and lake.cells.size() >= MIN_CELLS and lake.cells.size() <= MAX_CELLS:
			lake.area_m2 = step_m * step_m * lake.cells.size()
			lake.aridity = dry / lake.cells.size()
			var spill: int = lake.spill
			while flow.downstream[spill] >= 0 and lake.cells.has(spill):
				spill = flow.downstream[spill]
			lake.spill = spill
			result.append(lake)
	return result
