extends RefCounted
## CPU-only image generation. The renderer uploads and shares completed tiles.

const Recipes = preload("res://procedural/geometry/material_recipes.gd")
const Kind = Recipes.Kind

const NAMES: Array[String] = ["Solo com grama", "Solo com musgo", "Terra exposta", "Areia desértica",
		"Rocha", "Casca de árvore", "Folhagem", "Vegetação seca", "Cacto", "Folhas caídas", "Cascalho mineral",
		"Prado dourado", "Ardósia azul", "Arenito", "Trilha de terra clara", "Pétalas"]
const Palette = preload("res://procedural/geometry/material_palette.gd")
const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Cells = preload("res://procedural/geometry/material_cell_field.gd")
const Strokes = preload("res://procedural/geometry/material_strokes.gd")

class Tile:
	var albedo: Image
	var surface: Image


static func bake_water_pattern() -> Image:
	const WATER_SIZE: int = 64
	var image := Image.create_empty(WATER_SIZE, WATER_SIZE, false, Image.FORMAT_RGB8)
	var noise: FastNoiseLite = NoiseFactory.create(4221, "aquatic_wash", 1.0, 3)
	for row: int in range(WATER_SIZE):
		for col: int in range(WATER_SIZE):
			var uv := Vector2(float(col), float(row)) / WATER_SIZE
			var bend: float = _periodic(noise, uv, Vector2(5.0, 5.0))
			var crest: float = 0.5 + 0.5 * sin(TAU * (uv.y * 7.0 + uv.x * 2.0) + bend * 4.5)
			var pigment: float = 0.5 + _periodic(noise, uv + Vector2(0.32, 0.56), Vector2(13.0, 8.0)) * 0.8
			image.set_pixel(col, row, Color(crest, pigment, clampf(bend + 0.5, 0.0, 1.0)))
	image.generate_mipmaps()
	return image


static func bake_bed_patterns() -> Image:
	const SIZE: int = 64
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var wash: FastNoiseLite = NoiseFactory.create(8237, "aquatic_sediment", 1.0, 3)
	var rng: RandomNumberGenerator = Seed.generator(8237, "aquatic_gravel", Vector2i.ZERO, Seed.AQUATIC_HABITAT_VERSION)
	var gravel := Cells.new(Vector2i(11, 8), rng)
	for y: int in range(SIZE):
		for x: int in range(SIZE):
			var uv := Vector2(float(x), float(y)) / SIZE
			var broad: float = _periodic(wash, uv, Vector2(6.0, 5.0))
			var fine: float = _periodic(wash, uv, Vector2(22.0, 19.0))
			var ripple: float = 0.5 + sin(TAU * (uv.x * 3.0 + uv.y * 9.0) + broad * 6.0) * 0.5
			var organic: float = smoothstep(-0.14, 0.22, broad + fine * 0.47)
			var cell: Vector4 = gravel.sample(uv + Vector2.ONE * broad * 0.018, 0.18)
			image.set_pixel(x, y, Color(ripple, 0.5 + broad * 0.39 + fine * 0.20,
					cell.x * (0.48 + 0.52 * cell.y), organic))
	image.generate_mipmaps()
	return image


static func bake_set(size: int = 256) -> Array[Tile]:
	var result: Array[Tile] = []
	for id: int in range(NAMES.size()):
		result.append(bake(id, size))
	return result


