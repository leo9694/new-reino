extends RefCounted

const Builder = preload("res://procedural/geometry/natural_mesh.gd")

const FACES: Array[Vector2] = [
	Vector2(-0.92, -0.28), Vector2(-0.30, -0.86), Vector2(0.62, -0.69),
	Vector2(0.92, 0.02), Vector2(0.34, 0.76), Vector2(-0.66, 0.62),
]


static func outcrop(mesh: Builder, desert: bool, variant: int, tier: int) -> void:
	if variant == 0:
		_slab(mesh, Vector3.ZERO, Vector3(0.95, 0.94, 0.85), Vector2(0.30, -0.19), desert, tier)
		return
	if desert:
		_slab(mesh, Vector3.ZERO, Vector3(1.47, 3.58, 0.97), Vector2(0.54, 0.17), true, tier)
		_slab(mesh, Vector3(-0.79, -0.05, 0.30), Vector3(0.89, 1.64, 0.86), Vector2(-0.28, 0.16), true, tier)
	else:
		_slab(mesh, Vector3.ZERO, Vector3(1.07, 4.52, 1.06), Vector2(1.65, -0.41), false, tier)
		_slab(mesh, Vector3(-0.63, -0.06, 0.39), Vector3(0.91, 1.67, 0.72), Vector2(-0.55, 0.32), false, tier)


static func _slab(mesh: Builder, origin: Vector3, size: Vector3, drift: Vector2, desert: bool, tier: int) -> void:
	var rows: int = 3 if tier == 2 else 4
	var rings: Array[PackedVector3Array] = []
	for row: int in range(rows):
		var level: float = ([-0.20, 0.57, 0.93] if rows == 3 else [-0.20, 0.29, 0.66, 0.93])[row]
		var width: float = ([0.88, 0.89, 0.47] if rows == 3 else [0.88, 1.0, 0.84, 0.47])[row]
		if desert and row == rows - 1:
			width *= 1.38
		var ring := PackedVector3Array()
		for i: int in range(FACES.size()):
			var corner: Vector2 = FACES[i]
			var point: Vector2 = corner * width + drift * level
			var fracture: float = (corner.x * 0.13 + corner.y * 0.055) * float(row > 0)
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
			_facet(mesh, a, b, c, Vector3(outward.x, 0.0, outward.y), row, i, desert)
			_facet(mesh, b, d, c, Vector3(outward.x, 0.0, outward.y), row, i, desert)
	var top: PackedVector3Array = rings.back()
	for i: int in range(1, top.size() - 1):
		_facet(mesh, top[0], top[i], top[i + 1], Vector3.UP, 3, i, desert)


static func _facet(mesh: Builder, a: Vector3, b: Vector3, c: Vector3, out: Vector3,
		row: int, side: int, desert: bool) -> void:
	var face: Vector3 = (c - a).cross(b - a).normalized()
	if face.dot(out) < 0.0:
		face = -face
	var lit: float = clampf(face.dot(Vector3(-0.58, 0.69, 0.41)) * 0.61 + 0.35, 0.0, 1.0)
	var shadow := Color("#394e80") if not desert else Color("#825a71")
	var sunlit := Color("#b5cccd") if not desert else Color("#edb47d")
	var color: Color = shadow.lerp(sunlit, lit).lightened(float((side * 5 + row) % 3) * 0.034)
	if face.y > 0.66 and not desert and side % 3 == 1:
		color = color.lerp(Color("#8cb566"), 0.43)
	mesh.painted_triangle(a, b, c, PackedVector3Array([face, face, face]),
			PackedColorArray([color.darkened(0.10), color, color.lightened(0.075)]), 0.0)
