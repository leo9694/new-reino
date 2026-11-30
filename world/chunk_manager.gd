extends Node3D

const GroundMaterial = preload("res://rendering/ground_material.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const NatureLibrary = preload("res://rendering/nature_library.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Job = preload("res://world/chunk_job.gd")
const Chunk = preload("res://world/terrain_chunk.gd")

const BUDGET_USEC: int = 1800
const COLLISION_RADIUS: int = 1
const MAX_RADIUS: int = 4

var field: Field
var anchor := Vector2i.ZERO
var center := Vector2i.ZERO
var chunks: Dictionary[Vector2i, Chunk] = {}
var queue: Array[Vector2i] = []
var last_build_ms: float
var max_slice_ms: float
var completed: int
var build_total_ms: float
var radius: int = 2:
	set(value):
		radius = clampi(value, 1, MAX_RADIUS)
		_dirty = true

var _nature := NatureLibrary.new()
var _flora: Scatter
var _heading := Vector2i.ZERO
var _topology: PackedInt32Array
var _material: StandardMaterial3D
var _job: Job
var _job_key: Vector2i
var _amplitude: float
var _dirty: bool = true


func _ready() -> void:
	_topology = Grid.create_indices(Job.CELLS)
	_material = GroundMaterial.create()


func configure(settings: Settings) -> void:
	for chunk: Chunk in chunks.values():
		remove_child(chunk)
		chunk.queue_free()
	chunks.clear()
	queue.clear()
	_job = null
	field = Field.new(settings)
	_flora = Scatter.new(settings.world_seed)
	_amplitude = settings.amplitude
	completed = 0
	last_build_ms = 0.0
	build_total_ms = 0.0
	max_slice_ms = 0.0
	_dirty = true


func logical_key(local: Vector3) -> Vector2i:
	return anchor + Vector2i(floori(local.x / Job.SIZE), floori(local.z / Job.SIZE))


func origin_of(key: Vector2i) -> Vector2:
	return Vector2(key - anchor) * Job.SIZE


func set_anchor(next: Vector2i) -> void:
	anchor = next
	for key: Vector2i in chunks:
		_place(chunks[key], key)


func ready_to_walk(local: Vector3) -> bool:
	var chunk: Chunk = chunks.get(logical_key(local))
	return chunk != null and chunk.ground != null


func stream(local: Vector3, direction: Vector3) -> void:
	var current: Vector2i = logical_key(local)
	var heading := Vector2i(roundi(direction.x), roundi(direction.z))
	if _dirty or current != center or heading != _heading:
		center = current
		_heading = heading
		_replan()
		_dirty = false
	var started: int = Time.get_ticks_usec()
	_build_slice()
	if Time.get_ticks_usec() - started < BUDGET_USEC:
		_grow_one()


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
			chunk.visible = steps <= radius
			chunk.set_collision(steps <= COLLISION_RADIUS)
	if _job != null and distance(_job_key, center) > radius:
		_job = null
	queue.clear()
	for z: int in range(-radius, radius + 1):
		for x: int in range(-radius, radius + 1):
			var key: Vector2i = center + Vector2i(x, z)
			if not chunks.has(key) and (_job == null or key != _job_key):
				queue.append(key)
	queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _priority(a) < _priority(b))
	if _job != null and not queue.is_empty() and _priority(queue[0]) < _priority(_job_key) - 16:
		_job = null
		_replan()


func _priority(key: Vector2i) -> int:
	var offset: Vector2i = key - center
	return distance(key, center) * 32 + offset.length_squared() * 4 - (offset.x * _heading.x + offset.y * _heading.y) * 3


func _build_slice() -> void:
	var started: int = Time.get_ticks_usec()
	if _job == null:
		if queue.is_empty():
			return
		_job_key = queue.pop_front()
		_job = Job.new(field, _job_key, _topology, _amplitude, _flora)
	var finished: bool = _job.advance(started + BUDGET_USEC)
	if finished:
		var chunk := Chunk.new()
		_place(chunk, _job_key)
		chunk.publish(_job, _material)
		chunk.set_collision(distance(_job_key, center) <= COLLISION_RADIUS)
		chunks[_job_key] = chunk
		add_child(chunk)
	var took: int = Time.get_ticks_usec() - started
	_job.work_usec += took
	max_slice_ms = maxf(max_slice_ms, took / 1000.0)
	if finished:
		last_build_ms = _job.work_usec / 1000.0
		build_total_ms += last_build_ms
		completed += 1
		_job = null


func _place(chunk: Chunk, key: Vector2i) -> void:
	var origin: Vector2 = origin_of(key)
	chunk.position = Vector3(origin.x, 0, origin.y)


func _grow_one() -> void:
	var best: Chunk
	var best_priority: int = 10000
	for key: Vector2i in chunks:
		var chunk: Chunk = chunks[key]
		if chunk.visible and not chunk.pending.is_empty():
			var priority: int = _priority(key)
			if priority < best_priority:
				best = chunk
				best_priority = priority
	if best != null:
		best.grow(_nature)
