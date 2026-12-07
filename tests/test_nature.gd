extends SceneTree

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Job = preload("res://world/chunk_job.gd")
const Climate = preload("res://procedural/biomes/climate.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const Library = preload("res://rendering/nature_library.gd")
const Nature = preload("res://rendering/chunk_nature.gd")

const SEEDS: Array[int] = [0, 1, -42, 28491, 2147483647]
var failures: int


func _initialize() -> void:
	var topology: PackedInt32Array = Grid.create_indices(Job.CELLS)
	var bank := Library.new()
	var kinds: Dictionary[int, int] = {}
	var silhouettes: Dictionary[int, bool] = {}
	for seed_value: int in SEEDS:
		var settings := Settings.new()
		settings.world_seed = seed_value
		var field := Field.new(settings)
		var forest: Vector2i = field.climate.locate(Climate.Region.FOREST, Vector2i.ZERO)
		var desert: Vector2i = field.climate.locate(Climate.Region.DESERT, Vector2i.ZERO)
		var existing: Dictionary[Vector2, bool] = {}
		for key: Vector2i in [forest, forest + Vector2i.RIGHT, desert]:
			var job: Job = _build(field, seed_value, key, topology, settings.amplitude)
			for batch: int in job.groups:
				var kind: int = Scatter.kind_of(batch)
				silhouettes[batch] = true
				kinds[kind] = kinds.get(kind, 0) + job.groups[batch].size()
				for item: Scatter.Placement in job.groups[batch]:
					var local := Vector2(item.transform.origin.x, item.transform.origin.z)
					var point: Vector2 = local + Vector2(key) * Job.SIZE
					check(not existing.has(point), "posições únicas entre vizinhos")
					existing[point] = true
					check(local.x > 0.0 and local.x < Job.SIZE and local.y > 0.0 and local.y < Job.SIZE,
							"célula inteira possui um único chunk")
					var gap: float = _triangle_height(job, local) - item.transform.origin.y
					var rock: bool = kind in [Scatter.Kind.FOREST_ROCK, Scatter.Kind.DESERT_ROCK]
					var valid_depth: bool = gap >= 0.015 and gap <= 0.30 if rock else absf(gap - 0.045) < 0.002
					check(valid_depth, "apoio no triângulo em seed %d, objeto %d, %s (distância %.4f)" % [
						seed_value, kind, point, gap])
					var ground: Vector2 = job.surface_at(local)
					var aridity: float = field.climate.desert_weight(point.x, point.y)
					check(field.trail(point.x, point.y, 1.0 - ground.y, aridity) <= 0.72, "centro da trilha livre")
					if Scatter.is_biome_detail(kind):
						var forest_detail: bool = kind in [Scatter.Kind.FERN, Scatter.Kind.MUSHROOM]
						check(aridity < 0.38 if forest_detail else aridity > 0.62, "detalhe pertence ao bioma")
					if kind == Scatter.Kind.TREE:
						check(field.climate.desert_weight(point.x, point.y) < 1.0, "árvore fora de deserto puro")
			if key != forest:
				continue
			var repeated: Job = _build(Field.new(settings), seed_value, key, topology, settings.amplitude)
			check(_placements(job) == _placements(repeated), "natureza reproduzível fora da ordem de visita")
	check(kinds.size() == Scatter.LEGACY_KIND_COUNT, "todas as categorias do mundo clássico presentes")
	for kind: int in range(Scatter.LEGACY_KIND_COUNT):
		var bounds: Dictionary[AABB, bool] = {}
		for variant: int in range(Scatter.VARIANTS[kind]):
			if Scatter.is_canopy(kind) or kind == Scatter.Kind.FLOWER:
				check(silhouettes.has(kind + variant * Scatter.VARIANTS.size()), "variante principal ocorre no mundo")
			for tier: int in range(3):
				_check_mesh(bank, kind, tier, variant)
			bounds[bank.mesh_for(kind, 0, variant).get_aabb()] = true
		if Scatter.is_canopy(kind) or Scatter.is_rock(kind) or Scatter.is_biome_detail(kind) or kind == Scatter.Kind.FLOWER:
			check(bounds.size() == Scatter.VARIANTS[kind], "silhuetas distintas na categoria %d" % kind)
		if Scatter.is_rock(kind):
			var common: AABB = bank.mesh_for(kind, 0, 0).get_aabb()
			for tier: int in range(3):
				var landmark: AABB = bank.mesh_for(kind, tier, 1).get_aabb()
				check(landmark.size.y > common.size.y * 2.5, "marco rochoso reconhecível em todos os LODs")
	_check_regional_foliage(bank)
	print("Natureza: %d seeds, %d falhas." % [SEEDS.size(), failures])
	quit(1 if failures > 0 else 0)


func _check_regional_foliage(bank: Library) -> void:
	var nature := Nature.new()
	var painter := Nature.Painter.new()
	var crowns: int = 0
	for kind: int in range(Scatter.VARIANTS.size()):
		var node := MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.multimesh.mesh = bank.mesh_for(kind)
		nature.batches[kind] = node
		if not Scatter.is_canopy(kind) or kind == Scatter.Kind.CACTUS:
			continue
		for variant: int in range(Scatter.VARIANTS[kind]):
			for tier: int in range(3):
				var mesh: ArrayMesh = bank.mesh_for(kind, tier, variant)
				var data: Array = mesh.surface_get_arrays(0)
				var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
				var materials: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
				var bounds := AABB()
				for index: int in range(vertices.size()):
					if int(materials[index].x) in [Library.MaterialIds.Kind.LEAF, Library.Regional.DECIDUOUS_LEAF]:
						bounds = bounds.expand(vertices[index]) if bounds != AABB() else AABB(vertices[index], Vector3.ZERO)
				var context: String = "copa do objeto %d, LOD %d, variante %d" % [kind, tier, variant]
				check(bounds.end.y > mesh.get_aabb().end.y * 0.6 and bounds.size.x > 0.3 and bounds.size.z > 0.3,
						"folhagem presente no alto: " + context)
				if kind == Scatter.Kind.PALM:
					check(bounds.size.y > 1.0, "folhas arqueadas: " + context)
					_check_mesh(bank, kind, tier, variant)
				crowns += 1
	nature.apply_materials(painter, true)
	for kind: int in nature.batches:
		var node: MultiMeshInstance3D = nature.batches[kind]
		var base: BaseMaterial3D = node.multimesh.mesh.surface_get_material(0) as BaseMaterial3D
		if base.cull_mode == BaseMaterial3D.CULL_DISABLED:
			var override: ShaderMaterial = node.material_override as ShaderMaterial
			check(override != null and override.shader == painter.foliage.shader, "material de duas faces preservado: %d" % kind)
		if kind in [Scatter.Kind.PALM, Scatter.Kind.REEDS]:
			check(node.material_override == painter.foliage, "folhagem Painterly nas duas faces: %d" % kind)
		node.free()
	nature.batches.clear()
	print("Copas verificadas: %d combinações de espécie, variante e LOD." % crowns)


func _triangle_height(job: Job, local: Vector2) -> float:
	var scaled: Vector2 = local / Job.STEP
	var cell: Vector2i = Vector2i(scaled.floor())
	var relative: Vector2 = scaled - Vector2(cell)
	var at: int = (cell.y * Job.CELLS + cell.x) * 6 + (0 if relative.x + relative.y <= 1.0 else 3)
	var plane := Plane(job.grid.vertices[job.grid.indices[at]],
			job.grid.vertices[job.grid.indices[at + 1]], job.grid.vertices[job.grid.indices[at + 2]])
	return (plane.d - plane.normal.x * local.x - plane.normal.z * local.y) / plane.normal.y


func _check_mesh(bank: Library, kind: int, tier: int, variant: int) -> void:
	var mesh: ArrayMesh = bank.mesh_for(kind, tier, variant)
	var context: String = "objeto %d, LOD %d, variante %d" % [kind, tier, variant]
	check(mesh == bank.mesh_for(kind, tier, variant) and mesh.get_surface_count() == 1, "variante reutilizada: " + context)
	if mesh.get_surface_count() != 1:
		return
	var data: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var corners: int = indices.size() if not indices.is_empty() else vertices.size()
	var valid: bool = vertices.size() == normals.size() and vertices.size() > 0 and corners % 3 == 0
	check(valid, "atributos de malha: " + context)
	if not valid:
		return
	for i: int in range(0, corners, 3):
		var a: int = indices[i] if not indices.is_empty() else i
		var b: int = indices[i + 1] if not indices.is_empty() else i + 1
		var c: int = indices[i + 2] if not indices.is_empty() else i + 2
		var face: Vector3 = (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a])
		var normal: Vector3 = face.normalized()
		check(face.length_squared() > 0.0000000001 and normal.dot(normals[a]) > 0.32 and normals[a].is_normalized()
				and normal.dot(normals[b]) > 0.32 and normal.dot(normals[c]) > 0.32,
				"face válida e normal coerente: %s, triângulo %d" % [context, i / 3])
	if kind == Scatter.Kind.TREE:
		check(corners >= [900, 240, 3][tier] and corners <= [2850, 600, 237][tier],
				"orçamento de faces: " + context)
		if tier == 0:
			check(vertices.size() * 5 <= corners * 4, "copa reaproveita vértices: " + context)
	if kind == Scatter.Kind.FLOWER:
		check(corners <= [540, 160, 35][tier], "orçamento de flores: " + context)


func _build(field: Field, seed_value: int, key: Vector2i, indices: PackedInt32Array, amplitude: float) -> Job:
	var job := Job.new(field, key, indices, amplitude, Scatter.new(seed_value))
	while not job.advance(Time.get_ticks_usec() + 5000):
		pass
	return job


func _placements(job: Job) -> Dictionary[int, Array]:
	var result: Dictionary[int, Array] = {}
	for batch: int in job.groups:
		result[batch] = []
		for item: Scatter.Placement in job.groups[batch]:
			result[batch].append([item.transform, item.rank, item.tint])
	return result


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr(description)
