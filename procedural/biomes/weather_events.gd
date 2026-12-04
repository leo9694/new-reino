extends RefCounted

const Seed = preload("res://core/seeds/world_seed.gd")
const Weather = preload("res://procedural/biomes/weather_state.gd")
const WINDOW: int = 5760


class Episode:
	var kind: Weather.Event
	var start: int
	var length: int
	var origin: Vector2
	var drift: Vector2
	var radius: float
	var strength: float

	func weight(point: Vector2, minute: int) -> float:
		var progress: float = float(minute - start) / length
		if progress <= 0.0 or progress >= 1.0:
			return 0.0
		var area: float = 1.0 - smoothstep(0.15, 1.0, point.distance_to(origin + drift * progress) / radius)
		return area * strength * sin(progress * PI)

	func rain_bias() -> float:
		return [0.0, 0.40, -0.56, -0.90, 0.88, -0.25, 0.10, 0.07, 0.02][kind]

	func heat_bias() -> float:
		return [0.0, -1.8, 1.9, 4.0, -4.6, 8.0, -8.0, 0.0, -1.7][kind]


var seed_value: int
var extent: Vector2
var _cache: Dictionary[int, Episode] = {}


func _init(seed_number: int, half_extent: Vector2) -> void:
	seed_value = seed_number
	extent = half_extent


func episode(epoch: int) -> Episode:
	if _cache.has(epoch):
		return _cache[epoch]
	var rng: RandomNumberGenerator = Seed.generator(seed_value, "weather_episode", Vector2i(epoch, 0), Seed.CLIMATE_VERSION)
	var result := Episode.new()
	result.kind = rng.randi_range(Weather.Event.RAINY, Weather.Event.MIST) as Weather.Event
	result.start = epoch * WINDOW + rng.randi_range(0, WINDOW / 3)
	result.length = rng.randi_range(900, 4800)
	if result.kind == Weather.Event.DROUGHT:
		result.length += 3500
	result.origin = Vector2(rng.randf_range(-0.78, 0.78), rng.randf_range(-0.78, 0.78)) * extent
	result.radius = minf(extent.x, extent.y) * rng.randf_range(0.40, 0.89)
	result.drift = Vector2(0.70, -0.24).rotated(rng.randf_range(-0.7, 0.7)) * result.radius
	result.strength = rng.randf_range(0.55, 1.0)
	if _cache.size() >= 6:
		_cache.erase(_cache.keys()[0])
	_cache[epoch] = result
	return result


@warning_ignore("integer_division")
func strongest(point: Vector2, minute: int) -> Episode:
	var current: Episode = episode(minute / WINDOW)
	var previous: Episode = episode(minute / WINDOW - 1)
	return current if current.weight(point, minute) >= previous.weight(point, minute) else previous
