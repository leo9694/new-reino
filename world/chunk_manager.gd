extends Node3D

const Hydrology = preload("res://procedural/hydrology/hydrology_manager.gd")
const WaterMaterial = preload("res://rendering/water_material.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")
const Painter = preload("res://rendering/painter_renderer.gd")
const Look = preload("res://core/configuration/painter_settings.gd")
const Shadows = preload("res://rendering/world_shadows.gd")
const Art = preload("res://core/configuration/art_settings.gd")
const GroundMaterial = preload("res://rendering/ground_material.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const NatureLibrary = preload("res://rendering/nature_library.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Job = preload("res://world/chunk_job.gd")
const Chunk = preload("res://world/terrain_chunk.gd")
const FloraSoil = preload("res://procedural/flora/soil_resources.gd")
const Aquatic = Job.Aquatic

const BUDGET_USEC: int = 1800
const NATURE_SLICE_USEC: int = 400
const COLLISION_RADIUS: int = 1
const MAX_RADIUS: int = 4

var field: Field
var hydrology := Hydrology.new()
var anchor := Vector2i.ZERO
var center := Vector2i.ZERO
var chunks: Dictionary[Vector2i, Chunk] = {}
var queue: Array[Vector2i] = []
var last_build_ms: float
var max_slice_ms: float
var max_stream_ms: float
var completed: int
var options := Options.new()
var art := Art.new()
var painter := Painter.new()
var look := Look.new()
var shadow_renderer := Shadows.new()
var edges: bool = false
var _line_material: StandardMaterial3D
var _last_view := Vector3(INF, 0, INF)
var _view: Vector3
var _visuals_dirty: bool = true
var build_total_ms: float
var radius: int = Options.DEFAULT_RADIUS:
	set(value):
		radius = clampi(value, 1, MAX_RADIUS)
		_dirty = true

var _nature := NatureLibrary.new()
var _flora: Scatter
var _heading := Vector2i.ZERO
var _topology: PackedInt32Array
var _material: StandardMaterial3D
var _water_material: ShaderMaterial
var _water_look := Vector3(-1.0, -1.0, -1.0)
var _lake_clock: int = -1
var _floating_check_at: int
var _water_flags := Vector3i(-1, -1, -1)
var external_hydro_clock: bool
var _job: Job
var _job_key: Vector2i
var _amplitude: float
var _dirty: bool = true
var flora_preview_day: int = -1
var _experiment_flora: Dictionary[Vector2i, PackedVector4Array] = {}
var _world_flora: Dictionary[Vector2i, PackedVector4Array] = {}
var _flora_preview_regions: Dictionary[Vector2i, Dictionary] = {}
var _flora_preview_targets: Dictionary[Vector2i, bool] = {}
var _flora_chunk_revisions: Dictionary[Vector2i, int] = {}
var _flora_preview_revision: int
var _flora_preview_density: Vector4


func _ready() -> void:
	_topology = Grid.create_indices(Job.CELLS)
	if DisplayServer.get_name() != "headless":
		painter.bank.start()
	_material = GroundMaterial.create()
	_water_material = WaterMaterial.create()
	_line_material = StandardMaterial3D.new()
	_line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_material.albedo_color = Color("#fff290")


func configure(settings: Settings, retain_hydrology: bool = false) -> void:
	flora_preview_day = -1
	_experiment_flora.clear()
	_world_flora.clear()
	_flora_preview_regions.clear()
	_flora_preview_targets.clear()
	_flora_chunk_revisions.clear()
	for chunk: Chunk in chunks.values():
		remove_child(chunk)
		chunk.queue_free()
	chunks.clear()
	queue.clear()
	_job = null
	field = Field.new(settings)
	if not retain_hydrology:
		hydrology.configure(settings)
	_nature.configure_art(art)
	_flora = Scatter.new(settings.world_seed, settings.tree_scale_variation, settings.plant_clustering)
	_amplitude = settings.amplitude
	completed = 0
	last_build_ms = 0.0
	build_total_ms = 0.0
	max_slice_ms = 0.0
	max_stream_ms = 0.0
	_dirty = true


func logical_key(local: Vector3) -> Vector2i:
	return anchor + Vector2i(floori(local.x / Job.SIZE), floori(local.z / Job.SIZE))


func origin_of(key: Vector2i) -> Vector2:
	return Vector2(key - anchor) * Job.SIZE


func set_anchor(next: Vector2i) -> void:
	anchor = next
	_water_material.set_shader_parameter(&"world_offset", Vector2(anchor) * Job.SIZE)
	_visuals_dirty = true
	for key: Vector2i in chunks:
		_place(chunks[key], key)


func ready_to_walk(local: Vector3) -> bool:
	var point: Vector2 = Vector2(local.x, local.z) + Vector2(anchor) * Job.SIZE
	if not field.geography.contains(point):
		return false
	var chunk: Chunk = chunks.get(logical_key(local))
	return chunk != null and chunk.ground != null


func _exit_tree() -> void:
	painter.bank.close()
	hydrology.close()


func stream(local: Vector3, direction: Vector3, delta: float = 0.0) -> void:
	if external_hydro_clock:
		hydrology.poll()
	else:
		hydrology.update(delta)
	_sync_water_material()
	painter.poll_materials()
	var frame_start: int = Time.get_ticks_usec()
	_view = local
	var current: Vector2i = logical_key(local)
	var heading := Vector2i(roundi(direction.x), roundi(direction.z))
	if _dirty or current != center or heading != _heading:
		center = current
		_heading = heading
		_replan()
		_dirty = false
	var started: int = Time.get_ticks_usec()
	var building: bool = _job != null or not queue.is_empty()
	_grow_pending(started + (NATURE_SLICE_USEC if building else BUDGET_USEC))
	if building and Time.get_ticks_usec() < started + BUDGET_USEC:
		_build_slice(started + BUDGET_USEC)
	if not _flora_preview_targets.is_empty():
		_process_flora_preview(Time.get_ticks_usec() + 900)
	if _visuals_dirty or _view.distance_squared_to(_last_view) > 64.0:
		_refresh_visuals()
	max_stream_ms = maxf(max_stream_ms, (Time.get_ticks_usec() - frame_start) / 1000.0)


static func distance(a: Vector2i, b: Vector2i) -> int:
	var delta: Vector2i = (a - b).abs()
	return maxi(delta.x, delta.y)


func _replan() -> void:
	for key: Vector2i in chunks.keys():
		var steps: int = distance(key, center)
		var chunk: Chunk = chunks[key]
		if steps > radius + 1:
			chunks.erase(key)
			remove_child(chunk)
			chunk.queue_free()
		else:
			if chunk.visible != (steps <= radius):
				_visuals_dirty = true
			chunk.visible = steps <= radius
			chunk.show_edge(edges and chunk.visible, _line_material)
			chunk.set_collision(steps <= COLLISION_RADIUS)
	if _job != null and distance(_job_key, center) > radius:
		_job = null
	queue.clear()
	for z: int in range(-radius, radius + 1):
		for x: int in range(-radius, radius + 1):
			var key: Vector2i = center + Vector2i(x, z)
			if field.geography.contains_chunk(key) and not chunks.has(key) and (_job == null or key != _job_key):
				queue.append(key)
	queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _priority(a) < _priority(b))
	if _job != null and not queue.is_empty() and _priority(queue[0]) < _priority(_job_key) - 16:
		_job = null
		_replan()


