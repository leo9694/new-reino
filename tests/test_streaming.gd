extends SceneTree

const Demo = preload("res://scenes/world_demo.gd")
const SCENE = preload("res://scenes/world_demo.tscn")
const Manager = preload("res://world/chunk_manager.gd")

var failures: int
var _demo: Demo


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_demo = SCENE.instantiate()
	root.add_child(_demo)
	var world: Manager = _demo.stream
	world.radius = 1
	_demo.travel_to(Vector2i.ZERO)
	await _settle()
	check(world.chunks.size() == 9 and world.ready_to_walk(_demo.explorer.position), "janela inicial e colisão")
	check(world.logical_key(Vector3(-0.01, 0, -64.01)) == Vector2i(-1, -2), "floor em coordenadas negativas")
	if not world.chunks.has(Vector2i.ZERO):
		quit(1)
		return
	var old: Array = world.chunks[Vector2i.ZERO].terrain.mesh.surface_get_arrays(0)
	var material: Material = world.chunks[Vector2i.ZERO].terrain.material_override
	_demo.explorer.position = Vector3(-1450, 40, 2230)
	await _settle()
	var logical: Vector2i = world.logical_key(_demo.explorer.position)
	check(logical == Vector2i(-23, 34) and world.anchor == logical, "recentralização mantém coordenada lógica")
	check(not world.chunks.has(Vector2i.ZERO), "descarregamento após deslocamento distante")
	for key: Vector2i in [Vector2i(-22, 34), Vector2i(-22, 35), Vector2i(-23, 35), Vector2i(-24, 35)]:
		_demo.travel_to(key)
		await _settle()
		check(world.chunks.size() <= 25 and world.center == key, "limite com histerese")
	_demo.travel_to(Vector2i.ZERO)
	await _settle()
	if world.chunks.has(Vector2i.ZERO):
		var rebuilt: Array = world.chunks[Vector2i.ZERO].terrain.mesh.surface_get_arrays(0)
		check(old == rebuilt, "reconstrução após retorno")
		check(material == world.chunks[Vector2i.ZERO].terrain.material_override, "material compartilhado")
		await physics_frame
		await physics_frame
		var from := Vector3(64.05, 100, 32)
		var ray := PhysicsRayQueryParameters3D.create(from, from - Vector3.UP * 200, 1)
		var hit: Dictionary = _demo.get_world_3d().direct_space_state.intersect_ray(ray)
		check(not hit.is_empty(), "colisão presente do outro lado da borda")
	else:
		check(false, "chunk de retorno disponível")
	print("Streaming: %d falhas." % failures)
	quit(1 if failures > 0 else 0)


func _settle() -> void:
	for i: int in range(400):
		await process_frame
		if _demo.stream.queue.is_empty() and not _demo.waiting and _demo.stream.chunks.size() >= 9:
			# A última tarefa já saiu da fila e ainda pode estar em execução.
			for frame: int in range(12):
				await process_frame
			return
	check(false, "janela de streaming completou dentro do limite")


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr(description)
