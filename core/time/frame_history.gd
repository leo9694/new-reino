extends RefCounted

const LIMIT: int = 1800

var _frames := PackedFloat32Array()
var _cursor: int
var _previous: int


func record() -> void:
	var now: int = Time.get_ticks_usec()
	if _previous > 0:
		var frame_ms: float = (now - _previous) / 1000.0
		if _frames.size() < LIMIT:
			_frames.append(frame_ms)
		else:
			_frames[_cursor] = frame_ms
			_cursor = (_cursor + 1) % LIMIT
	_previous = now


func reset() -> void:
	_frames.clear()
	_cursor = 0
	_previous = Time.get_ticks_usec()


func summary(tail: int = LIMIT) -> Dictionary:
	var count: int = mini(tail, _frames.size())
	if count == 0:
		return {"frames": 0, "fps": 0.0, "mean_ms": 0.0, "p95_ms": 0.0, "p99_ms": 0.0, "max_ms": 0.0}
	var sorted := PackedFloat32Array()
	var total: float
	if _frames.size() < LIMIT:
		sorted = _frames.slice(_frames.size() - count)
	else:
		for i: int in range(count):
			sorted.append(_frames[posmod(_cursor - count + i, LIMIT)])
	for value: float in sorted:
		total += value
	sorted.sort()
	return {"frames": count, "fps": 1000.0 * count / maxf(total, 0.001), "mean_ms": total / count,
			"p95_ms": sorted[ceili(count * 0.95) - 1], "p99_ms": sorted[ceili(count * 0.99) - 1], "max_ms": sorted[-1]}
