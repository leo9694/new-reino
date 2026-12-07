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
	var old_node: WeakRef = weakref(world.chunks[Vector2i.ZERO])
	var material: Material = world.chunks[Vector2i.ZERO].terrain.material_override
	# This jump bypasses travel_to. Keep the controller from respawning before the new collider arrives.
	_demo.explorer.set_physics_process(false)
	_demo.explorer.position = Vector3(-1450, 40, 2230)
	await _settle()
	_demo.explorer.set_physics_process(true)
	var logical: Vector2i = world.logical_key(_demo.explorer.position)
	check(logical == Vector2i(-23, 34) and world.anchor == logical, "recentralização mantém coordenada lógica")
	check(not world.chunks.has(Vector2i.ZERO) and old_node.get_ref() == null, "nó distante foi liberado")
	_check_window()
	for key: Vector2i in [Vector2i(-22, 34), Vector2i(-22, 35), Vector2i(-23, 35), Vector2i(-24, 35)]:
		_demo.travel_to(key)
		await _settle()
		check(world.center == key, "centro após deslocamento %s" % str(key))
		_check_window()
	if not OS.get_cmdline_user_args().has("--quick-tests"):
		await _sweep()
	_demo.travel_to(Vector2i.ZERO)
	await _settle()
	if world.chunks.has(Vector2i.ZERO):
		var rebuilt: Array = world.chunks[Vector2i.ZERO].terrain.mesh.surface_get_arrays(0)
		check(old == rebuilt, "reconstrução após retorno")
		check(material == world.chunks[Vector2i.ZERO].terrain.material_override, "material compartilhado")
		await physics_frame
		await physics_frame
		_check_seam_collision()
	else:
		check(false, "chunk de retorno disponível")
	await _verify_profiles()
	print("Streaming: %d falhas." % failures)
	quit(1 if failures > 0 else 0)


func _check_window() -> void:
	var world: Manager = _demo.stream
	var expected := {}
	for z: int in range(-world.radius, world.radius + 1):
		for x: int in range(-world.radius, world.radius + 1):
			expected[world.center + Vector2i(x, z)] = true
	var actual := {}
	for key: Vector2i in world.active_keys():
		actual[key] = true
	check(actual == expected, "janela ativa completa e sem setores extras em %s" % str(world.center))
	for key: Vector2i in world.chunks:
		var offset: Vector2i = (key - world.center).abs()
		check(offset.x <= world.radius + 1 and offset.y <= world.radius + 1, "limite de retenção em %s" % str(key))
		check((world.chunks[key].ground != null) == (offset.x <= 1 and offset.y <= 1),
				"colisão restrita à vizinhança em %s" % str(key))


func _check_seam_collision() -> void:
	for key: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT]:
		var chunk: Chunk = _demo.stream.chunks.get(key)
		if chunk == null or chunk.ground == null:
			check(false, "chunk sem colisão na costura: %s" % str(key))
			continue
		var shape: CollisionShape3D = chunk.ground.get_child(0)
		var mesh_center: Vector3 = chunk.terrain.get_aabb().get_center()
		var collision_center: Vector3 = chunk.to_local(shape.global_position)
		check(Vector2(collision_center.x, collision_center.z).distance_to(Vector2(mesh_center.x, mesh_center.z)) < 0.001,
				"colisão na costura desalinhada da malha em %s" % str(key))
	var space: PhysicsDirectSpaceState3D = _demo.get_world_3d().direct_space_state
	for z: float in [4.25, 18.75, 32.5, 49.0, 59.25]:
		var heights := PackedFloat32Array()
		for x: float in [63.97, 64.03]:
			var point := Vector3(x, 160.0, z)
			var ray := PhysicsRayQueryParameters3D.create(point, point - Vector3.UP * 320.0, 1)
			var hit: Dictionary = space.intersect_ray(ray)
			check(not hit.is_empty(), "colisão na costura em %.2f, %.2f" % [x, z])
			if not hit.is_empty():
				var impact: Vector3 = hit["position"]
				heights.append(impact.y)
		if heights.size() == 2:
			check(absf(heights[0] - heights[1]) < 0.12, "colisão contínua na costura em z=%.2f" % z)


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
	var test_radius: int = world.radius
	world.options.apply_profile(Options.Profile.ULTRA)
	world.options.radius = test_radius
	world.options.vegetation = false
	_demo.apply_graphics()
	await _settle()
	check(center.terrain.mesh == terrain and world.chunks[Vector2i.ZERO] == center, "perfil preserva terreno")
	check(node.multimesh.instance_count == natural_count and node.multimesh.get_instance_transform(0) == first,
			"perfil preserva distribuição lógica")
	var before_edges: int = center.get_child_count()
	world.set_edges(true)
	check(center.get_child_count() == before_edges + 1, "depuração de bordas")


func _settle() -> void:
	var world: Manager = _demo.stream
	var published: int = world.completed
	var last_publication: int = Time.get_ticks_msec()
	var deadline: int = last_publication + 16000
	# O teste simula quadros fixos, mas a publicação gasta tempo real.
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if not _demo.waiting and not world.busy():
			return
		var now: int = Time.get_ticks_msec()
		if world.completed != published:
			published = world.completed
			last_publication = now
		if now - last_publication >= 8000:
			check(false, "streaming sem publicação por 8 s em %s, fila %d" % [world.center, world.pending_count()])
			return
	check(false, "streaming excedeu 16 s em %s, fila %d" % [world.center, world.pending_count()])


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr(description)
