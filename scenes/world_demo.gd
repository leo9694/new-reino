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

const REBASE_METERS: float = 1024.0

@onready var explorer: Explorer = $Explorer
@onready var stream: Manager = $Chunks

var settings := Settings.new()
var laboratory: Laboratory
var waiting: bool = true
var _distant_landscape := DistantLandscape.new()
var painted_sky := PaintedSky.new()
var _water_environment: Environment
var _submerged: bool


func _ready() -> void:
	Explorer.register_controls()
	Style.atmosphere($Environment.environment, $Sun)
	add_child(_distant_landscape)
	add_child(painted_sky)
	laboratory = Laboratory.new()
	laboratory.stream = stream
	add_child(laboratory)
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
	laboratory.flora_travel_requested.connect(locate_flora)
	laboratory.sync_fields(settings)
	explorer.ground_available = stream.ready_to_walk
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--benchmark"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	apply_graphics(OS.get_cmdline_user_args().has("--native-resolution"))
	request_generation(settings)


func request_generation(next: Settings) -> void:
	settings = next
	laboratory.sync_fields(next)
	stream.configure(next)
	travel_to(stream.field.climate.locate(Climate.Region.FOREST, Vector2i.ZERO))
	_face_landscape()
	laboratory.world_changed(global_flat())


func regenerate_vegetation(scale_variation: float, clustering: float) -> void:
	settings.tree_scale_variation = scale_variation
	settings.plant_clustering = clustering
	stream.configure(settings)
	explorer.set_physics_process(false)
	waiting = true
	laboratory.set_generating(true)


func travel_to(key: Vector2i, offset: Vector2 = Vector2(32, 32), altitude_offset: float = 0.0) -> void:
	stream.set_anchor(key)
	var absolute: Vector2 = Vector2(key) * Job.SIZE + offset
	var height: float = stream.field.height(absolute.x, absolute.y)
	explorer.reset_at(Vector3(offset.x, height + 0.55 + altitude_offset, offset.y))
	explorer.set_physics_process(false)
	waiting = true
	laboratory.set_generating(true)


func _process(delta: float) -> void:
	var local: Vector3 = explorer.position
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
	_distant_landscape.update_region(stream.field, stream.center, stream.anchor, stream.radius, stream.hydrology)
	painted_sky.follow(explorer.camera, delta)
	if DisplayServer.get_name() != "headless":
		_update_camera_water()
	if waiting and stream.ready_to_walk(explorer.position):
		waiting = false
		explorer.set_physics_process(true)
		laboratory.set_generating(false)
	laboratory.update_world(settings, global_flat(), explorer.position.y, Seed.LANDSCAPE_VERSION, explorer.flying)


func _update_camera_water() -> void:
	var depth: float = stream.camera_water_depth(explorer.camera.global_position)
	var submerged: bool = depth > (0.022 if _submerged else 0.055)
	if submerged == _submerged:
		return
	_submerged = submerged
	stream.set_camera_submerged(submerged)
	painted_sky.visible = not submerged
	_distant_landscape.visible = not submerged
	if submerged:
		_water_environment = $Environment.environment.duplicate()
		_water_environment.background_mode = Environment.BG_COLOR
		_water_environment.background_color = Color("#2a6377")
		_water_environment.fog_enabled = true
		_water_environment.fog_mode = Environment.FOG_MODE_DEPTH
		_water_environment.fog_depth_begin = 0.32
		_water_environment.fog_depth_end = 24.0
		_water_environment.fog_density = 0.82
		_water_environment.fog_depth_curve = 0.74
		_water_environment.fog_light_color = Color("#3f7e90")
		_water_environment.ambient_light_color = Color("#75b8bf")
	explorer.camera.environment = _water_environment if submerged else null


func toggle_flight() -> void:
	explorer.toggle_flight()
	if not explorer.flying and not stream.ready_to_walk(explorer.position):
		var key: Vector2i = stream.logical_key(explorer.position)
		var origin: Vector2 = stream.origin_of(key)
		travel_to(key, Vector2(explorer.position.x, explorer.position.z) - origin)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_F1:
				laboratory.toggle_panel()
				get_viewport().set_input_as_handled()
			KEY_F2:
				toggle_flight()
				get_viewport().set_input_as_handled()
			KEY_F3:
				laboratory.open_materials()
				get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		laboratory.hide_panel()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func global_flat() -> Vector2:
	return Vector2(stream.anchor) * Job.SIZE + Vector2(explorer.position.x, explorer.position.z)


func locate_region(region: Climate.Region) -> void:
	travel_to(stream.field.climate.locate(region, stream.center))
	_face_landscape()


func locate_flora(point: Vector2, water_depth: float) -> void:
	if water_depth > 0.0 and not explorer.flying:
		toggle_flight()
	var key := Vector2i((point / Job.SIZE).floor())
	var altitude: float = water_depth + 4.0 if water_depth > 0.0 else (2.0 if explorer.flying else 0.0)
	travel_to(key, point - Vector2(key) * Job.SIZE, altitude)
	laboratory.world_changed(point)
	_face_landscape()


func locate_water(point: Vector2) -> void:
	if not explorer.flying:
		toggle_flight()
	var bank: Vector2 = point + Vector2(8.0, 8.0)
	var key := Vector2i((bank / Job.SIZE).floor())
	travel_to(key, bank - Vector2(key) * Job.SIZE, 6.0)
	var direction: Vector2 = (point - bank).normalized()
	explorer.rotation.y = atan2(-direction.x, -direction.y)
	explorer.camera.rotation.x = -0.24


func _face_landscape() -> void:
	var heading: Vector2 = stream.field.view_heading(global_flat())
	explorer.rotation.y = atan2(-heading.x, -heading.y)


func apply_art(look: Art) -> void:
	var repaint: bool = not look.has_same_pigments(stream.art.paint_signature())
	stream.art = look
	_update_atmosphere()
	if repaint:
		stream.configure(settings)
		explorer.set_physics_process(false)
		waiting = true
		laboratory.set_generating(true)


func _set_depth_enabled(enabled: bool) -> void:
	stream.art.depth_enabled = enabled
	_update_atmosphere()


func _update_atmosphere() -> void:
	var sun: DirectionalLight3D = $Sun
	Style.light_and_depth($Environment.environment, sun, stream.art, float(stream.radius * Job.SIZE))
	Shadows.calibrate_exposure(sun, stream.options)


func apply_graphics(use_current_resolution: bool = false) -> void:
	stream.graphics_changed()
	var sun: DirectionalLight3D = $Sun
	_update_atmosphere()
	explorer.camera.far = DistantLandscape.FAR_PLANE
	stream.shadow_renderer.apply_sun(sun, stream.options)
	if DisplayServer.get_name() != "headless":
		var window: Window = get_window()
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		var render_height: int = window.size.y if use_current_resolution else stream.options.height
		var render_width: int = window.size.x if use_current_resolution else roundi(render_height * 16.0 / 9.0)
		window.content_scale_size = Vector2i(render_width, render_height)
