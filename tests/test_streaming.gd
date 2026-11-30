extends SceneTree

const Demo = preload("res://scenes/world_demo.gd")
const SCENE = preload("res://scenes/world_demo.tscn")
const Manager = preload("res://world/chunk_manager.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const Chunk = preload("res://world/terrain_chunk.gd")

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
	await _sweep()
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
	await _verify_profiles()
	print("Streaming: %d falhas." % failures)
	quit(1 if failures > 0 else 0)


func _sweep() -> void:
	var memory: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	var world: Manager = _demo.stream
	for lap: int in range(2):
		for step: int in range(10):
			var key := Vector2i(-24 + step, 35 + step * (1 if lap == 0 else -1))
			_demo.travel_to(key)
			await _settle()
			check(world.chunks.size() <= 25 and world.ready_to_walk(_demo.explorer.position),
					"cache e vizinhança de colisão limitados no percurso estendido")
	var growth: float = Performance.get_monitor(Performance.MEMORY_STATIC) - memory
	check(growth < 14.0 * 1048576.0, "sem acúmulo de memória estática durante a varredura")


func _verify_profiles() -> void:
	var world: Manager = _demo.stream
	if not world.chunks.has(Vector2i.ZERO):
		return
	var center: Chunk = world.chunks[Vector2i.ZERO]
	if center.nature.batches.is_empty():
		check(false, "lotes decorativos do centro publicados")
		return
	var node: MultiMeshInstance3D = center.nature.batches.values()[0]
	var natural_count: int = node.multimesh.instance_count
	var first: Transform3D = node.multimesh.get_instance_transform(0)
	var terrain: Mesh = center.terrain.mesh
	world.options.apply_profile(Options.Profile.ULTRA)
	world.options.vegetation = false
	_demo.apply_graphics()
	await _settle()
	check(center.terrain.mesh == terrain and world.chunks[Vector2i.ZERO] == center, "perfil preserva terreno")
	check(node.multimesh.instance_count == natural_count and node.multimesh.get_instance_transform(0) == first,
			"perfil preserva distribuição lógica")
	world.set_edges(true)
	check(center.get_children().size() > 2, "depuração de bordas")


func _settle() -> void:
	for i: int in range(400):
		await process_frame
		if not _demo.waiting and not _demo.stream.busy():
			return
	check(false, "janela de streaming completou dentro do limite")


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr(description)
