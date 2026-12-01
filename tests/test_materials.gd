extends SceneTree

const Generator = preload("res://procedural/geometry/procedural_material_generator.gd")

var failures: int


func _initialize() -> void:
	var materials: Array[Generator.Tile] = Generator.bake_set(128)
	var heights: Dictionary[int, bool] = {}
	var colors: Dictionary[int, bool] = {}
	for id: int in range(materials.size()):
		var tile: Generator.Tile = materials[id]
		check(tile.albedo.get_size() == Vector2i(128, 128) and tile.albedo.has_mipmaps(), "cor com mipmaps")
		check(tile.surface.get_size() == tile.albedo.get_size() and tile.surface.has_mipmaps(), "relevo com mipmaps")
		var seam: float = _seam_error(tile.albedo)
		check(seam < 0.09, "continuidade em %s (erro %.3f)" % [Generator.NAMES[id], seam])
		check(_seam_error(tile.surface) < 0.12, "continuidade do relevo em %s" % Generator.NAMES[id])
		heights[hash(tile.surface.get_data())] = true
		colors[hash(tile.albedo.get_data())] = true
	check(heights.size() == Generator.NAMES.size() and colors.size() == Generator.NAMES.size(), "receitas com cores e relevos distintos")
	var moss: Generator.Tile = Generator.bake(Generator.Kind.MOSS, 128)
	check(moss.surface.get_data() == materials[Generator.Kind.MOSS].surface.get_data(), "seed reproduz o material")
	var alternate: Generator.Tile = Generator.bake(Generator.Kind.MOSS, 128, 418)
	check(alternate.surface.get_data() != moss.surface.get_data(), "seed alternativa muda o material")
	print("Materiais: %d falhas." % failures)
	quit(1 if failures else 0)


func _seam_error(tile: Image) -> float:
	var total: float = 0.0
	var edge: int = tile.get_width() - 1
	for i: int in range(edge + 1):
		total += _distance_rgb(tile.get_pixel(0, i), tile.get_pixel(edge, i))
		total += _distance_rgb(tile.get_pixel(i, 0), tile.get_pixel(i, edge))
	return total / (2.0 * (edge + 1))


func _distance_rgb(first: Color, second: Color) -> float:
	var delta: Color = first - second
	return maxf(absf(delta.r), maxf(absf(delta.g), absf(delta.b)))


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
