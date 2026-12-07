extends SceneTree

const Demo = preload("res://scenes/world_demo.gd")
const Scene = preload("res://scenes/world_demo.tscn")
const Atlas = Demo.Climate.Atlas
const Scatter = Demo.Manager.Scatter
const LUMINOUS_KINDS := [Scatter.Kind.LUMINOUS_TREE, Scatter.Kind.LUMINOUS_FLOWER,
		Scatter.Kind.LUMINOUS_MUSHROOM, Scatter.Kind.LUMINOUS_FERN, Scatter.Kind.LUMINOUS_GRASS]
var _demo: Demo
var _failures: int


class PhotoSubject:
	var world_bounds: AABB
	var distance: float = INF
	var variant: int


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_demo = Scene.instantiate()
	var output: String = ""
	var selected_biomes: Array[int] = []
	var comparison: bool = false
	var show_hud: bool = true
	var signature_gallery: bool = false
	var intra_only: bool = false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			output = argument.trim_prefix("--capture-dir=")
		if argument.begins_with("--seed="):
			_demo.settings.world_seed = int(argument.trim_prefix("--seed="))
		if argument == "--comparison":
			comparison = true
			show_hud = false
		if argument == "--clean":
			show_hud = false
		if argument == "--signature-gallery":
			signature_gallery = true
		if argument == "--intra-biome-only":
			intra_only = true
			show_hud = false
		if argument.begins_with("--biome="):
			var index: String = argument.trim_prefix("--biome=")
			if not index.is_valid_int() or not int(index) in range(1, Atlas.NAMES.size() + 1):
				printerr("Bioma de teste deve ser um índice entre 1 e %d." % Atlas.NAMES.size())
				quit(1)
				return
			selected_biomes.append(int(index) - 1)
	root.add_child(_demo)
	_demo.world_time.paused = true
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	elif intra_only:
		printerr("Informe --capture-dir com --intra-biome-only.")
		quit(1)
		return
	var atlas: Atlas = _demo.stream.field.climate.atlas
	if atlas == null:
		printerr("A cena não iniciou com a receita regional.")
		quit(1)
		return
	var panel: Demo.Laboratory.RegionalLab = _demo.laboratory.regional_lab
	_check(_demo.ecology.population.catalog.species.size() == 1000, "catálogo regional")
	if not intra_only:
		await _check_world_map(atlas, output)
	var reference: Demo.Manager.Job.Field
	if comparison:
		var original: Demo.Settings = Demo.Settings.from_recipe(_demo.settings.recipe())
		original.regional_version = Atlas.VERSION
		reference = Demo.Manager.Job.Field.new(original, atlas)
	for biome: int in range(Atlas.NAMES.size()):
		if not selected_biomes.is_empty() and biome not in selected_biomes:
			continue
		if intra_only:
			_demo.laboratory.hide()
			await _capture_other_region(atlas, biome, output)
			continue
		var destination: Vector2 = atlas.destinations[biome]
		if not destination.is_finite():
			_check(false, "destino disponível para " + Atlas.NAMES[biome])
			continue
		panel._names.select(biome)
		panel._travel()
		if reference != null:
			var heading: Vector2 = reference.view_heading(destination)
			_demo.explorer.rotation.y = atan2(-heading.x, -heading.y)
		var limit: int = Time.get_ticks_msec() + 14000
		while (not _demo.stream.ready_to_walk(_demo.explorer.position) or _demo.stream.chunks.size() < 23
				or _demo.stream.pending_count() > 6) and Time.get_ticks_msec() < limit:
			await process_frame
		_check(_demo.stream.ready_to_walk(_demo.explorer.position), "colisão em " + Atlas.NAMES[biome])
		_check(_demo.global_flat().distance_to(destination) < 2.0 and atlas.region_at(_demo.global_flat()) == biome,
				"viagem real para " + Atlas.NAMES[biome])
		var chunk: Demo.Manager.Chunk = _demo.stream.chunks.get(_demo.stream.center)
		if chunk == null:
			_check(false, "geometria publicada em " + Atlas.NAMES[biome])
			continue
		limit = Time.get_ticks_msec() + 7000
		while not chunk.pending.is_empty() and Time.get_ticks_msec() < limit:
			await process_frame
		var canopy: int = 0
		var kinds: Dictionary[int, bool] = {}
		var palm: MultiMeshInstance3D
		for batch: int in chunk.nature.batches:
			var kind: int = Scatter.kind_of(batch)
			var node: MultiMeshInstance3D = chunk.nature.batches[batch]
			kinds[kind] = true
			if Scatter.is_canopy(kind):
				canopy += node.multimesh.instance_count
			if kind == Scatter.Kind.PALM and biome == 3:
				_check(node.material_override == _demo.stream.painter.foliage, "palmeira tropical usa folhagem de duas faces")
				palm = node
		if biome == 3:
			_check(Demo.Manager.Scatter.Kind.PALM in kinds, "palmeiras instanciadas pelo streaming tropical")
		if biome == 4:
			_check(Demo.Manager.Scatter.Kind.TITAN in kinds, "árvores monumentais instanciadas pelo streaming")
		if biome == 6:
			_check(Demo.Manager.Scatter.Kind.CONIFER in kinds, "coníferas instanciadas pelo streaming")
		if biome == 10:
			limit = Time.get_ticks_msec() + 60000
			while not _near_has_swamp_trees() and Time.get_ticks_msec() < limit:
				await process_frame
			_check(_near_has_swamp_trees(), "árvores de raízes expostas no pântano")
		if biome == 11:
			var nearby: Dictionary[int, MultiMeshInstance3D] = _visible_luminous()
			limit = Time.get_ticks_msec() + 60000
			while nearby.size() < LUMINOUS_KINDS.size() and Time.get_ticks_msec() < limit:
				await process_frame
				nearby = _visible_luminous()
			for kind: int in LUMINOUS_KINDS:
				_check(nearby.has(kind), "flora luminescente visível no entorno: %d" % kind)
			_check(Demo.Manager.Scatter.Kind.MUSHROOM not in kinds, "cogumelos do bioma têm variante luminescente")
		print("Bioma %02d %s · %.0f,%.0f · solo %.1f m · lotes %d · copas %d · formas %s · associações %d" % [
			biome + 1, Atlas.NAMES[biome], destination.x, destination.y, _demo.stream.field.height(destination.x, destination.y),
			chunk.nature.batches.size(), canopy, str(kinds.keys()),
			_demo.ecology.population.catalog.registry.by_biome.get(biome, []).size()])
		var mineral: PhotoSubject
		if not output.is_empty():
			limit = Time.get_ticks_msec() + 45000
			while _demo.stream.busy() and Time.get_ticks_msec() < limit:
				await process_frame
			_demo.laboratory.visible = show_hud
			await _capture(output.path_join("bioma_%02d.png" % (biome + 1)))
			if palm != null:
				await _capture_palm(palm, output)
			if signature_gallery:
				mineral = await _capture_signature(atlas, biome, output)
		if biome == 11:
			_verify_luminous_coverage(atlas)
			_check(float(_demo.stream._water_material.get_shader_parameter(&"sunlight")) > 0.75,
					"a água recebe luz diurna")
			_check(float(_demo.stream.painter.luminous.get_shader_parameter(&"night_emission")) < 0.25,
					"a emissão é baixa durante o dia")
			_check(float(_demo.stream.painter.grass.get_shader_parameter(&"night_emission")) < 0.25,
					"as gramíneas têm pouca emissão durante o dia")
			_demo.world_time.advance(posmod(23 * 60 - _demo.world_time.minute, 1440))
			_demo._update_atmosphere()
			_check(float(_demo.stream.painter.luminous.get_shader_parameter(&"night_emission")) > 0.65,
					"o céu noturno ativa emissão")
			_check(float(_demo.stream.painter.grass.get_shader_parameter(&"night_emission")) > 0.65,
					"o céu noturno ativa a emissão da grama")
			_check(float(_demo.stream._water_material.get_shader_parameter(&"sunlight")) < 0.35,
					"o céu noturno ativa o brilho da água")
			if not output.is_empty():
				await _capture(output.path_join("bioma_12_noite.png"))
				var featured: MultiMeshInstance3D = _visible_luminous().get(Scatter.Kind.LUMINOUS_MUSHROOM)
				if featured != null:
					await _capture_undergrowth(featured, output.path_join("bioma_12_cogumelos.png"), 0.48)
				var grass: MultiMeshInstance3D = _visible_luminous().get(Scatter.Kind.LUMINOUS_GRASS)
				if grass != null:
					await _capture_undergrowth(grass, output.path_join("bioma_12_grama.png"), 0.29)
				if mineral != null:
					await _capture_subject(mineral, output.path_join("cristais_12_noite.png"))
		if biome == 8:
			var weather: Demo.Atmosphere.Weather = _demo.local_weather
			weather.temperature = -7.0
			weather.rain = 1.0
			_demo._project_weather(true)
			_check(float(_demo._rain._material.get_shader_parameter(&"snow_fraction")) > 0.95, "nevasca usa flocos")
			if not output.is_empty():
				await _capture(output.path_join("bioma_09_nevasca_controlada.png"))
		if biome == 5 and signature_gallery and not output.is_empty():
			await _capture_seasons(output)
		if biome in [3, 9] and signature_gallery and not output.is_empty():
			await _capture_other_region(atlas, biome, output)
	print("Biomas regionais em jogo: %d falhas." % _failures)
	quit(int(_failures > 0))


