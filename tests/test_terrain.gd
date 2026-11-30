extends SceneTree

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/height_field.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Demo = preload("res://scenes/terrain_demo.gd")
const SCENE = preload("res://scenes/terrain_demo.tscn")
const SEEDS: Array[int] = [0, 1, -42, 28491, 2147483647]

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hashes: Dictionary[int, bool] = {}
	var cells: int = 32
	var topology: PackedInt32Array = Grid.create_indices(cells)
	var origin := Vector2(-64, -32)
	for seed_value: int in SEEDS:
		var settings := Settings.new()
		settings.world_seed = seed_value
		var field := Field.new(settings)
		var edge_origin: Vector2 = origin + Vector2(cells * Settings.STEP, 0)
		var a: Grid = build(field, origin, cells, topology)
		var b: Grid = build(field, edge_origin, cells, topology)
		var again: Grid = build(Field.new(settings), origin, cells, topology, 0)
		check(a.vertices == again.vertices and a.normals == again.normals and a.tint == again.tint,
				"seed e ordem de processamento reproduzíveis")
		hashes[hash(a.vertices)] = true
		check(a.indices == topology and a.indices.size() == cells * cells * 6, "topologia reutilizável")
		check(a.vertices.size() == (cells + 1) * (cells + 1), "contagem de vértices")
		var valid: bool = true
		for i: int in range(a.vertices.size()):
			valid = valid and a.vertices[i].is_finite() and a.normals[i].is_normalized()
			valid = valid and a.normals[i].y > 0.0 and a.tint[i] >= 0.0 and a.tint[i] <= 1.0
		for i: int in range(0, a.indices.size(), 3):
			var p: int = a.indices[i]
			var q: int = a.indices[i + 1]
			var r: int = a.indices[i + 2]
			if mini(p, mini(q, r)) < 0 or maxi(p, maxi(q, r)) >= a.vertices.size():
				valid = false
				break
			valid = valid and (a.vertices[r] - a.vertices[p]).cross(a.vertices[q] - a.vertices[p]).y > 0.0
		check(valid, "triângulos, winding, vértices, normais e máscaras válidos")
		for row: int in range(cells + 1):
			var left: int = row * (cells + 1) + cells
			var right: int = row * (cells + 1)
			check(a.vertices[left] == b.vertices[right] and a.normals[left] == b.normals[right]
					and a.tint[left] == b.tint[right], "continuidade na borda compartilhada")
	check(hashes.size() == SEEDS.size(), "relevo distinto para as cinco seeds")
	await _test_scene()
	print("Terreno e cena: %d seeds, %d falhas." % [SEEDS.size(), failures])
	quit(1 if failures > 0 else 0)


func _test_scene() -> void:
	var demo: Demo = SCENE.instantiate()
	root.add_child(demo)
	if not await _wait_for_generation(demo, 1):
		return
	var old_mesh: Mesh = demo.terrain.mesh
	var cancelled := Settings.new()
	cancelled.world_seed = -42
	demo.request_generation(cancelled)
	var requested := Settings.new()
	requested.world_seed = 1
	demo.request_generation(requested)
	check(demo.terrain.mesh == old_mesh, "malha anterior disponível durante regeneração")
	if not await _wait_for_generation(demo, 2):
		return
	check(demo.generation_id == 2 and demo.settings.world_seed == 1, "publicação da última solicitação")
	check(demo.terrain.mesh != old_mesh and demo.terrain.mesh.get_surface_count() == 1, "nova malha publicada")
	check(demo.collision.shape != null and demo.triangle_count == 32768, "colisão e triângulos da cena")
	for i: int in range(45):
		await physics_frame
	check(demo.explorer.is_on_floor(), "personagem assenta no terreno")
	_check_collision_grid(demo)
	var point: Vector3 = demo.explorer.position
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 3.0, point - Vector3.UP * 4.0, 1)
	var hit: Dictionary = demo.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty(), "raio encontra a superfície")
	if not hit.is_empty():
		var surface: Vector3 = hit["position"]
		check(absf(surface.y - point.y) < 0.12, "posição do personagem acompanha a superfície")
	demo.toggle_flight()
	check(demo.explorer.flying and demo.explorer.collision_mask == 0, "modo de inspeção")
	demo.toggle_flight()
	check(not demo.explorer.flying and demo.explorer.collision_mask == 1, "retorno à exploração a pé")
	await _test_laboratory(demo)


func _test_laboratory(demo: Demo) -> void:
	var fields: Array[Node] = demo.find_children("*", "SpinBox", true, false)
	check(fields.size() == 4, "campos do laboratório")
	if fields.size() != 4:
		return
	var seed_input: SpinBox = fields[0]
	seed_input.get_line_edit().text = "-126"
	_press_button(demo, "Regenerar ambiente")
	check(demo.settings.world_seed == -126, "laboratório aplica o texto editado")
	_press_button(demo, "Restaurar")
	if await _wait_for_generation(demo, 3):
		check(demo.settings.world_seed == Settings.DEFAULT_SEED, "restauração prevalece sobre o valor editado")


func _press_button(demo: Demo, title: String) -> void:
	for node: Node in demo.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == title:
			button.pressed.emit()
			return
	check(false, "botão encontrado: " + title)


func _check_collision_grid(demo: Demo) -> void:
	var field := Field.new(demo.settings)
	var space: PhysicsDirectSpaceState3D = demo.get_world_3d().direct_space_state
	for cell: Vector2 in [Vector2(-34, -20), Vector2(8, 10), Vector2(12, 38), Vector2(50, -74)]:
		var step: float = Settings.STEP
		var a: float = field.height(cell.x, cell.y)
		var b: float = field.height(cell.x + step, cell.y)
		var c: float = field.height(cell.x, cell.y + step)
		var d: float = field.height(cell.x + step, cell.y + step)
		for offset: Vector2 in [Vector2(0.33, 0.44), Vector2(0.76, 0.53)]:
			var p: Vector2 = cell + offset * step
			var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, 110, p.y), Vector3(p.x, -110, p.y), 1)
			var hit: Dictionary = space.intersect_ray(ray)
			if hit.is_empty():
				check(false, "altura física existe na célula " + str(p))
				continue
			var surface: Vector3 = hit["position"]
			var expected: float
			if offset.x + offset.y <= 1.0:
				expected = a + (b - a) * offset.x + (c - a) * offset.y
			else:
				expected = d + (c - d) * (1.0 - offset.x) + (b - d) * (1.0 - offset.y)
			check(absf(surface.y - expected) < 0.015, "diagonal física coincide com a malha em " + str(p))


func _wait_for_generation(demo: Demo, expected: int) -> bool:
	for frame: int in range(300):
		if demo.generation_id >= expected:
			return true
		await process_frame
	check(false, "tempo limite da geração")
	return false


func build(field: Field, origin: Vector2, cells: int, topology: PackedInt32Array,
		budget_usec: int = 100_000) -> Grid:
	var grid := Grid.new(field, origin, cells, Settings.STEP, topology)
	while not grid.advance(budget_usec):
		pass
	return grid


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr(description)
