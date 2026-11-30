extends RefCounted

const Settings = preload("res://core/configuration/terrain_settings.gd")
const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")
const Math = preload("res://core/mathematics/world_math.gd")

var _amplitude: float
var _hills: FastNoiseLite
var _valleys: FastNoiseLite
var _tint: FastNoiseLite


func _init(settings: Settings, legacy: bool = true) -> void:
	_amplitude = settings.amplitude
	if not legacy:
		return
	_hills = NoiseFactory.create(settings.world_seed, "hills", settings.frequency, settings.octaves)
	_valleys = NoiseFactory.create(settings.world_seed, "valleys", settings.frequency * 0.38, 2)
	_tint = NoiseFactory.create(settings.world_seed, "ground_tint", settings.frequency * 2.3, 2,
			FastNoiseLite.TYPE_PERLIN)


func height(x: float, z: float) -> float:
	var relief: float = Math.smooth_range(_valleys.get_noise_2d(x, z), -0.65, 0.65)
	var hills: float = _hills.get_noise_2d(x, z)
	return _amplitude * (0.8 * (relief - 0.5) + hills * lerpf(0.5, 1.45, relief))


func tint(x: float, z: float) -> float:
	return Math.unit_range(_tint.get_noise_2d(x, z), -0.6, 0.6)
