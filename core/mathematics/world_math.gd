extends RefCounted

static func unit_range(value: float, low: float, high: float) -> float:
	return clampf(inverse_lerp(low, high, value), 0.0, 1.0)


static func smooth_range(value: float, low: float, high: float) -> float:
	var t: float = unit_range(value, low, high)
	return t * t * (3.0 - 2.0 * t)


static func surface_normal(west: float, east: float, north: float, south: float, step: float) -> Vector3:
	return Vector3(west - east, 2.0 * step, north - south).normalized()
