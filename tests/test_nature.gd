extends SceneTree

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Job = preload("res://world/chunk_job.gd")
const Climate = preload("res://procedural/biomes/climate.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const Library = preload("res://rendering/nature_library.gd")

const SEEDS: Array[int] = [0, 1, -42, 28491, 2147483647]
var failures: int


func _initialize() -> void:
	var topology: PackedInt32Array = Grid.create_indices(Job.CELLS)
	var bank := Library.new()
	var kinds: Dictionary[int, int] = {}
	for seed_value: int in SEEDS:
		var settings := Settings.new()
		settings.world_seed = seed_value
		var field := Field.new(settings)
		var forest: Vector2i = field.climate.locate(Climate.Region.FOREST, Vector2i.ZERO)
		var desert: Vector2i = field.climate.locate(Climate.Region.DESERT, Vector2i.ZERO)
		var existing: Dictionary[Vector2, bool] = {}
		for key: Vector2i in [forest, forest + Vector2i.RIGHT, desert]:
			var job: Job = _build(field, seed_value, key, topology, settings.amplitude)
			for kind: int in job.groups:
				kinds[kind] = kinds.get(kind, 0) + job.groups[kind].size()
				for item: Scatter.Placement in job.groups[kind]:
					var local := Vector2(item.transform.origin.x, item.transform.origin.z)
					var point: Vector2 = local + Vector2(key) * Job.SIZE
					check(not existing.has(point), "posições únicas entre vizinhos")
					existing[point] = true
					check(local.x > 0.0 and local.x < Job.SIZE and local.y > 0.0 and local.y < Job.SIZE,
							"célula inteira possui um único chunk")
					check(item.transform.origin.y <= job.surface_at(local).x + 0.0001, "posição segue malha")
					if kind == Scatter.Kind.TREE:
						check(field.climate.desert_weight(point.x, point.y) < 1.0, "árvore fora de deserto puro")
			if key != forest:
				continue
			var repeated: Job = _build(Field.new(settings), seed_value, key, topology, settings.amplitude)
			check(_placements(job) == _placements(repeated), "natureza reproduzível fora da ordem de visita")
	check(kinds.size() == 8, "todas as categorias presentes")
	for kind: int in range(8):
		var mesh: ArrayMesh = bank.mesh_for(kind)
		check(mesh == bank.mesh_for(kind) and mesh.get_surface_count() == 1, "variantes reutilizadas")
		var data: Array = mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		for i: int in range(0, vertices.size(), 3):
			check((vertices[i + 2] - vertices[i]).cross(vertices[i + 1] - vertices[i]).length_squared() > 0.0000000001
					and normals[i].is_normalized(), "faces decorativas válidas")
	print("Natureza: %d seeds, %d falhas." % [SEEDS.size(), failures])
	quit(1 if failures > 0 else 0)


func _build(field: Field, seed_value: int, key: Vector2i, indices: PackedInt32Array, amplitude: float) -> Job:
	var job := Job.new(field, key, indices, amplitude, Scatter.new(seed_value))
	while not job.advance(Time.get_ticks_usec() + 5000):
		pass
	return job


func _placements(job: Job) -> Dictionary[int, Array]:
	var result: Dictionary[int, Array] = {}
	for kind: int in job.groups:
		result[kind] = []
		for item: Scatter.Placement in job.groups[kind]:
			result[kind].append([item.transform, item.rank])
	return result


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr(description)
