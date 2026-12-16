extends "res://tests/regional_graphics_smoke.gd"
## Offline stills. See docs/SHOWCASE.md for flags and the selection procedure.

var folder := "res://.godot/showcase"
var camera: Camera3D

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--benchmark") or not args.has("--regional") or DisplayServer.get_name() == "headless":
		printerr("Use --benchmark --regional em uma janela gráfica.")
		quit(1)
		return
	var ids: Array[int] = []
	_demo = Scene.instantiate()
	_demo.settings.world_seed = -1252060816
	for arg: String in args:
		if arg.begins_with("--biome="):
			ids.append(int(arg.get_slice("=", 1)))
		if arg.begins_with("--capture-dir="):
			folder = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--seed="):
			_demo.settings.world_seed = int(arg.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	(_demo.get_node("Chunks") as Demo.Manager).options.apply_profile(Demo.Graphics.Profile.HIGH)
	root.add_child(_demo)
	_demo.world_time.paused = true
	_demo.laboratory.hide()
	camera = _demo.explorer.camera
	var atlas: Atlas = _demo.stream.field.climate.atlas
	if args.has("--details"):
		await _details(atlas)
		quit(int(_failures > 0))
		return
	if args.has("--landscapes"):
		await _landscapes(atlas)
		quit(int(_failures > 0))
		return
	for id: int in [11, 5, 1, 2, 3, 4, 6, 7, 8, 9, 10, 12]:
		if ids.size() > 0 and not ids.has(id):
			continue
		var point: Vector2 = atlas.destinations[id - 1]
		_demo.locate_geography(point)
		await _settle()
		_check(atlas.region_at(_demo.global_flat()) == id - 1, "destino " + str(id))
		print("SHOW ", id, " ", point, " ", root.get_texture().get_size())
		await _views(id)
		if id in [5, 11]:
			await _ground(id, atlas)
		if args.has("--signature-gallery") and id in [5, 11, 12]:
			var mineral: PhotoSubject = await _capture_signature(atlas, id - 1, folder)
			if id == 12:
				var mushroom: MultiMeshInstance3D = _visible_luminous().get(Scatter.Kind.LUMINOUS_MUSHROOM)
				if mushroom != null:
					await _capture_undergrowth(mushroom, folder.path_join("mushrooms.png"), 0.48)
				if mineral != null:
					await _capture_subject(mineral, folder.path_join("glow.png"))
		if id == 1:
			_demo.laboratory.show()
			_demo.laboratory.toggle_panel()
			_demo.laboratory.menu._go("Biomas")
			await _capture(folder.path_join("lab.png"))
			_demo.laboratory.hide_panel()
			await _check_world_map(atlas, folder)
			_demo.laboratory.hide()
	if args.has("--water"):
		await _water(atlas)
	print("FINAL ", _failures)
	quit(int(_failures > 0))


func _settle() -> void:
	# Skip GPU work only during streaming. Restore real frames before every exposure.
	RenderingServer.render_loop_enabled = false
	var deadline: int = Time.get_ticks_msec() + 180000
	await process_frame
	while _demo.waiting or _demo.stream.busy() or not _demo.stream.painter.bank.ready:
		if Time.get_ticks_msec() > deadline:
			printerr("Timeout ", _demo.global_flat())
			quit(1)
			return
		await process_frame
	RenderingServer.render_loop_enabled = true
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw


func _views(id: int) -> void:
	var start := camera.transform
	var yaw: float = _demo.explorer.rotation.y
	var count: int = 10 if id in [5, 11, 12] else 5
	for phase: int in (2 if id == 12 else 1):
		if phase == 1:
			_demo.world_time.advance(posmod(1380 - _demo.world_time.minute, 1440))
			_demo._update_atmosphere()
			await _settle()
		for i: int in count:
			camera.transform = start
			var high: bool = i % 5 >= 3
			var rise: float = (33.0 if id == 5 else 13.0) if high else 0.0
			if i == 4:
				rise *= 1.55
			camera.position.y += rise
			if not high and i > 4:
				camera.global_position.y = _demo.stream.field.height(_demo.global_flat().x, _demo.global_flat().y) + 1.65
			_demo.explorer.rotation.y = yaw + float(i) * 2.4
			camera.rotation.x = -0.35 if high else (0.59 if id == 5 else -0.075)
			camera.fov = 64 if high else 71
			await _capture(folder.path_join("%02d-%d-%d.png" % [id, phase, i]))
	camera.transform = start
	_demo.explorer.rotation.y = yaw
	if id == 6:
		await _capture_seasons(folder)
	if id == 9:
		_demo.local_weather.temperature = -7.0
		_demo.local_weather.rain = 1.0
		_demo._project_weather(true)
		await create_timer(1.0).timeout
		await _capture(folder.path_join("snow.png"))


func _ground(id: int, atlas: Atlas) -> void:
	var kind: int = Scatter.Kind.TITAN if id == 5 else Scatter.Kind.SWAMP_TREE
	var subject := _find_subject(atlas, id - 1, [kind])
	if subject == null:
		return
	var initial := camera.global_transform
	var trunk := subject.world_bounds.get_center()
	var offset := Vector2(_demo.stream.anchor) * Demo.Manager.Job.SIZE
	for j: int in 6:
		var point := Vector2(trunk.x, trunk.z) + Vector2.RIGHT.rotated(j * 1.047) * (10 if id == 5 else 6)
		var ground: float = _demo.stream.field.height(point.x + offset.x, point.y + offset.y)
		camera.global_position = Vector3(point.x, ground + 1.65, point.y)
		camera.look_at(Vector3(trunk.x, ground + (12 if id == 5 else 2.1), trunk.z))
		await _capture(folder.path_join("roots-%02d-%d.png" % [id, j]))
	camera.global_transform = initial


func _water(atlas: Atlas) -> void:
	_demo.locate_geography(atlas.destinations[11])
	await _settle()
	var point := _demo.stream.nearest_aquatic_site(_demo.global_flat())
	if point.is_finite():
		_demo.locate_dive(point)
		await _settle()
		if not _demo._submerged:
			_check(false, "mergulho")
			return
		_focus_submerged_flora(false)
		await _capture(folder.path_join("underwater.png"))


func _focus_submerged_flora(required: bool = true) -> void:
	var eye: Vector3 = _demo.explorer.camera.global_position
	var target := Vector3.INF
	var closest: float = 32.0 * 32.0
	var count: int = 0
	for chunk: Demo.Manager.Chunk in _demo.stream.chunks.values():
		if not chunk.visible:
			continue
		for key: int in chunk.nature.batches:
			if Demo.Manager.Scatter.kind_of(key) != Demo.Manager.Scatter.Kind.AQUATIC:
				continue
			var node: MultiMeshInstance3D = chunk.nature.batches[key]
			for i: int in range(node.multimesh.visible_instance_count):
				var center: Vector3 = node.to_global(node.multimesh.get_instance_transform(i).origin) + Vector3.UP * 0.28
				if _demo.stream.camera_water_depth(center) <= 0.0:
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
		_demo.explorer.rotation.y = atan2(-direction.x, -direction.z)
		_demo.explorer.camera.rotation.x = clampf(asin(direction.y), -0.64, 0.54)


func _landscapes(atlas: Atlas) -> void:
	var size: Vector2 = _demo.stream.field.geography.half_extent
	var target := Vector2.INF
	var highest: float = 0.14
	for z: int in range(-28, 29):
		for x: int in range(-28, 29):
			var point: Vector2 = Vector2(x + 0.33, z + 0.67) * size / 32.0
			var weights: Vector3 = atlas.material_weights(point, atlas.material_regions(point))
			if weights.z > highest and _demo.stream.field.height(point.x, point.y) > Demo.Manager.Field.Geography.SEA_LEVEL + 8.0:
				highest = weights.z
				target = point
	_check(target.is_finite(), "encontro terrestre de três biomas")
	if not target.is_finite():
		return
	_demo.locate_geography(target)
	await _settle()
	print("Ecótono triplo · %s · influências %s" % [str(target), str(atlas.material_weights(target, atlas.material_regions(target)))])
	await _capture(folder.path_join("triple.png"))
	await _panorama("boundary", 19.0)
	var nearest := Vector2.INF
	var fall := Vector2.INF
	var best: float = INF
	var height: float = 0.0
	for basin: Demo.Manager.Hydrology.Region in _demo.stream.hydrology.cache.regions():
		for reach: Demo.Manager.Hydrology.Region.Rivers.Reach in basin.reaches:
			if not reach.renderable or reach.stations.is_empty():
				continue
			var center: Vector2 = reach.stations[reach.stations.size() >> 1]
			if reach.falls and reach.stage_a - reach.stage_b > height:
				height = reach.stage_a - reach.stage_b
				fall = center
			if atlas.region_at(reach.a) == atlas.region_at(reach.b):
				continue
			if center.distance_squared_to(target) < best:
				nearest = center
				best = center.distance_squared_to(target)
	if nearest.is_finite():
		_demo.locate_geography(nearest)
		await _settle()
		await _panorama("river", 9.0)
	if fall.is_finite():
		_demo.locate_geography(fall)
		await _settle()
		await _panorama("cascade", 5.0)
	_demo.locate_geography(atlas.destinations[4])
	await _settle()
	await _panorama("skyline", 72.0)


func _panorama(label: String, elevation: float) -> void:
	var original := camera.global_transform
	var center: Vector3 = camera.global_position - Vector3.UP * 5
	print(label, " ", _demo.global_flat())
	for i: int in 6:
		var direction := Vector2.RIGHT.rotated(i * TAU / 6)
		camera.global_position = center + Vector3(direction.x * 1.45, 1.0, direction.y * 1.45) * elevation
		camera.look_at(center + Vector3.UP * elevation * 0.23)
		await _capture(folder.path_join("%s-%d.png" % [label, i]))
	camera.global_transform = original


func _details(atlas: Atlas) -> void:
	_demo.locate_geography(atlas.destinations[6])
	await _settle()
	camera.rotation.x = -0.08
	camera.fov = 64
	for mode: Demo.ClimateLab.Scenario in [Demo.ClimateLab.Scenario.MIST, Demo.ClimateLab.Scenario.CLEAR]:
		_demo._set_weather_preview(mode)
		_demo._project_weather(true)
		await create_timer(1.2).timeout
		await _capture(folder.path_join("weather-%d.png" % mode))
	_demo.laboratory._paint_enabled.button_pressed = false
	await _capture(folder.path_join("original.png"))
	_demo.laboratory._paint_enabled.button_pressed = true
	_demo._set_weather_preview(Demo.ClimateLab.Scenario.NATURAL)
	_demo.locate_geography(atlas.destinations[11] + Vector2(160, 160))
	await _settle()
	_check(atlas.region_at(_demo.global_flat()) == 11, "região luminosa")
	var views: Array[Transform3D] = []
	var home := camera.global_transform
	for chunk: Demo.Manager.Chunk in _demo.stream.chunks.values():
		for key: int in chunk.nature.batches:
			if Scatter.kind_of(key) != Scatter.Kind.CRYSTAL:
				continue
			var node: MultiMeshInstance3D = chunk.nature.batches[key]
			if not node.is_visible_in_tree() or Scatter.Crystals.biome_of(Scatter.variant_of(key)) != 11:
				continue
			for i: int in node.multimesh.visible_instance_count:
				var box: AABB = node.global_transform * (node.multimesh.get_instance_transform(i) * node.multimesh.mesh.get_aabb())
				var target := box.get_center()
				if target.distance_to(home.origin) > 110 or views.size() >= 14:
					continue
				var direction := (home.origin - target).normalized()
				direction.y = 0.21
				camera.global_position = target + direction * maxf(2.0, box.size.length() * 1.65)
				camera.look_at(target + Vector3.UP * 0.25)
				views.append(camera.global_transform)
	print("Cristais ", views.size())
	_check(not views.is_empty(), "cristais regionais")
	for phase: int in 2:
		if phase == 1:
			_demo.world_time.advance(660)
			_demo._update_atmosphere()
			await _settle()
		camera.global_transform = home
		for j: int in 4:
			camera.rotation.y = j * PI * 0.5
			camera.rotation.x = -0.23
			await _capture(folder.path_join("grove-%d-%d.png" % [phase, j]))
		for i: int in views.size():
			camera.global_transform = views[i]
			await _capture(folder.path_join("gem-%d-%02d.png" % [phase, i]))
