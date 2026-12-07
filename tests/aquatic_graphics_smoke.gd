extends SceneTree

const Demo = preload("res://scenes/world_demo.gd")
const World = preload("res://scenes/world_demo.tscn")

var demo: Demo
var failures: int
var output: String
var coastal_only: bool
var ocean_only: bool
var ecotone_only: bool
var biome_ids: PackedInt32Array


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	demo = World.instantiate()
	demo.settings.world_seed = -1252060816
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			output = argument.trim_prefix("--capture-dir=")
		if argument.begins_with("--aquatic-biomes="):
			for id: String in argument.trim_prefix("--aquatic-biomes=").split(",", false):
				if id.is_valid_int() and int(id) in range(12):
					biome_ids.append(int(id))
		coastal_only = coastal_only or argument == "--coastal-only"
		ocean_only = ocean_only or argument == "--ocean-only"
		ecotone_only = ecotone_only or argument == "--ecotone-only"
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	root.add_child(demo)
	demo.world_time.paused = true
	demo.laboratory.hide()
	var atlas: Demo.Climate.Atlas = demo.stream.field.climate.atlas
	if atlas == null:
		quit(1)
		return
	demo.world_time.advance(posmod(12 * 60 - demo.world_time.minute, 1440))
	demo._update_atmosphere()
	if ocean_only:
		await _capture_ocean()
		_finish()
		return
	if ecotone_only:
		await _capture_triple(atlas)
		_finish()
		return
	if not biome_ids.is_empty():
		demo.stream.options.radius = 1
		demo.stream.graphics_changed()
		for biome: int in biome_ids:
			await _capture_biome(atlas, biome)
		_finish()
		return
	demo.locate_geography(atlas.destinations[11])
	var deadline: int = Time.get_ticks_msec() + 75000
	var lake := Vector2.INF
	while Time.get_ticks_msec() < deadline:
		await create_timer(0.33).timeout
		lake = demo.stream.nearest_aquatic_site(demo.global_flat())
		if lake.is_finite():
			break
	if lake.is_finite():
		demo.locate_geography(lake)
		await _wait_ground()
		await _capture("luminescente-superficie")
		demo.locate_dive(lake)
		await _wait_water()
		_focus_submerged_flora()
		await _capture("luminescente-dia")
		await _measure_water("luminescente_submersa")
		demo.world_time.advance(posmod(23 * 60 - demo.world_time.minute, 1440))
		demo._update_atmosphere()
		await _capture("luminescente-noite")
		demo.world_time.advance(posmod(12 * 60 - demo.world_time.minute, 1440))
		demo._update_atmosphere()
	else:
		_check(false, "coluna real localizada na Floresta Luminescente")
	await _capture_ocean()
	var boundary: Vector2 = atlas.nearest_boundary(atlas.destinations[0])
	if coastal_only:
		_finish()
		return
	_check(boundary.is_finite(), "ecótono terrestre acessível")
	if boundary.is_finite():
		var a: int = atlas.region_at(boundary)
		var gradient := Vector2(atlas.influences_at(boundary + Vector2.RIGHT * 160.0)[a] - atlas.influences_at(boundary - Vector2.RIGHT * 160.0)[a],
				atlas.influences_at(boundary + Vector2.DOWN * 160.0)[a] - atlas.influences_at(boundary - Vector2.DOWN * 160.0)[a])
		var axis: Vector2 = gradient.normalized() if gradient.length_squared() > 0.000001 else Vector2.RIGHT
		demo.locate_geography(boundary - axis * 180.0)
		demo.explorer.rotation.y = atan2(-axis.x, -axis.y)
		demo.explorer.camera.rotation.x = -0.18
		await _wait_ground()
		await _capture("ecotone-1")
		for step: int in range(1, 3):
			await _cross_boundary(boundary + axis * float(step - 1) * 180.0)
			await _capture("ecotone-%d" % (step + 1))
		_check(not demo._submerged, "retorno da câmera ao ambiente terrestre")
	_finish()


func _capture_ocean() -> void:
	var limit: Vector2 = demo.stream.field.geography.half_extent
	demo.locate_dive(limit * Vector2(0.96, 0.76))
	await _wait_water()
	var marine: Demo.Manager.Aquatic.Sample = demo.stream.aquatic_at(demo.global_flat())
	_check(marine != null and marine.water == Demo.Manager.Aquatic.Water.OCEAN and marine.salinity > 0.90,
			"perfil oceânico ligado à coluna marinha")
	await _capture("oceano")
	await _measure_water("oceano_submerso")


