extends Node3D

const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const Nature = preload("res://rendering/chunk_nature.gd")
const Library = preload("res://rendering/nature_library.gd")
const WaterMesh = preload("res://procedural/hydrology/water_mesh_generator.gd")
const Job = preload("res://world/chunk_job.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")

var nature := Nature.new()
var groups: Dictionary[int, Array]
var pending: Array[int]
var terrain: MeshInstance3D
var water: MeshInstance3D
var water_volume: WaterMesh.Volume
var flora_water: Riverbed
var _water_lakes: Array[Depressions.Lake] = []
var contacts: MeshInstance3D
var heights: PackedFloat32Array
var ground: StaticBody3D
var _edge: MeshInstance3D
var _floating_batches: Array[MultiMeshInstance3D] = []
var _aquatic_batches: Dictionary[int, Array] = {}
var _ice_slots: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]


func publish(job: Job, material: Material, contact_material: Material, water_material: Material = null) -> void:
	flora_water = job.riverbed
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = job.grid.vertices
	arrays[Mesh.ARRAY_NORMAL] = job.grid.normals
	arrays[Mesh.ARRAY_INDEX] = job.grid.indices
	arrays[Mesh.ARRAY_COLOR] = job.colors
	arrays[Mesh.ARRAY_TEX_UV] = job.uv
	arrays[Mesh.ARRAY_TEX_UV2] = job.paint_uv
	var flags: int = 0
	if job.biome_recipes.x >= 0:
		arrays[Mesh.ARRAY_CUSTOM0] = job.biome_surface
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if not job.aquatic_bed.is_empty():
		arrays[Mesh.ARRAY_CUSTOM1] = job.aquatic_bed
		flags |= Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	heights = job.grid.collision_heights
	groups = job.groups
	pending = groups.keys()
	terrain = MeshInstance3D.new()
	terrain.mesh = mesh
	terrain.material_override = material
	if job.biome_recipes.x >= 0:
		terrain.set_instance_shader_parameter(&"biome_style", Vector3(job.biome_recipes))
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)
	if job.water_mesh != null and water_material != null:
		var surface: ArrayMesh = job.water_mesh.mesh()
		if surface != null:
			water = MeshInstance3D.new()
			water.mesh = surface
			water_volume = job.water_volume
			water.material_override = water_material
			if job.water_style.size() == 4:
				water.set_instance_shader_parameter(&"biome_water_nw", job.water_style[0])
				water.set_instance_shader_parameter(&"biome_water_ne", job.water_style[1])
				water.set_instance_shader_parameter(&"biome_water_sw", job.water_style[2])
				water.set_instance_shader_parameter(&"biome_water_se", job.water_style[3])
				if job.water_glow != Vector4.ZERO:
					water.set_instance_shader_parameter(&"biome_water_glow", job.water_glow)
			water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(water)
			_water_lakes.assign(job.water_mesh.lakes)
			update_lakes()
	var patch: ArrayMesh = job.contacts.build()
	if patch != null:
		contacts = MeshInstance3D.new()
		contacts.mesh = patch
		contacts.material_override = contact_material
		contacts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(contacts)


func update_lakes() -> void:
	if water == null or _water_lakes.is_empty():
		return
	var slots: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	var frozen: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	for i: int in range(_water_lakes.size()):
		@warning_ignore("integer_division")
		var lane: int = i / 4
		var values: Vector4 = slots[lane]
		values[i % 4] = _water_lakes[i].level_drop()
		slots[lane] = values
		values = frozen[lane]
		values[i % 4] = _water_lakes[i].ice_cover
		frozen[lane] = values
	water.set_instance_shader_parameter(&"lake_drop_a", slots[0])
	water.set_instance_shader_parameter(&"lake_drop_b", slots[1])
	water.set_instance_shader_parameter(&"lake_drop_c", slots[2])
	if frozen != _ice_slots:
		water.set_instance_shader_parameter(&"lake_ice_a", frozen[0])
		water.set_instance_shader_parameter(&"lake_ice_b", frozen[1])
		water.set_instance_shader_parameter(&"lake_ice_c", frozen[2])
		_ice_slots = frozen


