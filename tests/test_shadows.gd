extends SceneTree

const Options = preload("res://core/configuration/visual_settings.gd")
const Patch = preload("res://procedural/geometry/contact_patch.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")

var failures: int


func _initialize() -> void:
	var options := Options.new()
	check(options.dynamic_shadows() and options.visible_contacts(), "perfil Leve híbrido")
	options.apply_profile(Options.Profile.ULTRA)
	check(not options.dynamic_shadows() and options.visible_contacts(), "Ultra Leve usa contato")
	options.apply_profile(Options.Profile.BALANCED)
	check(options.dynamic_shadows() and options.visible_contacts() and options.shadow_distance > 60.0,
			"Equilibrado amplia o alcance da luz")
	options.compare_without_shadows = true
	check(not options.dynamic_shadows() and not options.visible_contacts(), "comparação desliga as duas camadas")
	options.compare_without_shadows = false
	check(options.dynamic_shadows() and options.visible_contacts(), "comparação preserva os ajustes")
	_check_edge()
	print("Sombras: %d falhas." % failures)
	quit(1 if failures > 0 else 0)


func _check_edge() -> void:
	var field := Field.new(Settings.new())
	var topology: PackedInt32Array = Grid.create_indices(Patch.CELLS)
	var first := Grid.new(field, Vector2(-64, 0), Patch.CELLS, Patch.STEP, topology, true)
	var neighbor := Grid.new(field, Vector2.ZERO, Patch.CELLS, Patch.STEP, topology, true)
	while not first.advance(1000):
		pass
	while not neighbor.advance(1000):
		pass
	var patch := Patch.new()
	var prop := Scatter.Placement.new()
	prop.transform = Transform3D(Basis.IDENTITY, Vector3(63.8, 0, 22.0))
	patch.stamp(first, prop, Scatter.Kind.TREE, 0.375)
	check(not patch.indices.is_empty() and patch.indices.size() % 6 == 0, "topologia projetada")
	check(patch.vertices.size() == patch.uv.size() and patch.vertices.size() == patch.visibility.size(), "atributos alinhados")
	for index: int in patch.indices:
		check(index >= 0 and index < patch.vertices.size(), "índice válido")
	var crosses: bool = false
	for i: int in range(patch.vertices.size()):
		var point: Vector3 = patch.vertices[i]
		if point.x >= 64.0:
			crosses = crosses or point.x > 64.0
			var expected: float = neighbor.lattice_height(roundi((point.x - 64.0) / Patch.STEP), roundi(point.z / Patch.STEP))
			check(absf(point.y - Patch.OFFSET_Y - expected) < 0.0001, "projeção acompanha chunk vizinho")
		check(patch.visibility[i] == Vector2(0.375, 1.0), "máscara preserva categoria e corte")
	check(crosses, "contacto cruza borda sem recorte")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