func _capture_signature(atlas: Atlas, biome: int, output: String) -> PhotoSubject:
	var preferred: int = [1, 2, 0, 2, 0, 1, 2, 3, 1, 3, 0, 0][biome]
	var mineral: PhotoSubject
	var flora: PhotoSubject
	var low: PhotoSubject
	var deadline: int = Time.get_ticks_msec() + 35000
	while true:
		mineral = _find_subject(atlas, biome, [Scatter.Kind.CRYSTAL])
		flora = _find_subject(atlas, biome, [Scatter.Kind.SIGNATURE_MID], preferred)
		low = _find_subject(atlas, biome, [Scatter.Kind.SIGNATURE_GROUND])
		if (mineral != null and flora != null and low != null) or not _demo.stream.busy() or Time.get_ticks_msec() >= deadline:
			break
		await create_timer(0.35).timeout
	_check(mineral != null, "cristal publicado em " + Atlas.NAMES[biome])
	_check(flora != null and low != null, "flora assinatura publicada em " + Atlas.NAMES[biome])
	if mineral != null and flora != null and low != null:
		print("Galeria %02d · cristal %d · flora média %d · flora rasteira %d" % [biome + 1,
				mineral.variant % Scatter.Crystals.RECIPES_PER_BIOME, flora.variant % Scatter.Signature.FORMS_PER_BIOME,
				low.variant % Scatter.Signature.FORMS_PER_BIOME])
	if mineral != null:
		await _capture_subject(mineral, output.path_join("cristais_%02d.png" % (biome + 1)))
	if flora != null:
		await _capture_subject(flora, output.path_join("flora_%02d.png" % (biome + 1)))
	if low != null:
		await _capture_subject(low, output.path_join("rasteira_%02d.png" % (biome + 1)))
	return mineral


