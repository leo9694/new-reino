extends RefCounted
## Continuous continental envelope in global metres. No mesh or world-sized cache.

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")
const MACRO_METERS: int = 128
const ECO_METERS: int = 1024
const CLIMATE_METERS: int = 4096
const REGIONAL_SOIL_METERS: int = 256
const SEA_LEVEL: float = -44.0
const SHELF: float = -71.0
const INLAND: float = 0.28

var half_extent: Vector2
var _shape: FastNoiseLite
var _warping: FastNoiseLite
var _range: FastNoiseLite


func _init(settings: Settings) -> void:
	half_extent = Vector2(settings.width_km, settings.length_km) * 500.0
	_shape = _noise(settings.world_seed, "continental_mass", 2.9, 3)
	_warping = _noise(settings.world_seed, "continental_warp", 2.0, 2)
	_range = _noise(settings.world_seed, "continental_ridges", 5.2, 3)


func contains(point: Vector2) -> bool:
	return point.x >= -half_extent.x and point.y >= -half_extent.y and point.x < half_extent.x and point.y < half_extent.y


func contains_chunk(key: Vector2i) -> bool:
	var start: Vector2 = Vector2(key) * Settings.CHUNK_SIZE
	var end: Vector2 = start + Vector2.ONE * Settings.CHUNK_SIZE
	return start.x < half_extent.x and start.y < half_extent.y and end.x > -half_extent.x and end.y > -half_extent.y


func clamp_point(point: Vector2) -> Vector2:
	return point.clamp(-half_extent + Vector2.ONE, half_extent - Vector2.ONE)


func oceanward(point: Vector2) -> bool:
	# The envelope is fully submerged at this distance even at the largest relief amplitude.
	var normalized: Vector2 = (point / half_extent).abs()
	return maxf(normalized.x, normalized.y) >= 0.98 or normalized.length_squared() >= 1.21


func surface(point: Vector2, local: float) -> float:
	var normalized: Vector2 = point / half_extent
	var distance: float = normalized.length()
	if distance <= INLAND:
		return local
	if distance >= 1.10:
		return SHELF
	var warp: float = _warping.get_noise_2d(normalized.x + 14.0, normalized.y - 8.0)
	var skew: float = _warping.get_noise_2d(normalized.x - 9.0, normalized.y + 17.0)
	var shifted: Vector2 = normalized + Vector2(warp, skew) * 0.16
	var outline: float = shifted.length() + _shape.get_noise_2d(shifted.x, shifted.y) * 0.19
	var transition: float = smoothstep(INLAND, 0.50, distance)
	var island: float = 1.0 - smoothstep(0.53, 0.98, outline)
	var ocean_ring: float = 1.0 - smoothstep(0.83, 0.98, maxf(absf(normalized.x), absf(normalized.y)))
	var coast: float = island * ocean_ring
	var coast_relief: float = lerpf(SHELF, local * smoothstep(0.26, 0.76, coast) + 14.0, coast)
	var ridge: float = maxf(0.0, _range.get_noise_2d(shifted.x, shifted.y))
	coast_relief += ridge * 38.0 * smoothstep(0.54, 0.93, coast)
	return lerpf(local, coast_relief, transition)


static func _noise(seed_value: int, category: String, frequency: float, octaves: int) -> FastNoiseLite:
	return NoiseFactory.create(seed_value, category, frequency, octaves, FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
			FastNoiseLite.FRACTAL_FBM, Seed.WORLD_GEOGRAPHY_VERSION)
