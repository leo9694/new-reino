extends RefCounted
## Build a single closed surface from the rounded union of intersecting lobes.

const VARIANTS: int = 8

class Shape:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()


static func volume(variant: int, high: bool) -> Shape:
	var lobes: Array[Vector3] = _lobes(variant, high)
	var shape := Shape.new()
	var sides: int = 15 if high else 26
	var bands: int = 9 if high else 15
	_sample(shape, Vector3.UP, lobes)
	for band: int in range(1, bands):
		var latitude: float = PI * band / bands
		for side: int in range(sides):
			var azimuth: float = TAU * (side + 0.5 * (band % 2)) / sides
			_sample(shape, Vector3(cos(azimuth) * sin(latitude), cos(latitude), sin(azimuth) * sin(latitude)), lobes)
	_sample(shape, Vector3.DOWN, lobes)
	for side: int in range(sides):
		var next: int = (side + 1) % sides
		_face(shape, 0, 1 + side, 1 + next)
		for band: int in range(bands - 2):
			var ring: int = 1 + band * sides
			if band % 2 == 0:
				_face(shape, ring + side, ring + sides + side, ring + next)
				_face(shape, ring + next, ring + sides + side, ring + sides + next)
			else:
				_face(shape, ring + side, ring + sides + side, ring + sides + next)
				_face(shape, ring + next, ring + side, ring + sides + next)
		var last: int = 1 + (bands - 2) * sides
		_face(shape, shape.points.size() - 1, last + next, last + side)
	return shape


static func _lobes(variant: int, high: bool) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7611 + variant * 137
	var result: Array[Vector3] = [
		Vector3.ZERO, Vector3(0.69, 0.23, 0.48),
		Vector3(-0.45, -0.02, 0.08), Vector3(0.48, 0.26, 0.42),
		Vector3(0.43, -0.05, -0.12), Vector3(0.48, 0.27, 0.43),
		Vector3(-0.26, -0.14, -0.18), Vector3(0.40, 0.23, 0.42),
		Vector3(0.18, -0.10, 0.25), Vector3(0.42, 0.25, 0.40),
	]
	var lift: float = [0.03, 0.17, 0.09, 0.0][variant % 4] if not high else 0.0
	for index: int in range(3 if high else 5):
		var position := Vector3((index - (1 if high else 2)) * (0.32 if high else 0.26),
				rng.randf_range(0.09, 0.31) + lift * (1.0 - absf(index - 2) * 0.23),
				rng.randf_range(-0.29, 0.29))
		var radii := Vector3(rng.randf_range(0.26, 0.42), rng.randf_range(0.25, 0.38), rng.randf_range(0.29, 0.44))
		result.append(position)
		result.append(radii)
	return result


static func _distance(point: Vector3, lobes: Array[Vector3]) -> float:
	var distance: float = 4.0
	for index: int in range(0, lobes.size(), 2):
		var radii: Vector3 = lobes[index + 1]
		var lobe: float = (((point - lobes[index]) / radii).length() - 1.0) * minf(radii.x, minf(radii.y, radii.z))
		var overlap: float = maxf(0.115 - absf(distance - lobe), 0.0)
		distance = minf(distance, lobe) - overlap * overlap / 0.46
	return distance


static func _sample(shape: Shape, direction: Vector3, lobes: Array[Vector3]) -> void:
	var inside: float = 0.0
	var outside: float = 1.45
	for step: int in range(10):
		var middle: float = (inside + outside) * 0.5
		if _distance(direction * middle, lobes) < 0.0:
			inside = middle
		else:
			outside = middle
	var point: Vector3 = direction * (inside + outside) * 0.5
	var d: float = _distance(point, lobes)
	var normal := Vector3(_distance(point + Vector3.RIGHT * 0.004, lobes) - d,
			_distance(point + Vector3.UP * 0.004, lobes) - d,
			_distance(point + Vector3.BACK * 0.004, lobes) - d)
	shape.points.append(point)
	shape.normals.append(normal.normalized())


static func _face(shape: Shape, a: int, b: int, c: int) -> void:
	var normal: Vector3 = (shape.points[c] - shape.points[a]).cross(shape.points[b] - shape.points[a])
	if normal.dot(shape.points[a] + shape.points[b] + shape.points[c]) < 0.0:
		shape.indices.append_array(PackedInt32Array([a, c, b]))
	else:
		shape.indices.append_array(PackedInt32Array([a, b, c]))
