extends RefCounted

const Generator = preload("res://procedural/geometry/procedural_material_generator.gd")
const Biomes = preload("res://procedural/geometry/biome_materials.gd")

var colors := Texture2DArray.new()
var surfaces := Texture2DArray.new()
var small_colors := Texture2DArray.new()
var small_surfaces := Texture2DArray.new()
var biome_colors := Texture2DArray.new()
var bed_patterns: ImageTexture
var preview_budget_mib: int = 8:
	set(value):
		preview_budget_mib = clampi(value, 1, 32)
		_trim_previews()
var ready: bool
var elapsed_ms: float
var _thread := Thread.new()
var _started: int
var _tiles: Array[Generator.Tile] = []
var _previews: Dictionary[Vector2i, ImageTexture] = {}
var _recent: Array[Vector2i] = []
var _preview_bytes: int


func start() -> void:
	_started = Time.get_ticks_msec()
	if _thread.start(_bake) != OK:
		push_error("Falha ao iniciar a geração das texturas procedurais.")


func poll() -> bool:
	if ready or not _thread.is_started() or _thread.is_alive():
		return false
	var baked: Dictionary = _thread.wait_to_finish()
	_tiles.assign(baked.library)
	var regional: Array[Image] = []
	regional.assign(baked.regional)
	var regional_ready: bool = biome_colors.create_from_images(regional) == OK
	bed_patterns = ImageTexture.create_from_image(baked.bed)
	var albedo: Array[Image] = []
	var detail: Array[Image] = []
	var low_albedo: Array[Image] = []
	var low_detail: Array[Image] = []
	for tile: Generator.Tile in _tiles:
		albedo.append(tile.albedo)
		detail.append(tile.surface)
		low_albedo.append(_sized(tile.albedo, 128))
		low_detail.append(_sized(tile.surface, 128))
	ready = regional_ready and colors.create_from_images(albedo) == OK and surfaces.create_from_images(detail) == OK
	ready = ready and small_colors.create_from_images(low_albedo) == OK and small_surfaces.create_from_images(low_detail) == OK
	elapsed_ms = Time.get_ticks_msec() - _started
	if not ready:
		push_error("Falha ao publicar as texturas procedurais.")
	return ready


static func _bake() -> Dictionary:
	return {"library": Generator.bake_set(), "regional": Biomes.bake(), "bed": Generator.bake_bed_patterns()}


func close() -> void:
	if _thread.is_started():
		_thread.wait_to_finish()


func preview(kind: int, channel: int = 0) -> ImageTexture:
	var key := Vector2i(kind, channel)
	_recent.erase(key)
	_recent.append(key)
	if not _previews.has(key):
		_previews[key] = texture_for(_tiles[kind], channel)
		_preview_bytes += _preview_cost(_previews[key])
	var result: ImageTexture = _previews[key]
	_trim_previews()
	return result


func replace_layer(kind: int, source: Generator.Tile) -> void:
	var tile := Generator.Tile.new()
	tile.albedo = _sized(source.albedo, 256)
	tile.surface = _sized(source.surface, 256)
	colors.update_layer(tile.albedo, kind)
	surfaces.update_layer(tile.surface, kind)
	small_colors.update_layer(_sized(tile.albedo, 128), kind)
	small_surfaces.update_layer(_sized(tile.surface, 128), kind)
	_tiles[kind] = tile
	for channel: int in range(3):
		_remove_preview(Vector2i(kind, channel))


func _trim_previews() -> void:
	while _preview_bytes > preview_budget_mib * 1048576 and not _recent.is_empty():
		_remove_preview(_recent[0])


func _remove_preview(key: Vector2i) -> void:
	_recent.erase(key)
	if _previews.has(key):
		_preview_bytes -= _preview_cost(_previews[key])
		_previews.erase(key)


static func _preview_cost(texture: Texture2D) -> int:
	return texture.get_width() * texture.get_height() * 4


static func _sized(source: Image, side: int) -> Image:
	if source.get_width() == side:
		return source
	var image: Image = source.duplicate()
	image.clear_mipmaps()
	image.resize(side, side, Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	return image


static func texture_for(tile: Generator.Tile, channel: int) -> ImageTexture:
	var image: Image = tile.albedo
	if channel != 0:
		image = Image.create_empty(tile.surface.get_width(), tile.surface.get_height(), false, Image.FORMAT_RGB8)
		for y: int in range(image.get_height()):
			for x: int in range(image.get_width()):
				var packed: Color = tile.surface.get_pixel(x, y)
				if channel == 1:
					image.set_pixel(x, y, Color(packed.r, packed.r, packed.r))
				else:
					var xy := Vector2(packed.g - 0.5, packed.b - 0.5) * 2.0
					image.set_pixel(x, y, Color(packed.g, packed.b, 0.5 + sqrt(maxf(0.0, 1.0 - xy.length_squared())) * 0.5))
		image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
