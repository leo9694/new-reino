extends SceneTree

const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const Cache = preload("res://rendering/botanical_cache.gd")
const Art = preload("res://core/configuration/art_settings.gd")
const Genome = Catalog.Genome
const ROW_WIDTH: int = 16
var _stage := Node3D.new()
var _art := Art.new()
var _species: Array[Genome] = []
var _camera := Camera3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	root.add_child(_stage)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#7295aa")
	environment.environment.ambient_light_color = Color("#afbaca")
	environment.environment.ambient_light_energy = 0.6
	_stage.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44.0, 23.0, 0.0)
	_stage.add_child(sun)
	_stage.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.current = true
	var book := Catalog.new(28491)
	for plant: Genome in book.species:
		if plant.functional_type in [Genome.Type.TREE, Genome.Type.SHRUB]:
			_species.append(plant)
	for unique: int in [4, 8, 16]:
		if not await _measure("diversidade_%d" % unique, unique, 128):
			quit(1)
			return
	for density: int in [64, 128, 256]:
		if not await _measure("densidade_%d" % density, 8, density):
			quit(1)
			return
	quit()


func _measure(label: String, unique: int, total: int) -> bool:
	var plants := Node3D.new()
	_stage.add_child(plants)
	var cache := Cache.new()
	var base_memory: int = OS.get_static_memory_usage()
	var build_started: int = Time.get_ticks_usec()
	var materials: Array[ShaderMaterial] = []
	for index: int in range(unique):
		var plant: Genome = _species[index]
		var group := MultiMeshInstance3D.new()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cache.mesh(plant, _art, 1, 3, false, false)
		batch.instance_count = floori(float(total) / unique)
		for slot: int in range(batch.instance_count):
			var n: int = index + slot * unique
			var point := Vector3((n % ROW_WIDTH) * 2.1, 0.0, floori(float(n) / ROW_WIDTH) * 2.1)
			var height: float = 1.0 / maxf(0.3, batch.mesh.get_aabb().size.y)
			batch.set_instance_transform(slot, Transform3D(Basis.from_euler(Vector3(0.0, n * 0.37, 0.0)).scaled(Vector3.ONE * height), point))
		group.multimesh = batch
		var material: ShaderMaterial = cache.material(plant)
		group.material_override = material
		materials.append(material)
		plants.add_child(group)
	var build_ms: float = (Time.get_ticks_usec() - build_started) / 1000.0
	var middle := Vector3(15.75, 0.0, 15.75)
	_camera.position = middle + Vector3(0.0, 36.0, 22.0)
	_camera.look_at(middle)
	_camera.size = 36.0
	var bake_start: int = Time.get_ticks_usec()
	var bound: int
	while bound < unique and Time.get_ticks_usec() - bake_start < 12000000:
		cache.poll()
		if cache.bind_texture(materials[bound], _species[bound], 2):
			bound += 1
		await RenderingServer.frame_post_draw
	var bake_ms: float = (Time.get_ticks_usec() - bake_start) / 1000.0
	await create_timer(0.4).timeout
	var started: int = Time.get_ticks_usec()
	var frames: int
	var draws: float
	var triangles: float
	while Time.get_ticks_usec() - started < 2000000:
		await RenderingServer.frame_post_draw
		frames += 1
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var elapsed: float = (Time.get_ticks_usec() - started) / 1000000.0
	print("%s fps=%.2f desenhos=%.2f primitivas=%.0f plantas=%d especies=%d geometria_ms=%.2f tecidos_ms=%.2f texturadas=%d memoria_mib=%.2f" % [
		label, frames / elapsed, draws / frames, triangles / frames, total, unique, build_ms, bake_ms, bound,
		(OS.get_static_memory_usage() - base_memory) / 1048576.0])
	cache.close()
	plants.queue_free()
	await process_frame
	return bound == unique
