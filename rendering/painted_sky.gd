extends MeshInstance3D
## Cloud pigment, thickness and sunward edge are baked once into a repeating tile.

const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")

const TILE_SIZE: int = 384
const NEAR_RIDGE := Color("#6187b8")

static var _tile: ImageTexture

var _material := ShaderMaterial.new()
var _elapsed: float
var _travel: float
var _upper_travel: float


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var dome := SphereMesh.new()
	dome.radius = 3420.0
	dome.height = dome.radius * 2.0
	dome.radial_segments = 32
	dome.rings = 16
	mesh = dome
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = preload("res://rendering/painted_sky.gdshader")
	if _tile == null:
		_tile = ImageTexture.create_from_image(bake_clouds())
	_material.set_shader_parameter(&"cloud_tile", _tile)
	material_override = _material


func follow(camera: Camera3D, delta: float) -> void:
	if mesh == null:
		return
	global_position = camera.global_position
	_elapsed += delta
	# Integrate a prevailing wind with gentle, periodic gusts and shear aloft.
	var gust: float = sin(_elapsed * 0.33) * 0.24 + sin(_elapsed * 0.71) * 0.08
	_travel = fposmod(_travel + delta * (0.0036 + gust * 0.0017), 1.0)
	_upper_travel = fposmod(_upper_travel + delta * (0.0050 + gust * 0.0019), 1.0)
	_material.set_shader_parameter(&"cloud_offset", Vector2(_travel, _upper_travel))
	_material.set_shader_parameter(&"gust", sin(_elapsed * 0.19) * 0.67 + gust)


static func bake_clouds() -> Image:
	var rolls: FastNoiseLite = NoiseFactory.create(385, "massas_nuvem", 1.0, 4)
	var edge: FastNoiseLite = NoiseFactory.create(478, "contorno_nuvem", 1.0, 3)
	var density := PackedFloat32Array()
	density.resize(TILE_SIZE * TILE_SIZE)
	var channels := PackedByteArray()
	channels.resize(TILE_SIZE * TILE_SIZE * 3)
	for y: int in range(TILE_SIZE):
		for x: int in range(TILE_SIZE):
			var uv := Vector2(float(x) / TILE_SIZE, float(y) / TILE_SIZE)
			var fold: float = _periodic(rolls, uv + Vector2(0.28, 0.53), Vector2(3.8, 4.2))
			var ragged: float = _periodic(edge, uv, Vector2(17.0, 22.0))
			var body: float = _periodic(rolls, uv + Vector2(fold, ragged) * 0.046, Vector2(5.7, 7.4))
			var spread: float = body + fold * 0.39 + ragged * 0.23
			density[y * TILE_SIZE + x] = clampf(0.43 + spread * 0.91, 0.0, 1.0)
	for y: int in range(TILE_SIZE):
		for x: int in range(TILE_SIZE):
			var p: int = y * TILE_SIZE + x
			var cover: float = density[p]
			var toward_sun: float = density[posmod(y + 4, TILE_SIZE) * TILE_SIZE + posmod(x - 6, TILE_SIZE)]
			channels[p * 3] = roundi(cover * 255.0)
			channels[p * 3 + 1] = roundi(clampf(0.49 + (cover - toward_sun) * 1.45, 0.0, 1.0) * 255.0)
			channels[p * 3 + 2] = roundi(smoothstep(0.33, 0.83, cover) * 255.0)
	var image := Image.create_from_data(TILE_SIZE, TILE_SIZE, false, Image.FORMAT_RGB8, channels)
	image.generate_mipmaps()
	return image


static func _periodic(noise: FastNoiseLite, uv: Vector2, scale: Vector2) -> float:
	var point := Vector2(fposmod(uv.x, 1.0), fposmod(uv.y, 1.0))
	var p: Vector2 = point * scale
	var u: float = smoothstep(0.0, 1.0, point.x)
	var v: float = smoothstep(0.0, 1.0, point.y)
	var top: float = lerpf(noise.get_noise_2d(p.x, p.y), noise.get_noise_2d(p.x - scale.x, p.y), u)
	var bottom: float = lerpf(noise.get_noise_2d(p.x, p.y - scale.y), noise.get_noise_2d(p.x - scale.x, p.y - scale.y), u)
	return lerpf(top, bottom, v)
