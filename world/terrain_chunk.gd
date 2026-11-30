extends Node3D

const Job = preload("res://world/chunk_job.gd")

var terrain: MeshInstance3D
var heights: PackedFloat32Array
var ground: StaticBody3D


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