func _capture_triple(atlas: Demo.Climate.Atlas) -> void:
	var size: Vector2 = demo.stream.field.geography.half_extent
	var target := Vector2.INF
	var highest: float = 0.14
	for z: int in range(-28, 29):
		for x: int in range(-28, 29):
			var point: Vector2 = Vector2(x + 0.33, z + 0.67) * size / 32.0
			var weights: Vector3 = atlas.material_weights(point, atlas.material_regions(point))
			if weights.z > highest and demo.stream.field.height(point.x, point.y) > Demo.Manager.Field.Geography.SEA_LEVEL + 8.0:
				highest = weights.z
				target = point
	_check(target.is_finite(), "encontro terrestre de três biomas")
	if not target.is_finite():
		return
	demo.locate_geography(target)
	await _wait_ground()
	print("Ecótono triplo · %s · influências %s" % [str(target), str(atlas.material_weights(target, atlas.material_regions(target)))])
	await _capture("ecotono-triplo")
	await _capture_crossing_river(atlas)


func _capture_crossing_river(atlas: Demo.Climate.Atlas) -> void:
	var nearest := Vector2.INF
	var distance: float = INF
	for basin: Demo.Manager.Hydrology.Region in demo.stream.hydrology.cache.regions():
		for reach: Demo.Manager.Hydrology.Region.Rivers.Reach in basin.reaches:
			if not reach.renderable or atlas.region_at(reach.a) == atlas.region_at(reach.b):
				continue
			var middle: Vector2 = (reach.a + reach.b) * 0.5
			var diff: float = middle.distance_squared_to(demo.global_flat())
			if diff < distance:
				distance = diff
				nearest = middle
	if nearest.is_finite():
		demo.locate_geography(nearest)
		await _wait_ground()
		demo.explorer.camera.rotation.x = -0.52
		print("Rio em fronteira do atlas · %s" % str(nearest))
		await _capture("rio-na-fronteira")
	else:
		print("Nenhum curso com fronteira entre os extremos da amostra publicada.")


func _capture_biome(atlas: Demo.Climate.Atlas, biome: int) -> void:
	demo.locate_geography(atlas.destinations[biome])
	await _wait_ground()
	var site: Vector2 = demo.stream.nearest_aquatic_site(demo.global_flat())
	var sample: Demo.Manager.Aquatic.Sample = demo.stream.aquatic_at(site) if site.is_finite() else null
	if sample == null or sample.profile != biome:
		site = _find_lake_in_region(atlas, biome)
	_check(site.is_finite(), "água publicada no destino %d" % biome)
	if not site.is_finite():
		return
	demo.locate_dive(site)
	await _wait_water()
	sample = demo.stream.aquatic_at(site)
	_check(sample != null and sample.profile == biome, "perfil hídrico do destino %d" % biome)
	if sample == null or sample.profile != biome or not demo._submerged:
		return
	print("Habitat %d · %s · %.2f m · %s" % [biome, Demo.Manager.Aquatic.LABELS[sample.water], sample.depth, str(site)])
	_focus_submerged_flora(false)
	await _capture("habitat-%02d" % biome)
	if biome == 7:
		await _capture_frozen_lake(site)


func _capture_frozen_lake(site: Vector2) -> void:
	var hydrology: Demo.Manager.Hydrology = demo.stream.hydrology
	var basin: Demo.Manager.Hydrology.Region = hydrology.cache.touch(hydrology.Watershed.key_at(site))
	if basin == null:
		_check(false, "bacia ativa para a captura de congelamento")
		return
	var natural_weather: Callable = hydrology.regional_weather
	hydrology.regional_weather = func(point: Vector2, minute: int) -> Demo.Atmosphere.Weather:
		var weather: Demo.Atmosphere.Weather = natural_weather.call(point, minute)
		weather.temperature = -14.0
		return weather
	hydrology._simulate_region(basin, 28.0 * 3600.0)
	hydrology.regional_weather = natural_weather
	var under_ice: Demo.Manager.Aquatic.Sample = demo.stream.aquatic_at(site, -14.0)
	_check(under_ice != null and under_ice.water == Demo.Manager.Aquatic.Water.FROZEN, "lago congelado após passo hídrico de frio")
	if under_ice == null or under_ice.water != Demo.Manager.Aquatic.Water.FROZEN:
		return
	demo.explorer.camera.rotation.x = 0.22
	demo._update_atmosphere()
	await _capture("tundra-sob-gelo")


