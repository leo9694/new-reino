extends Node3D

const Options = preload("res://core/configuration/visual_settings.gd")
const Nature = preload("res://rendering/chunk_nature.gd")
const Library = preload("res://rendering/nature_library.gd")
const Job = preload("res://world/chunk_job.gd")

var nature := Nature.new()
var groups: Dictionary[int, Array]
var pending: Array[int]
var terrain: MeshInstance3D
var heights: PackedFloat32Array
var ground: StaticBody3D
var _edge: MeshInstance3D


func publish(job: Job, material: Material) -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = job.grid.vertices
	arrays[Mesh.ARRAY_NORMAL] = job.grid.normals
	arrays[Mesh.ARRAY_INDEX] = job.grid.indices
	arrays[Mesh.ARRAY_COLOR] = job.colors
	arrays[Mesh.ARRAY_TEX_UV] = job.uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	heights = job.grid.collision_heights
	groups = job.groups
	pending = groups.keys()
	terrain = MeshInstance3D.new()
	terrain.mesh = mesh
	terrain.material_override = material
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)


func set_collision(enabled: bool) -> void:
	if enabled == (ground != null):
		return
	if not enabled:
		remove_child(ground)
		ground.queue_free()
		ground = null
		return
	var shape := HeightMapShape3D.new()
	shape.map_width = Job.CELLS + 1
	shape.map_depth = Job.CELLS + 1
	shape.map_data = heights
	var collider := CollisionShape3D.new()
	collider.position = Vector3(Job.SIZE * 0.5, 0.0, Job.SIZE * 0.5)
	collider.scale = Vector3.ONE * Job.STEP
	collider.shape = shape
	ground = StaticBody3D.new()
	ground.collision_mask = 0
	ground.add_child(collider)
	add_child(ground)


func grow(bank: Library, options: Options, gap: float) -> void:
	if pending.is_empty():
		return
	var kind: int = pending.pop_front()
	nature.create(self, bank, kind, groups[kind], options, gap)
	groups.erase(kind)


func show_edge(enabled: bool, line_material: Material) -> void:
	if _edge != null:
		_edge.visible = enabled
		return
	if not enabled:
		return
	var border := ImmediateMesh.new()
	border.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, line_material)
	for row: int in range(4):
		for i: int in range(Job.CELLS):
			match row:
				0: _edge_point(border, i, 0)
				1: _edge_point(border, Job.CELLS, i)
				2: _edge_point(border, Job.CELLS - i, Job.CELLS)
				3: _edge_point(border, 0, Job.CELLS - i)
	_edge_point(border, 0, 0)
	border.surface_end()
	_edge = MeshInstance3D.new()
	_edge.mesh = border
	_edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_edge)


func _edge_point(border: ImmediateMesh, x: int, z: int) -> void:
	var y: float = float(heights[z * (Job.CELLS + 1) + x]) * Job.STEP
	border.surface_add_vertex(Vector3(x * Job.STEP, y + 0.08, z * Job.STEP))
