extends RefCounted

const Art = preload("res://core/configuration/art_settings.gd")
const Palette = preload("res://rendering/world_palette.gd")

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


func surface(material: Material, art: Art) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	for i: int in range(_colors.size()):
		_colors[i] = Palette.tone(_colors[i], art)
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


func painted_triangle(a: Vector3, b: Vector3, c: Vector3, normals: PackedVector3Array,
		colors: PackedColorArray, smooth_weight: float) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	var outward: Vector3 = normals[0] + normals[1] + normals[2]
	var flipped: bool = normal.dot(outward) < 0.0
	if flipped:
		normal = -normal
	var points: Array[Vector3] = [a, b, c]
	for i: int in ([0, 2, 1] if flipped else [0, 1, 2]):
		var safe_weight: float = smooth_weight if normal.dot(normals[i]) > 0.12 else 0.0
		_vertices.append(points[i])
		_normals.append(normal.lerp(normals[i], safe_weight).normalized())
		_colors.append(colors[i])


func tube(centers: PackedVector3Array, radii: PackedFloat32Array, sides: int, color: Color,
		smooth_weight: float = 0.0, rib: float = 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	for i: int in range(centers.size()):
		var along: Vector3 = (centers[mini(i + 1, centers.size() - 1)] - centers[maxi(0, i - 1)]).normalized()
		var lateral: Vector3 = along.cross(Vector3.RIGHT if absf(along.z) > 0.9 else Vector3.FORWARD).normalized()
		var crosswise: Vector3 = along.cross(lateral)
		var ring := PackedVector3Array()
		for k: int in range(sides):
			var t: float = TAU * k / sides
			var contour: float = 1.0 + rib * cos(t * (sides / 2.0))
			ring.append(centers[i] + (lateral * cos(t) + crosswise * sin(t)) * radii[i] * contour)
		rings.append(ring)
	for i: int in range(centers.size() - 1):
		for j: int in range(sides):
			var next: int = (j + 1) % sides
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][next]
			var c: Vector3 = rings[i + 1][j]
			var d: Vector3 = rings[i + 1][next]
			var n0: Vector3 = (a - centers[i]).normalized()
			var n1: Vector3 = (b - centers[i]).normalized()
			var n2: Vector3 = (c - centers[i + 1]).normalized()
			var n3: Vector3 = (d - centers[i + 1]).normalized()
			var tint: Color = color.lightened(0.09 * float(j % 3) / 2.0)
			var lower: Color = tint.darkened(0.15) if i == 0 else tint
			var upper: Color = tint.lightened(0.03 + 0.032 * i)
			painted_triangle(a, b, c, PackedVector3Array([n0, n1, n2]),
					PackedColorArray([lower, lower, upper]), smooth_weight)
			painted_triangle(b, d, c, PackedVector3Array([n1, n3, n2]),
					PackedColorArray([lower, upper, upper]), smooth_weight)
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