func _priority(key: Vector2i) -> int:
	var offset: Vector2i = key - center
	return distance(key, center) * 32 + offset.length_squared() * 4 - (offset.x * _heading.x + offset.y * _heading.y) * 3


func _build_slice(deadline: int) -> void:
	var started: int = Time.get_ticks_usec()
	if _job == null:
		if queue.is_empty():
			return
		_job_key = queue[0]
		var patch: Riverbed = hydrology.patch_for_chunk(_job_key)
		if patch == null:
			return
		queue.pop_front()
		var water: Riverbed = patch if patch.has_water(_job_key) else null
		_job = Job.new(field, _job_key, _topology, _amplitude, _flora, art, water)
	var finished: bool = _job.advance(deadline)
	if finished:
		var chunk := Chunk.new()
		_place(chunk, _job_key)
		chunk.publish(_job, painter.ground if look.enabled else _material, shadow_renderer.contacts, _water_material)
		if chunk.water != null:
			chunk.water.visible = hydrology.visible
		chunk.show_edge(edges, _line_material)
		chunk.apply_shadows(options, _chunk_gap(chunk))
		chunk.set_collision(distance(_job_key, center) <= COLLISION_RADIUS)
		chunks[_job_key] = chunk
		add_child(chunk)
		if _flora_preview_regions.has(_job_key):
			_flora_preview_targets[_job_key] = true
	var took: int = Time.get_ticks_usec() - started
	_job.work_usec += took
	max_slice_ms = maxf(max_slice_ms, took / 1000.0)
	if finished:
		last_build_ms = _job.work_usec / 1000.0
		build_total_ms += last_build_ms
		completed += 1
		_job = null


