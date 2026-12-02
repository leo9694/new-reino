extends SceneTree

const Ecology = preload("res://procedural/flora/world_ecology.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const State = preload("res://procedural/flora/flora_state.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")

var _field := Field.new(Settings.new())


func _initialize() -> void:
	var folder: String = "user://flora_world_audit_%d" % OS.get_process_id()
	var ecology := Ecology.new(28491, folder)
	var first := Vector2i.ZERO
	ecology.move(Soil.center(first))
	for frame: int in range(100):
		ecology.update(36, 1.0, _soil)
	var cell: Ecology.Population.Cell = ecology.population.cells[first]
	var saved: Array = State.cell_row(first, cell)
	var good: bool = cell.last_day == 36 and ecology.population.cells.size() == 49
	ecology.flush()
	for step: int in range(1, 4):
		ecology.move(Soil.center(Vector2i(step * 50, -step * 50)))
		for frame: int in range(100):
			ecology.update(36, 1.0, _soil)
		good = good and ecology.population.cells.size() <= Ecology.MAX_CACHED
	good = good and not ecology.population.cells.has(first) and ecology.unloaded > 0
	ecology = Ecology.new(28491, folder)
	ecology.move(Soil.center(first))
	ecology.update(36, 1.0, _soil)
	cell = ecology.population.cells[first]
	good = good and cell.last_day == 36 and State.cell_row(first, cell) == saved
	for frame: int in range(500):
		ecology.update(1000, 1.0, _soil)
	good = good and cell.last_day == 1000 and not ecology.visual_state().is_empty()
	var stock: float = ecology.query_resource(first, Ecology.Resources.Kind.ORGANIC)
	var consumed: float = ecology.consume_resource(first, Ecology.Resources.Kind.ORGANIC, stock + 1.0)
	good = good and is_equal_approx(consumed, stock) and ecology.query_resource(first, Ecology.Resources.Kind.ORGANIC) == 0.0
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Ecologia do mundo: %d falhas." % int(not good))
	quit(int(not good))


func _soil(key: Vector2i) -> Soil:
	return Soil.sample(_field, key)
