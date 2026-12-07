extends RefCounted
## Samples the world field on a continuous four-metre grid for the exploration map.

const Field = preload("res://procedural/terrain/world_field.gd")
const TILE_METERS: int = 256
const TEXELS: int = 64
const STEP: float = float(TILE_METERS) / TEXELS
const LIGHT := Vector3(-0.52, 0.68, -0.52)
const SEA := Color("#254b63")
const SHOAL := Color("#609a9a")
const BEACH := Color("#dbc591")
const GRASS := Color("#789b6d")
const GROVE := Color("#406c57")
const SAND := Color("#c9a477")
const STONE := Color("#a3a9b6")


static func bake(settings: Field.Settings, keys: Array[Vector2i],
		atlas: Field.Climate.Atlas = null) -> Dictionary[Vector2i, Image]:
	var field := Field.new(settings, atlas)
	var images: Dictionary[Vector2i, Image] = {}
	for key: Vector2i in keys:
		images[key] = _tile(field, key)
	return images


static func _tile(field: Field, key: Vector2i) -> Image:
	const PADDED: int = TEXELS + 2
	var origin: Vector2 = Vector2(key) * TILE_METERS + Vector2.ONE * STEP * 0.5
	var heights := PackedFloat32Array()
	heights.resize(PADDED * PADDED)
	for y: int in range(PADDED):
		for x: int in range(PADDED):
			var point: Vector2 = origin + Vector2(x - 1, y - 1) * STEP
			heights[y * PADDED + x] = field.height(point.x, point.y)
	var pixels := PackedByteArray()
	pixels.resize(TEXELS * TEXELS * 3)
	for y: int in range(TEXELS):
		for x: int in range(TEXELS):
			var index: int = (y + 1) * PADDED + x + 1
			var level: float = heights[index]
			var color: Color
			if level < Field.Geography.SEA_LEVEL:
				color = SEA.lerp(SHOAL, smoothstep(-65.0, Field.Geography.SEA_LEVEL, level))
			else:
				var normal := Vector3(heights[index - 1] - heights[index + 1], STEP * 2.0,
						heights[index - PADDED] - heights[index + PADDED]).normalized()
				var point: Vector2 = origin + Vector2(x, y) * STEP
				color = _land(field, point, level, normal)
			var offset: int = (y * TEXELS + x) * 3
			pixels[offset] = roundi(color.r * 255.0)
			pixels[offset + 1] = roundi(color.g * 255.0)
			pixels[offset + 2] = roundi(color.b * 255.0)
	return Image.create_from_data(TEXELS, TEXELS, false, Image.FORMAT_RGB8, pixels)


static func _land(field: Field, point: Vector2, height: float, normal: Vector3) -> Color:
	var climate: Field.Climate.Sample = field.climate.sample(point.x, point.y, height, normal.y)
	var ground: Color = GRASS.lerp(GROVE, climate.growth).lerp(SAND, climate.desert)
	if climate.biome >= 0:
		ground = ground.lerp(climate.pigment, 0.75)
	var exposed: float = maxf(smoothstep(0.035, 0.23, climate.slope), smoothstep(20.0, 56.0, height) * 0.7)
	ground = ground.lerp(STONE, exposed)
	ground = BEACH.lerp(ground, smoothstep(Field.Geography.SEA_LEVEL, -39.0, height))
	var shade: float = clampf(normal.dot(LIGHT) - LIGHT.y, -0.7, 0.32)
	var contour: float = minf(fposmod(height, 8.0), fposmod(-height, 8.0))
	var ink: float = (1.0 - smoothstep(0.0, 0.9, contour)) * smoothstep(0.002, 0.022, climate.slope)
	return (ground * (1.0 + shade * 0.66 - ink * 0.13)).clamp()