func _find_subject(atlas: Atlas, biome: int, kinds: Array[int], form: int = -1) -> PhotoSubject:
	var best: PhotoSubject
	var explorer: Vector3 = _demo.explorer.position
	var trunks := PackedVector2Array()
	for chunk: Demo.Manager.Chunk in _demo.stream.chunks.values():
		for batch: int in chunk.nature.batches:
			var kind: int = Scatter.kind_of(batch)
			if not Scatter.is_canopy(kind) or kind == Scatter.Kind.CACTUS:
				continue
			var tree: MultiMeshInstance3D = chunk.nature.batches[batch]
			for i: int in range(tree.multimesh.visible_instance_count):
				var point: Vector3 = tree.to_global(tree.multimesh.get_instance_transform(i).origin)
				trunks.append(Vector2(point.x, point.z))
	for key: Vector2i in _demo.stream.chunks:
		var chunk: Demo.Manager.Chunk = _demo.stream.chunks[key]
		var origin: Vector2 = Vector2(key) * Demo.Manager.Job.SIZE
		for batch: int in chunk.nature.batches:
			var kind: int = Scatter.kind_of(batch)
			if kind not in kinds:
				continue
			var node: MultiMeshInstance3D = chunk.nature.batches[batch]
			if not node.is_visible_in_tree():
				continue
			var variant: int = Scatter.variant_of(batch)
			var instances: MultiMesh = node.multimesh
			for i: int in range(instances.visible_instance_count):
				var placement: Transform3D = instances.get_instance_transform(i)
				var point: Vector3 = node.to_global(placement.origin)
				var distance: float = explorer.distance_squared_to(point)
				if form >= 0 and variant % Scatter.Signature.FORMS_PER_BIOME != form:
					distance += 2100.0
				if best != null and distance >= best.distance:
					continue
				if atlas.region_at(origin + Vector2(placement.origin.x, placement.origin.z)) != biome:
					continue
				var floor_point := Vector2(point.x, point.z)
				for trunk: Vector2 in trunks:
					if trunk.distance_squared_to(floor_point) < (9.0 if biome in [4, 10] else 3.24):
						distance += 3600.0
						break
				if best != null and distance >= best.distance:
					continue
				best = PhotoSubject.new()
				best.distance = distance
				best.variant = variant
				best.world_bounds = node.global_transform * (placement * instances.mesh.get_aabb())
	return best


