extends RefCounted

const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")

const GRAIN_SIZE: int = 64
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