func camera_water_depth(position: Vector3) -> float:
	if not hydrology.visible:
		return 0.0
	var chunk: Chunk = chunks.get(logical_key(position))
	if position.y < Field.Geography.SEA_LEVEL and chunk != null:
		var flat := Vector2(position.x - chunk.position.x, position.z - chunk.position.z)
		var ground: float = chunk.surface_height(flat)
		if ground < Field.Geography.SEA_LEVEL and position.y >= ground - 0.07:
			return Field.Geography.SEA_LEVEL - position.y
	if chunk == null or chunk.water_volume == null:
		return 0.0
	var local: Vector3 = position - chunk.position
	var box: AABB = chunk.water.get_aabb().grow(0.10)
	if local.y > box.end.y or not Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z)).has_point(Vector2(local.x, local.z)):
		return 0.0
	return chunk.water_volume.depth_at(local, snappedf(hydrology.runoff, 0.001), hydrology.groundwater, hydrology.effective_evaporation())


func set_camera_submerged(submerged: bool) -> void:
	_water_material.set_shader_parameter(&"camera_submerged", submerged)


func aquatic_at(point: Vector2, temperature: float = INF) -> Aquatic.Sample:
	var key := Vector2i((point / Job.SIZE).floor())
	var chunk: Chunk = chunks.get(key)
	if chunk == null:
		return null
	var local: Vector2 = point - Vector2(key) * Job.SIZE
	var floor_height: float = chunk.surface_height(local)
	var depth: float = camera_water_depth(Vector3(chunk.position.x + local.x, floor_height + 0.015, chunk.position.z + local.y))
	var region: int = field.climate.atlas.region_at(point) if field.climate.atlas != null else int(field.climate.desert_weight(point.x, point.y) > 0.5)
	var river: Riverbed.Surface = chunk.flora_water.river_at(point.x, point.y) if chunk.flora_water != null else null
	var lake: Riverbed.Surface = chunk.flora_water.lake_at(point.x, point.y, floor_height) if chunk.flora_water != null and depth > 0.035 else null
	var ice: float = lake.lake.ice_cover if lake != null and lake.lake != null and lake.lake_footprint > 0.0 else 0.0
	var flow: float = smoothstep(0.01, 1.2, river.discharge) if river != null and river.margin > 0.0 else 0.0
	var marine: bool = floor_height < Field.Geography.SEA_LEVEL
	var slope: float = absf(chunk.surface_height(local + Vector2.RIGHT) - floor_height)
	var shelf: float = smoothstep(0.0, 20.0, depth) if marine else 0.0
	if not is_finite(temperature):
		temperature = field.climate.sample(point.x, point.y, floor_height, 1.0).temperature * 30.0
	var sample: Aquatic.Sample = Aquatic.sample(region, depth, slope, lake != null and lake.lake_footprint > 0.0, marine, shelf,
			flow, temperature, field.climate.humidity(point.x, point.y), ice)
	if field.climate.atlas != null:
		sample.tint = Aquatic.blended_tint(field.climate.atlas.influences_at(point), shelf, sample.tint)
	return sample


func nearest_aquatic_site(from: Vector2) -> Vector2:
	var best := Vector2.INF
	var proximity: float = INF
	for key: Vector2i in chunks:
		var chunk: Chunk = chunks[key]
		if not chunk.visible:
			continue
		var origin: Vector2 = Vector2(key) * Job.SIZE
		for z: int in range(4, Job.SIZE, 8):
			for x: int in range(4, Job.SIZE, 8):
				var point: Vector2 = origin + Vector2(x, z)
				var distance_m: float = from.distance_squared_to(point)
				if distance_m >= proximity:
					continue
				var height: float = chunk.surface_height(Vector2(x, z))
				if height >= Field.Geography.SEA_LEVEL and chunk.water_volume == null:
					continue
				var depth: float = camera_water_depth(chunk.position + Vector3(x, height + 0.015, z))
				if depth > 1.16:
					best = point
					proximity = distance_m
	return best