func _capture_subject(subject: PhotoSubject, path: String) -> void:
	var bounds: AABB = subject.world_bounds
	var target: Vector3 = bounds.get_center() + Vector3.UP * bounds.size.y * 0.03
	var distance: float = maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z)) * 1.27
	var origin: Vector2 = Vector2(_demo.stream.anchor) * Demo.Manager.Job.SIZE
	var best: Vector3
	var rise: float = INF
	for direction: Vector3 in [Vector3(0.68, 0.50, 0.74), Vector3(-0.68, 0.50, 0.74),
			Vector3(0.68, 0.50, -0.74), Vector3(-0.68, 0.50, -0.74)]:
		var point: Vector3 = target + distance * direction
		var lift: float = 0.0
		for at: float in [0.28, 0.56, 0.80, 1.0]:
			var view_point: Vector3 = target.lerp(point, at)
			var plane: Vector2 = origin + Vector2(view_point.x, view_point.z)
			var ground: float = _demo.stream.field.height(plane.x, plane.y)
			lift = maxf(lift, (ground - view_point.y + 0.22) / at)
		if lift < rise:
			best = point + Vector3.UP * lift
			rise = lift
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = best
	camera.look_at(target)
	camera.near = 0.035
	camera.fov = 53.0
	camera.make_current()
	await _capture(path)
	_demo.explorer.camera.make_current()
	camera.queue_free()


func _capture_seasons(output: String) -> void:
	var original: float = _demo.local_weather.annual
	for index: int in range(4):
		_demo.local_weather.annual = [0.10, 0.38, 0.65, 0.89][index]
		_demo._project_weather(true)
		await _capture(output.path_join("temperada_estacao_%d.png" % (index + 1)))
	_demo.local_weather.annual = original
	_demo._project_weather(true)


