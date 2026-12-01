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
	var image := Image.create_empty(BRUSH_SIZE, BRUSH_SIZE, false, Image.FORMAT_R8)
	var wash: FastNoiseLite = NoiseFactory.create(711, "pincel", 0.22, 2)
	var speckle: FastNoiseLite = NoiseFactory.create(601, "pigmento", 0.58, 1)
	for y: int in range(BRUSH_SIZE):
		for x: int in range(BRUSH_SIZE):
			var point := Vector2(x, y)
			var glaze: float = _repeat_noise(wash, point, 0.62)
			var fleck: float = _repeat_noise(speckle, point, 0.85)
			var pigment: float = smoothstep(0.01, 0.49, fleck) - 0.28
			var shade: float = smoothstep(-0.59, 0.62, glaze * 0.72 + pigment * 0.38)
			image.set_pixel(x, y, Color(shade, 0.0, 0.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _repeat_noise(noise: FastNoiseLite, point: Vector2, stretch: float) -> float:
	var u: float = point.x + point.y * 0.15
	var v: float = point.y * stretch
	var horizontal: float = smoothstep(0.0, float(BRUSH_SIZE), point.x)
	var vertical: float = smoothstep(0.0, float(BRUSH_SIZE), point.y)
	var top: float = lerpf(noise.get_noise_2d(u, v), noise.get_noise_2d(u - BRUSH_SIZE, v), horizontal)
	u -= BRUSH_SIZE * 0.15
	v -= BRUSH_SIZE * stretch
	var bottom: float = lerpf(noise.get_noise_2d(u, v), noise.get_noise_2d(u - BRUSH_SIZE, v), horizontal)
	return lerpf(top, bottom, vertical)
