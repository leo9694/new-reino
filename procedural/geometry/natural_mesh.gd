extends RefCounted

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


func surface(material: Material) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh


func triangle(a: Vector3, b: Vector3, c: Vector3, outward: Vector3, shade: Color,
		gradient: float = 0.0) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	if normal.dot(outward) < 0.0:
		var swap: Vector3 = b
		b = c
		c = swap
		normal = -normal
	for point: Vector3 in [a, b, c]:
		_vertices.append(point)
		_normals.append(normal)
		var amount: float = point.y * gradient + normal.y * 0.08
		_colors.append(Color(clampf(shade.r + amount, 0.0, 1.0), clampf(shade.g + amount, 0.0, 1.0), clampf(shade.b + amount, 0.0, 1.0)))


func tube(centers: PackedVector3Array, radii: PackedFloat32Array, sides: int, color: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	for i: int in range(centers.size()):
		var along: Vector3 = (centers[mini(i + 1, centers.size() - 1)] - centers[maxi(0, i - 1)]).normalized()
		var lateral: Vector3 = along.cross(Vector3.RIGHT if absf(along.z) > 0.9 else Vector3.FORWARD).normalized()
		var crosswise: Vector3 = along.cross(lateral)
		var ring := PackedVector3Array()
		for k: int in range(sides):
			var t: float = TAU * k / sides
			ring.append(centers[i] + (lateral * cos(t) + crosswise * sin(t)) * radii[i])
		rings.append(ring)
	for i: int in range(centers.size() - 1):
		for j: int in range(sides):
			var next: int = (j + 1) % sides
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][next]
			var c: Vector3 = rings[i + 1][j]
			var d: Vector3 = rings[i + 1][next]
			var outward: Vector3 = a + b - centers[i] * 2.0
			var tint: Color = color.lightened(0.12 * float(j % 3) / 2.0)
			triangle(a, b, c, outward, tint, 0.007)
			triangle(b, d, c, outward, tint, 0.007)
	var top: int = rings.size() - 1
	var outward: Vector3 = centers[top] - centers[top - 1]
	for k: int in range(sides):
		triangle(centers[top], rings[top][k], rings[top][(k + 1) % sides], outward, color.lightened(0.16))


func volume(center: Vector3, scale: Vector3, sides: int, belts: int,
		rng: RandomNumberGenerator, color: Color, roughness: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for i: int in range(1, belts):
		var lat: float = PI * i / belts
		var ring := PackedVector3Array()
		for j: int in range(sides):
			var angle: float = TAU * (j + float(i % 2) * 0.3) / sides
			var radial := Vector3(sin(lat) * cos(angle), cos(lat), sin(lat) * sin(angle))
			var noise: float = rng.randf_range(1.0 - roughness, 1.0 + roughness)
			ring.append(center + radial * scale * noise)
		rings.append(ring)
	var top: Vector3 = center + Vector3.UP * scale.y
	var bottom: Vector3 = center - Vector3.UP * scale.y
	for j: int in range(sides):
		var next: int = (j + 1) % sides
		_volume_face(top, rings[0][j], rings[0][next], center, color, rng)
		for i: int in range(rings.size() - 1):
			_volume_face(rings[i][j], rings[i + 1][j], rings[i][next], center, color, rng)
			_volume_face(rings[i][next], rings[i + 1][j], rings[i + 1][next], center, color, rng)
		_volume_face(bottom, rings.back()[next], rings.back()[j], center, color, rng)


func _volume_face(a: Vector3, b: Vector3, c: Vector3, center: Vector3, color: Color,
		rng: RandomNumberGenerator) -> void:
	var outward: Vector3 = (a + b + c) / 3.0 - center
	var shade: Color = color.lightened(rng.randf_range(0.0, 0.13) + maxf(outward.y, 0.0) * 0.08)
	triangle(a, b, c, outward, shade)