func _capture_other_region(atlas: Atlas, biome: int, output: String) -> void:
	var destination: Vector2 = atlas.destinations[biome]
	var secondary: Vector2 = destination
	for distance: float in [1350.0, 850.0, 500.0]:
		for direction: Vector2 in [Vector2.RIGHT, Vector2.UP, Vector2.LEFT, Vector2.DOWN]:
			var point: Vector2 = destination + direction * distance
			if atlas.region_at(point) == biome and _demo.stream.field.height(point.x, point.y) > 0.0 \
					and not _demo.stream.field.geography.oceanward(point):
				secondary = point
				break
		if secondary != destination:
			break
	if secondary == destination:
		return
	_demo.locate_geography(secondary)
	await process_frame
	var key := Vector2i((secondary / Demo.Manager.Job.SIZE).floor())
	var deadline: int = Time.get_ticks_msec() + 50000
	while (_demo.stream.center != key or not _demo.stream.ready_to_walk(_demo.explorer.position)
			or _demo.stream.busy()) and Time.get_ticks_msec() < deadline:
		await process_frame
	var ready: bool = _demo.stream.center == key and _demo.stream.ready_to_walk(_demo.explorer.position)
	_check(ready, "segunda região publicada em " + Atlas.NAMES[biome])
	if not ready:
		return
	_demo.explorer.camera.rotation.x = deg_to_rad(-9.0)
	await _capture(output.path_join("bioma_%02d_outra_regiao.png" % (biome + 1)))
	_demo.explorer.camera.rotation.x = 0.0


func _visible_luminous() -> Dictionary[int, MultiMeshInstance3D]:
	var result: Dictionary[int, MultiMeshInstance3D] = {}
	for key: Vector2i in _demo.stream.chunks:
		if (key - _demo.stream.center).length_squared() > 9:
			continue
		var chunk: Demo.Manager.Chunk = _demo.stream.chunks[key]
		for batch: int in chunk.nature.batches:
			var kind: int = Scatter.kind_of(batch)
			var node: MultiMeshInstance3D = chunk.nature.batches[batch]
			var material: ShaderMaterial = _demo.stream.painter.grass if kind == Scatter.Kind.LUMINOUS_GRASS else _demo.stream.painter.luminous
			if kind in LUMINOUS_KINDS and node.is_visible_in_tree() and node.material_override == material:
				result[kind] = node
	return result


func _verify_luminous_coverage(atlas: Atlas) -> void:
	var grass: int = 0
	var ordinary: int = 0
	var water: int = 0
	for key: Vector2i in _demo.stream.chunks:
		if (key - _demo.stream.center).length_squared() > 4:
			continue
		var chunk: Demo.Manager.Chunk = _demo.stream.chunks[key]
		var origin: Vector2 = Vector2(key) * Demo.Manager.Job.SIZE
		if chunk.water != null:
			var glow: Variant = chunk.water.get_instance_shader_parameter(&"biome_water_glow")
			water += int(glow is Vector4 and glow.length_squared() > 0.0)
		for batch: int in chunk.nature.batches:
			var kind: int = Scatter.kind_of(batch)
			if kind not in [Scatter.Kind.GRASS, Scatter.Kind.LUMINOUS_GRASS, Scatter.Kind.DRY]:
				continue
			if kind == Scatter.Kind.DRY and Scatter.variant_of(batch) != 1:
				continue
			var instances: MultiMesh = chunk.nature.batches[batch].multimesh
			for i: int in range(instances.instance_count):
				var point: Vector3 = instances.get_instance_transform(i).origin
				if atlas.region_at(origin + Vector2(point.x, point.z)) == 11:
					grass += 1
					ordinary += int(kind != Scatter.Kind.LUMINOUS_GRASS)
	_check(grass > 0 and ordinary == 0, "todos os %d tufos no bioma são bioluminescentes (%d comuns)" % [grass, ordinary])
	if _demo.settings.world_seed == -1252060816:
		_check(water > 0, "o lago da seed de referência recebe máscara de bioluminescência")
	print("Bioluminescência · %d tufos · %d tufos comuns · %d chunks de água com brilho" % [grass, ordinary, water])


