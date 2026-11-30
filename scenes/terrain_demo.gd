extends Node3D

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Field = preload("res://procedural/terrain/height_field.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Style = preload("res://rendering/terrain_style.gd")
const Explorer = preload("res://controllers/explorer.gd")
const Laboratory = preload("res://debug/laboratory.gd")

const ORIGIN := Vector2(-128.0, -128.0)
const BUILD_BUDGET_USEC: int = 2000

@onready var explorer: Explorer = $Explorer
@onready var terrain: MeshInstance3D = $Terrain
@onready var collision: CollisionShape3D = $Ground/Collision

var settings := Settings.new()
var generation_ms: float = 0.0
var generation_wall_ms: float = 0.0
var longest_generation_slice_ms: float = 0.0
var triangle_count: int = 0
var generation_id: int = 0
var _job: Grid
var _field: Field
var _topology: PackedInt32Array
var _lab: Laboratory
var _started: int
var _work_usec: int
var _longest_usec: int
var _color_cursor: int
var _colors := PackedColorArray()


func _ready() -> void:
	_register_controls()
	Style.configure($Environment.environment, $Sun)
	_lab = Laboratory.new()
	add_child(_lab)
	_lab.apply_requested.connect(request_generation)
	_lab.flight_requested.connect(toggle_flight)
	_lab.sync_fields(settings)
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--benchmark"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	request_generation(settings)


func request_generation(next: Settings) -> void:
	settings = next
	_started = Time.get_ticks_usec()
	_work_usec = 0
	_longest_usec = 0
	if _topology.is_empty():
		_topology = Grid.create_indices(Settings.CELLS)
	_field = Field.new(settings)
	_job = Grid.new(_field, ORIGIN, Settings.CELLS, Settings.STEP, _topology)
	_color_cursor = 0
	_colors.resize(_job.vertices.size())
	_work_usec = Time.get_ticks_usec() - _started
	_longest_usec = _work_usec
	_lab.set_generating(true)
	if generation_id == 0:
		explorer.set_physics_process(false)


func _process(_delta: float) -> void:
	if _job != null:
		var started: int = Time.get_ticks_usec()
		var finished: bool = _job.advance(BUILD_BUDGET_USEC) and _paint_terrain(started + BUILD_BUDGET_USEC)
		if finished:
			_publish_terrain()
		var elapsed: int = Time.get_ticks_usec() - started
		_work_usec += elapsed
		_longest_usec = maxi(_longest_usec, elapsed)
		if finished:
			_job = null
			generation_id += 1
			generation_ms = _work_usec / 1000.0
			longest_generation_slice_ms = _longest_usec / 1000.0
			generation_wall_ms = (Time.get_ticks_usec() - _started) / 1000.0
			_lab.set_generating(false)
	_lab.update_metrics(settings.world_seed, Seed.VERSION, generation_ms, triangle_count, explorer.flying)


func _paint_terrain(deadline: int) -> bool:
	while _color_cursor < _colors.size() and Time.get_ticks_usec() < deadline:
		var i: int = _color_cursor
		_colors[i] = Style.ground_color(_job.vertices[i].y, _job.normals[i].y, _job.tint[i], settings.amplitude)
		_color_cursor += 1
	return _color_cursor == _colors.size()


func _publish_terrain() -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _job.vertices
	arrays[Mesh.ARRAY_NORMAL] = _job.normals
	arrays[Mesh.ARRAY_INDEX] = _job.indices
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	terrain.mesh = mesh
	var shape := HeightMapShape3D.new()
	shape.map_width = Settings.CELLS + 1
	shape.map_depth = Settings.CELLS + 1
	shape.map_data = _job.collision_heights
	collision.scale = Vector3.ONE * Settings.STEP
	collision.shape = shape
	triangle_count = _job.indices.size() / 3
	var start := Vector2(0.0, 80.0)
	explorer.reset_at(Vector3(start.x, _field.height(start.x, start.y) + 0.35, start.y))
	explorer.set_physics_process(true)


func toggle_flight() -> void:
	explorer.toggle_flight()
	if not explorer.flying:
		explorer.reset_at(explorer.spawn)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_F1:
				_lab.toggle_panel()
				get_viewport().set_input_as_handled()
			KEY_F2:
				toggle_flight()
				get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_lab.hide_panel()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _register_controls() -> void:
	var bindings: Dictionary[StringName, Key] = {
		"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
		"jump": KEY_SPACE, "run": KEY_SHIFT, "descend": KEY_CTRL,
	}
	for action: StringName in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key := InputEventKey.new()
			key.physical_keycode = bindings[action]
			InputMap.action_add_event(action, key)
