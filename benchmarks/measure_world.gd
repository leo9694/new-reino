extends SceneTree

const Demo = preload("res://scenes/world_demo.gd")
const SCENE = preload("res://scenes/world_demo.tscn")
const Climate = preload("res://procedural/biomes/climate.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const HydroRegion = preload("res://procedural/hydrology/hydro_region.gd")
const Watersheds = preload("res://procedural/hydrology/watershed_generator.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")
const Rivers = preload("res://procedural/hydrology/river_network.gd")
const ChunkNature = preload("res://rendering/chunk_nature.gd")
const Job = preload("res://world/chunk_job.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Painter = preload("res://rendering/painter_renderer.gd")
const Materials = preload("res://procedural/geometry/procedural_material_generator.gd")

const NAMES: Array[String] = ["floresta", "deserto", "transicao"]
var _demo: Demo
var _capture: bool
var _art: bool
var _paint: bool
var _shadows: bool
var _vegetation: bool
var _landscape: bool
var _fields: bool
var _materials: bool
var _sky: bool
var _biome_detail: bool
var _settle_override_ms: int
var _hydrology: bool
var _foundation: bool
var _climate: bool
var _soil: bool
var _profiling_endurance: bool
var _invalid_endurance_window: bool


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Benchmark requer renderização gráfica.")
		quit(1)
		return
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_capture = args.has("--capture")
	_art = args.has("--art")
	_paint = args.has("--painter-benchmark")
	_fields = args.has("--fields")
	_materials = args.has("--materials")
	_sky = args.has("--sky")
	_biome_detail = args.has("--biome-detail")
	for argument: String in args:
		if argument.begins_with("--settle-seconds="):
			_settle_override_ms = clampi(int(argument.get_slice("=", 1)), 60, 180) * 1000
	_hydrology = args.has("--hydrology")
	_foundation = args.has("--foundation")
	_climate = args.has("--climate")
	_soil = args.has("--soil")
	if _paint or _fields or _materials or _hydrology:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_shadows = args.has("--shadow-benchmark")
	_vegetation = args.has("--vegetation")
	_landscape = args.has("--landscape")
	var profile: Options.Profile = Options.Profile.LIGHT
	if args.has("--ultra"):
		profile = Options.Profile.ULTRA
	if args.has("--balanced"):
		profile = Options.Profile.BALANCED
	if args.has("--high"):
		profile = Options.Profile.HIGH
	_demo = SCENE.instantiate()
	for argument: String in args:
		if argument.begins_with("--seed="):
			_demo.settings.world_seed = int(argument.trim_prefix("--seed="))
	root.add_child(_demo)
	_demo.stream.options.apply_profile(profile)
	if not args.has("--profile-resolution"):
		_demo.stream.options.height = 720
	_demo.apply_graphics()
	_demo.toggle_flight()
	if (_materials or _biome_detail) and not await _wait_for_materials():
		return
	print("GPU: ", RenderingServer.get_video_adapter_name(), " | ", RenderingServer.get_video_adapter_api_version())
	print("Perfil %s | interno %s | janela %s | raio %d | sombras %s" % [
		Options.PROFILE_NAMES[profile], root.content_scale_size, root.size,
		_demo.stream.radius, _demo.stream.options.shadows])
	var climate: Climate = _demo.stream.field.climate
	if args.has("--luminous-biome"):
		_demo.world_time.paused = true
		_demo.world_time.advance(posmod(23 * 60 - _demo.world_time.minute, 1440))
		var point: Vector2 = climate.atlas.destinations[11]
		_demo.locate_geography(point)
		var started: int = Time.get_ticks_msec()
		if not await _settle(110000):
			return
		print("Bioma %s · seed %d · XZ %s" % [climate.atlas.NAMES[11], _demo.settings.world_seed, point])
		print("preparacao_ms=%d" % (Time.get_ticks_msec() - started))
		await _measure("floresta_luminescente_23h", 10.0)
		print("geracao chunks=%d media_ms=%.3f maior_fatia_ms=%.3f" % [
			_demo.stream.completed, _demo.stream.build_total_ms / maxi(_demo.stream.completed, 1), _demo.stream.max_slice_ms])
		quit(0)
		return
	var transition: Vector2i = climate.locate(Climate.Region.TRANSITION, Vector2i.ZERO)
	var keys: Array[Vector2i] = [
		climate.locate(Climate.Region.FOREST, transition),
		climate.locate(Climate.Region.DESERT, transition),
		transition,
	]
	for argument: String in args:
		if argument.begins_with("--endurance-minutes="):
			var minutes: int = int(argument.get_slice("=", 1))
			quit(0 if await _endurance(keys, minutes) else 1)
			return
	var fixed_views: int = 0 if args.has("--travel-only") else keys.size()
	for i: int in range(fixed_views):
		_demo.travel_to(keys[i], Vector2(32, 32), 4.0)
		if not await _settle():
			return
		_orient(keys[i], i)
		await create_timer(0.8).timeout
		print("%s chunk=%s peso_deserto=%.3f" % [NAMES[i], keys[i],
			climate.desert_weight(_demo.global_flat().x, _demo.global_flat().y)])
		if _capture and not await _snapshot(_capture_prefix() + NAMES[i]):
			return
		await _measure(NAMES[i], 4.0)
		if _capture and (_vegetation or _landscape) and i < 2:
			var kind: int = Scatter.Kind.TREE if i == 0 else Scatter.Kind.CACTUS
			var caption: String = ("paisagem_detalhe_" if _landscape else "vegetacao_detalhe_") + NAMES[i]
			if not await _capture_detail(kind, caption):
				return
		if _capture and _biome_detail:
			if i == 0 and not (await _capture_detail(Scatter.Kind.FERN, "biomas_samambaias")
					and await _capture_detail(Scatter.Kind.MUSHROOM, "biomas_cogumelos")):
				return
			if i == 1 and not (await _capture_detail(Scatter.Kind.AGAVE, "biomas_agaves")
					and await _capture_detail(Scatter.Kind.PADDLE_CACTUS, "biomas_cacto_palmas")):
				return
	var origin: Vector2 = Vector2(keys[0]) * Job.SIZE + Vector2(32, 32)
	var finish: Vector2 = Vector2(keys[1]) * Job.SIZE + Vector2(32, 32)
	if _demo.settings.regional_version > 0:
		finish = origin + (finish - origin).normalized() * 128.0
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
	if _paint:
		if not await _compare_painter(keys):
			return
		if _capture and not await _seed_gallery("painterly_seeds"):
			return
	if _capture and _landscape:
		if not await _capture_trail(keys[0]) or not await _seed_gallery("paisagem_seeds"):
			return
	if _shadows and not await _compare_shadows(keys):
		return
	if _art and not await _compare_art(keys):
		return
	if _vegetation and not await _compare_layers(keys):
		return
	if _fields:
		if not await _compare_fields(keys):
			return
		if _capture and not await _capture_trail(keys[0]):
			return
	if _materials and not await _compare_materials(keys[2], keys[0]):
		return
	if _sky and _capture and not _foundation and not _climate and not await _capture_cloud_motion(keys[0]):
		return
	if _hydrology and not await _measure_water(keys[0]):
		return
	if _foundation and not await _measure_foundation(keys[0]):
		return
	if _climate and not await _measure_climate(keys[0]):
		return
	if _soil and not await _measure_soil(keys[0]):
		return
	quit()


func _endurance(keys: Array[Vector2i], minutes: int) -> bool:
	if minutes not in [10, 30, 60]:
		return false
	_profiling_endurance = true
	_demo.travel_to(keys[0], Vector2(32, 32), 4.0)
	if not await _settle():
		return false
	var geography: Field.Geography = _demo.stream.field.geography
	var forest: Vector2 = Vector2(keys[0]) * Job.SIZE + Vector2(32, 32)
	var waypoints: Array[Vector2] = [forest, Vector2(240.0, 0.0), Vector2(240.0, 240.0),
			Vector2(-240.0, 240.0), Vector2(-240.0, -240.0), Vector2(0.0, -240.0)]
	for i: int in range(1, waypoints.size()):
		waypoints[i] = geography.clamp_point(forest + waypoints[i])
	const METERS_PER_SECOND: float = 4.0
	_demo.world_time.speed = 8.0
	var start_minute: int = _demo.world_time.minute
	var started: int = Time.get_ticks_msec()
	var duration_ms: int = 60000 * minutes
	var index: int
	while Time.get_ticks_msec() - started < duration_ms:
		var from: Vector2 = waypoints[index % waypoints.size()]
		var to: Vector2 = waypoints[(index + 1) % waypoints.size()]
		var label: String = "exploracao_%02d" % (index + 1)
		var remaining: float = (duration_ms - (Time.get_ticks_msec() - started)) / 1000.0
		if remaining <= 0.0:
			break
		var distance: float = from.distance_to(to)
		var velocity: Vector2 = (to - from).normalized() * METERS_PER_SECOND
		var seconds: float = minf(distance / METERS_PER_SECOND, remaining)
		if seconds < 0.01:
			index += 1
			continue
		await _measure(label, seconds, from, from + velocity * seconds)
		if _invalid_endurance_window:
			return false
		var hydrology: int = _demo.stream.hydrology.cache.count()
		var cells: int = _demo.ecology.population.cells.size()
		var backlog: Vector2i = _demo.ecology.backlog(_demo.world_time.day())
		print("%s memoria_mib=%.2f agua_cache=%d flora_cache=%d atraso_dias=%d dias_simulados=%.2f fila_ambiente=%d segundos_reais=%.2f" % [
			label, OS.get_static_memory_usage() / 1048576.0, hydrology, cells, backlog.y,
			(_demo.world_time.minute - start_minute) / 1440.0, _demo.scheduler.pending, (Time.get_ticks_msec() - started) / 1000.0])
		if cells > Demo.Ecology.MAX_CACHED or hydrology > _demo.stream.hydrology.cache.LIMIT:
			printerr("Retenção ecológica ou hídrica acima do limite em ", label)
			return false
		index += 1
	return true


func _measure_soil(forest: Vector2i) -> bool:
	_demo.travel_to(forest, Vector2(32, 32), 4.0)
	if not await _settle():
		return false
	_orient(forest, 0)
	_demo.world_time.advance(14 * 1440)
	await _measure("solo_vivo", 10.0)
	var region := Vector2i((Vector2(_demo.ecology.center) / Demo.Ecology.REGION_CELLS).floor())
	var begin: int = Time.get_ticks_usec()
	var summary: Dictionary = _demo.ecology.region_resources(region, Demo.Ecology.Resources.Kind.EDIBLE)
	var duration: int = Time.get_ticks_usec() - begin
	var records: int = 0
	for cell: Demo.Ecology.Population.Cell in _demo.ecology.population.cells.values():
		records += cell.residents.size()
	print("solo_regiao consulta_us=%d residentes=%d amostradas=%d coortes=%d kg=%.3f litros=%.1f atraso_dias=%d" % [
		duration, _demo.ecology.population.cells.size(), summary.cells, records,
		summary.available, summary.water_liters, _demo.ecology.backlog(_demo.world_time.day()).y])
	return true


func _measure_climate(forest: Vector2i) -> bool:
	_demo.travel_to(forest, Vector2(32, 32), 4.0)
	if not await _settle():
		return false
	_orient(forest, 0)
	_demo.world_time.paused = true
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var samples: Array[Array] = [["ceu_limpo", 0.0, 0.12, 2.0, false], ["chuva_leve", 0.35, 0.63, 4.0, false],
			["chuva_intensa", 2.8, 0.95, 8.0, false], ["neblina", 0.0, 0.82, 3.0, true], ["vento_forte", 0.0, 0.5, 16.0, false]]
	for values: Array in samples:
		var weather: Demo.Atmosphere.Weather = _demo.local_weather
		weather.rain = values[1]
		weather.cloud = values[2]
		weather.wind = Vector2(values[3], -1.0)
		weather.moisture = 0.94 if values[4] else 0.53
		weather.event = Demo.Atmosphere.Weather.Event.MIST if values[4] else Demo.Atmosphere.Weather.Event.CLEAR
		weather.intensity = 0.93 if values[4] else 0.0
		for sample: int in range(20):
			_demo._project_weather()
		await create_timer(0.45).timeout
		if _capture and not await _snapshot("clima_" + values[0]):
			return false
		await _measure("clima_" + values[0], 3.0)
	_demo.world_time.advance(120 * 1440)
	await _measure("clima_avanco_120_dias", 10.0)
	print("clima atraso_min=%d fatia_pico_us=%d agua_pico_us=%d flora_pico_us=%d" % [
			maxi(0, _demo.world_time.minute - _demo.climate_grid.minute - 59), _demo.climate_grid.peak_usec,
			_demo.scheduler.jobs[&"água"].peak_usec, _demo.scheduler.jobs[&"flora"].peak_usec])
	var at: Vector2 = _demo.global_flat()
	var region: HydroRegion = _demo.stream.hydrology.cache.touch(Watersheds.key_at(at))
	var nearby: Rivers.Reach
	var distance: float = INF
	if region != null:
		for reach: Rivers.Reach in region.reaches:
			var gap: float = at.distance_squared_to(reach.a)
			if reach.renderable and gap < distance and reach.discharge > 0.035:
				distance = gap
				nearby = reach
	if nearby != null:
		var margin: Vector2 = nearby.a.lerp(nearby.b, 0.5)
		_demo.locate_water(margin)
		if not await _settle():
			return false
		await _measure("clima_margem", 4.0)
	return true


func _measure_foundation(forest: Vector2i) -> bool:
	_demo.travel_to(forest, Vector2(32, 32), 4.0)
	if not await _settle():
		return false
	_orient(forest, 0)
	_demo.world_time.advance(120 * 1440)
	var center: Vector2i = _demo.ecology.center
	var start: int = Time.get_ticks_msec()
	var target: int = _demo.world_time.day()
	var cell: Demo.Ecology.Population.Cell = _demo.ecology.population.cells.get(center)
	await _measure("flora_avanco", 12.0)
	var lag: Vector2i = _demo.ecology.backlog(target)
	print("fundacao dia_alvo=%d dia_central=%d atraso_celulas=%d atraso_dias=%d plantas_visiveis=%d ambiente_pico_us=%d excessos=%d duracao_ms=%d" % [
			target, cell.last_day if cell != null else -1, lag.x, lag.y, _demo._living_flora.visible_recruits().size(),
			_demo.scheduler.peak_usec, _demo.scheduler.overruns, Time.get_ticks_msec() - start])
	for job: Demo.Scheduler.Job in _demo.scheduler.jobs.values():
		print("agenda %s chamadas=%d ultimo_us=%d pico_us=%d" % [job.id, job.runs, job.last_usec, job.peak_usec])
	var geography: Field.Geography = _demo.stream.field.geography
	var coast: Vector2 = _find_coast(geography)
	_demo.locate_geography(coast)
	if not await _settle():
		return false
	_demo.explorer.position.y += 8.0
	_demo.explorer.rotation.y = PI * 0.33
	_demo.explorer.camera.rotation.x = -0.25
	if _capture and not await _snapshot("fundacao_litoral"):
		return false
	await _measure("litoral", 4.0)
	var along: Vector2 = geography.clamp_point(coast + Vector2(0.0, 384.0))
	await _measure("percurso_litoral", 32.0, coast, along)
	print("percurso_litoral cache_hidrologia=%d cache_flora=%d tarefas=%d pendencias=%d" % [
			_demo.stream.hydrology.cache.count(), _demo.ecology.population.cells.size(),
			_demo.scheduler.jobs.size(), _demo.scheduler.pending])
	var border: Vector2 = geography.clamp_point(Vector2(geography.half_extent.x + 10000.0, coast.y))
	_demo.locate_geography(border)
	if not await _settle():
		return false
	await _measure("fronteira", 4.0)
	if _capture:
		var lab: Demo.Laboratory = _demo.laboratory
		lab._panel.show()
		var geo: Control = lab.geography_lab.get_parent().get_parent().get_parent()
		lab._tabs.current_tab = lab._tabs.get_tab_idx_from_control(geo)
		var deadline: int = Time.get_ticks_msec() + 12000
		while lab.geography_lab._atlas == null and Time.get_ticks_msec() < deadline:
			await process_frame
		if lab.geography_lab._atlas == null or not await _snapshot("fundacao_mapa"):
			quit(2)
			return false
	return true


func _find_coast(geography: Field.Geography) -> Vector2:
	var along: float = geography.half_extent.y * 0.23
	var inner: float = geography.half_extent.x * 0.16
	var outer: float = geography.half_extent.x * 0.99
	for step: int in range(16):
		var x: float = (inner + outer) * 0.5
		if _demo.stream.field.height(x, along) > Field.Geography.SEA_LEVEL:
			inner = x
		else:
			outer = x
	return Vector2(outer + 25.0, along)


func _wait_for_materials() -> bool:
	var deadline: int = Time.get_ticks_msec() + 18000
	while not _demo.stream.painter.bank.ready:
		await process_frame
		if Time.get_ticks_msec() > deadline:
			printerr("Texturas procedurais excederam 18 segundos.")
			quit(1)
			return false
	print("materiais_bake_ms=%.1f" % _demo.stream.painter.bank.elapsed_ms)
	return true


func _compare_materials(key: Vector2i, forest: Vector2i) -> bool:
	if _capture:
		if not await _capture_trail(forest) or not await _capture_material_gallery():
			return false
		_demo.laboratory.toggle_panel()
	_demo.travel_to(key, Vector2(32, 32), 4.0)
	if not await _settle():
		return false
	_orient(key, 2)
	var renderer: Painter = _demo.stream.painter
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for phase: int in range(5):
		renderer.library_enabled = phase > 0
		renderer.refresh_library()
		renderer.ground.set_shader_parameter(&"blend_world_materials", phase != 1)
		renderer.ground.set_shader_parameter(&"micro_normals", phase == 0 or phase >= 3)
		renderer.ground.set_shader_parameter(&"slope_projection", phase == 0 or phase == 4)
		await create_timer(0.7).timeout
		await _measure(["material_anterior", "material_dominante", "material_mistura",
				"material_normal", "material_triplanar"][phase], 3.0)
	return true


func _capture_material_gallery() -> bool:
	const TILE: int = 192
	const COLUMNS: int = 4
	var rows: int = ceili(float(Materials.NAMES.size()) / COLUMNS)
	var sheet := Image.create_empty(TILE * COLUMNS, TILE * rows, false, Image.FORMAT_RGB8)
	for kind: int in range(Materials.NAMES.size()):
		var preview: Image = _demo.stream.painter.bank.preview(kind).get_image()
		preview.clear_mipmaps()
		preview.convert(Image.FORMAT_RGB8)
		preview.resize(TILE, TILE, Image.INTERPOLATE_LANCZOS)
		@warning_ignore("integer_division")
		sheet.blit_rect(preview, Rect2i(0, 0, TILE, TILE), Vector2i(kind % COLUMNS, kind / COLUMNS) * TILE)
	if sheet.save_png(ProjectSettings.globalize_path("res://docs/screenshots/" + _capture_prefix() + "amostras.png")) != OK:
		printerr("Falha ao gravar amostras de materiais.")
		quit(1)
		return false
	_demo.laboratory.open_materials()
	await process_frame
	await RenderingServer.frame_post_draw
	return await _snapshot(_capture_prefix() + "galeria")


func _compare_fields(keys: Array[Vector2i]) -> bool:
	var vsync: DisplayServer.VSyncMode = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var options: Options = _demo.stream.options
	var painter: ShaderMaterial = _demo.stream.painter.ground
	var density: float = options.grass
	var normals: bool = painter.get_shader_parameter(&"micro_normals")
	var triplanar: bool = painter.get_shader_parameter(&"slope_projection")
	_demo.travel_to(keys[0], Vector2(32, 32), 4.0)
	if not await _settle():
		return false
	_orient(keys[0], 0)
	for fraction: float in [0.0, density * 0.5, density, 1.0]:
		options.grass = fraction
		_demo.apply_graphics()
		await create_timer(0.6).timeout
		await _measure("grama_%03d" % roundi(fraction * 100.0), 3.0)
	options.grass = density
	options.vegetation = false
	_demo.apply_graphics()
	if _capture and not await _snapshot("campos_solo_floresta"):
		return false
	_demo.travel_to(keys[2], Vector2(32, 32), 4.0)
	if not await _settle():
		return false
	_orient(keys[2], 2)
	if _capture and not await _snapshot("campos_solo_transicao"):
		return false
	for mode: int in range(4):
		painter.set_shader_parameter(&"detailed_brush", mode > 0)
		painter.set_shader_parameter(&"micro_normals", mode >= 2)
		painter.set_shader_parameter(&"slope_projection", mode == 3)
		await create_timer(0.6).timeout
		await _measure(["pigmento", "planar", "normal", "triplanar"][mode], 3.0)
	options.vegetation = true
	_demo.apply_graphics()
	painter.set_shader_parameter(&"micro_normals", normals)
	painter.set_shader_parameter(&"slope_projection", triplanar)
	DisplayServer.window_set_vsync_mode(vsync)
	return true


func _compare_shadows(keys: Array[Vector2i]) -> bool:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var options: Options = _demo.stream.options
	var standard_sun: bool = options.shadows
	_demo.travel_to(keys[0], Vector2(32, 32), 3.0)
	if not await _settle():
		return false
	var grove: Vector2i = _denser_grove(keys[0])
	var sites: Array[Vector2i] = [keys[0], keys[1], grove]
	var scenes: Array[String] = ["floresta", "deserto", "bosque"]
	for region: int in range(sites.size()):
		var key: Vector2i = sites[region]
		_demo.travel_to(key, Vector2(32, 32), 3.0)
		if not await _settle():
			return false
		_orient(key, int(region == 1))
		for phase: int in range(4):
			options.shadows = phase >= 2
			options.contact_shadows = phase == 1 or phase == 3
			_demo.apply_graphics()
			await create_timer(0.65).timeout
			var suffix: String = ["sem", "contato", "dinamica", "hibrida"][phase]
			var label: String = scenes[region] + "_" + suffix
			if _capture and region == 2 and phase in [0, 1, 3] and not await _snapshot("sombras_" + label):
				return false
			await _measure(label, 2.25)
	options.shadows = standard_sun
	options.contact_shadows = true
	_demo.apply_graphics()
	return true


func _denser_grove(center: Vector2i) -> Vector2i:
	var best: Vector2i = center
	var best_trees: int = -1
	for key: Vector2i in _demo.stream.active_keys():
		var offset: Vector2i = (key - center).abs()
		if offset.x > 1 or offset.y > 1:
			continue
		var point: Vector2 = Vector2(key) * Job.SIZE + Vector2(32, 32)
		if _demo.stream.field.climate.desert_weight(point.x, point.y) >= 0.20:
			continue
		var count: int = 0
		var nature: ChunkNature = _demo.stream.chunks[key].nature
		for batch: int in nature.batches:
			if Scatter.kind_of(batch) == Scatter.Kind.TREE:
				count += nature.batches[batch].multimesh.instance_count
		var earlier: bool = key.x < best.x or (key.x == best.x and key.y < best.y)
		if count > best_trees or (count == best_trees and earlier):
			best_trees = count
			best = key
	print("Bosque selecionado: ", best, " | árvores candidatas no chunk: ", best_trees)
	return best


func _compare_painter(keys: Array[Vector2i]) -> bool:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for region: int in range(keys.size()):
		_demo.travel_to(keys[region], Vector2(32, 32), 4.0)
		if not await _settle():
			return false
		_orient(keys[region], region)
		for enabled: bool in [false, true]:
			_demo.stream.look.enabled = enabled
			_demo.stream.update_painter()
			await create_timer(0.60).timeout
			var mode: String = "pintura" if enabled else "original"
			await _measure(NAMES[region] + "_" + mode, 3.0)
	return true


func _seed_gallery(name: String) -> bool:
	var original: Settings = _demo.settings
	var original_radius: int = _demo.stream.options.radius
	_demo.stream.options.radius = 1
	_demo.apply_graphics()
	var gallery := Image.create_empty(1600, 360, false, Image.FORMAT_RGB8)
	var seeds: Array[int] = [0, 1, -42, 28491, 2147483647]
	for column: int in range(seeds.size()):
		var next := Settings.new()
		next.world_seed = seeds[column]
		_demo.request_generation(next)
		for row: int in range(2):
			var region: Climate.Region = Climate.Region.FOREST if row == 0 else Climate.Region.DESERT
			var key: Vector2i = _demo.stream.field.climate.locate(region, Vector2i.ZERO)
			var height: float = 7.0 if _landscape else 3.0
			_demo.travel_to(key, Vector2(32, 32), height)
			if not await _settle():
				return false
			_orient(key, row)
			await RenderingServer.frame_post_draw
			var preview: Image = root.get_texture().get_image()
			preview.convert(Image.FORMAT_RGB8)
			preview.resize(320, 180, Image.INTERPOLATE_LANCZOS)
			gallery.blit_rect(preview, Rect2i(0, 0, 320, 180), Vector2i(column * 320, row * 180))
	print("Galeria %s renderizada em %d seeds." % [name, seeds.size()])
	var path: String = ProjectSettings.globalize_path("res://docs/screenshots/" + name + ".png")
	if gallery.save_png(path) != OK:
		printerr("Falha ao gravar a galeria painterly.")
		quit(1)
		return false
	_demo.stream.options.radius = original_radius
	_demo.apply_graphics()
	_demo.request_generation(original)
	return true


func _compare_art(keys: Array[Vector2i]) -> bool:
	# Historical material audit uses the standard material and its texture.
	var previously_enabled: bool = _demo.stream.look.enabled
	_demo.stream.look.enabled = false
	_demo.stream.update_painter()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var environment: WorldEnvironment = _demo.get_node("Environment")
	var sun: DirectionalLight3D = _demo.get_node("Sun")
	print("Camadas de arte, modo VSync: ", DisplayServer.window_get_vsync_mode())
	for region: int in range(2):
		_demo.travel_to(keys[region], Vector2(32, 32), 4.0)
		if not await _settle():
			return false
		_orient(keys[region], region)
		var material: StandardMaterial3D = _demo.stream.chunks[keys[region]].terrain.material_override
		var grain: Texture2D = material.albedo_texture
		for phase: int in range(4):
			material.albedo_texture = null if phase == 1 else grain
			environment.environment.fog_enabled = phase != 2
			sun.visible = phase != 3
			await create_timer(0.60).timeout
			var part: String = ["completo", "sem_grao", "sem_nevoa", "sem_sol"][phase]
			await _measure(NAMES[region] + "_" + part, 3.0)
		material.albedo_texture = grain
		sun.visible = true
		environment.environment.fog_enabled = true
	_demo.stream.look.enabled = previously_enabled
	_demo.stream.update_painter()
	return true


func _compare_layers(keys: Array[Vector2i]) -> bool:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("Comparação de camadas, modo VSync reportado: ", DisplayServer.window_get_vsync_mode())
	var options: Options = _demo.stream.options
	for region: int in range(2):
		_demo.travel_to(keys[region], Vector2(32, 32), 4.0)
		if not await _settle():
			return false
		_orient(keys[region], region)
		for phase: int in range(3):
			options.vegetation = phase < 2
			options.secondary_vegetation = phase == 0
			_demo.apply_graphics()
			await create_timer(0.65).timeout
			var phase_name: String = ["completo", "copas", "sem_vegetacao"][phase]
			await _measure(NAMES[region] + "_" + phase_name, 4.0)
		options.vegetation = true
		options.secondary_vegetation = true
		_demo.apply_graphics()
	return true


func _settle(minimum_deadline_ms: int = 0) -> bool:
	var limit_ms: int = 24000 if _materials or _sky or _biome_detail or _hydrology else 14000
	# The presets now stream the full 7 × 7 area.
	if _demo.stream.radius >= 3:
		limit_ms = maxi(limit_ms, 60000)
	if _soil:
		limit_ms = maxi(limit_ms, 90000)
	limit_ms = maxi(limit_ms, maxi(minimum_deadline_ms, _settle_override_ms))
	var deadline: int = Time.get_ticks_msec() + limit_ms
	while _demo.waiting or _demo.stream.busy():
		await process_frame
		if Time.get_ticks_msec() > deadline:
			printerr("Streaming excedeu %d ms: %d FPS, %d chunks, %d na fila, centro %s, posição %s." % [
				limit_ms, Engine.get_frames_per_second(), _demo.stream.chunks.size(), _demo.stream.pending_count(),
				_demo.stream.center, _demo.explorer.position])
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


func _capture_detail(target_kind: int, caption: String) -> bool:
	var camera: Camera3D = _demo.explorer.camera
	var original: Transform3D = camera.global_transform

	var target: AABB
	var best: float = INF
	for key: Vector2i in _demo.stream.active_keys():
		var nature: ChunkNature = _demo.stream.chunks[key].nature
		for batch: int in nature.batches:
			if Scatter.kind_of(batch) != target_kind:
				continue
			var node: MultiMeshInstance3D = nature.batches[batch]
			if not node.visible:
				continue
			var mesh: MultiMesh = node.multimesh
			for i: int in range(mesh.visible_instance_count):
				var bounds: AABB = (node.global_transform * mesh.get_instance_transform(i)) * mesh.mesh.get_aabb()
				var position: Vector3 = bounds.get_center()
				var score: float = camera.global_position.distance_to(position) - bounds.size.y * (1.6 if target_kind == Scatter.Kind.TREE else 3.0)
				if score < best:
					best = score
					target = bounds
	if best == INF:
		printerr("Nenhum exemplar disponível para captura de perto.")
		quit(1)
		return false
	var center: Vector3 = target.get_center()
	var clearance: float = maxf(target.size.y * 1.55, target.size.x * 1.35)
	var framing := Vector3(-0.48, 0.03, 0.88)
	if Scatter.is_biome_detail(target_kind):
		clearance = maxf(clearance * 1.20, 1.95)
		framing.y = 0.43
	camera.global_position = center + framing * clearance
	camera.look_at(center)
	var captured: bool = await _snapshot(caption)
	camera.global_transform = original
	return captured


func _capture_trail(forest: Vector2i) -> bool:
	var field: Field = _demo.stream.field
	var origin := Vector2(forest) * Job.SIZE + Vector2.ONE * (Job.SIZE * 0.5)
	var best: float = -INF
	var chosen := origin
	var direction := Field.TRAIL_DIRECTION.normalized()
	var view := direction
	for z: int in range(-54, 55, 2):
		for x: int in range(-54, 55, 2):
			var point := origin + Vector2(x, z)
			var aridity: float = field.climate.desert_weight(point.x, point.y)
			if aridity > 0.18 or field.trail(point.x, point.y, 0.0, aridity) < 0.82:
				continue
			var height: float = field.height(point.x, point.y)
			for heading: Vector2 in [direction, -direction]:
				var ahead: Vector2 = point + heading * 14.0
				var flank: Vector2 = ahead + heading.orthogonal() * 10.0
				var rise: float = field.height(ahead.x, ahead.y) - height
				var framing: float = field.height(flank.x, flank.y) - height
				var line: float = field.trail(ahead.x, ahead.y, 0.0, aridity)
				var score: float = line * 2.7 + clampf(framing, 0.0, 6.0) * 0.17
				score -= absf(rise + 0.8) * 0.35 + origin.distance_to(point) * 0.014
				if score > best:
					best = score
					chosen = point
					view = heading
	if best == -INF:
		printerr("Trilha indisponível para captura na floresta de referência.")
		quit(1)
		return false
	var key := Vector2i((chosen / Job.SIZE).floor())
	_demo.travel_to(key, chosen - Vector2(key) * Job.SIZE, 0.7)
	if not await _settle():
		return false
	var camera: Camera3D = _demo.explorer.camera
	var position: Vector3 = camera.global_position
	camera.look_at(position + Vector3(view.x * 25.0, -1.8, view.y * 25.0))
	var caption: String = (_capture_prefix() + "trilha") if _materials else ("campos_trilha" if _fields else "paisagem_trilha_floresta")
	return await _snapshot(caption)


func _capture_cloud_motion(key: Vector2i) -> bool:
	_demo.travel_to(key, Vector2(32, 32), 1.0)
	if not await _settle():
		return false
	_orient(key, 0)
	_demo.explorer.camera.rotate_object_local(Vector3.RIGHT, 0.28)
	for i: int in range(2):
		if not await _snapshot("nuvens_movimento_%d" % (i + 1)):
			return false
		if i == 0:
			await create_timer(12.0).timeout
	return true


func _measure_water(forest: Vector2i) -> bool:
	var home: Vector2 = (Vector2(forest) + Vector2(0.5, 0.5)) * Job.SIZE
	var key: Vector2i = Watersheds.key_at(home)
	var region: HydroRegion = _demo.stream.hydrology.request(key)
	var deadline: int = Time.get_ticks_msec() + 15000
	while region == null and Time.get_ticks_msec() < deadline:
		await process_frame
		region = _demo.stream.hydrology.request(key)
	if region == null:
		printerr("Região hidrográfica indisponível.")
		quit(1)
		return false
	var chosen: Rivers.Reach
	var fall: Rivers.Reach
	var best: float = INF
	var fall_distance: float = INF
	var falls: int = 0
	for reach: Rivers.Reach in region.reaches:
		if not reach.renderable or reach.discharge < 0.024:
			continue
		var distance: float = reach.a.distance_squared_to(home)
		var river_score: float = distance + 1000000.0 * reach.aridity + (100000.0 if reach.infiltrates else 0.0)
		if reach.stage_a - reach.stage_b < 1.4 and river_score < best:
			best = river_score
			chosen = reach
		if reach.falls:
			falls += 1
			if distance < fall_distance:
				fall_distance = distance
				fall = reach
	var clock: float = _demo.world_time.speed
	_demo.world_time.speed = 60.0
	await create_timer(0.52).timeout
	_demo.world_time.speed = clock
	print("hidrologia grade=%d² geração_ms=%.2f trechos=%d nascentes=%d lagos=%d quedas=%d cache=%d sim_us=%.2f" % [
			region.side, region.generation_ms, region.reaches.size(), region.springs.size(), region.lakes.size(), falls,
			_demo.stream.hydrology.cache.count(), _demo.stream.hydrology.last_sim_usec])
	if chosen != null:
		if not await _water_view(chosen, "rio"):
			return false
		_demo.stream.hydrology.visible = false
		await _measure("agua_oculta", 4.0)
		_demo.stream.hydrology.visible = true
		if _capture and not await _capture_column(chosen):
			return false
	if fall != null and not await _water_view(fall, "cachoeira"):
		return false
	var lake: Depressions.Lake
	var distance: float = INF
	for candidate: Depressions.Lake in region.lakes:
		var point: Vector2 = Rivers.position(region.key, candidate.spill, region.side)
		if candidate.volume_m3 > 0.22 * candidate.capacity_m3 and point.distance_squared_to(home) - candidate.area_m2 < distance:
			lake = candidate
			distance = point.distance_squared_to(home) - candidate.area_m2
	if lake != null:
		var aim: Vector2 = Rivers.position(region.key, lake.cells[lake.cells.size() >> 1], region.side)
		var lake_height: float = lake.level - 0.18 - lake.level_drop()
		if not await _feature_view(aim, aim + Vector2(18.0, 13.0), lake_height, "lago"):
			return false
		if _capture and not await _capture_submerged(region, lake, lake_height):
			return false
	if _capture and _demo.settings.world_seed == 28491:
		return await _capture_deep_lake()
	return true


func _capture_deep_lake() -> bool:
	# This position reproduced the dipping surface in the offline audit.
	var eye := Vector2(-125.5, 784.5)
	var key := Vector2i((eye / Job.SIZE).floor())
	_demo.travel_to(key, eye - Vector2(key) * Job.SIZE)
	if not await _settle():
		return false
	var patch: Riverbed = _demo.stream.hydrology.patch_for_chunk(key)
	var ground: float = _demo.stream.field.height(eye.x, eye.y)
	var basin: Riverbed.Surface = patch.lake_at(eye.x, eye.y, patch.carve(eye.x, eye.y, ground))
	if basin == null or basin.depth < 2.0:
		printerr("O ponto de captura não está no lago profundo.")
		quit(1)
		return false
	return await _feature_view(eye + Vector2(-16.0, 12.0), eye, basin.level - basin.lake.level_drop(), "profundo")


func _capture_submerged(region: HydroRegion, lake: Depressions.Lake, height: float) -> bool:
	var deepest: int = lake.cells[0]
	for cell: int in lake.cells:
		if region.heights[cell] < region.heights[deepest]:
			deepest = cell
	if height - region.heights[deepest] < 0.65:
		return true
	var eye: Vector2 = Rivers.position(region.key, deepest, region.side)
	var key := Vector2i((eye / Job.SIZE).floor())
	_demo.travel_to(key, eye - Vector2(key) * Job.SIZE)
	if not await _settle():
		return false
	var camera: Camera3D = _demo.explorer.camera
	camera.global_position.y = height - 0.48
	camera.look_at(camera.global_position + Vector3(0.5, 0.12, -1.0))
	await create_timer(0.25).timeout
	if _demo.stream.camera_water_depth(camera.global_position) < 0.10:
		printerr("A câmera de teste não entrou no volume do lago.")
		quit(1)
		return false
	return await _snapshot(_capture_prefix() + "submerso")


func _capture_column(reach: Rivers.Reach) -> bool:
	@warning_ignore("integer_division")
	var station: int = reach.stations.size() / 2
	var target: Vector2 = reach.stations[station]
	var forward: Vector2 = (reach.b - reach.a).normalized()
	var eye: Vector2 = target + forward.orthogonal() * (reach.width * 0.46 + 1.65) - forward * 2.1
	var key := Vector2i((eye / Job.SIZE).floor())
	_demo.travel_to(key, eye - Vector2(key) * Job.SIZE, 0.6)
	if not await _settle():
		return false
	var patch: Riverbed = _demo.stream.hydrology.patch_for_chunk(key)
	var soil: float = _demo.stream.field.height(eye.x, eye.y)
	var bank: float = patch.carve(eye.x, eye.y, soil) if patch != null else soil
	var camera: Camera3D = _demo.explorer.camera
	var height: float = reach.stages[station]
	var relative: Vector2 = target - Vector2(_demo.stream.anchor) * Job.SIZE
	camera.global_position.y = maxf(bank + 0.58, height + 0.56)
	camera.look_at(Vector3(relative.x + forward.x * 3.0, height + 0.04, relative.y + forward.y * 3.0))
	return await _snapshot(_capture_prefix() + "margem")


func _water_view(reach: Rivers.Reach, caption: String) -> bool:
	@warning_ignore("integer_division")
	var station: int = reach.stations.size() / 2
	var middle: Vector2 = reach.stations[station]
	var downstream: Vector2 = (reach.stations[mini(station + 1, reach.stations.size() - 1)]
			- reach.stations[maxi(station - 1, 0)]).normalized()
	var eye: Vector2 = middle + downstream.orthogonal() * maxf(reach.width * 1.48, 10.0) + downstream * 4.0
	return await _feature_view(middle, eye, reach.stages[station], caption)


func _feature_view(aim: Vector2, eye: Vector2, height: float, caption: String) -> bool:
	var key := Vector2i((eye / Job.SIZE).floor())
	_demo.travel_to(key, eye - Vector2(key) * Job.SIZE, 6.0)
	if not await _settle():
		return false
	var relative: Vector2 = aim - Vector2(_demo.stream.anchor) * Job.SIZE
	var camera: Camera3D = _demo.explorer.camera
	camera.global_position.y = maxf(camera.global_position.y, height + 1.5)
	camera.look_at(Vector3(relative.x, height, relative.y))
	await create_timer(0.35).timeout
	if _capture and not await _snapshot(_capture_prefix() + caption):
		return false
	await _measure(caption, 4.0)
	return true


func _capture_prefix() -> String:
	if _climate:
		return "clima_"
	if _foundation:
		return "fundacao_"
	if _hydrology:
		return "lagos_planos_"
	if _biome_detail:
		return "biomas_"
	if _sky:
		return "nuvens_"
	if _materials:
		return "materiais_pintura_depois_"
	if _fields:
		return "campos_depois_"
	if _landscape:
		return "paisagem_depois_"
	if _paint:
		return "painterly_depois_"
	if _shadows:
		return "sombras_"
	if _art:
		return "arte_"
	return "vegetacao_" if _vegetation else ""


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
	var environment := PackedInt32Array()
	var soil_cost := PackedInt32Array()
	var resources_cost := PackedInt32Array()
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
	var render_cpu: float
	var render_gpu: float
	if moving:
		_steer(start, direction)
	if _profiling_endurance:
		await process_frame
	else:
		await RenderingServer.frame_post_draw
	var begun: int = Time.get_ticks_usec()
	var previous: int = begun
	var prior_drawn_frame: int = Engine.get_frames_drawn()
	var prior_logic_frame: int = Engine.get_process_frames()
	var prior_physics_frame: int = Engine.get_physics_frames()
	var elapsed: float = 0.0
	while elapsed < seconds:
		if _profiling_endurance:
			await process_frame
			if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED:
				_invalid_endurance_window = true
				printerr("Exploração inválida para medição gráfica: janela minimizada em ", label)
				return
			var drawn_frame: int = Engine.get_frames_drawn()
			if drawn_frame == prior_drawn_frame:
				if Time.get_ticks_usec() - previous > 5000000:
					_invalid_endurance_window = true
					printerr("Exploração inválida: mais de 5 s sem novo quadro, com a janela não minimizada em ", label)
					return
				continue
			prior_drawn_frame = drawn_frame
		else:
			await RenderingServer.frame_post_draw
		var now: int = Time.get_ticks_usec()
		elapsed = (now - begun) / 1000000.0
		samples.append((now - previous) / 1000.0)
		if _profiling_endurance:
			var logic_frame: int = Engine.get_process_frames()
			var physics_frame: int = Engine.get_physics_frames()
			if now - previous > 250000:
				print("%s pausa_ms=%.2f quadros_logicos=%d passos_fisicos=%d foco=%s janela=%d cenario=%s streaming_pico_ms=%.2f" % [
					label, (now - previous) / 1000.0, logic_frame - prior_logic_frame, physics_frame - prior_physics_frame,
					DisplayServer.window_is_focused(), DisplayServer.window_get_mode(), _demo.global_flat(), _demo.stream.max_stream_ms])
			prior_logic_frame = logic_frame
			prior_physics_frame = physics_frame
		environment.append(_demo.scheduler.last_usec)
		if _soil:
			var ran: bool = _demo.scheduler.jobs[&"flora"].last_usec > 0
			soil_cost.append(_demo.ecology.population.last_soil_usec if ran else 0)
			resources_cost.append(_demo.ecology.population.last_resources_usec if ran else 0)
		previous = now
		if moving:
			var point: Vector2 = start.lerp(finish, minf(elapsed / seconds, 1.0))
			_steer(point, direction)
		peak_retained = maxi(peak_retained, _demo.stream.chunks.size())
		peak_pending = maxi(peak_pending, _demo.stream.pending_count())
		if elapsed >= stats_at:
			stats_at += 0.20
			ticks += 1
			if _paint or _fields or _materials or _hydrology or (_climate and label.begins_with("clima_")):
				render_cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
				render_gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			if not _demo.stream.ready_to_walk(_demo.explorer.position):
				missed_ground += 1
			total_instances += _demo.stream.active_instances()
			total_draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			total_primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			total_render_objects += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			var absolute: Vector2 = _demo.global_flat()
			var local_climate: Climate = _demo.stream.field.climate
			var region_name: String = (Climate.Atlas.NAMES[local_climate.atlas.region_at(absolute)] if local_climate.atlas != null
					else Climate.label(local_climate.desert_weight(absolute.x, absolute.y)))
			climates[region_name] = true
	samples.sort()
	environment.sort()
	var worst: float = samples[-1]
	print("%s fps=%.2f fps_pior=%.2f media_ms=%.2f p95_ms=%.2f p99_ms=%.2f max_ms=%.2f desenhos=%.1f primitivas=%.0f objetos=%.1f instancias=%.0f retidos=%d fila=%d sem_colisao=%d/%d biomas=%s" % [
		label, samples.size() / elapsed, 1000.0 / worst, elapsed * 1000.0 / samples.size(),
		samples[ceili(samples.size() * 0.95) - 1], samples[ceili(samples.size() * 0.99) - 1],
		worst, total_draws / ticks, total_primitives / ticks, total_render_objects / ticks, float(total_instances) / ticks,
		peak_retained, peak_pending, missed_ground, ticks, str(climates.keys())])
	print("%s amostras=%d 1pc_low_fps=%.2f 01pc_low_fps=%.2f ambiente_p95_us=%d ambiente_p99_us=%d ambiente_pico_us=%d" % [
			label, samples.size(), _slow_frame_fps(samples, 0.01), _slow_frame_fps(samples, 0.001) if samples.size() >= 1000 else 0.0,
			environment[ceili(environment.size() * 0.95) - 1], environment[ceili(environment.size() * 0.99) - 1], environment[-1]])
	if _soil:
		soil_cost.sort()
		resources_cost.sort()
		print("%s solo_p95_us=%d solo_pico_us=%d recursos_p95_us=%d recursos_pico_us=%d" % [
				label, soil_cost[ceili(soil_cost.size() * 0.95) - 1], soil_cost[-1],
				resources_cost[ceili(resources_cost.size() * 0.95) - 1], resources_cost[-1]])
	if _paint or _fields or _materials or _hydrology or (_climate and label.begins_with("clima_")):
		print("%s viewport_cpu_ms=%.3f viewport_gpu_ms=%.3f" % [label, render_cpu / ticks, render_gpu / ticks])
	if _vegetation:
		var visible: Vector2i = _visible_vegetation()
		print("%s visiveis_estimados copas=%d secundarios=%d" % [label, visible.x, visible.y])


static func _slow_frame_fps(sorted: PackedFloat64Array, fraction: float) -> float:
	var count: int = ceili(sorted.size() * fraction)
	var total: float = 0.0
	for index: int in range(sorted.size() - count, sorted.size()):
		total += sorted[index]
	return 1000.0 * count / total


func _visible_vegetation() -> Vector2i:
	var count := Vector2i.ZERO
	var camera: Camera3D = _demo.explorer.camera
	for key: Vector2i in _demo.stream.active_keys():
		var nature: ChunkNature = _demo.stream.chunks[key].nature
		for batch: int in nature.batches:
			var kind: int = Scatter.kind_of(batch)
			var node: MultiMeshInstance3D = nature.batches[batch]
			if not node.visible or Scatter.is_rock(kind):
				continue
			var mesh: MultiMesh = node.multimesh
			var aabb_center: Vector3 = node.to_global(mesh.custom_aabb.get_center())
			if node.visibility_range_end > 0.0 and camera.global_position.distance_to(aabb_center) >= node.visibility_range_end:
				continue
			var local_center: Vector3 = mesh.mesh.get_aabb().get_center()
			for i: int in range(mesh.visible_instance_count):
				var point: Vector3 = node.to_global(mesh.get_instance_transform(i) * local_center)
				if camera.is_position_in_frustum(point):
					if Scatter.is_canopy(kind):
						count.x += 1
					else:
						count.y += 1
	return count


func _steer(point: Vector2, direction: Vector2) -> void:
	var offset: Vector2 = point - Vector2(_demo.stream.anchor) * Job.SIZE
	var y: float = _demo.stream.field.height(point.x, point.y) + 8.0
	_demo.explorer.position = Vector3(offset.x, y, offset.y)
	_demo.explorer.rotation.y = atan2(-direction.x, -direction.y)
	_demo.explorer.camera.rotation = Vector3(-0.22, 0, 0)