func _near_has_swamp_trees() -> bool:
	for key: Vector2i in _demo.stream.chunks:
		if (key - _demo.stream.center).length_squared() > 4:
			continue
		var chunk: Demo.Manager.Chunk = _demo.stream.chunks[key]
		for batch: int in chunk.nature.batches:
			if Scatter.kind_of(batch) == Scatter.Kind.SWAMP_TREE:
				return true
	return false


func _capture_palm(node: MultiMeshInstance3D, output: String) -> void:
	var instance: Transform3D = node.multimesh.get_instance_transform(0)
	var bounds: AABB = node.multimesh.mesh.get_aabb()
	var target: Vector3 = node.to_global(instance * Vector3(bounds.get_center().x, bounds.end.y * 0.89, bounds.get_center().z))
	var camera := Camera3D.new()
	var original: Camera3D = root.get_camera_3d()
	root.add_child(camera)
	camera.position = node.to_global(instance.origin) + Vector3(4.4, 1.7, 5.8)
	camera.look_at(target)
	camera.make_current()
	var material: Material = node.material_override
	node.material_override = _demo.stream.painter.solid
	await _capture(output.path_join("copa_palmeira_uma_face.png"))
	node.material_override = material
	await _capture(output.path_join("copa_palmeira_duas_faces.png"))
	original.make_current()
	camera.queue_free()


func _capture_undergrowth(node: MultiMeshInstance3D, path: String, height: float) -> void:
	var target: Vector3 = node.to_global(node.multimesh.get_instance_transform(0).origin) + Vector3.UP * height
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = target + Vector3(1.35, 0.65, 2.15)
	camera.look_at(target)
	camera.make_current()
	await _capture(path)
	_demo.explorer.camera.make_current()
	camera.queue_free()


func _check_world_map(atlas: Atlas, output: String) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_M
	key.pressed = true
	root.push_input(key, true)
	var overlay: Demo.TravelMap = _demo._travel_map
	var deadline: int = Time.get_ticks_msec() + 7000
	while overlay._map.texture == null and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(overlay.visible and overlay._biome_key.is_visible_in_tree()
			and overlay._biome_key.get_child_count() == Atlas.NAMES.size(), "mapa M exibe legenda regional")
	if overlay._map.texture != null:
		var image: Image = overlay._map.texture.get_image()
		for id: int in range(Atlas.NAMES.size()):
			var uv: Vector2 = (atlas.destinations[id] / atlas.geography.half_extent + Vector2.ONE) * 0.5
			var pixel := Vector2i((uv * Vector2(image.get_size())).floor())
			_check(image.get_pixelv(pixel).to_html(false) == Atlas.COLORS[id].to_html(false),
					"cor do destino " + Atlas.NAMES[id] + " no mapa M")
		if not output.is_empty():
			while not _demo.stream.ready_to_walk(_demo.explorer.position) and Time.get_ticks_msec() < deadline:
				await process_frame
			await _capture(output.path_join("mapa_biomas.png"))
	else:
		_check(false, "mapa M publica a textura regional")
	root.push_input(key, true)
	_check(not overlay.visible, "atalho M fecha o mapa regional")
	if overlay._map.texture != null:
		root.push_input(key, true)
		await process_frame
		var destination: Vector2 = atlas.destinations[0]
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = overlay._map.get_global_transform_with_canvas() * overlay._map._project(destination)
		root.push_input(click, true)
		_check(not overlay.visible and _demo.global_flat().distance_to(destination) < 1.0,
				"mapa regional teleporta para a coordenada selecionada")


func _capture(path: String) -> void:
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(path) == OK, "gravação de " + path)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr(message)
