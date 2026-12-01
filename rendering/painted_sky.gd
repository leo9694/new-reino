extends RefCounted

const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")

const WIDTH: int = 1024
const HEIGHT: int = 512
const ZENITH := Color("#337ab7")
const HORIZON := Color("#a7cdea")

const NEAR_RIDGE := Color("#6187b8")
const CLOUD_SHADOW := Color("#a6c5e4")
const CLOUD_LIGHT := Color("#eef6fb")

static var _cached: PanoramaSkyMaterial


static func material() -> PanoramaSkyMaterial:
	if _cached != null:
		return _cached
	var cloud: FastNoiseLite = NoiseFactory.create(385, "sky_washes", 0.070, 3)
	var panorama := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)
	for x: int in range(WIDTH):
		var bearing: float = TAU * (x + 0.5) / WIDTH
		var direction := Vector2.from_angle(bearing)
		for y: int in range(HEIGHT):
			var angle: float = PI * (0.5 - (y + 0.5) / HEIGHT)
			var elevation: float = sin(angle)
			var color: Color = HORIZON.lerp(ZENITH, smoothstep(-0.02, 0.70, elevation))
			if elevation > 0.025:
				var plane: float = 16.0 + 58.0 * cos(angle)
				var p := Vector3(direction.x * plane, elevation * 119.0, direction.y * plane)
				var pigment: float = cloud.get_noise_3d(p.x, p.y, p.z)
				var bank: float = cloud.get_noise_3d(p.x * 0.38 + 39.0, p.y * 0.42, p.z * 0.38)
				var wash: float = pigment + bank * 0.47
				var edge: float = smoothstep(0.12, 0.31, wash) * smoothstep(0.032, 0.12, elevation)
				var crown: float = smoothstep(0.20, 0.61, wash + cloud.get_noise_3d(p.x, p.y + 4.8, p.z) * 0.45)
				color = color.lerp(CLOUD_SHADOW.lerp(CLOUD_LIGHT, 0.26 + crown * 0.74), edge)
			panorama.set_pixel(x, y, color)
	_cached = PanoramaSkyMaterial.new()
	_cached.panorama = ImageTexture.create_from_image(panorama)
	return _cached