static func bake(kind: int, requested_size: int = 256, seed_value: int = 0,
		detail: float = 1.0, tint: Color = Color.WHITE) -> Tile:
	var size: int = 512 if requested_size >= 512 else (128 if requested_size <= 128 else 256)
	var wash: FastNoiseLite = NoiseFactory.create(seed_value + 631 + kind, "manchas", 1.0, 4)
	var marks: FastNoiseLite = NoiseFactory.create(seed_value + 261 + kind, "pinceladas", 1.0, 3)
	var rng: RandomNumberGenerator = Seed.generator(seed_value, "formas_materiais", Vector2i(kind, 0), Seed.MATERIAL_VERSION)
	var cells: Cells
	match kind:
		Kind.EARTH:
			cells = Cells.new(Vector2i(10, 9), rng)
		Kind.ROCK:
			cells = Cells.new(Vector2i(5, 6), rng)
		Kind.BARK:
			cells = Cells.new(Vector2i(9, 5), rng)
		Kind.DESERT_GRAVEL, Kind.TRAIL:
			cells = Cells.new(Vector2i(17, 15), rng)
		Kind.SLATE:
			cells = Cells.new(Vector2i(6, 9), rng)
		Kind.SANDSTONE:
			cells = Cells.new(Vector2i(5, 8), rng)
	var base_color: Color = Palette.color_at(kind, 0.5)
	var bend: float = 0.031 if cells != null else 0.027
	var color_bytes := PackedByteArray()
	var height := PackedFloat32Array()
	var surface_bytes := PackedByteArray()
	color_bytes.resize(size * size * 3)
	height.resize(size * size)
	surface_bytes.resize(color_bytes.size())
	var detail_scale: Vector2 = [Vector2(24, 14), Vector2(27, 29), Vector2(43, 39),
			Vector2(34, 37), Vector2(20, 16), Vector2(25, 7), Vector2(18, 20),
			Vector2(30, 12), Vector2(24, 31), Vector2(28, 31), Vector2(48, 41), Vector2(13, 8),
			Vector2(19, 32), Vector2(23, 18), Vector2(38, 35), Vector2(8, 29)][kind]
	for y: int in range(size):
		for x: int in range(size):
			var uv := Vector2(float(x) / size, float(y) / size)
			var broad: float = _periodic(wash, uv, Vector2(4.3, 4.3))
			var warp: float = _periodic(wash, uv + Vector2(0.37, 0.61), Vector2(3.7, 3.7))
			var p: Vector2 = uv + Vector2(broad, warp) * bend
			var fine: float = _periodic(marks, p, detail_scale)
			var pigment: Color = Recipes.sample(kind, p, broad, warp, fine, cells)
			var color: Color = base_color.lerp(pigment, detail).clamp()
			var index: int = y * size + x
			color_bytes[index * 3] = roundi(color.r * 255.0)
			color_bytes[index * 3 + 1] = roundi(color.g * 255.0)
			color_bytes[index * 3 + 2] = roundi(color.b * 255.0)
			height[index] = clampf(lerpf(0.5, pigment.a, detail), 0.0, 1.0)
	if kind in [Kind.GRASS, Kind.MOSS, Kind.LEAF, Kind.DRY, Kind.LEAF_LITTER, Kind.MEADOW]:
		var strokes := Strokes.new(size, detail, color_bytes, height)
		strokes.paint(kind, rng)
		color_bytes = strokes.colors
		height = strokes.height
	for y: int in range(size):
		var north: int = posmod(y - 1, size) * size
		var south: int = posmod(y + 1, size) * size
		for x: int in range(size):
			var index: int = y * size + x
			var dx: float = height[y * size + posmod(x + 1, size)] - height[y * size + posmod(x - 1, size)]
			color_bytes[index * 3] = roundi(float(color_bytes[index * 3]) * clampf(tint.r, 0.0, 1.0))
			color_bytes[index * 3 + 1] = roundi(float(color_bytes[index * 3 + 1]) * clampf(tint.g, 0.0, 1.0))
			color_bytes[index * 3 + 2] = roundi(float(color_bytes[index * 3 + 2]) * clampf(tint.b, 0.0, 1.0))
			var dy: float = height[south + x] - height[north + x]
			surface_bytes[index * 3] = roundi(height[index] * 255.0)
			surface_bytes[index * 3 + 1] = roundi(clampf(0.5 - dx * 0.76, 0.0, 1.0) * 255.0)
			surface_bytes[index * 3 + 2] = roundi(clampf(0.5 - dy * 0.76, 0.0, 1.0) * 255.0)
	var tile := Tile.new()
	tile.albedo = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, color_bytes)
	tile.surface = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, surface_bytes)
	tile.albedo.generate_mipmaps()
	tile.surface.generate_mipmaps()
	return tile


static func _periodic(noise: FastNoiseLite, uv: Vector2, scale: Vector2) -> float:
	var local := Vector2(fposmod(uv.x, 1.0), fposmod(uv.y, 1.0))
	var p: Vector2 = local * scale
	var tx: float = smoothstep(0.0, 1.0, local.x)
	var ty: float = smoothstep(0.0, 1.0, local.y)
	var a: float = lerpf(noise.get_noise_2d(p.x, p.y), noise.get_noise_2d(p.x - scale.x, p.y), tx)
	var b: float = lerpf(noise.get_noise_2d(p.x, p.y - scale.y), noise.get_noise_2d(p.x - scale.x, p.y - scale.y), tx)
	return lerpf(a, b, ty)
