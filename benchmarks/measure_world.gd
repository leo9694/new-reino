extends SceneTree

const Demo = preload("res://scenes/world_demo.gd")
const SCENE = preload("res://scenes/world_demo.tscn")
const Climate = preload("res://procedural/biomes/climate.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const Job = preload("res://world/chunk_job.gd")

const NAMES: Array[String] = ["floresta", "deserto", "transicao"]
var _demo: Demo
var _capture: bool


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Benchmark requer renderização gráfica.")
		quit(1)
		return
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_capture = args.has("--capture")
	var profile: Options.Profile = Options.Profile.LIGHT
	if args.has("--ultra"):
		profile = Options.Profile.ULTRA
	if args.has("--balanced"):
		profile = Options.Profile.BALANCED
	_demo = SCENE.instantiate()
	root.add_child(_demo)
	_demo.stream.options.apply_profile(profile)
	_demo.stream.options.height = 720
	_demo.apply_graphics()
	_demo.toggle_flight()
	print("GPU: ", RenderingServer.get_video_adapter_name(), " | ", RenderingServer.get_video_adapter_api_version())
	print("Perfil %s | interno %s | janela %s | raio %d | sombras %s" % [
		Options.PROFILE_NAMES[profile], root.content_scale_size, root.size,
		_demo.stream.radius, _demo.stream.options.shadows])
	var climate: Climate = _demo.stream.field.climate
	var transition: Vector2i = climate.locate(Climate.Region.TRANSITION, Vector2i.ZERO)
	var keys: Array[Vector2i] = [
		climate.locate(Climate.Region.FOREST, transition),
		climate.locate(Climate.Region.DESERT, transition),
		transition,
	]
	for i: int in range(keys.size()):
		_demo.travel_to(keys[i], Vector2(32, 32), 4.0)
		if not await _settle():
			return
		_orient(keys[i], i)
		await create_timer(0.8).timeout
		print("%s chunk=%s peso_deserto=%.3f" % [NAMES[i], keys[i],
			climate.desert_weight(_demo.global_flat().x, _demo.global_flat().y)])
		if _capture and not await _snapshot(NAMES[i]):
			return
		await _measure(NAMES[i], 4.0)
	var origin: Vector2 = Vector2(keys[0]) * Job.SIZE + Vector2(32, 32)
	var finish: Vector2 = Vector2(keys[1]) * Job.SIZE + Vector2(32, 32)
	_demo.travel_to(keys[0], Vector2(32, 32), 7.0)
	if not await _settle():
		return
	print("travessia_m=%.1f" % origin.distance_to(finish))
	await _measure("travessia", 15.0, origin, finish)
	if not await _settle():
		return
	print("geracao chunks=%d media_ms=%.3f maior_fatia_ms=%.3f maior_tick_stream_ms=%.3f retidos_final=%d" % [
		_demo.stream.completed, _demo.stream.build_total_ms / maxi(_demo.stream.completed, 1),
		_demo.stream.max_slice_ms, _demo.stream.max_stream_ms, _demo.stream.chunks.size()])
	quit()


func _settle() -> bool:
	var deadline: int = Time.get_ticks_msec() + 14000
	while _demo.waiting or _demo.stream.busy():
		await process_frame
		if Time.get_ticks_msec() > deadline:
			printerr("Streaming excedeu 14 segundos.")
			quit(1)
			return false
	return true


func _orient(key: Vector2i, region: int) -> void:
	var forward: Vector2 = [Vector2(0.36, -0.93), Vector2(-0.52, 0.85), Vector2(0.65, -0.75)][region]
	var site: Vector2 = Vector2(key) * Job.SIZE + Vector2(32, 32)
	var climate: Climate = _demo.stream.field.climate
	if region != 0:
		var driest: float = -1.0
		for i: int in range(16):
			var heading := Vector2.from_angle(i * TAU / 16.0)
			var a: Vector2 = site + heading * 44.0
			var b: Vector2 = site + heading * 86.0
			var score: float = climate.desert_weight(a.x, a.y) * 0.7 + climate.desert_weight(b.x, b.y) * 0.3
			if score > driest:
				driest = score
				forward = heading
		if region == 2:
			forward = forward.rotated(0.86)
	var target: Vector2 = Vector2(key) * Job.SIZE + Vector2(32, 32) + forward * 38.0
	var camera: Camera3D = _demo.explorer.camera
	var y: float = _demo.stream.field.height(target.x, target.y)
	var point: Vector3 = camera.global_position
	camera.look_at(Vector3(point.x + forward.x * 38.0, y + 1.8, point.z + forward.y * 38.0))


func _snapshot(name: String) -> bool:
	var folder: String = ProjectSettings.globalize_path("res://docs/screenshots")
	await RenderingServer.frame_post_draw
	var result: Error = root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	if result != OK:
		printerr("Captura falhou: ", error_string(result))
		quit(1)
		return false
	return true


func _measure(label: String, seconds: float, start: Vector2 = Vector2.ZERO, finish: Vector2 = Vector2.ZERO) -> void:
	var samples := PackedFloat64Array()
	var moving: bool = start != finish
	var direction: Vector2 = (finish - start).normalized()
	var climates: Dictionary[String, bool] = {}
	var peak_retained: int = 0
	var peak_pending: int = 0
	var missed_ground: int = 0
	var total_draws: float
	var total_primitives: float
	var total_instances: int
	var total_render_objects: float
	var ticks: int
	var stats_at: float
	if moving:
		_steer(start, direction)
	await RenderingServer.frame_post_draw
	var begun: int = Time.get_ticks_usec()
	var previous: int = begun
	var elapsed: float = 0.0
	while elapsed < seconds:
		await RenderingServer.frame_post_draw
		var now: int = Time.get_ticks_usec()
		elapsed = (now - begun) / 1000000.0
		samples.append((now - previous) / 1000.0)
		previous = now
		if moving:
			var point: Vector2 = start.lerp(finish, minf(elapsed / seconds, 1.0))
			_steer(point, direction)
		peak_retained = maxi(peak_retained, _demo.stream.chunks.size())
		peak_pending = maxi(peak_pending, _demo.stream.pending_count())
		if elapsed >= stats_at:
			stats_at += 0.20
			ticks += 1
			if not _demo.stream.ready_to_walk(_demo.explorer.position):
				missed_ground += 1
			total_instances += _demo.stream.active_instances()
			total_draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			total_primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			total_render_objects += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			var absolute: Vector2 = _demo.global_flat()
			climates[Climate.label(_demo.stream.field.climate.desert_weight(absolute.x, absolute.y))] = true
	samples.sort()
	var worst: float = samples[-1]
	print("%s fps=%.2f fps_pior=%.2f media_ms=%.2f p95_ms=%.2f p99_ms=%.2f max_ms=%.2f desenhos=%.1f primitivas=%.0f objetos=%.1f instancias=%.0f retidos=%d fila=%d sem_colisao=%d/%d biomas=%s" % [
		label, samples.size() / elapsed, 1000.0 / worst, elapsed * 1000.0 / samples.size(),
		samples[ceili(samples.size() * 0.95) - 1], samples[ceili(samples.size() * 0.99) - 1],
		worst, total_draws / ticks, total_primitives / ticks, total_render_objects / ticks, float(total_instances) / ticks,
		peak_retained, peak_pending, missed_ground, ticks, str(climates.keys())])


func _steer(point: Vector2, direction: Vector2) -> void:
	var offset: Vector2 = point - Vector2(_demo.stream.anchor) * Job.SIZE
	var y: float = _demo.stream.field.height(point.x, point.y) + 8.0
	_demo.explorer.position = Vector3(offset.x, y, offset.y)
	_demo.explorer.rotation.y = atan2(-direction.x, -direction.y)
	_demo.explorer.camera.rotation = Vector3(-0.22, 0, 0)