func shade_water(daylight: float, ice: float = 0.0) -> void:
	_water_material.set_shader_parameter(&"regional_ice", ice)
	_water_material.set_shader_parameter(&"sunlight", daylight)


func weather_ripples(amount: float) -> void:
	_water_material.set_shader_parameter(&"rain_ripples", amount)


func _sync_water_material() -> void:
	if _lake_clock != hydrology.lake_epoch:
		_lake_clock = hydrology.lake_epoch
		for chunk: Chunk in chunks.values():
			chunk.update_lakes()
	var weather := Vector3(snappedf(hydrology.runoff, 0.001), hydrology.effective_evaporation(), hydrology.groundwater)
	if weather != _water_look:
		_water_look = weather
		_water_material.set_shader_parameter(&"weather", weather.x)
		_water_material.set_shader_parameter(&"losses", weather.y)
		_water_material.set_shader_parameter(&"groundwater", weather.z)
	var now: int = Time.get_ticks_msec()
	if field != null and field.uses_regional_landforms and now >= _floating_check_at:
		_floating_check_at = now + 400
		for y: int in range(-1, 2):
			for x: int in range(-1, 2):
				var neighbor: Chunk = chunks.get(center + Vector2i(x, y))
				if neighbor != null and neighbor.visible:
					neighbor.float_leaves(weather.x, weather.z, weather.y)
	var flags := Vector3i(int(hydrology.visible), int(hydrology.falls_visible), int(not hydrology.compare_material))
	if flags != _water_flags:
		_water_flags = flags
		for chunk: Chunk in chunks.values():
			if chunk.water != null:
				chunk.water.visible = hydrology.visible
		_water_material.set_shader_parameter(&"show_water", hydrology.visible)
		_water_material.set_shader_parameter(&"show_falls", hydrology.falls_visible)
		_water_material.set_shader_parameter(&"painted", not hydrology.compare_material)


func _place(chunk: Chunk, key: Vector2i) -> void:
	var origin: Vector2 = origin_of(key)
	chunk.position = Vector3(origin.x, 0, origin.y)


func _grow_pending(deadline: int) -> void:
	if Time.get_ticks_usec() >= deadline:
		return
	var best: Chunk
	var best_priority: int = 10000
	for key: Vector2i in chunks:
		var chunk: Chunk = chunks[key]
		if chunk.visible and not chunk.pending.is_empty():
			var priority: int = _priority(key)
			if priority < best_priority:
				best = chunk
				best_priority = priority
	if best == null:
		return
	var gap: float = _chunk_gap(best)
	while not best.pending.is_empty() and Time.get_ticks_usec() < deadline:
		var batch: int = best.grow(_nature, options, gap)
		best.nature.apply_batch_material(batch, painter, look.enabled)


func graphics_changed() -> void:
	painter.apply(look, options.profile)
	shadow_renderer.apply_contacts(options)
	radius = options.radius
	_visuals_dirty = true
	var density := Vector4(options.trees, options.shrubs, options.flowers, options.grass)
	if not density.is_equal_approx(_flora_preview_density):
		_flora_preview_density = density
		_flora_preview_revision += 1
		for key: Vector2i in _flora_preview_regions:
			_flora_chunk_revisions[key] = _flora_preview_revision
			_flora_preview_targets[key] = true


func set_flora_preview(cells: Dictionary[Vector2i, PackedVector4Array], day: int) -> void:
	flora_preview_day = day
	_experiment_flora = cells
	_queue_flora_view()


func set_world_flora(cells: Dictionary[Vector2i, PackedVector4Array]) -> void:
	if cells == _world_flora:
		return
	_world_flora = cells
	_queue_flora_view()


func _queue_flora_view() -> void:
	var regions: Dictionary[Vector2i, Dictionary] = {}
	var ratio: float = Job.SIZE / FloraSoil.CELL_METERS
	var cells: Dictionary[Vector2i, PackedVector4Array] = _world_flora.duplicate()
	cells.merge(_experiment_flora, true)
	for cell: Vector2i in cells:
		var key := Vector2i((Vector2(cell) / ratio).floor())
		if not regions.has(key):
			var region: Dictionary[Vector2i, PackedVector4Array] = {}
			regions[key] = region
		regions[key][cell] = cells[cell]
	_flora_preview_revision += 1
	for key: Vector2i in regions:
		if regions[key] != _flora_preview_regions.get(key, {}):
			_flora_chunk_revisions[key] = _flora_preview_revision
			_flora_preview_targets[key] = true
	for key: Vector2i in _flora_preview_regions:
		if not regions.has(key):
			if chunks.has(key):
				_flora_chunk_revisions[key] = _flora_preview_revision
				_flora_preview_targets[key] = true
			else:
				_flora_chunk_revisions.erase(key)
				_flora_preview_targets.erase(key)
	_flora_preview_regions = regions