func _find_lake_in_region(atlas: Demo.Climate.Atlas, biome: int) -> Vector2:
	var target := Vector2.INF
	var score: float = INF
	for region: Demo.Manager.Hydrology.Region in demo.stream.hydrology.cache.regions():
		for lake: Demo.Manager.Hydrology.Depressions.Lake in region.lakes:
			for index: int in lake.cells:
				var depth: float = lake.level - lake.level_drop() - region.heights[index]
				if depth < 1.5:
					continue
				var point: Vector2 = region.Rivers.position(region.key, index, region.side)
				var distance: float = point.distance_squared_to(atlas.destinations[biome])
				if distance < score and atlas.region_at(point) == biome:
					target = point
					score = distance
	return target


func _finish() -> void:
	print("Verificação gráfica submersa: %d falhas." % failures)
	quit(int(failures > 0))


func _cross_boundary(destination: Vector2) -> void:
	var start: Vector2 = demo.global_flat()
	for step: int in range(1, 91):
		await process_frame
		var point: Vector2 = start.lerp(destination, float(step) / 90.0)
		var ground: float = demo.stream.field.height(point.x, point.y)
		var local: Vector2 = point - Vector2(demo.stream.anchor) * demo.stream.Job.SIZE
		demo.explorer.position = Vector3(local.x, maxf(ground, demo.stream.Field.Geography.SEA_LEVEL) + 5.55, local.y)
		demo.explorer.reset_physics_interpolation()
	await _wait_ground()


func _wait_water() -> void:
	var deadline: int = Time.get_ticks_msec() + 75000
	while not demo._submerged and Time.get_ticks_msec() < deadline:
		await process_frame
		if not demo.waiting and not demo._pending_dive.is_finite():
			await process_frame
			break
	_check(demo._submerged and demo.explorer.camera.environment == demo._water_environment, "mergulho exibido pelo controlador")
	await _wait_ground()


func _focus_submerged_flora(required: bool = true) -> void:
	var eye: Vector3 = demo.explorer.camera.global_position
	var target := Vector3.INF
	var closest: float = 32.0 * 32.0
	var count: int = 0
	for chunk: Demo.Manager.Chunk in demo.stream.chunks.values():
		if not chunk.visible:
			continue
		for key: int in chunk.nature.batches:
			if Demo.Manager.Scatter.kind_of(key) != Demo.Manager.Scatter.Kind.AQUATIC:
				continue
			var node: MultiMeshInstance3D = chunk.nature.batches[key]
			for i: int in range(node.multimesh.visible_instance_count):
				var center: Vector3 = node.to_global(node.multimesh.get_instance_transform(i).origin) + Vector3.UP * 0.28
				if demo.stream.camera_water_depth(center) <= 0.0:
					continue
				count += 1
				var distance: float = eye.distance_squared_to(center)
				if distance < closest:
					closest = distance
					target = center
	print("Flora submersa publicada: %d exemplares no entorno." % count)
	_check(not required or count > 0, "flora aquática no ambiente submerso publicado")
	if target.is_finite():
		var direction: Vector3 = (target - eye).normalized()
		demo.explorer.rotation.y = atan2(-direction.x, -direction.z)
		demo.explorer.camera.rotation.x = clampf(asin(direction.y), -0.64, 0.54)


func _wait_ground() -> void:
	var deadline: int = Time.get_ticks_msec() + 55000
	await process_frame
	var minimum: int = 8 if demo.stream.radius == 1 else 20
	var maximum_pending: int = 1 if demo.stream.radius == 1 else 7
	while (demo.waiting or demo.stream.chunks.size() < minimum or demo.stream.pending_count() > maximum_pending) and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(demo.stream.ready_to_walk(demo.explorer.position), "terreno publicado em %s" % str(demo.global_flat()))


func _capture(name: String) -> void:
	if output.is_empty():
		return
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(output.path_join(name + ".png")) == OK, "captura real de " + name)


func _measure_water(name: String) -> void:
	var deadline: int = Time.get_ticks_msec() + 10000
	while demo.stream.pending_count() > 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	demo.frame_history.reset()
	await create_timer(5.0).timeout
	var measured: Dictionary = demo.frame_history.summary()
	print("%s: %.2f FPS · p95 %.2f ms · p99 %.2f ms · %d quadros · %d chunks pendentes" % [
		name, measured.fps, measured.p95_ms, measured.p99_ms, measured.frames, demo.stream.pending_count()])


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
