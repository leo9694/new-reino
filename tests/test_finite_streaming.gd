extends SceneTree

const Demo = preload("res://scenes/world_demo.gd")
const Scene = preload("res://scenes/world_demo.tscn")
const WorldStore = preload("res://core/configuration/world_store.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var demo: Demo = Scene.instantiate()
	root.add_child(demo)
	demo.set_process(false)
	demo.set_physics_process(false)
	var folder: String = "user://finite_stream_%d" % OS.get_process_id()
	demo.world_store = WorldStore.new(folder)
	var settings := Demo.Settings.new()
	demo.request_generation(settings)
	demo.stream.radius = 1
	demo.toggle_flight()
	demo.travel_to(Vector2i(700, 0), Vector2(32.0, 32.0), 40.0)
	var point: Vector2 = demo.global_flat()
	var key: Vector2i = demo.stream.anchor
	var good: bool = point.x == 31999.0 and key.x == 499
	if not good:
		printerr("Posição/âncora na borda: ", point, " / ", key)
	for iteration: int in range(250):
		demo.stream.stream(demo.explorer.position, Vector3.RIGHT)
		if not demo.stream.busy():
			break
	var ready: bool = demo.stream.chunks.size() == 6 and demo.stream.ready_to_walk(demo.explorer.position)
	if not ready:
		printerr("Chunks na fronteira: ", demo.stream.chunks.keys(), " · fila: ", demo.stream.pending_count())
	good = good and ready
	for chunk_key: Vector2i in demo.stream.chunks:
		good = good and demo.stream.field.geography.contains_chunk(chunk_key)
	var a: Demo.Manager.Chunk = demo.stream.chunks.get(key + Vector2i.LEFT)
	var b: Demo.Manager.Chunk = demo.stream.chunks.get(key)
	good = good and a != null and b != null
	if good:
		for z: float in [0.0, 19.0, 63.0]:
			good = good and is_equal_approx(a.surface_height(Vector2(64.0, z)), b.surface_height(Vector2(0.0, z)))
	demo.world_time.advance(2880)
	var clock: Dictionary = demo.world_time.snapshot()
	var id: String = settings.world_id
	demo._save_clock()
	demo.free()
	demo = Scene.instantiate()
	root.add_child(demo)
	demo.set_process(false)
	demo.set_physics_process(false)
	demo.world_store = WorldStore.new(folder)
	demo.load_world(id)
	var restored: bool = demo.settings.world_id == id and demo.global_flat() == point and demo.world_time.snapshot() == clock
	if not restored:
		printerr("Sessão restaurada: ", demo.settings.world_id, " / ", id, " · ", demo.global_flat(), " / ", point,
				" · ", demo.world_time.snapshot(), " / ", clock)
	good = good and restored
	demo.free()
	_clean(folder)
	print("Streaming finito e sessão: %d falhas." % int(not good))
	quit(int(not good))


func _clean(folder: String) -> void:
	for name: String in DirAccess.get_directories_at(folder):
		_clean(folder.path_join(name))
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