func sample_ecology(key: Vector2i) -> FloraSoil:
	var point: Vector2 = FloraSoil.center(key)
	if not ecological_cell_available(key):
		return null
	var chunk_key := Vector2i((point / Job.SIZE).floor())
	var chunk: Chunk = chunks.get(chunk_key)
	if chunk == null:
		if distance(chunk_key, center) <= radius:
			return null
		var patch: Riverbed = hydrology.patch_for_chunk(chunk_key)
		return FloraSoil.sample(field, key, patch) if patch != null else null
	var soil: FloraSoil = FloraSoil.sample(field, key, chunk.flora_water)
	refresh_flora_water(key, soil)
	return soil


func ecological_cell_available(key: Vector2i) -> bool:
	var point: Vector2 = FloraSoil.center(key)
	return field.geography.contains(point) and (not field.geography.oceanward(point) or (field.uses_regional_landforms
			and field.height(point.x, point.y) >= Field.Geography.SEA_LEVEL - 22.0))


func refresh_flora_water(key: Vector2i, soil: FloraSoil) -> void:
	var center_point: Vector2 = FloraSoil.center(key)
	var chunk_key := Vector2i((center_point / Job.SIZE).floor())
	var chunk: Chunk = chunks.get(chunk_key)
	if field.climate.atlas != null and soil.biome_weights.is_empty():
		soil.biome_weights = field.climate.atlas.influences_at(center_point)
	if chunk == null:
		return
	var point: Vector2 = center_point - Vector2(chunk_key) * Job.SIZE
	var floor_height: float = chunk.surface_height(point)
	var fresh: float = chunk.water_volume.depth_at(Vector3(point.x, floor_height + 0.015, point.y),
			hydrology.runoff, hydrology.groundwater, hydrology.effective_evaporation()) if chunk.water_volume != null else 0.0
	soil.depth_m = maxf(0.0, maxf(Field.Geography.SEA_LEVEL - floor_height, fresh))
	soil.inundated = soil.depth_m > 0.035


func supply_lake_bank(key: Vector2i, soil: FloraSoil, days: int) -> float:
	if soil.inundated or soil.bank_influence <= 0.05:
		return 0.0
	var point: Vector2 = FloraSoil.center(key)
	var chunk_key := Vector2i((point / Job.SIZE).floor())
	var chunk: Chunk = chunks.get(chunk_key)
	if chunk == null or chunk.flora_water == null:
		return 0.0
	var region: Hydrology.Region = hydrology.cache.touch(Hydrology.Watershed.key_at(point))
	if region == null:
		return 0.0
	var shore: Riverbed.Surface = chunk.flora_water.lake_at(point.x, point.y, soil.altitude)
	if shore == null or not region.lakes.has(shore.lake) or shore.lake_footprint < -1.5:
		return 0.0
	var lake: Hydrology.Depressions.Lake = shore.lake
	var above_water: float = soil.altitude - (lake.level - lake.level_drop())
	var proximity: float = 1.0 - smoothstep(0.25, 2.4, above_water)
	var requested: float = minf(soil.bank_influence * 0.26 * days * proximity,
			maxf(0.0, soil.bucket.profile.field_capacity.y - soil.bucket.liquid.y))
	const VOLUME_PER_MM: float = FloraSoil.CELL_METERS * FloraSoil.CELL_METERS / 1000.0
	var supplied: float = lake.draw_capillary(requested * VOLUME_PER_MM) / VOLUME_PER_MM
	if supplied > 0.0:
		region.lake_revision += 1
		hydrology.lake_epoch += 1
	return supplied


