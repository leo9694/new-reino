extends RefCounted
## An hourly double-buffered atmosphere in global coordinates.

const Field = preload("res://procedural/terrain/world_field.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Clock = preload("res://core/time/world_time.gd")
const Weather = preload("res://procedural/biomes/weather_state.gd")
const Events = preload("res://procedural/biomes/weather_events.gd")
const Seasons = preload("res://procedural/biomes/seasons.gd")
const FORMAT: int = 1
const DEFAULT_CELL: int = 4000
const STEP_MINUTES: int = 60
const BATCH: int = 128

var dimensions: Vector2i
var cell_m: int
var extent: Vector2
var _spacing: Vector2
var minute: int
var target: int
var last_usec: int
var peak_usec: int
var balance := Vector4.ZERO
var year_days: int = 360
var latitude_scale: float
var _base := PackedVector4Array() # Mean °C, habitat humidity, altitude, maritime influence.
var _atlas: Field.Climate.Atlas
var _wind := PackedVector2Array()
var _air := PackedVector4Array() # Moisture, rain mm/h, cloud, trailing rain mm/h.
var _next := PackedVector4Array()
var _previous := PackedVector4Array()
var _forcing: FastNoiseLite
var events: Events
var _cursor: int
var _next_minute: int
var _step_annual: float
var _resume_step: int
var _input_sum: float
var _rain_sum: float
var _transport_sum: float
var _stored_sum: float


@warning_ignore("integer_division")
func _init(settings: Field.Settings, instant: int = 720, resolution: int = DEFAULT_CELL,
		fantasy_scale: float = 1.0) -> void:
	cell_m = resolution if resolution in [2000, 4000, 8000] else DEFAULT_CELL
	latitude_scale = clampf(fantasy_scale, 0.0, 1.5)
	var field := Field.new(settings)
	_atlas = field.climate.atlas
	extent = field.geography.half_extent
	events = Events.new(settings.world_seed, extent)
	dimensions = Vector2i((extent * 2.0 / cell_m).ceil())
	_spacing = extent * 2.0 / Vector2(dimensions)
	minute = (instant / STEP_MINUTES) * STEP_MINUTES
	target = minute
	_forcing = Field.NoiseFactory.create(settings.world_seed, "atmosphere", 0.64, 2,
			FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.FRACTAL_FBM, Seed.CLIMATE_VERSION)
	var count: int = dimensions.x * dimensions.y
	_base.resize(count)
	_wind.resize(count)
	_air.resize(count)
	_next.resize(count)
	for index: int in range(count):
		var p: Vector2 = center(index)
		var altitude: float = field.height(p.x, p.y)
		var humidity: float = field.climate.humidity(p.x, p.y)
		var left: float = field.height(p.x - _spacing.x * 0.45, p.y)
		var right: float = field.height(p.x + _spacing.x * 0.45, p.y)
		var ocean: float = 1.0 - smoothstep(-40.0, 0.0, minf(altitude, minf(left, right)))
		var maritime: float = maxf(ocean, smoothstep(0.59, 1.08, (p / extent).length()) * 0.58)
		var virtual_latitude: float = p.y / extent.y * latitude_scale
		var heat: float = 13.0 + field.climate.baseline_heat(p.x, p.y) * 15.0 - altitude * 0.038 - virtual_latitude * 2.8
		if field.climate.atlas != null:
			heat = -10.0 + field.climate.baseline_heat(p.x, p.y) * 43.0 - maxf(0.0, altitude) * 0.025
		_base[index] = Vector4(heat, humidity, altitude, maritime)
		var origin: Vector2 = p / cell_m
		_wind[index] = Vector2(0.69, -0.23).rotated(_forcing.get_noise_2d(origin.x, origin.y) + clampf((right - left) * 0.004, -0.35, 0.35))
		_air[index] = Vector4(0.30 + humidity * 0.53, 0.0, humidity * 0.65, 0.18 + humidity * 0.24)
	_previous = _air.duplicate()


@warning_ignore("integer_division")
func center(index: int) -> Vector2:
	return (Vector2(index % dimensions.x, index / dimensions.x) + Vector2.ONE * 0.5) * _spacing - extent


func advance(instant: int, allowance_usec: int) -> void:
	target = maxi(target, instant)
	if _cursor == 0 and target < minute + STEP_MINUTES:
		last_usec = 0
		return
	var started: int = Time.get_ticks_usec()
	if _cursor == 0:
		# Very long manual jumps use the same equations with a bounded historical resolution.
		@warning_ignore("integer_division")
		var gap: int = (target - minute) / STEP_MINUTES
		_next_minute = minute + (24 if gap > 720 else (6 if gap > 168 else 1)) * STEP_MINUTES
		_step_annual = Seasons.progress(_next_minute, year_days)
		if _resume_step > minute:
			_next_minute = _resume_step
			_step_annual = Seasons.progress(_next_minute, year_days)
		_input_sum = 0.0
		_rain_sum = 0.0
		_transport_sum = 0.0
		_stored_sum = 0.0
	var finish: int = mini(_cursor + BATCH, _air.size())
	while _cursor < finish and Time.get_ticks_usec() - started < allowance_usec:
		_integrate(_cursor)
		_cursor += 1
	if _cursor == _air.size():
		var old: PackedVector4Array = _previous
		_previous = _air
		_air = _next
		_next = old
		_cursor = 0
		_resume_step = 0
		minute = _next_minute
		balance = Vector4(_input_sum, _rain_sum, _transport_sum, _stored_sum)
	last_usec = Time.get_ticks_usec() - started
	peak_usec = maxi(peak_usec, last_usec)


@warning_ignore("integer_division")
func _integrate(i: int) -> void:
	var key := Vector2i(i % dimensions.x, i / dimensions.x)
	var previous: Vector4 = _air[i]
	var moved: float = _transport(i, key)
	var dt: float = (_next_minute - minute) / 60.0
	var wet_season: float = Seasons.wet(_step_annual, _base[i].w, _base[i].y)
	var source: float = lerpf(0.012 + 0.023 * _base[i].y + previous.w * 0.006, 0.064, _base[i].w) * (1.0 + wet_season * 0.27)
	var front: float = _front(Vector2(key), _next_minute)
	var point: Vector2 = center(i)
	var episode: Events.Episode = events.strongest(point, _next_minute)
	front += episode.rain_bias() * episode.weight(point, _next_minute)
	var water: float = maxf(0.0, previous.x + moved + source * dt)
	var lifted: float = clampf((_base[i].z - _base[maxi(0, i - int(key.x > 0))].z) * 0.003, -0.10, 0.14)
	var threshold: float = 0.55 + (_base[i].x - 20.0) * 0.009 - front * 0.36 - lifted - wet_season * 0.11
	var condensation: float = maxf(0.0, water - threshold) * (1.0 - exp(-dt * maxf(0.10, 0.20 + front * 0.62)))
	var removed: float = clampf(condensation, 0.0, water)
	var rainfall: float = removed * 15.0 / dt
	var clouds: float = clampf(water * 0.79 + rainfall * 0.59 + front * 0.30, 0.0, 1.0)
	_next[i] = Vector4(water - removed, rainfall, clouds, lerpf(previous.w, rainfall, 1.0 - exp(-dt / 96.0)))
	_input_sum += source * dt
	_rain_sum += removed
	_transport_sum += moved
	_stored_sum += water - removed - previous.x


func _transport(i: int, cell: Vector2i) -> float:
	var net: float = 0.0
	var water: float = _air[i].x
	var wind: Vector2 = _wind[i]
	if cell.x > 0:
		net += _air[i - 1].x * maxf(0.0, _wind[i - 1].x) - water * maxf(0.0, -wind.x)
	if cell.x + 1 < dimensions.x:
		net += _air[i + 1].x * maxf(0.0, -_wind[i + 1].x) - water * maxf(0.0, wind.x)
	if cell.y > 0:
		var up: int = i - dimensions.x
		net += _air[up].x * maxf(0.0, _wind[up].y) - water * maxf(0.0, -wind.y)
	if cell.y + 1 < dimensions.y:
		var down: int = i + dimensions.x
		net += _air[down].x * maxf(0.0, -_wind[down].y) - water * maxf(0.0, wind.y)
	return net * 0.16


func _front(key: Vector2, instant: int) -> float:
	var hours: float = instant / 60.0
	return _forcing.get_noise_3d(key.x * 0.51 - hours * 0.055, key.y * 0.51 + hours * 0.018, hours * 0.045)


func sample(point: Vector2, instant: int, altitude: float = NAN, shade: float = 0.0, bank: float = 0.0) -> Weather:
	var grid: Vector2 = ((point + extent) / _spacing - Vector2.ONE * 0.5).clamp(Vector2.ZERO, Vector2(dimensions - Vector2i.ONE))
	var cell := Vector2i(grid.floor())
	var fraction: Vector2 = grid - Vector2(cell)
	var a: int = cell.y * dimensions.x + cell.x
	var b: int = a + int(cell.x + 1 < dimensions.x)
	var c: int = a + dimensions.x * int(cell.y + 1 < dimensions.y)
	var d: int = c + int(b != a)
	var land: Vector4 = _base[a].lerp(_base[b], fraction.x).lerp(_base[c].lerp(_base[d], fraction.x), fraction.y)
	var air: Vector4 = _air[a].lerp(_air[b], fraction.x).lerp(_air[c].lerp(_air[d], fraction.x), fraction.y)
	if instant >= minute and instant < minute + STEP_MINUTES:
		var previous: Vector4 = _previous[a].lerp(_previous[b], fraction.x).lerp(_previous[c].lerp(_previous[d], fraction.x), fraction.y)
		air = previous.lerp(air, smoothstep(0.0, STEP_MINUTES, float(instant - minute)))
	var wind: Vector2 = _wind[a].lerp(_wind[b], fraction.x).lerp(_wind[c].lerp(_wind[d], fraction.x), fraction.y)
	var front: float = _front(grid, mini(instant, minute + STEP_MINUTES))
	var hour: float = posmod(instant, Clock.MINUTES_PER_DAY) / 60.0
	var result := Weather.new()
	result.annual = Seasons.progress(instant, year_days)
	var latitude: float = (_atlas.latitude_at(point) if _atlas != null else clampf(point.y / extent.y, -1.0, 1.0)) * latitude_scale
	var season_heat: float = Seasons.heat(result.annual)
	result.daylight_hours = Seasons.day_length(result.annual, latitude)
	var event_time: int = mini(instant, minute + STEP_MINUTES)
	var episode: Events.Episode = events.strongest(point, event_time)
	result.intensity = episode.weight(point, event_time)
	if result.intensity > 0.04:
		result.event = episode.kind
		result.event_start = episode.start
		result.event_length = episode.length
		result.event_radius = episode.radius
	result.moisture = clampf(air.x + bank * 0.13, 0.0, 1.0)
	result.rain = air.y
	result.rain_mean = air.w
	result.cloud = air.z
	result.coast = land.w
	result.sunlight = maxf(0.0, cos((hour - 12.0) * TAU / 24.0) * 0.59 + Seasons.solar_lift(result.annual, latitude)) / 0.78
	result.sunlight *= (1.0 - air.z * 0.63) * (1.0 - shade * 0.55)
	var wave: float = cos((hour - 15.0) * TAU / 24.0)
	var elevation: float = altitude - land.z if is_finite(altitude) else 0.0
	result.temperature = land.x + wave * (6.5 - land.w * 3.2) * (1.0 - air.z * 0.62) - elevation * 0.05 - shade * result.sunlight * 2.4 - front * 3.2 + episode.heat_bias() * result.intensity
	result.temperature += season_heat * lerpf(6.3, 2.8, land.w) * (0.8 + absf(latitude) * 0.28)
	var gust: float = result.intensity * 13.0 if episode.kind in [Weather.Event.GALE, Weather.Event.STORM] else 0.0
	result.wind = wind.rotated(front * 1.3 + season_heat * 0.24) * (4.8 + absf(front) * 12.0 + gust)
	result.pressure = clampf(0.62 - front * 0.45 - land.z * 0.001, 0.0, 1.0)
	result.evaporation = clampf((0.48 + result.temperature * 0.025 + result.sunlight * 0.60 + result.wind.length() * 0.055)
			* (1.16 - result.moisture * 0.45), 0.1, 3.5)
	return result


func snapshot() -> Dictionary:
	return {"format": FORMAT, "version": Seed.CLIMATE_VERSION, "size": dimensions, "cell": cell_m,
			"latitude_scale": latitude_scale,
			"minute": minute, "target": target, "air": _air, "previous": _previous,
			"in_flight": _next_minute if _cursor > 0 else _resume_step}


func restore(data: Dictionary) -> bool:
	if (data.get("format") != FORMAT or data.get("version") != Seed.CLIMATE_VERSION
			or data.get("size") != dimensions or data.get("cell") != cell_m or data.get("latitude_scale", 1.0) != latitude_scale):
		return false
	var stored_minute = data.get("minute")
	var stored_target = data.get("target")
	if (not stored_minute is int or not stored_target is int or stored_minute < 0 or stored_minute % STEP_MINUTES != 0
			or stored_target < stored_minute or stored_target > Clock.MAX_MINUTE):
		return false
	for key: String in ["air", "previous"]:
		var values = data.get(key)
		if not values is PackedVector4Array or values.size() != _air.size():
			return false
		for cell: Vector4 in values:
			if not cell.is_finite() or minf(minf(cell.x, cell.y), minf(cell.z, cell.w)) < 0.0 or cell.z > 1.0:
				return false
	minute = stored_minute
	target = stored_target
	_air = data.air
	_previous = data.previous
	_cursor = 0
	var pending = data.get("in_flight", 0)
	_resume_step = pending if pending is int and pending > minute and pending <= target else 0
	return true
