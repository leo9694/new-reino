extends SceneTree

const Demo = preload("res://scenes/terrain_demo.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const SCENE = preload("res://scenes/terrain_demo.tscn")
const SEEDS: Array[int] = [0, 1, -42, 28491, 2147483647]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Benchmark requer renderização gráfica.")
		quit(1)
		return
	print("GPU: ", RenderingServer.get_video_adapter_name(), " | ", RenderingServer.get_video_adapter_api_version())
	var demo: Demo = SCENE.instantiate()
	root.add_child(demo)
	print("Perfil Leve | viewport %s | Compatibilidade" % str(root.get_visible_rect().size))
	if not await _wait_generation(demo, 1):
		return
	_print_generation(demo)
	for seed_value: int in SEEDS:
		var next := Settings.new()
		next.world_seed = seed_value
		var target: int = demo.generation_id + 1
		demo.request_generation(next)
		if not await _wait_generation(demo, target):
			return
		_print_generation(demo)
	var defaults := Settings.new()
	demo.request_generation(defaults)
	if not await _wait_generation(demo, demo.generation_id + 1):
		return
	await create_timer(2.0).timeout
	var preview: String = OS.get_environment("PROCEDURAL_WORLD_PREVIEW")
	if not preview.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(preview)
	await _measure_frames(demo, 4.0, false)
	demo.toggle_flight()
	await _measure_frames(demo, 8.0, true)
	quit()


func _wait_generation(demo: Demo, target: int) -> bool:
	var deadline: int = Time.get_ticks_msec() + 10000
	while demo.generation_id < target:
		await process_frame
		if Time.get_ticks_msec() > deadline:
			printerr("Geração excedeu 10 s.")
			quit(1)
			return false
	return true


func _print_generation(demo: Demo) -> void:
	print("seed=%d cpu_ms=%.2f wall_ms=%.2f max_slice_ms=%.2f terrain_triangles=%d" % [
		demo.settings.world_seed, demo.generation_ms, demo.generation_wall_ms,
		demo.longest_generation_slice_ms, demo.triangle_count])


func _measure_frames(demo: Demo, seconds: float, moving: bool) -> void:
	var samples := PackedFloat64Array()
	await RenderingServer.frame_post_draw
	var started: int = Time.get_ticks_usec()
	var previous: int = started
	var elapsed: float = 0.0
	while elapsed < seconds:
		await RenderingServer.frame_post_draw
		var now: int = Time.get_ticks_usec()
		elapsed = (now - started) / 1000000.0
		samples.append((now - previous) / 1000.0)
		previous = now
		if moving:
			var progress: float = minf(elapsed / seconds, 1.0)
			var point := Vector3(sin(progress * PI) * 32.0, demo.explorer.spawn.y + 22.0, 80.0 - progress * 116.0)
			demo.explorer.position = point
			demo.explorer.camera.look_at(Vector3(-12.0, point.y - 15.0, point.z - 58.0))
	samples.sort()
	var last: int = samples.size() - 1
	print("%s frames=%d fps=%.2f p95_ms=%.2f p99_ms=%.2f max_ms=%.2f objects=%d draw_calls=%d primitives=%d" % [
		"voo" if moving else "parado", samples.size(), samples.size() / elapsed,
		samples[ceili(samples.size() * 0.95) - 1], samples[ceili(samples.size() * 0.99) - 1], samples[last],
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