func recruit_height(point: Vector2, aquatic_form: int = -1) -> float:
	var key := Vector2i((point / Job.SIZE).floor())
	var chunk: Chunk = chunks.get(key)
	if chunk == null or not chunk.visible:
		return NAN
	var local: Vector2 = point - Vector2(key) * Job.SIZE
	var height: float = chunk.surface_height(local)
	if aquatic_form >= 0:
		var depth: float = camera_water_depth(Vector3(chunk.position.x + local.x, height + 0.018, chunk.position.z + local.y))
		if depth < 0.13:
			return NAN
		return height + depth if aquatic_form == Aquatic.Form.FLOATING else height
	if height < Field.Geography.SEA_LEVEL:
		return NAN
	var slope: float = maxf(absf(chunk.surface_height(local + Vector2.RIGHT) - height),
			absf(chunk.surface_height(local + Vector2.DOWN) - height))
	if slope > 0.45 or field.trail(point.x, point.y, slope * 0.50, field.climate.desert_weight(point.x, point.y)) > 0.47:
		return NAN
	if chunk.water_volume != null and chunk.water_volume.flooded_at(local):
		return NAN
	return height


func _process_flora_preview(deadline: int) -> void:
	var ratio: int = roundi(Job.SIZE / FloraSoil.CELL_METERS)
	for key: Vector2i in _flora_preview_targets.keys():
		if Time.get_ticks_usec() >= deadline:
			break
		var chunk: Chunk = chunks.get(key)
		var active: bool = _flora_preview_regions.has(key)
		if chunk == null:
			if not active:
				_flora_preview_targets.erase(key)
				_flora_chunk_revisions.erase(key)
			continue
		if not chunk.pending.is_empty():
			continue
		var cells: Dictionary[Vector2i, PackedVector4Array] = {}
		if active:
			cells = _flora_preview_regions[key]
		var revision: int = _flora_chunk_revisions[key]
		if chunk.contacts != null and chunk.nature._preview_revision != revision:
			chunk.contacts.set_instance_shader_parameter(&"flora_preview_bounds", _flora_contact_bounds(cells, key * ratio))
		if chunk.nature.preview_step(cells, key * ratio, options, _nature, _chunk_gap(chunk),
				revision, deadline):
			_flora_preview_targets.erase(key)
			if not active:
				_flora_chunk_revisions.erase(key)


static func _flora_contact_bounds(cells: Dictionary[Vector2i, PackedVector4Array], origin: Vector2i) -> Vector4:
	if cells.is_empty():
		return Vector4.ZERO
	var first := Vector2i(100, 100)
	var past := Vector2i.ZERO
	for cell: Vector2i in cells:
		var slot: Vector2i = cell - origin
		first = first.min(slot)
		past = past.max(slot + Vector2i.ONE)
	return Vector4(first.x, first.y, past.x, past.y) * FloraSoil.CELL_METERS


func update_painter() -> void:
	painter.apply(look, options.profile)
	for chunk: Chunk in chunks.values():
		chunk.terrain.material_override = painter.ground if look.enabled else _material
		chunk.nature.apply_materials(painter, look.enabled)


func busy() -> bool:
	if _job != null or not queue.is_empty():
		return true
	for chunk: Chunk in chunks.values():
		if chunk.visible and not chunk.pending.is_empty():
			return true
	return false


func pending_count() -> int:
	return queue.size() + int(_job != null)


func active_keys() -> Array[Vector2i]:
	var keys: Array[Vector2i] = []
	for key: Vector2i in chunks:
		if chunks[key].visible:
			keys.append(key)
	return keys


func active_instances() -> int:
	var count: int = 0
	for chunk: Chunk in chunks.values():
		if chunk.visible:
			count += chunk.nature.count_active()
	return count


func set_edges(visible: bool) -> void:
	edges = visible
	for chunk: Chunk in chunks.values():
		chunk.show_edge(edges and chunk.visible, _line_material)


func _refresh_visuals() -> void:
	_last_view = _view
	_visuals_dirty = false
	for chunk: Chunk in chunks.values():
		if chunk.visible:
			_apply_chunk_options(chunk)
			chunk.apply_shadows(options, _chunk_gap(chunk))


func _apply_chunk_options(chunk: Chunk) -> void:
	chunk.nature.apply(_nature, options, _chunk_gap(chunk))


func _chunk_gap(chunk: Chunk) -> float:
	var relative: Vector3 = chunk.position + Vector3(Job.SIZE * 0.5, 0, Job.SIZE * 0.5) - _view
	return Vector2(relative.x, relative.z).length()
