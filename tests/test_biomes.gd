extends SceneTree

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Art = preload("res://core/configuration/art_settings.gd")
const Palette = preload("res://rendering/world_palette.gd")
const Climate = preload("res://procedural/biomes/climate.gd")
const Job = preload("res://world/chunk_job.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")

const SEEDS: Array[int] = [0, 1, -42, 28491, 2147483647]
var failures: int


func _initialize() -> void:
	_check_paint()
	var topology: PackedInt32Array = Grid.create_indices(Job.CELLS)
	var sites: Array[Vector2i] = [Vector2i(-1, -1), Vector2i.ZERO, Vector2i(-2, -3),
			Vector2i(2047, -2048), Vector2i(-98, 117)]
	for case_index: int in range(SEEDS.size()):
		var seed_value: int = SEEDS[case_index]
		var settings := Settings.new()
		settings.world_seed = seed_value
		var field := Field.new(settings)
		var key: Vector2i = sites[case_index]
		var context: String = "seed %d, chunk %s" % [seed_value, key]
		var main: Job = build(field, key, topology, settings.amplitude)
		var east: Job = build(field, key + Vector2i.RIGHT, topology, settings.amplitude)
		var south: Job = build(field, key + Vector2i.DOWN, topology, settings.amplitude)
		var repeated: Job = build(Field.new(settings), key, topology, settings.amplitude)
		check(main.grid.vertices == repeated.grid.vertices and main.colors == repeated.colors
				and main.paint_uv == repeated.paint_uv, "reprodução do terreno e pigmento")
		var line: int = Job.CELLS + 1
		for i: int in range(line):
			_same_edge(main, i * line + Job.CELLS, east, i * line, context + " leste")
			_same_edge(main, Job.CELLS * line + i, south, i, context + " sul")
		var forest: Vector2 = _locate(field, Climate.Region.FOREST)
		var desert: Vector2 = _locate(field, Climate.Region.DESERT)
		var transition: Vector2 = _locate(field, Climate.Region.TRANSITION)
		check(field.climate.desert_weight(forest.x, forest.y) < 0.12, "localiza floresta")
		check(field.climate.desert_weight(desert.x, desert.y) > 0.88, "localiza deserto")
		var blend: float = field.climate.desert_weight(transition.x, transition.y)
		check(blend > 0.25 and blend < 0.75, "localiza transição")
		_check_route(field, forest, desert)
	print("Biomas: %d seeds, %d falhas." % [SEEDS.size(), failures])
	quit(1 if failures > 0 else 0)


func _check_paint() -> void:
	var look := Art.new()
	var climate := Climate.Sample.new()
	climate.altitude = 10.0
	climate.humidity = 0.49
	climate.desert = 0.46
	var original: Color = Palette.ground(climate, 0.62, 30.0)
	look.transition = 0.0
	check(original != Palette.ground(climate, 0.62, 30.0, Palette.Overlay.OFF, Vector3.UP, look),
			"o controle altera a cor da transição")
	look.saturation = 0.0
	var mono: Color = Palette.ground(climate, 0.62, 30.0, Palette.Overlay.OFF, Vector3.UP, look)
	check(is_equal_approx(mono.r, mono.g) and is_equal_approx(mono.g, mono.b), "saturação zero gera cinza")


func _same_edge(a: Job, i: int, b: Job, j: int, context: String) -> void:
	check(a.grid.vertices[i].y == b.grid.vertices[j].y and a.grid.normals[i] == b.grid.normals[j]
			and a.colors[i] == b.colors[j] and a.grid.tint[i] == b.grid.tint[j]
			and a.paint_uv[i] == b.paint_uv[j], "borda contínua: %s, vértice %d" % [context, i])


func _locate(field: Field, region: Climate.Region) -> Vector2:
	return Vector2(field.climate.locate(region, Vector2i.ZERO)) * Job.SIZE + Vector2(32, 32)


func _check_route(field: Field, start: Vector2, finish: Vector2) -> void:
	var steps: int = maxi(2, ceili(start.distance_to(finish)))
	var previous: float = field.climate.desert_weight(start.x, start.y)
	var saw_transition: bool = false
	for i: int in range(1, steps + 1):
		var point: Vector2 = start.lerp(finish, float(i) / steps)
		var weight: float = field.climate.desert_weight(point.x, point.y)
		check(absf(weight - previous) < 0.10, "rota sem salto climático")
		saw_transition = saw_transition or (weight > 0.35 and weight < 0.65)
		previous = weight
	check(saw_transition, "rota atravessa faixa de mistura")


func build(field: Field, key: Vector2i, indices: PackedInt32Array, amplitude: float) -> Job:
	var job := Job.new(field, key, indices, amplitude)
	while not job.advance(Time.get_ticks_usec() + 5000):
		pass
	return job


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr(description)
