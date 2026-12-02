extends SceneTree

const Shapes = preload("res://procedural/sky/cloud_shapes.gd")
const CloudTexture = preload("res://procedural/sky/cloud_texture.gd")


func _initialize() -> void:
	var failures: int = 0
	for variant: int in range(Shapes.VARIANTS):
		for high: bool in [false, true]:
			var shape: Shapes.Shape = Shapes.volume(variant, high)
			if not _is_closed(shape):
				failures += 1
				printerr("Variante de nuvem %d (alta=%s) não produz uma superfície fechada." % [variant, high])
	var slices: Array[Image] = CloudTexture.slices()
	if slices.size() != CloudTexture.SIDE or slices[0].get_data() == slices[1].get_data():
		failures += 1
		printerr("O campo de pigmento deve variar também em profundidade.")
	print("Nuvens: %d falhas." % failures)
	quit(int(failures > 0))


func _is_closed(shape: Shapes.Shape) -> bool:
	var edges: Dictionary[Vector2i, int] = {}
	for i: int in range(0, shape.indices.size(), 3):
		var triangle := Vector3i(shape.indices[i], shape.indices[i + 1], shape.indices[i + 2])
		var a: Vector3 = shape.points[triangle.x]
		var b: Vector3 = shape.points[triangle.y]
		var c: Vector3 = shape.points[triangle.z]
		var face: Vector3 = (c - a).cross(b - a)
		if face.length_squared() <= 0.00000001 or face.dot(a + b + c) <= 0.0:
			return false
		for pair: Vector2i in [Vector2i(triangle.x, triangle.y), Vector2i(triangle.y, triangle.z), Vector2i(triangle.z, triangle.x)]:
			var edge := Vector2i(mini(pair.x, pair.y), maxi(pair.x, pair.y))
			edges[edge] = edges.get(edge, 0) + 1
	for count: int in edges.values():
		if count != 2:
			return false
	return true
