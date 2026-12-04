extends RefCounted

const Art = preload("res://core/configuration/art_settings.gd")
const Palette = preload("res://rendering/world_palette.gd")

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _material_coordinates := PackedVector2Array()
var material_kind: int = -1
var material_phase: float


func surface(material: Material, art: Art, reuse_vertices: bool = false) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface_data(art, reuse_vertices))
	mesh.surface_set_material(0, material)
	return mesh


func surface_data(art: Art, reuse_vertices: bool = false) -> Array:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	for i: int in range(_colors.size()):
		_colors[i] = Palette.tone(_colors[i], art)
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _material_coordinates
	if reuse_vertices:
		_index_surface(arrays)
	return arrays


func _index_surface(arrays: Array) -> void:
	var indices := PackedInt32Array()
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var coordinates := PackedVector2Array()
	var shared: Dictionary[Array, int] = {}
	indices.resize(_vertices.size())
	for i: int in range(_vertices.size()):
		var key: Array = [_vertices[i], _normals[i], _colors[i], _material_coordinates[i]]
		var index: int = shared.get(key, -1)
		if index < 0:
			index = positions.size()
			shared[key] = index
			positions.append(_vertices[i])
			normals.append(_normals[i])
			colors.append(_colors[i])
			coordinates.append(_material_coordinates[i])
		indices[i] = index
	if positions.size() * 5 > _vertices.size() * 4:
		return
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = coordinates
	arrays[Mesh.ARRAY_INDEX] = indices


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
		_material_coordinates.append(Vector2(material_kind, material_phase))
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
		var alignment: float = normal.dot(normals[i])
		var safe_weight: float = smooth_weight if alignment > 0.12 else 0.0
		_vertices.append(points[i])
		_material_coordinates.append(Vector2(material_kind, material_phase))
		_normals.append(normals[i] if safe_weight == 1.0 and alignment > 0.50
				else normal.lerp(normals[i], 0.80 if safe_weight == 1.0 else safe_weight).normalized())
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
			var at: float = float(i) / (rings.size() - 1)
			var next_at: float = float(i + 1) / (rings.size() - 1)
			var low: Color = color.darkened(0.21 * (1.0 - at)).lightened(0.15 * at)
			var high: Color = color.darkened(0.21 * (1.0 - next_at)).lightened(0.15 * next_at)
			painted_triangle(a, b, c, PackedVector3Array([n0, n1, n2]), PackedColorArray([low, low, high]), smooth_weight)
			painted_triangle(b, d, c, PackedVector3Array([n1, n3, n2]), PackedColorArray([low, high, high]), smooth_weight)
	var top: int = rings.size() - 1
	var outward: Vector3 = centers[top] - centers[top - 1]
	for k: int in range(sides):
		triangle(centers[top], rings[top][k], rings[top][(k + 1) % sides], outward, color.lightened(0.16))
