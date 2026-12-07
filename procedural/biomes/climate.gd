extends RefCounted

const Settings = preload("res://core/configuration/terrain_settings.gd")
const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Math = preload("res://core/mathematics/world_math.gd")
const Atlas = preload("res://procedural/biomes/regional_biome_atlas.gd")

enum Region { FOREST, DESERT, TRANSITION }

class Sample:
	var temperature: float
	var humidity: float
	var desert: float
	var altitude: float
	var slope: float
	var growth: float
	var exposure: float
	var biome: int = -1
	var pigment := Color.WHITE

var _heat: FastNoiseLite
var _rain: FastNoiseLite
var _cover: FastNoiseLite
var _width: float
var atlas: Atlas


func _init(settings: Settings) -> void:
	var scale: float = settings.biome_scale
	_width = settings.transition_width
	_heat = NoiseFactory.create(settings.world_seed, "climate_heat", 0.0015 / scale, 2,
			FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.FRACTAL_FBM, Seed.STREAM_VERSION)
	_rain = NoiseFactory.create(settings.world_seed, "climate_rain", 0.0021 / scale, 2,
			FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.FRACTAL_FBM, Seed.STREAM_VERSION)
	_cover = NoiseFactory.create(settings.world_seed, "climate_cover", 0.032, 2,
			FastNoiseLite.TYPE_SIMPLEX, FastNoiseLite.FRACTAL_FBM, Seed.STREAM_VERSION)
	# Offsets remove the common zero-crossing at the world origin.
	_heat.offset = Vector3(1227, -424, 0)
	_rain.offset = Vector3(-921, 1917, 0)


func humidity(x: float, z: float) -> float:
	if atlas != null:
		return atlas.field_at(Vector2(x, z)).y
	return clampf(0.5 + _rain.get_noise_2d(x, z) * 0.83, 0.0, 1.0)


func baseline_heat(x: float, z: float) -> float:
	if atlas != null:
		return atlas.field_at(Vector2(x, z)).x
	return clampf(0.5 + _heat.get_noise_2d(x, z) * 0.74, 0.0, 1.0)


func desert_weight(x: float, z: float) -> float:
	if atlas != null:
		return atlas.pigment_at(Vector2(x, z)).a
	return _weight(humidity(x, z), baseline_heat(x, z))


func _weight(wet: float, heat: float) -> float:
	var aridity: float = lerpf(1.0 - wet, heat, 0.35)
	return Math.smooth_range(aridity, 0.5 - _width * 0.5, 0.5 + _width * 0.5)


func sample(x: float, z: float, elevation: float, up: float) -> Sample:
	var result := Sample.new()
	result.altitude = elevation
	result.slope = 1.0 - up
	var heat: float
	if atlas != null:
		var point := Vector2(x, z)
		var regional: Vector4 = atlas.field_at(point)
		result.biome = atlas.region_at(point)
		result.pigment = atlas.pigment_at(point)
		result.humidity = regional.y
		heat = regional.x
		result.desert = result.pigment.a
	else:
		result.humidity = humidity(x, z)
		heat = baseline_heat(x, z)
		result.desert = _weight(result.humidity, heat)
	result.temperature = clampf(heat - maxf(elevation, 0.0) * 0.0022, 0.0, 1.0)
	var cover: float = Math.smooth_range(_cover.get_noise_2d(x, z), -0.5, 0.45)
	result.growth = cover * lerpf(0.5, 1.0, result.humidity) * (1.0 - Math.smooth_range(result.slope, 0.035, 0.29))
	result.exposure = Math.smooth_range(result.slope + (1.0 - cover) * 0.15 + maxf(elevation, 0.0) * 0.0016, 0.08, 0.37)
	return result


static func label(desert: float) -> String:
	if desert < 0.2:
		return "Floresta baixa"
	if desert > 0.8:
		return "Deserto"
	return "Transição"


func locate(region: Region, around: Vector2i, allowed: Callable = Callable()) -> Vector2i:
	if atlas != null and region != Region.TRANSITION:
		var point: Vector2 = atlas.destinations[int(region)]
		if point.is_finite():
			var destination := Vector2i((point / Settings.CHUNK_SIZE).floor())
			if not allowed.is_valid() or allowed.call(destination):
				return destination
	if atlas != null and region == Region.TRANSITION:
		var forest: Vector2 = atlas.destinations[0]
		var desert: Vector2 = atlas.destinations[1]
		if forest.is_finite() and desert.is_finite():
			var closest_transition := Vector2i((forest.lerp(desert, 0.5) / Settings.CHUNK_SIZE).floor())
			var closest_error: float = INF
			for index: int in range(1, 64):
				var probe: Vector2 = forest.lerp(desert, float(index) / 64.0)
				var key := Vector2i((probe / Settings.CHUNK_SIZE).floor())
				if allowed.is_valid() and not allowed.call(key):
					continue
				var error: float = absf(desert_weight(probe.x, probe.y) - 0.5)
				if error < closest_error:
					closest_transition = key
					closest_error = error
			return closest_transition
	var target: float = 0.5 if region == Region.TRANSITION else float(region)
	var closest: Vector2i = around
	var best: float = INF
	for ring: int in range(0, 23):
		for z: int in range(-ring, ring + 1):
			for x: int in range(-ring, ring + 1):
				if maxi(absi(x), absi(z)) != ring:
					continue
				var cell: Vector2i = around + Vector2i(x, z) * (2 if ring < 20 else 4)
				if allowed.is_valid() and not allowed.call(cell):
					continue
				var side: float = Settings.CHUNK_SIZE
				var weight: float = desert_weight((float(cell.x) + 0.5) * side, (float(cell.y) + 0.5) * side)
				var error: float = absf(weight - target)
				if error < best:
					closest = cell
					best = error
				if error < (0.07 if region == Region.TRANSITION else 0.02):
					return cell
	return closest
