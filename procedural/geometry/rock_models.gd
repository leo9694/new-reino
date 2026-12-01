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
	var rows: int = 3 if tier == 2 else 4
	var rings: Array[PackedVector3Array] = []
	for row: int in range(rows):
		var level: float = ([-0.24, 0.49, 0.91] if rows == 3 else [-0.24, 0.18, 0.64, 0.91])[row]
		var width: float = ([0.91, 0.91, 0.45] if rows == 3 else [0.91, 1.04, 0.84, 0.45])[row]
		if desert and row == rows - 1:
			width *= 1.38
		var ring := PackedVector3Array()
		for i: int in range(FACES.size()):
			var corner: Vector2 = FACES[i]
			var offset: float = sin(i * 2.4 + row * 0.93) * 0.084 * float(row > 0)
			var point: Vector2 = corner * (width + offset) + drift * level
			var fracture: float = (corner.x * 0.17 + corner.y * 0.07) * float(row > 0)
			ring.append(origin + Vector3(point.x * size.x, (level + fracture) * size.y, point.y * size.z))
		rings.append(ring)
	for row: int in range(rows - 1):
		for i: int in range(FACES.size()):
			var j: int = (i + 1) % FACES.size()
			var a: Vector3 = rings[row][i]
			var b: Vector3 = rings[row][j]
			var c: Vector3 = rings[row + 1][i]
			var d: Vector3 = rings[row + 1][j]
			var outward: Vector2 = FACES[i] + FACES[j]
			_facet(mesh, a, b, c, Vector3(outward.x, 0.0, outward.y), i, origin, size, desert)
			_facet(mesh, b, d, c, Vector3(outward.x, 0.0, outward.y), i, origin, size, desert)
	var top: PackedVector3Array = rings.back()
	for i: int in range(1, top.size() - 1):
		_facet(mesh, top[0], top[i], top[i + 1], Vector3.UP, 0, origin, size, desert)


static func _facet(mesh: Builder, a: Vector3, b: Vector3, c: Vector3, out: Vector3,
		side: int, origin: Vector3, size: Vector3, desert: bool) -> void:
	var face: Vector3 = (c - a).cross(b - a).normalized()
	if face.dot(out) < 0.0:
		face = -face
	var lit: float = clampf(out.normalized().dot(Vector3(-0.58, 0.69, 0.41)) * 0.62 + 0.42, 0.0, 1.0)
	var shadow := Color("#526a90") if not desert else Color("#896478")
	var sunlit := Color("#b9c8bc") if not desert else Color("#e3aa79")
	var seam := Color("#546956") if not desert else Color("#a47862")
	var deposit := Color("#8e9f69") if not desert else Color("#d0a177")
	var pigment: Color = shadow.lerp(sunlit, lit).lightened(float(side % 3) * 0.028)
	var colors := PackedColorArray()
	for point: Vector3 in [a, b, c]:
		var local: Vector3 = (point - origin) / size
		var band: float = smoothstep(0.02, 0.73, local.y + local.x * 0.12)
		var mottling: float = sin(local.x * 4.6 + local.z * 3.4 + local.y * 4.4) * 0.11 + 0.35
		var weathered: Color = pigment.lerp(seam, (1.0 - band) * 0.42)
		colors.append(weathered.lerp(deposit, mottling * maxf(0.0, face.y) * band))
	mesh.painted_triangle(a, b, c, PackedVector3Array([face, face, face]), colors, 0.0)
