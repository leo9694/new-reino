extends RefCounted
## Refines the drainage graph onto the same lattice and diagonals as the terrain mesh.

const STEP: float = 2.0
const MAX_CUT: float = 5.0
const EDGES: Array[Vector2i] = [
	Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(1, -1), Vector2i(-1, 1),
]


var _height: Callable
var _samples: Dictionary[Vector2i, float] = {}


func _init(height_at: Callable = Callable()) -> void:
	_height = height_at


func trace(start: Vector2, finish: Vector2, stage_a: float, stage_b: float) -> Array:
	if start == finish or stage_a < stage_b:
		return []
	if not _height.is_valid():
		return [PackedVector2Array([start, finish]), PackedFloat32Array([stage_a, stage_b])]
	var first := Vector2i((start / STEP).round())
	var last := Vector2i((finish / STEP).round())
	if first == last:
		return []
	var direction: Vector2 = (finish - start).normalized()
	var center: Vector2 = (start + finish) * 0.5
	var best_path := PackedVector2Array()
	var best_levels := PackedFloat32Array()
	var best_cost: float = INF
	var visited: Array[Vector2i] = []
	for offset: float in [0.0, -2.0, 2.0, -4.0, 4.0]:
		var middle := Vector2i(((center + direction.orthogonal() * offset) / STEP).round())
		if visited.has(middle) or (middle == first or middle == last) and offset != 0.0:
			continue
		visited.append(middle)
		var path := PackedVector2Array([Vector2(first) * STEP])
		if not _walk(path, first, middle, start, finish) or not _walk(path, middle, last, start, finish):
			continue
		var fit: PackedFloat32Array = _fit(path, stage_a, stage_b)
		if fit.is_empty():
			continue
		var cost: float = absf(offset) * 0.16 + float(path.size()) * 0.12
		for i: int in range(1, path.size() - 1):
			var soil: float = _elevation(Vector2i((path[i] / STEP).round()))
			cost += maxf(soil - fit[i], 0.0) * 0.44
		if cost < best_cost:
			best_cost = cost
			best_path = path
			best_levels = fit
	if best_path.is_empty():
		return []
	return [best_path, best_levels]


func _walk(path: PackedVector2Array, start: Vector2i, finish: Vector2i, a: Vector2, b: Vector2) -> bool:
	var current: Vector2i = start
	while current != finish:
		var remaining: int = _distance(current - finish)
		var best_cost: float = INF
		var next: Vector2i = current
		for edge: Vector2i in EDGES:
			var candidate: Vector2i = current + edge
			if _distance(candidate - finish) >= remaining:
				continue
			var world: Vector2 = Vector2(candidate) * STEP
			if path.has(world):
				continue
			var offset: float = world.distance_to(Geometry2D.get_closest_point_to_segment(world, a, b))
			var elevation: float = _elevation(candidate)
			var climb: float = maxf(elevation - _elevation(current), 0.0)
			var cost: float = elevation + offset * 0.23 + climb * 0.64
			if cost < best_cost:
				best_cost = cost
				next = candidate
		if next == current:
			return false
		current = next
		path.append(Vector2(current) * STEP)
	return true


func _fit(path: PackedVector2Array, stage_a: float, stage_b: float) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(path.size())
	result[0] = stage_a
	result[-1] = stage_b
	var ceiling: float = stage_a
	var span: Vector2 = path[-1] - path[0]
	for i: int in range(1, path.size() - 1):
		var t: float = clampf((path[i] - path[0]).dot(span) / span.length_squared(), 0.0, 1.0)
		var ground: float = _elevation(Vector2i((path[i] / STEP).round()))
		var grade: float = lerpf(stage_a, stage_b, t)
		var stage: float = clampf(lerpf(grade, ground - 0.19, 0.45), stage_b, ceiling)
		if stage - ground > 0.52 or ground - stage > MAX_CUT:
			return PackedFloat32Array()
		result[i] = stage
		ceiling = stage
	return result


static func _distance(delta: Vector2i) -> int:
	return maxi(absi(delta.x), absi(delta.y)) if delta.x * delta.y <= 0 else absi(delta.x) + absi(delta.y)


func _elevation(cell: Vector2i) -> float:
	if not _samples.has(cell):
		_samples[cell] = _height.call(cell.x * STEP, cell.y * STEP)
	return _samples[cell]
