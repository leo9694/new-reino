extends Node3D

const Shadows = preload("res://rendering/world_shadows.gd")
const Art = preload("res://core/configuration/art_settings.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Style = preload("res://rendering/world_palette.gd")
const Explorer = preload("res://controllers/explorer.gd")
const Manager = preload("res://world/chunk_manager.gd")
const Job = preload("res://world/chunk_job.gd")
const Laboratory = preload("res://debug/world_laboratory.gd")
const Climate = preload("res://procedural/biomes/climate.gd")
const DistantLandscape = preload("res://rendering/distant_landscape.gd")
const PaintedSky = preload("res://rendering/painted_sky.gd")
const Genome = preload("res://procedural/flora/plant_genome.gd")
const FloraSoil = preload("res://procedural/flora/soil_resources.gd")
const Botanical = preload("res://rendering/botanical_cache.gd")
const Appearance = preload("res://procedural/flora/plant_appearance.gd")
const Graphics = preload("res://core/configuration/visual_settings.gd")
const FloraOutline = preload("res://rendering/flora_outline.gdshader")
const TimeEngine = preload("res://core/time/world_time.gd")
const Ecology = preload("res://procedural/flora/world_ecology.gd")
const LivingView = preload("res://rendering/living_flora_view.gd")
const Store = preload("res://core/configuration/world_store.gd")
const Ocean = preload("res://rendering/painted_ocean.gd")
const Scheduler = preload("res://core/time/simulation_scheduler.gd")
const FrameHistory = preload("res://core/time/frame_history.gd")
const FieldGeography = preload("res://procedural/terrain/world_geography.gd")
const TravelMap = preload("res://debug/travel_map.gd")
const MiniMap = preload("res://debug/exploration_minimap.gd")
const Atmosphere = preload("res://procedural/biomes/climate_grid.gd")
const ClimateLab = preload("res://debug/climate_laboratory.gd")
const Phenology = preload("res://procedural/flora/plant_phenology.gd")
const Rain = preload("res://rendering/painterly_rain.gd")

const REBASE_METERS: float = 1024.0
const FLIGHT_CEILING: float = 1500.0

@onready var explorer: Explorer = $Explorer
@onready var stream: Manager = $Chunks

var settings := Settings.new()
var world_time := TimeEngine.new()
var climate_grid: Atmosphere
var local_weather: Atmosphere.Weather
var _preview_scenario: ClimateLab.Scenario = ClimateLab.Scenario.NATURAL
var _preview_weather: Atmosphere.Weather
var _weather_minute: int = -1
var _weather_point := Vector2.INF
var _rain := Rain.new()
var _cloud_cover: float = 0.36
var _weather_wind := Vector2.ZERO
var _wetness: float
var ecology: Ecology
var scheduler := Scheduler.new()
var frame_history := FrameHistory.new()
var clock_usec: int
var _living_flora := LivingView.new()
var _ecology_refresh: float
var _soil_tint := Vector4.ZERO
var _soil_tint_target := Vector4.ZERO
var world_store: Store
var _runtime: Dictionary = {}
var _clock_key: String
var _sun_refresh: float
var _save_clock_in: float = 30.0
var laboratory: Laboratory
var _travel_map := TravelMap.new()
var _minimap := MiniMap.new()
var _map_mouse_mode: Input.MouseMode
var waiting: bool = true
var _distant_landscape := DistantLandscape.new()
var _ocean := Ocean.new()
var painted_sky := PaintedSky.new()
var _water_environment: Environment
var _air_background: Color
var _submerged: bool
var _water_sample_at: int
var _pending_dive := Vector2.INF
var _flora_specimen: MeshInstance3D
var _flora_point: Vector2
var _flora_altitude: float
var botanical := Botanical.new()
var _marked_plant: Genome
var _flora_material: ShaderMaterial
var _flora_tier: int
var _flora_texture_ready: bool
var _standing_eye: float


func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--benchmark") or OS.get_cmdline_user_args().has("--regional"):
		settings.regional_version = Seed.REGIONAL_LANDSCAPE_VERSION
	_standing_eye = explorer.camera.position.y
	Explorer.register_controls()
	Style.atmosphere($Environment.environment, $Sun)
	add_child(_distant_landscape)
	add_child(_ocean)
	add_child(painted_sky)
	add_child(_rain)
	add_child(_living_flora)
	laboratory = Laboratory.new()
	laboratory.stream = stream
	laboratory.botanical = botanical
	var performance := Laboratory.PerformanceLab.new()
	performance.scheduler = scheduler
	performance.history = frame_history
	performance.stream = stream
	performance.botanical = botanical
	performance.clock_cost = func() -> int: return clock_usec
	laboratory.performance_lab = performance
	var geography := Laboratory.GeographyLab.new()
	geography.stream = stream
	geography.load_requested.connect(load_world)
	geography.restart_requested.connect(restart_world)
	geography.travel_requested.connect(locate_geography)
	laboratory.geography_lab = geography
	add_child(laboratory)
	laboratory.climate_lab.preview_changed.connect(_set_weather_preview)
	laboratory.climate_lab.travel_requested.connect(_travel_from_map)
	laboratory.add_child(_minimap)
	laboratory.add_child(_travel_map)
	_travel_map.travel_requested.connect(_travel_from_map)
	stream.external_hydro_clock = true
	scheduler.register(&"clima", _climate_step, 6, 0, 200)
	scheduler.register(&"água", _hydrology_step, 5, 0, 250, [&"clima"])
	scheduler.register(&"flora", _ecology_step, 4, 0, 700, [&"água"])
	scheduler.register(&"projeção", _project_ecology, 2, 0, 500, [&"flora"])
	scheduler.register(&"luz", _light_step, 3, 0, 150)
	scheduler.register(&"gravação", _persist_step, 1, 0, 300)
	laboratory.time_lab.track_requested.connect(func(point: Vector2) -> void: _living_flora.tracked = point)
	laboratory.apply_requested.connect(request_generation)
	laboratory.flight_requested.connect(toggle_flight)
	laboratory.graphics_requested.connect(apply_graphics)
	laboratory.art_requested.connect(apply_art)
	laboratory.painter_requested.connect(stream.update_painter)
	laboratory.depth_requested.connect(_set_depth_enabled)
	laboratory.composition_requested.connect(regenerate_vegetation)
	laboratory.region_requested.connect(locate_region)
	laboratory.edges_requested.connect(stream.set_edges)
	laboratory.water_travel_requested.connect(locate_water)
	laboratory.dive_requested.connect(locate_dive)
	laboratory.boundary_requested.connect(locate_geography)
	laboratory.flora_travel_requested.connect(locate_flora)
	laboratory.regional_lab.travel_requested.connect(locate_geography)
	laboratory.sync_fields(settings)
	explorer.ground_available = stream.ready_to_walk
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--benchmark"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		world_store = Store.new()
		geography.store = world_store
		var saved: Settings = world_store.world_for_startup()
		if saved != null:
			settings = saved
	apply_graphics(OS.get_cmdline_user_args().has("--native-resolution"))
	request_generation(settings)


func request_generation(next: Settings) -> void:
	_close_travel_map()
	if world_store != null and next.world_id.is_empty():
		next.world_id = settings.world_id if settings.recipe() == next.recipe() else ""
		if next.world_id.is_empty():
			next.world_id = world_store.find(next)
		if next.world_id.is_empty():
			next.world_id = world_store.create(next)
		if next.world_id.is_empty():
			push_warning("Não foi possível criar o save do mundo.")
	var changed_world: bool = _open_clock(next)
	if is_instance_valid(_flora_specimen):
		_flora_specimen.queue_free()
		_flora_specimen = null
		_marked_plant = null
	settings = next
	laboratory.performance_lab.settings = settings
	laboratory.geography_lab.configure(next, ecology)
	laboratory.sync_fields(next)
	stream.configure(next, not changed_world)
	laboratory.regional_lab.field = stream.field
	laboratory.regional_lab.ecology = ecology
	laboratory.regional_lab.clock = world_time
	laboratory.regional_lab.atmosphere = climate_grid
	ecology.changed = true
	if changed_world:
		var water_storage: String = ""
		if world_store != null and not next.world_id.is_empty():
			water_storage = world_store.path_for(next.world_id).path_join("water")
		var hydro_state: Dictionary = _runtime.get("water", {})
		stream.hydrology.set_runtime(world_time.minute, water_storage, hydro_state)
		laboratory._hydrology.sync_weather()
	painted_sky.configure(next.world_seed)
	var saved_point: Variant = _runtime.get("position")
	if _runtime.get("reproject_position", _runtime.get("from_classic", false)) and saved_point is Vector2 and saved_point.is_finite():
		saved_point = stream.field.geography.clamp_point(saved_point)
		if not _runtime.get("flying", false) and stream.field.height(saved_point.x, saved_point.y) <= FieldGeography.SEA_LEVEL:
			saved_point = null
	if changed_world and saved_point is Vector2 and saved_point.is_finite():
		var chunk := Vector2i((saved_point / Job.SIZE).floor())
		var height: float = stream.field.height(saved_point.x, saved_point.y)
		var altitude: float = float(_runtime.get("altitude", height + 0.55))
		travel_to(chunk, saved_point - Vector2(chunk) * Job.SIZE, clampf(altitude - height - 0.55, 0.0, FLIGHT_CEILING - height))
		if bool(_runtime.get("flying", false)) != explorer.flying:
			toggle_flight()
		explorer.rotation.y = float(_runtime.get("heading", 0.0))
		explorer.camera.rotation.x = clampf(float(_runtime.get("pitch", -0.18)), -1.53, 1.53)
	else:
		travel_to(stream.field.climate.locate(Climate.Region.FOREST, Vector2i.ZERO))
		_face_landscape()
	laboratory.world_changed(global_flat())
	_minimap.configure(next, world_time, stream.field.climate.atlas)
	_track_minimap()


func load_world(id: String) -> void:
	if world_store == null:
		return
	var next: Settings = world_store.open(id)
	if next != null:
		request_generation(next)


func restart_world() -> void:
	if world_store == null:
		return
	var next: Settings = Settings.from_recipe(settings.recipe())
	next.regional_version = Seed.REGIONAL_LANDSCAPE_VERSION
	next.world_id = world_store.create(next)
	if not next.world_id.is_empty():
		request_generation(next)


func locate_geography(point: Vector2) -> void:
	if not explorer.flying:
		toggle_flight()
	var safe: Vector2 = stream.field.geography.clamp_point(point)
	var key := Vector2i((safe / Job.SIZE).floor())
	var depth: float = maxf(FieldGeography.SEA_LEVEL - stream.field.height(safe.x, safe.y), 0.0)
	travel_to(key, safe - Vector2(key) * Job.SIZE, depth + 5.0)
	_face_landscape()
	laboratory.hide_panel()


func regenerate_vegetation(scale_variation: float, clustering: float) -> void:
	settings.tree_scale_variation = scale_variation
	settings.plant_clustering = clustering
	stream.configure(settings, true)
	ecology.changed = true
	explorer.set_physics_process(false)
	waiting = true
	laboratory.set_generating(true)


func travel_to(key: Vector2i, offset: Vector2 = Vector2(32, 32), altitude_offset: float = 0.0) -> void:
	var absolute: Vector2 = Vector2(key) * Job.SIZE + offset
	absolute = stream.field.geography.clamp_point(absolute)
	var safe_key := Vector2i((absolute / Job.SIZE).floor())
	stream.set_anchor(safe_key)
	offset = absolute - Vector2(safe_key) * Job.SIZE
	var height: float = stream.field.height(absolute.x, absolute.y)
	explorer.camera.position.y = _standing_eye
	explorer.reset_at(Vector3(offset.x, height + 0.55 + altitude_offset, offset.y))
	laboratory.climate_lab.clear_preview()
	laboratory.climate_lab.player = absolute
	_sample_local_weather(absolute, mini(world_time.minute, climate_grid.minute + 59))
	_project_weather(true)
	_update_atmosphere()
	explorer.set_physics_process(false)
	waiting = true
	laboratory.set_generating(true)


func _process(delta: float) -> void:
	frame_history.record()
	if _travel_map.visible:
		_travel_map.track(global_flat())
	elif DisplayServer.get_name() != "headless":
		_track_minimap()
	if explorer.flying:
		explorer.position.y = clampf(explorer.position.y, -110.0, FLIGHT_CEILING)
	var local: Vector3 = explorer.position
	var absolute: Vector2 = global_flat()
	if not stream.field.geography.contains(absolute):
		var safe: Vector2 = stream.field.geography.clamp_point(absolute) - Vector2(stream.anchor) * Job.SIZE
		explorer.position.x = safe.x
		explorer.position.z = safe.y
		local = explorer.position
	if maxf(absf(local.x), absf(local.z)) >= REBASE_METERS:
		var key: Vector2i = stream.logical_key(local)
		var shift: Vector2 = stream.origin_of(key)
		explorer.position -= Vector3(shift.x, 0, shift.y)
		explorer.spawn -= Vector3(shift.x, 0, shift.y)
		explorer.reset_physics_interpolation()
		stream.set_anchor(key)
	var heading: Vector3 = explorer.get_real_velocity()
	heading.y = 0.0
	if heading.length_squared() < 0.1 or explorer.flying:
		heading = -explorer.global_basis.z
	stream.stream(explorer.position, heading.normalized(), delta)
	scheduler.tick(world_time.minute, delta)
	botanical.poll()
	_update_flora_marker()
	_distant_landscape.update_region(stream.field, stream.center, stream.anchor, stream.radius, stream.hydrology)
	_ocean.follow(stream.center, stream.anchor, stream.field.geography)
	painted_sky.follow(explorer.camera, delta, stream.anchor)
	_rain.follow(explorer.camera)
	if DisplayServer.get_name() != "headless":
		_update_camera_water()
	if waiting and stream.ready_to_walk(explorer.position):
		waiting = false
		explorer.set_physics_process(true)
		laboratory.set_generating(false)
	if _pending_dive.is_finite() and stream.ready_to_walk(explorer.position):
		_finish_dive()
	laboratory.update_world(settings, global_flat(), explorer.position.y, Seed.LANDSCAPE_VERSION, explorer.flying)


func _update_camera_water() -> void:
	var depth: float = stream.camera_water_depth(explorer.camera.global_position)
	var submerged: bool = depth > (0.022 if _submerged else 0.055)
	if submerged != _submerged:
		_submerged = submerged
		if submerged:
			_air_background = $Environment.environment.background_color
		else:
			$Environment.environment.background_color = _air_background
		stream.set_camera_submerged(submerged)
		_rain.set_submerged(submerged)
		painted_sky.visible = not submerged
		_distant_landscape.visible = not submerged
		_water_sample_at = 0
	if submerged and _water_environment == null:
		_water_environment = $Environment.environment.duplicate()
		_water_environment.background_mode = Environment.BG_COLOR
		_water_environment.background_color = Color("#2a6377")
		_water_environment.fog_enabled = true
		_water_environment.fog_mode = Environment.FOG_MODE_DEPTH
		_water_environment.fog_depth_begin = 1.25
		_water_environment.fog_depth_end = 24.0
		_water_environment.fog_density = 0.67
		_water_environment.fog_depth_curve = 0.74
		_water_environment.fog_light_color = Color("#3f7e90")
		_water_environment.ambient_light_color = Color("#75b8bf")
	if not submerged:
		explorer.camera.environment = null
		return
	if Time.get_ticks_msec() >= _water_sample_at:
		_water_sample_at = Time.get_ticks_msec() + 170
		var temperature: float = local_weather.temperature if local_weather != null else 13.0
		var habitat: Manager.Aquatic.Sample = stream.aquatic_at(global_flat(), temperature)
		if habitat != null:
			var dim: float = smoothstep(0.15, 23.0, depth)
			var haze: Color = habitat.tint.darkened(0.12 + dim * 0.47)
			_water_environment.background_color = haze
			_water_environment.fog_light_color = haze
			$Environment.environment.background_color = haze
			_ocean.set_underwater_haze(haze)
			_rain.update_underwater(habitat.turbidity, habitat.current)
			_water_environment.fog_depth_end = lerpf(37.0, 8.0, habitat.turbidity)
			_water_environment.ambient_light_color = habitat.tint.lightened(0.30 - dim * 0.24)
			_water_environment.ambient_light_energy = lerpf(0.75, 0.22, dim)
	explorer.camera.environment = _water_environment


func toggle_flight() -> void:
	explorer.camera.position.y = _standing_eye
	explorer.toggle_flight()
	if not explorer.flying and not stream.ready_to_walk(explorer.position):
		var key: Vector2i = stream.logical_key(explorer.position)
		var origin: Vector2 = stream.origin_of(key)
		travel_to(key, Vector2(explorer.position.x, explorer.position.z) - origin)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if _travel_map.visible:
					_close_travel_map()
					get_viewport().set_input_as_handled()
					return
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_M:
				if get_viewport().gui_get_focus_owner() is LineEdit:
					return
				_toggle_travel_map()
				get_viewport().set_input_as_handled()
			KEY_F1:
				_close_travel_map()
				laboratory.toggle_panel()
				get_viewport().set_input_as_handled()
			KEY_F2:
				toggle_flight()
				get_viewport().set_input_as_handled()
			KEY_F3:
				_close_travel_map()
				laboratory.open_materials()
				get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _travel_map.visible and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		laboratory.hide_panel()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _toggle_travel_map() -> void:
	if _travel_map.visible:
		_close_travel_map()
		return
	_map_mouse_mode = Input.MOUSE_MODE_CAPTURED if laboratory._panel.visible else Input.mouse_mode
	laboratory.hide_panel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_minimap.hide()
	_travel_map.open_map(settings, global_flat(), stream.field.climate.atlas)


func _close_travel_map() -> void:
	if _travel_map.visible:
		_travel_map.hide()
		_minimap.show()
		Input.mouse_mode = _map_mouse_mode


func _travel_from_map(point: Vector2) -> void:
	_close_travel_map()
	locate_geography(point)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func global_flat() -> Vector2:
	return Vector2(stream.anchor) * Job.SIZE + Vector2(explorer.position.x, explorer.position.z)


func _track_minimap() -> void:
	var forward: Vector3 = -explorer.global_basis.z
	_minimap.track(global_flat(), Vector2(forward.x, forward.z))
	if DisplayServer.get_name() != "headless":
		_minimap.refresh_water(stream.hydrology)


func locate_region(region: Climate.Region) -> void:
	var key: Vector2i = stream.field.climate.locate(region, stream.center, _on_land)
	if not _on_land(key):
		key = stream.field.climate.locate(region, Vector2i.ZERO, _on_land)
	travel_to(key)
	_face_landscape()


func _on_land(key: Vector2i) -> bool:
	var point: Vector2 = (Vector2(key) + Vector2.ONE * 0.5) * Job.SIZE
	return stream.field.geography.contains(point) and stream.field.height(point.x, point.y) > FieldGeography.SEA_LEVEL + 0.5


func locate_flora(plant: Genome, point: Vector2, soil: FloraSoil) -> void:
	if is_instance_valid(_flora_specimen):
		_flora_specimen.queue_free()
	_flora_point = point
	_flora_altitude = soil.altitude + (soil.depth_m if soil.inundated else 0.0)
	_flora_specimen = MeshInstance3D.new()
	_flora_specimen.name = "ExemplarFlora"
	_flora_specimen.set_meta("species_id", plant.id)
	_marked_plant = plant
	_flora_tier = int(stream.options.profile == Graphics.Profile.ULTRA)
	var state: Appearance = Appearance.adult_in(plant, soil)
	_flora_material = botanical.material(plant)
	_flora_material.set_shader_parameter(&"tissue_tint", state.pigments(plant))
	var variation: int = Seed.derive(plant.id, "specimen_site", Vector2i(point), Seed.FLORA_VISUAL_VERSION) % 4
	_flora_specimen.mesh = botanical.mesh(plant, stream.art, _flora_tier, state.stage, state.blooming, state.fruiting, variation)
	_flora_specimen.material_override = _flora_material
	_flora_texture_ready = botanical.bind_texture(_flora_material, plant, _flora_tier)
	_flora_specimen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bounds: AABB = _flora_specimen.mesh.get_aabb()
	var height: float = maxf(0.045, lerpf(plant.height_m.x, plant.height_m.y, 0.48 + state.health * 0.39))
	var vertical: float = height / maxf(bounds.end.y, 0.01)
	var width: float = lerpf(0.77, 1.25, float(plant.leaf) / 5.0)
	_flora_specimen.scale = Vector3(vertical * width, vertical, vertical / width)
	var outline := ShaderMaterial.new()
	outline.shader = FloraOutline
	for axis: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var edge := MeshInstance3D.new()
		edge.mesh = _flora_specimen.mesh
		edge.material_override = outline
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		edge.set_instance_shader_parameter(&"pixel_shift", axis * 3.0)
		_flora_specimen.add_child(edge)
	add_child(_flora_specimen)
	if not explorer.flying:
		toggle_flight()
	var heading: Vector2 = stream.field.view_heading(point).normalized()
	if heading.is_zero_approx():
		heading = Vector2.UP
	var distance: float = clampf(height * 2.5, 0.42, 23.0)
	var eye: Vector2 = point - heading * distance
	var key := Vector2i((eye / Job.SIZE).floor())
	var ground: float = stream.field.height(eye.x, eye.y)
	var eye_height: float = maxf(ground + minf(1.3, distance * 0.46), _flora_altitude + height * 0.62 + distance * 0.24)
	var camera_offset: float = clampf(eye_height - ground - 0.12, 0.10, _standing_eye)
	var body_height: float = maxf(ground + 0.12, eye_height - camera_offset)
	travel_to(key, eye - Vector2(key) * Job.SIZE, body_height - ground - 0.55)
	explorer.camera.position.y = camera_offset
	botanical.poll()
	_update_flora_marker()
	var focus: Vector3 = _flora_specimen.position + Vector3.UP * height * 0.44
	var facing: Vector3 = (focus - explorer.camera.global_position).normalized()
	explorer.rotation.y = atan2(-facing.x, -facing.z)
	explorer.camera.rotation.x = asin(clampf(facing.y, -1.0, 1.0))
	laboratory.world_changed(eye)
	laboratory.hide_panel()


func _update_flora_marker() -> void:
	if not is_instance_valid(_flora_specimen):
		return
	if not _flora_texture_ready:
		_flora_texture_ready = botanical.bind_texture(_flora_material, _marked_plant, _flora_tier)
	var local: Vector2 = _flora_point - Vector2(stream.anchor) * Job.SIZE
	_flora_specimen.position = Vector3(local.x, _flora_altitude, local.y)
	_flora_specimen.visible = stream.chunks.has(stream.logical_key(_flora_specimen.position)) and global_flat().distance_squared_to(_flora_point) < 2500.0


func _exit_tree() -> void:
	if ecology != null:
		ecology.flush()
	stream.hydrology.flush()
	_save_clock()
	botanical.close()


func _open_clock(next: Settings) -> bool:
	var key: String = next.ecology_key()
	if key == _clock_key:
		return false
	if ecology != null:
		ecology.flush()
	_save_clock()
	_clock_key = key
	world_time = TimeEngine.new()
	_cloud_cover = 0.36
	_weather_wind = Vector2.ZERO
	_wetness = 0.0
	_runtime = {}
	var folder: String = ""
	if world_store != null and not next.world_id.is_empty():
		_runtime = world_store.load_runtime(next.world_id)
		if _runtime.get("clock") is Dictionary:
			world_time.restore(_runtime.clock)
		folder = world_store.path_for(next.world_id).path_join("flora")
		world_store.select_world(next.world_id)
	ecology = Ecology.new(next.world_seed, folder, next.regional_version > 0)
	ecology.integrated_resources = true
	laboratory._flora_lab.ecology = ecology
	_soil_tint = Vector4.ZERO
	_soil_tint_target = Vector4.ZERO
	stream.painter.ground.set_shader_parameter(&"soil_state", _soil_tint)
	climate_grid = Atmosphere.new(next, world_time.minute)
	if _runtime.get("climate") is Dictionary:
		climate_grid.restore(_runtime.climate)
	laboratory.climate_lab.configure(climate_grid, world_time, ecology.population.catalog)
	laboratory.soil_lab.configure(ecology)
	laboratory.resources_lab.configure(ecology)
	laboratory.ecology_lab.configure(ecology)
	local_weather = null
	_weather_minute = -1
	_weather_point = Vector2.INF
	stream.hydrology.regional_weather = climate_grid.sample
	ecology.weather_for_cell = _plant_weather
	if next.regional_version > 0:
		ecology.lake_supply = stream.supply_lake_bank
	laboratory.performance_lab.clock = world_time
	laboratory.performance_lab.climate = climate_grid
	laboratory.performance_lab.ecology = ecology
	laboratory.time_lab.configure(world_time, ecology, _living_flora.visible_recruits)
	_living_flora.tracked = Vector2.INF
	_living_flora.select([])
	scheduler.reset(world_time.minute)
	_update_atmosphere()
	return true


func _climate_step(minute: int, _delta: float, budget: int) -> void:
	climate_grid.year_days = world_time.days_per_month * world_time.months_per_year
	climate_grid.advance(minute, budget)
	var point: Vector2 = global_flat()
	var modeled: int = mini(minute, climate_grid.minute + 59)
	if _weather_minute != modeled or _weather_point.distance_squared_to(point) > 24.0 * 24.0:
		_sample_local_weather(point, modeled)


func _sample_local_weather(point: Vector2, minute: int) -> void:
	_weather_minute = minute
	_weather_point = point
	local_weather = climate_grid.sample(point, minute)


func _hydrology_step(minute: int, _delta: float, budget: int) -> void:
	if local_weather != null:
		stream.hydrology.local_rain_factor = local_weather.rain_factor()
		stream.hydrology.local_evaporation = local_weather.evaporation
	stream.hydrology.advance_logical(mini(minute, climate_grid.minute + 59))
	stream.hydrology.settle_regions(budget)


func _ecology_step(_minute: int, _delta: float, budget: int) -> void:
	if ecology == null:
		return
	ecology.move(global_flat(), stream.ecological_cell_available)
	var rain: float = stream.hydrology.precipitation / maxf(0.35, stream.hydrology.evaporation)
	@warning_ignore("integer_division")
	var climate_day: int = (climate_grid.minute + 59) / TimeEngine.MINUTES_PER_DAY
	ecology.update(mini(world_time.day(), climate_day), rain, stream.sample_ecology, stream.refresh_flora_water, budget)


func _plant_weather(point: Vector2, soil: FloraSoil, day: int, days: int) -> Atmosphere.Weather:
	@warning_ignore("integer_division")
	var midpoint: int = maxi(0, day - 1 - days / 2)
	return climate_grid.sample(point, midpoint * TimeEngine.MINUTES_PER_DAY + 900, soil.altitude, soil.shade, soil.bank_influence)


func _project_ecology(_minute: int, delta: float, budget: int) -> void:
	_ecology_refresh -= delta
	if _ecology_refresh <= 0.0:
		_ecology_refresh = 0.50
		_soil_tint_target = ecology.soil_tint()
		ecology.begin_visual_projection()
		if not _soil_tint.is_equal_approx(_soil_tint_target):
			_soil_tint = _soil_tint.lerp(_soil_tint_target, 0.46)
			stream.painter.ground.set_shader_parameter(&"soil_state", _soil_tint)
	if ecology.advance_visual_projection(maxi(0, budget - 140)):
		stream.set_world_flora(ecology.projected_rows)
		_living_flora.select(ecology.recruits())
	if DisplayServer.get_name() != "headless":
		_living_flora.update(delta, stream, botanical)


func _save_clock() -> void:
	if world_store != null and not settings.world_id.is_empty() and stream.field != null:
		var error: Error = world_store.save_runtime(settings.world_id, {"clock": world_time.snapshot(),
				"position": global_flat(), "heading": explorer.rotation.y, "water": stream.hydrology.snapshot(),
				"climate": climate_grid.snapshot(),
				"altitude": explorer.position.y, "pitch": explorer.camera.rotation.x, "flying": explorer.flying})
		if error != OK:
			push_warning("Falha ao salvar o relógio do mundo: %s" % error_string(error))


func _physics_process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	world_time.tick(delta)
	clock_usec = Time.get_ticks_usec() - started


func _light_step(_minute: int, delta: float, _budget: int) -> void:
	_sun_refresh -= delta
	if _sun_refresh <= 0.0:
		_sun_refresh = 0.20
		_project_weather()
		_update_atmosphere()


func _set_weather_preview(scenario: ClimateLab.Scenario) -> void:
	_preview_scenario = scenario
	_preview_weather = null
	_sun_refresh = 0.0


func _project_weather(instant: bool = false) -> void:
	if local_weather == null:
		return
	var weather: Atmosphere.Weather = local_weather
	if _preview_scenario != ClimateLab.Scenario.NATURAL:
		_preview_weather = climate_grid.sample(global_flat(), _weather_minute)
		ClimateLab.apply_scenario(_preview_weather, _preview_scenario)
		weather = _preview_weather
	var rain: float = weather.rain
	_cloud_cover = lerpf(_cloud_cover, weather.cloud, 1.0 if instant else 0.13)
	_weather_wind = _weather_wind.lerp(weather.wind, 1.0 if instant else 0.16)
	var wetness: float = smoothstep(0.04, 1.8, rain)
	_wetness = wetness if instant else lerpf(_wetness, wetness, 0.16 if weather.has_visible_rain() else 0.035)
	painted_sky.apply_weather(_cloud_cover, _weather_wind)
	var snow_fraction: float = 1.0 - smoothstep(-1.0, 2.0, weather.temperature) if settings.regional_version > 0 else 0.0
	_rain.update_weather(rain, _weather_wind, 0.48 if stream.options.profile == Graphics.Profile.ULTRA else 1.0, snow_fraction)
	if instant:
		_rain.follow(explorer.camera)
	stream.painter.ground.set_shader_parameter(&"weather_wetness", _wetness)
	stream.painter.grass.set_shader_parameter(&"weather_wind", _weather_wind.limit_length(18.0) * 0.06)
	var canopy: Color = Phenology.canopy_tint(weather)
	var tint := Vector3(canopy.r, canopy.g, canopy.b)
	stream.painter.grass.set_shader_parameter(&"seasonal_canopy", tint)
	stream.painter.foliage.set_shader_parameter(&"seasonal_canopy", tint)
	stream.painter.solid.set_shader_parameter(&"seasonal_canopy", tint)
	stream.painter.luminous.set_shader_parameter(&"seasonal_canopy", tint)
	var snow: float = 0.0
	if settings.regional_version > 0:
		var cell: Ecology.Population.Cell = ecology.population.cells.get(ecology.center)
		if cell != null and cell.soil.bucket != null:
			snow = smoothstep(0.0, 36.0, cell.soil.bucket.snow_mm)
		var regional: Vector4 = stream.field.climate.atlas.field_at(global_flat())
		snow = maxf(snow, smoothstep(0.32, 0.12, regional.x) * (1.0 - smoothstep(-3.0, 5.0, weather.temperature)) * 0.82)
	for material: ShaderMaterial in [stream.painter.ground, stream.painter.solid, stream.painter.foliage, stream.painter.grass,
			stream.painter.luminous, stream.painter.crystal_glass]:
		material.set_shader_parameter(&"regional_snow", snow)
		material.set_shader_parameter(&"annual_phase", weather.annual)
	stream.weather_ripples(smoothstep(0.09, 2.0, rain))


func _persist_step(_minute: int, delta: float, _budget: int) -> void:
	ecology.save_one()
	_save_clock_in -= delta
	if _save_clock_in <= 0.0:
		_save_clock_in = 30.0
		_save_clock()


func locate_water(point: Vector2) -> void:
	if not explorer.flying:
		toggle_flight()
	var bank: Vector2 = point + Vector2(8.0, 8.0)
	var key := Vector2i((bank / Job.SIZE).floor())
	travel_to(key, bank - Vector2(key) * Job.SIZE, 6.0)
	var direction: Vector2 = (point - bank).normalized()
	explorer.rotation.y = atan2(-direction.x, -direction.y)
	explorer.camera.rotation.x = -0.24


func locate_dive(point: Vector2) -> void:
	locate_geography(point)
	_pending_dive = global_flat()


func _finish_dive() -> void:
	var target: Vector2 = _pending_dive
	_pending_dive = Vector2.INF
	var key := Vector2i((target / Job.SIZE).floor())
	var chunk: Manager.Chunk = stream.chunks.get(key)
	if chunk == null:
		return
	var habitat: Manager.Aquatic.Sample = stream.aquatic_at(target)
	if habitat == null or habitat.depth < 0.55:
		return
	var local: Vector2 = target - Vector2(key) * Job.SIZE
	var floor_height: float = chunk.surface_height(local)
	var eye_clearance: float = clampf(habitat.depth * 0.55, 0.42, 3.2)
	explorer.position.y = floor_height + eye_clearance - explorer.camera.position.y
	explorer.camera.rotation.x = -0.12
	explorer.reset_physics_interpolation()


func _face_landscape() -> void:
	var heading: Vector2 = stream.field.view_heading(global_flat())
	explorer.rotation.y = atan2(-heading.x, -heading.y)


func apply_art(look: Art) -> void:
	var repaint: bool = not look.has_same_pigments(stream.art.paint_signature())
	stream.art = look
	_update_atmosphere()
	if repaint:
		stream.configure(settings, true)
		ecology.changed = true
		explorer.set_physics_process(false)
		waiting = true
		laboratory.set_generating(true)


func _set_depth_enabled(enabled: bool) -> void:
	stream.art.depth_enabled = enabled
	_update_atmosphere()


func _update_atmosphere() -> void:
	var sun: DirectionalLight3D = $Sun
	var environment: Environment = $Environment.environment
	Style.light_and_depth(environment, sun, stream.art, float(stream.radius * Job.SIZE))
	var angle: float = (world_time.hour() - 12.0) * TAU / 24.0
	var direction := Vector3(-0.54 * cos(angle) - sin(angle) * 0.74, 0.59 * cos(angle),
			0.60 * cos(angle) - sin(angle) * 0.67)
	if climate_grid != null:
		var annual: float = Atmosphere.Seasons.progress(world_time.minute, world_time.days_per_month * world_time.months_per_year)
		var latitude: float = clampf(global_flat().y / climate_grid.extent.y, -1.0, 1.0) * climate_grid.latitude_scale
		direction.y += Atmosphere.Seasons.solar_lift(annual, latitude)
	direction = direction.normalized()
	sun.look_at(sun.global_position - direction)
	var daylight: float = smoothstep(-0.17, 0.26, direction.y)
	stream.painter.luminous.set_shader_parameter(&"night_emission", 1.0 - daylight)
	stream.painter.crystal_glass.set_shader_parameter(&"night_emission", 1.0 - daylight)
	stream.painter.aquatic.set_shader_parameter(&"night_emission", 1.0 - daylight)
	stream.painter.grass.set_shader_parameter(&"night_emission", 1.0 - daylight)
	stream.painter.ground.set_shader_parameter(&"night_emission", 1.0 - daylight)
	_living_flora.set_night(1.0 - daylight)
	if is_instance_valid(_flora_specimen) and _marked_plant.light_emission > 0.0:
		_flora_material.set_shader_parameter(&"emission_strength", _marked_plant.light_emission * (1.0 - daylight))
	var twilight: float = (1.0 - smoothstep(0.02, 0.32, absf(direction.y)))
	sun.light_color = sun.light_color.lerp(Color("#ff9d69"), twilight * 0.62)
	sun.light_energy *= smoothstep(-0.025, 0.28, direction.y)
	environment.ambient_light_color = Color("#5975b8").lerp(environment.ambient_light_color, daylight)
	environment.ambient_light_energy *= lerpf(0.36, 1.0, daylight)
	environment.fog_light_color = Color("#25365b").lerp(environment.fog_light_color, daylight)
	environment.fog_height_density = 0.0
	if stream.field != null and stream.field.climate.atlas != null:
		var atlas: Climate.Atlas = stream.field.climate.atlas
		var point: Vector2 = global_flat()
		var weights: PackedFloat32Array = atlas.influences_at(point)
		var air_tint := Color(0.0, 0.0, 0.0, 0.0)
		for biome: int in range(weights.size()):
			air_tint += Manager.Job.Biomes.LIGHT[biome] * weights[biome]
		var mist_weight: float = weights[10] * 0.63 + weights[2] * 0.28 + weights[11] * 0.21 + weights[7] * 0.14
		environment.fog_light_color = environment.fog_light_color.lerp(air_tint, 0.12 + mist_weight * 0.28)
		environment.ambient_light_color = environment.ambient_light_color.lerp(air_tint, 0.13)
		environment.fog_depth_begin *= 1.0 - mist_weight * 0.69
		environment.fog_depth_end *= 1.0 - mist_weight * 0.39
		environment.fog_height = -6.0
		environment.fog_height_density = weights[10] * 0.19
	var weather: Atmosphere.Weather = _preview_weather if _preview_weather != null else local_weather
	if weather != null:
		if weather.event == Atmosphere.Weather.Event.HEAT:
			sun.light_color = sun.light_color.lerp(Color("#ffd09d"), weather.intensity * daylight * 0.45)
		elif weather.event == Atmosphere.Weather.Event.COLD:
			sun.light_color = sun.light_color.lerp(Color("#c8d8ff"), weather.intensity * daylight * 0.50)
		var mist: float = smoothstep(0.60, 0.94, weather.moisture) * smoothstep(0.0, 0.74, _cloud_cover) * 0.42
		if weather.event == Atmosphere.Weather.Event.MIST:
			mist = maxf(mist, weather.intensity * 0.81)
		sun.light_energy *= 1.0 - smoothstep(0.22, 0.95, _cloud_cover) * 0.69
		environment.fog_density = lerpf(environment.fog_density, 0.99, mist)
		environment.fog_depth_begin *= 1.0 - mist * 0.78
		environment.fog_depth_end *= 1.0 - mist * 0.50
	Shadows.calibrate_exposure(sun, stream.options)
	sun.shadow_enabled = stream.options.dynamic_shadows() and direction.y > 0.04
	painted_sky.shade_at(direction, daylight, twilight)
	_rain.shade_at(daylight)
	_distant_landscape.shade_at(daylight, twilight)
	_ocean.shade_at(direction, daylight, twilight)
	var ice: float = 0.0
	if settings.regional_version > 0:
		var region: Manager.Hydrology.Region = stream.hydrology.cache.touch(Manager.Hydrology.Watershed.key_at(global_flat()))
		if region != null:
			for lake: Manager.Hydrology.Depressions.Lake in region.lakes:
				ice = maxf(ice, lake.ice_cover)
	stream.shade_water(daylight, ice)


func apply_graphics(use_current_resolution: bool = false) -> void:
	stream.graphics_changed()
	var sun: DirectionalLight3D = $Sun
	stream.shadow_renderer.apply_sun(sun, stream.options)
	_update_atmosphere()
	explorer.camera.far = DistantLandscape.FAR_PLANE
	if DisplayServer.get_name() != "headless":
		var window: Window = get_window()
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		var render_height: int = window.size.y if use_current_resolution else stream.options.height
		var render_width: int = window.size.x if use_current_resolution else roundi(render_height * 16.0 / 9.0)
		window.content_scale_size = Vector2i(render_width, render_height)
