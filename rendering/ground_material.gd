extends RefCounted

const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")

const GRAIN_SIZE: int = 64
const BRUSH_SIZE: int = 128
const UV_REPEAT_METERS: float = 16.0


static func create() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.albedo_texture = _grain_texture()
	return material


static func _grain_texture() -> ImageTexture:
	var image := Image.create_empty(GRAIN_SIZE, GRAIN_SIZE, false, Image.FORMAT_RGB8)
	var noise: FastNoiseLite = NoiseFactory.create(6442, "paint_grain", 0.38, 2)
	for y: int in range(GRAIN_SIZE):
		for x: int in range(GRAIN_SIZE):
			var a: float = float(x) / GRAIN_SIZE
			var b: float = float(y) / GRAIN_SIZE
			# Blend periodic copies so sampling across UV tiles does not reveal a seam.
			var top: float = lerpf(noise.get_noise_2d(x, y * 0.48), noise.get_noise_2d(x - GRAIN_SIZE, y * 0.48), a)
			var bottom: float = lerpf(noise.get_noise_2d(x, (y - GRAIN_SIZE) * 0.48),
					noise.get_noise_2d(x - GRAIN_SIZE, (y - GRAIN_SIZE) * 0.48), a)
			var shade: float = clampf(0.965 + lerpf(top, bottom, b) * 0.067, 0.87, 1.0)
			image.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func painter_brush() -> ImageTexture:
	var image := Image.create_empty(BRUSH_SIZE, BRUSH_SIZE, false, Image.FORMAT_RGB8)
	var wash: FastNoiseLite = NoiseFactory.create(711, "pincel", 0.085, 4)
	var warp: FastNoiseLite = NoiseFactory.create(602, "desvio", 0.047, 2)
	var cells: FastNoiseLite = NoiseFactory.create(601, "pedrinhas", 0.43, 1, FastNoiseLite.TYPE_CELLULAR)
	var pixels := PackedFloat32Array()
	pixels.resize(BRUSH_SIZE * BRUSH_SIZE)
	for y: int in range(BRUSH_SIZE):
		for x: int in range(BRUSH_SIZE):
			var point := Vector2(x, y)
			var offset := Vector2(_repeat_noise(warp, point), _repeat_noise(warp, point + Vector2(41, 59)))
			var glaze: float = _repeat_noise(wash, point + offset * 10.0)
			var fleck: float = _repeat_noise(cells, point + offset * 2.0)
			pixels[y * BRUSH_SIZE + x] = clampf(glaze * 0.82 + (fleck + 0.66) * 0.16, -0.55, 0.55)
	for y: int in range(BRUSH_SIZE):
		for x: int in range(BRUSH_SIZE):
			var shade: float = pixels[y * BRUSH_SIZE + x]
			var du: float = _texel(pixels, x + 1, y) - _texel(pixels, x - 1, y)
			var dv: float = _texel(pixels, x, y + 1) - _texel(pixels, x, y - 1)
			image.set_pixel(x, y, Color(0.5 + shade * 0.82,
					clampf(0.5 - du * 2.15, 0.0, 1.0), clampf(0.5 - dv * 2.15, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _texel(values: PackedFloat32Array, x: int, y: int) -> float:
	return values[posmod(y, BRUSH_SIZE) * BRUSH_SIZE + posmod(x, BRUSH_SIZE)]


static func _repeat_noise(noise: FastNoiseLite, point: Vector2) -> float:
	var u: float = fposmod(point.x, BRUSH_SIZE)
	var v: float = fposmod(point.y, BRUSH_SIZE)
	var horizontal: float = smoothstep(0.0, float(BRUSH_SIZE), u)
	var vertical: float = smoothstep(0.0, float(BRUSH_SIZE), v)
	var top: float = lerpf(noise.get_noise_2d(u, v), noise.get_noise_2d(u - BRUSH_SIZE, v), horizontal)
	var bottom: float = lerpf(noise.get_noise_2d(u, v - BRUSH_SIZE),
			noise.get_noise_2d(u - BRUSH_SIZE, v - BRUSH_SIZE), horizontal)
	return lerpf(top, bottom, vertical)
