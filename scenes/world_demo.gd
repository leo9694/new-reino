extends Node3D

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Style = preload("res://rendering/world_palette.gd")
const Explorer = preload("res://controllers/explorer.gd")
const Manager = preload("res://world/chunk_manager.gd")
const Job = preload("res://world/chunk_job.gd")
const Laboratory = preload("res://debug/laboratory.gd")

const REBASE_METERS: float = 1024.0

@onready var explorer: Explorer = $Explorer
@onready var stream: Manager = $Chunks

var settings := Settings.new()
var laboratory: Laboratory
var waiting: bool = true


func _ready() -> void:
	Explorer.register_controls()
	Style.atmosphere($Environment.environment, $Sun)
	laboratory = Laboratory.new()
	add_child(laboratory)
	laboratory.apply_requested.connect(request_generation)
	laboratory.flight_requested.connect(toggle_flight)
	laboratory.sync_fields(settings)
	explorer.ground_available = stream.ready_to_walk
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--benchmark"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	request_generation(settings)


func request_generation(next: Settings) -> void:
	settings = next
	stream.configure(next)
	travel_to(Vector2i.ZERO)


func travel_to(key: Vector2i, offset: Vector2 = Vector2(32, 32), altitude_offset: float = 0.0) -> void:
	stream.set_anchor(key)
	var absolute: Vector2 = Vector2(key) * Job.SIZE + offset
	var height: float = stream.field.height(absolute.x, absolute.y)
	explorer.reset_at(Vector3(offset.x, height + 0.55 + altitude_offset, offset.y))
	explorer.set_physics_process(false)
	waiting = true
	laboratory.set_generating(true)


func _process(_delta: float) -> void:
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
	stream.stream(explorer.position, heading.normalized())
	if waiting and stream.ready_to_walk(explorer.position):
		waiting = false
		explorer.set_physics_process(true)
		laboratory.set_generating(false)
	laboratory.update_metrics(settings.world_seed, Seed.STREAM_VERSION, stream.last_build_ms,
			stream.chunks.size() * Job.CELLS * Job.CELLS * 2, explorer.flying)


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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		laboratory.hide_panel()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
