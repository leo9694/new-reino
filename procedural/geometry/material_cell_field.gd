extends RefCounted
## Periodic Voronoi cells with an edge bevel and a stable pigment per plate.

var _size: Vector2i
var _stride: int
var _sites := PackedVector3Array()


func _init(cells: Vector2i, rng: RandomNumberGenerator) -> void:
	_size = cells
	_stride = cells.x + 2
	var core := PackedVector3Array()
	for i: int in range(cells.x * cells.y):
		core.append(Vector3(rng.randf_range(0.19, 0.81), rng.randf_range(0.17, 0.83), rng.randf()))
	for y: int in range(-1, cells.y + 1):
		for x: int in range(-1, cells.x + 1):
			var site: Vector3 = core[posmod(y, cells.y) * cells.x + posmod(x, cells.x)]
			_sites.append(site + Vector3(x, y, 0.0))


func sample(uv: Vector2, joint_width: float) -> Vector4:
	var p := Vector2(fposmod(uv.x, 1.0) * _size.x, fposmod(uv.y, 1.0) * _size.y)
	var tile := Vector2i(p.floor()).clamp(Vector2i.ZERO, _size - Vector2i.ONE)
	var first := Vector3.ZERO
	var second := Vector3.ZERO
	var nearest: float = INF
	var next: float = INF
	for row: int in range(3):
		var at: int = (tile.y + row) * _stride + tile.x
		for column: int in range(3):
			var site: Vector3 = _sites[at + column]
			var distance: float = p.distance_squared_to(Vector2(site.x, site.y))
			if distance < nearest:
				second = first
				next = nearest
				first = site
				nearest = distance
			elif distance < next:
				second = site
				next = distance
	var toward := Vector2(second.x - first.x, second.y - first.y)
	var width: float = maxf(toward.length(), 0.01)
	var gap: float = (next - nearest) / (2.0 * width)
	var bevel: float = smoothstep(joint_width * 0.35, joint_width, gap)
	var facing: float = toward.dot(Vector2(-0.71, -0.70)) / width
	return Vector4(bevel, first.z, facing, gap)
