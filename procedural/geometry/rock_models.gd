extends RefCounted

const Builder = preload("res://procedural/geometry/natural_mesh.gd")

const FACES: Array[Vector2] = [
	Vector2(-0.92, -0.28), Vector2(-0.30, -0.86), Vector2(0.62, -0.69),
	Vector2(0.92, 0.02), Vector2(0.34, 0.76), Vector2(-0.66, 0.62),
]


static func outcrop(mesh: Builder, desert: bool, variant: int, tier: int) -> void:
	if variant == 0:
		_slab(mesh, Vector3.ZERO, Vector3(1.08, 0.89, 0.82), Vector2(0.37, -0.26), desert, tier)
		return
	if desert:
		_slab(mesh, Vector3.ZERO, Vector3(1.47, 3.58, 0.97), Vector2(0.54, 0.17), true, tier)
		_slab(mesh, Vector3(-0.79, -0.05, 0.30), Vector3(0.89, 1.64, 0.86), Vector2(-0.28, 0.16), true, tier)
	else:
		_slab(mesh, Vector3.ZERO, Vector3(1.07, 4.52, 1.06), Vector2(1.29, -0.55), false, tier)
		_slab(mesh, Vector3(-0.63, -0.06, 0.39), Vector3(0.91, 1.67, 0.72), Vector2(-0.55, 0.32), false, tier)


static func _slab(mesh: Builder, origin: Vector3, size: Vector3, drift: Vector2, desert: bool, tier: int) -> void:
	var levels: Array[float] = [-0.24, 0.14, 0.31, 0.64, 0.84, 0.94]
	var widths: Array[float] = [0.83, 1.02, 1.06, 0.88, 0.65, 0.35]
	if tier > 0:
		levels.assign([-0.24, 0.20, 0.66, 0.91] if tier == 1 else [-0.24, 0.37, 0.86])
		widths.assign([0.83, 1.06, 0.84, 0.43] if tier == 1 else [0.88, 0.99, 0.52])
	var rings: Array[PackedVector3Array] = []
	for row: int in range(levels.size()):
		var level: float = levels[row]
		var width: float = widths[row]
		if desert and row == levels.size() - 1:
			width *= 1.25
		var raw := PackedVector3Array()
		for i: int in range(FACES.size()):
			var corner: Vector2 = FACES[i]
			var outline: float = sin(i * 2.4 + level * 3.1) * 0.064
			var point: Vector2 = corner * (width + outline) + drift * level
			var tilt: float = (corner.x * 0.13 + corner.y * 0.045) * smoothstep(-0.24, 0.7, level)
			raw.append(origin + Vector3(point.x * size.x, (level + tilt) * size.y, point.y * size.z))
		var ring := PackedVector3Array()
		for i: int in range(raw.size()):
			var previous: Vector3 = raw[posmod(i - 1, raw.size())]
			var next: Vector3 = raw[(i + 1) % raw.size()]
			var before: Vector3 = raw[i].lerp(previous, 0.24)
			var after: Vector3 = raw[i].lerp(next, 0.24)
			if tier == 0:
				ring.append(before)
				ring.append(raw[i] * 0.55 + (before + after) * 0.225)
			elif tier == 1:
				ring.append(before)
			ring.append(after)
		rings.append(ring)
	var top: PackedVector3Array = rings.back()
	var cap: Vector3 = origin + Vector3(drift.x * size.x * 0.96, size.y * 0.98, drift.y * size.z * 0.96)
	var contour: Array[PackedVector3Array] = _ring_normals(rings, cap)
	for i: int in range(top.size()):
		var j: int = (i + 1) % top.size()
		for row: int in range(rings.size() - 1):
			var a: Vector3 = rings[row][i]
			var b: Vector3 = rings[row][j]
			var c: Vector3 = rings[row + 1][i]
			var d: Vector3 = rings[row + 1][j]
			var lower: PackedVector3Array = contour[row]
			var upper: PackedVector3Array = contour[row + 1]
			_surface(mesh, a, b, c, PackedVector3Array([lower[i], lower[j], upper[i]]), origin, size, desert)
			_surface(mesh, b, d, c, PackedVector3Array([lower[j], upper[j], upper[i]]), origin, size, desert)
		_surface(mesh, cap, top[i], top[j], PackedVector3Array([Vector3.UP, contour.back()[i], contour.back()[j]]),
				origin, size, desert)


static func _ring_normals(rings: Array[PackedVector3Array], cap: Vector3) -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	for row: int in range(rings.size()):
		var ring: PackedVector3Array = rings[row]
		var normals := PackedVector3Array()
		for i: int in range(ring.size()):
			var side: Vector3 = (ring[(i + 1) % ring.size()] - ring[posmod(i - 1, ring.size())]).normalized()
			var lower: Vector3 = rings[maxi(row - 1, 0)][i]
			var upper: Vector3 = rings[row + 1][i] if row + 1 < rings.size() else cap
			normals.append((upper - lower).normalized().cross(side).normalized())
		result.append(normals)
	return result


static func _surface(mesh: Builder, a: Vector3, b: Vector3, c: Vector3, normals: PackedVector3Array,
		origin: Vector3, size: Vector3, desert: bool) -> void:
	var colors := PackedColorArray()
	var shade := Color("#435c86") if not desert else Color("#8a646b")
	var sunlit := Color("#ded6b3") if not desert else Color("#edbd8a")
	var deposit := Color("#8e9f69") if not desert else Color("#d0a177")
	var points: Array[Vector3] = [a, b, c]
	for i: int in range(points.size()):
		var local: Vector3 = (points[i] - origin) / size
		var crown: float = smoothstep(0.35, 0.97, local.y)
		var light: float = clampf(0.46 + normals[i].dot(Vector3(-0.58, 0.69, 0.41)) * 0.47, 0.0, 1.0)
		var patina: float = 0.18 + sin(local.x * 4.6 + local.z * 3.4 + local.y * 4.4) * 0.12
		colors.append(shade.lerp(sunlit, light).lerp(deposit, patina * crown))
	mesh.painted_triangle(a, b, c, normals, colors, 1.0)
