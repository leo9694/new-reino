extends RefCounted
## Priority-Flood proposes a parent through flats. D8 can improve the route downhill.

const NEIGHBORS: Array[Vector2i] = [
	Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1),
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1),
]

var routed := PackedFloat32Array()
var downstream := PackedInt32Array()
var order := PackedInt32Array()
var _grade := PackedInt32Array()
var _queue: Array[int] = []


func solve(heights: PackedFloat32Array, side: int, outlet: int) -> void:
	routed = heights.duplicate()
	downstream.resize(heights.size())
	downstream.fill(-1)
	_grade.resize(heights.size())
	_grade.fill(-1)
	_grade[outlet] = heights.size()
	_push(outlet)
	while not _queue.is_empty():
		var cell: int = _pop()
		_grade[cell] = order.size()
		order.append(cell)
		for neighbor: int in _neighbors(cell, side):
			if _grade[neighbor] != -1:
				continue
			_grade[neighbor] = heights.size()
			routed[neighbor] = maxf(heights[neighbor], routed[cell])
			downstream[neighbor] = cell
			_push(neighbor)
	for cell: int in order:
		if cell == outlet:
			continue
		var best: float = 0.0
		for neighbor: int in _neighbors(cell, side):
			if _grade[neighbor] >= _grade[cell]:
				continue
			var distance: float = 1.41421356 if abs(cell - neighbor) in [side - 1, side + 1] else 1.0
			var slope: float = (routed[cell] - routed[neighbor]) / distance
			if slope > best:
				best = slope
				downstream[cell] = neighbor


static func _neighbors(at: int, side: int) -> PackedInt32Array:
	@warning_ignore("integer_division")
	var position := Vector2i(at % side, at / side)
	var result := PackedInt32Array()
	for direction: Vector2i in NEIGHBORS:
		var point: Vector2i = position + direction
		if point.x >= 0 and point.y >= 0 and point.x < side and point.y < side:
			result.append(point.y * side + point.x)
	return result


func _less(a: int, b: int) -> bool:
	return routed[a] < routed[b] or (routed[a] == routed[b] and a < b)


func _push(cell: int) -> void:
	var at: int = _queue.size()
	_queue.append(cell)
	while at > 0:
		var parent: int = (at - 1) >> 1
		if not _less(cell, _queue[parent]):
			break
		_queue[at] = _queue[parent]
		at = parent
	_queue[at] = cell


func _pop() -> int:
	var first: int = _queue[0]
	var last: int = _queue.pop_back()
	if _queue.is_empty():
		return first
	var at: int = 0
	while at * 2 + 1 < _queue.size():
		var child: int = at * 2 + 1
		if child + 1 < _queue.size() and _less(_queue[child + 1], _queue[child]):
			child += 1
		if not _less(_queue[child], last):
			break
		_queue[at] = _queue[child]
		at = child
	_queue[at] = last
	return first
