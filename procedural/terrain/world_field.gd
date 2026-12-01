extends "res://procedural/terrain/height_field.gd"

const Climate = preload("res://procedural/biomes/climate.gd")
const Seed = preload("res://core/seeds/world_seed.gd")

var climate: Climate
var _continental: FastNoiseLite
var _ridges: FastNoiseLite
var _regional: FastNoiseLite
var _local: FastNoiseLite
var _wind: FastNoiseLite
var _warp: FastNoiseLite
var _paint: FastNoiseLite
var _height_scale: float


func _init(settings: Settings) -> void:
	super(settings, false)
	climate = Climate.new(settings)
	_height_scale = settings.amplitude
	var scale: float = settings.geography_scale
	_continental = _noise(settings, "continental", 0.00155 / scale, 2)
	_ridges = _noise(settings, "ranges", 0.0042 / scale, 2, FastNoiseLite.FRACTAL_RIDGED)
	_regional = _noise(settings, "foothills", settings.frequency * 0.80 / scale, settings.octaves)
	_local = _noise(settings, "surface", settings.frequency * 3.7 / scale, 1)
	_wind = _noise(settings, "sand", settings.frequency * 1.4 / scale, 2)
	_warp = _noise(settings, "bend", 0.0044 / scale, 1)
	_paint = _noise(settings, "ground_color", 0.041 / scale, 2)


func height(x: float, z: float) -> float:
	var continental: float = _continental.get_noise_2d(x + 310.0, z - 177.0)
	var mountain: float = Math.smooth_range(continental, 0.025, 0.57)
	var span: float = _warp.get_noise_2d(x, z) * 25.0
	var regions: float = _regional.get_noise_2d(x + span, z - span * 0.72)
	var ranges: float = _ridges.get_noise_2d(x, z) * 0.5 + 0.5
	var grain: float = _local.get_noise_2d(x, z) * 0.037
	var foothill: float = Math.smooth_range(ranges, 0.25, 0.85)
	var base: float = continental * 0.91 + mountain * lerpf(ranges, foothill, 0.45) * 1.34
	var valley: float = 1.0 - Math.smooth_range(absf(regions + 0.06), 0.0, 0.20)
	var meadow: float = regions * lerpf(0.24, 0.58, mountain) - valley * 0.046 + grain
	var wind_x: float = x * 0.79 + z * 0.61
	var wind_z: float = z * 0.79 - x * 0.61
	var dune: float = _wind.get_noise_2d(wind_x * 1.52 + span * 1.18, wind_z * 0.24)
	var gully: float = 1.0 - Math.smooth_range(absf(regions + 0.10), 0.0, 0.16)
	var crest: float = dune + 0.44 * dune * dune
	var escarpment: float = Math.smooth_range(ranges + regions * 0.14, 0.54, 0.76)
	var desert: float = crest * 0.33 + regions * 0.12 + escarpment * mountain * 0.25 - gully * mountain * 0.39 + grain * 0.29
	return _height_scale * (base + lerpf(meadow, desert, climate.desert_weight(x, z)))


func view_heading(point: Vector2) -> Vector2:
	var eye: float = height(point.x, point.y)
	var best := Vector2.UP
	var best_score: float = -INF
	for i: int in range(16):
		var direction := Vector2.from_angle(i * TAU / 16.0)
		var side := Vector2(-direction.y, direction.x)
		var close: Vector2 = point + direction * 16.0
		var middle: Vector2 = point + direction * 44.0
		var left: Vector2 = middle - side * 27.0
		var right: Vector2 = middle + side * 27.0
		var far: Vector2 = point + direction * 96.0
		var foreground: float = height(close.x, close.y) - eye
		var opening: float = height(middle.x, middle.y)
		var banks: float = height(left.x, left.y) + height(right.x, right.y) - opening * 2.0
		var backdrop: float = height(far.x, far.y) - opening
		var score: float = clampf(banks, -12.0, 12.0) * 0.58 + clampf(backdrop, -12.0, 12.0) * 0.52
		score -= maxf(foreground, 0.0) * 1.4 + absf(foreground + 1.6) * 0.26
		if score > best_score:
			best_score = score
			best = direction
	return best


func tint(x: float, z: float) -> float:
	var wash: float = _paint.get_noise_2d(x, z)
	var broad: float = _regional.get_noise_2d(x - 52.0, z + 84.0)
	return Math.unit_range(wash * 0.65 + broad * 0.35, -0.39, 0.39)


static func _noise(settings: Settings, category: String, frequency: float, octaves: int,
		fractal: FastNoiseLite.FractalType = FastNoiseLite.FRACTAL_FBM) -> FastNoiseLite:
	return NoiseFactory.create(settings.world_seed, category, frequency, octaves,
			FastNoiseLite.TYPE_SIMPLEX_SMOOTH, fractal, Seed.STREAM_VERSION)
