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
	var base: float = continental * 0.85 + mountain * ranges * 1.12
	var meadow: float = regions * lerpf(0.25, 0.69, mountain) + grain
	var wind_x: float = x * 0.79 + z * 0.61
	var wind_z: float = z * 0.79 - x * 0.61
	var dune: float = _wind.get_noise_2d(wind_x * 1.37 + span * 0.86, wind_z * 0.34)
	var gully: float = 1.0 - Math.smooth_range(absf(regions + 0.10), 0.0, 0.16)
	var desert: float = dune * 0.27 + regions * 0.16 - gully * mountain * 0.31 + grain * 0.42
	return _height_scale * (base + lerpf(meadow, desert, climate.desert_weight(x, z)))


func tint(x: float, z: float) -> float:
	return Math.unit_range(_paint.get_noise_2d(x, z), -0.48, 0.48)


static func _noise(settings: Settings, category: String, frequency: float, octaves: int,
		fractal: FastNoiseLite.FractalType = FastNoiseLite.FRACTAL_FBM) -> FastNoiseLite:
	return NoiseFactory.create(settings.world_seed, category, frequency, octaves,
			FastNoiseLite.TYPE_SIMPLEX_SMOOTH, fractal, Seed.STREAM_VERSION)