func apply_shadows(options: Options, gap: float) -> void:
	var casts: bool = options.dynamic_shadows() and gap < options.shadow_distance + 46.0
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if contacts != null:
		contacts.visible = options.visible_contacts()
		contacts.visibility_range_end = options.contact_horizon() + 40.0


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


func surface_height(point: Vector2) -> float:
	var grid: Vector2 = (point / Job.STEP).clamp(Vector2.ZERO, Vector2.ONE * (Job.CELLS - 0.001))
	var cell := Vector2i(grid.floor())
	var uv: Vector2 = grid - Vector2(cell)
	var row: int = Job.CELLS + 1
	var corner: int = cell.y * row + cell.x
	var a: float = heights[corner]
	var b: float = heights[corner + 1]
	var c: float = heights[corner + row]
	var d: float = heights[corner + row + 1]
	if uv.x + uv.y <= 1.0:
		return (a + (b - a) * uv.x + (c - a) * uv.y) * Job.STEP
	return (d + (c - d) * (1.0 - uv.x) + (b - d) * (1.0 - uv.y)) * Job.STEP


func grow(bank: Library, options: Options, gap: float) -> int:
	if pending.is_empty():
		return -1
	var batch: int = pending.pop_front()
	nature.create(self, bank, batch, groups[batch], options, gap)
	if Job.Scatter.kind_of(batch) == Job.Scatter.Kind.FLOATING_LEAF:
		_floating_batches.append(nature.batches[batch])
	elif Job.Scatter.kind_of(batch) == Job.Scatter.Kind.AQUATIC:
		_aquatic_batches[batch] = groups[batch]
	groups.erase(batch)
	return batch


func float_leaves(rain: float, groundwater: float, losses: float) -> void:
	for key: int in _aquatic_batches:
		var batch: MultiMesh = nature.batches[key].multimesh
		if not nature.batches[key].visible:
			continue
		var floating: bool = Job.Scatter.variant_of(key) % Job.Aquatic.FORM_COUNT == Job.Aquatic.Form.FLOATING
		for i: int in range(batch.visible_instance_count):
			var placement: Job.Scatter.Placement = _aquatic_batches[key][i]
			var transform_at: Transform3D = placement.transform
			var flat := Vector2(transform_at.origin.x, transform_at.origin.z)
			var bed: float = surface_height(flat)
			var depth: float = Job.Field.Geography.SEA_LEVEL - bed
			if depth <= 0.0 and water_volume != null:
				depth = water_volume.depth_at(Vector3(flat.x, bed + 0.018, flat.y), rain, groundwater, losses)
			if depth < 0.10:
				transform_at.origin.y = bed - 6.0
			elif floating:
				transform_at.origin.y = bed + depth + 0.018
			if absf(batch.get_instance_transform(i).origin.y - transform_at.origin.y) > 0.009:
				batch.set_instance_transform(i, transform_at)
	if _floating_batches.is_empty() or water_volume == null:
		return
	for node: MultiMeshInstance3D in _floating_batches:
		if not node.visible:
			continue
		var batch: MultiMesh = node.multimesh
		for i: int in range(batch.visible_instance_count):
			var leaf: Transform3D = batch.get_instance_transform(i)
			var ground: float = surface_height(Vector2(leaf.origin.x, leaf.origin.z))
			var point := Vector3(leaf.origin.x, ground, leaf.origin.z)
			var depth: float = water_volume.depth_at(point, rain, groundwater, losses)
			var level: float = ground + depth + 0.019 if depth > 0.035 else ground - 0.24
			if absf(leaf.origin.y - level) > 0.009:
				leaf.origin.y = level
				batch.set_instance_transform(i, leaf)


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
