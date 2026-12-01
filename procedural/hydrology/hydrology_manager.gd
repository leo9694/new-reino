extends RefCounted

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Region = preload("res://procedural/hydrology/hydro_region.gd")
const Watershed = preload("res://procedural/hydrology/watershed_generator.gd")
const Cache = preload("res://procedural/hydrology/hydrology_cache.gd")
const Balance = preload("res://procedural/hydrology/water_balance.gd")

const SIM_STEP_SECONDS: float = 900.0

var cache := Cache.new()
var latest_ms: float
var precipitation: float = 1.0
var evaporation: float = 1.0
var clock_scale: float = 60.0
var paused: bool
var visible: bool = true
var falls_visible: bool = true
var compare_material: bool
var simulated_s: float
var _settings: Settings
var _worker := Thread.new()
var _request: Vector2i
var _epoch: int
var _worker_epoch: int
var _elapsed: float


func configure(settings: Settings) -> void:
	_epoch += 1
	_settings = settings
	cache = Cache.new()
	simulated_s = 0.0
	_elapsed = 0.0


func update(delta: float) -> void:
	if _worker.is_started() and not _worker.is_alive():
		var data: Region = _worker.wait_to_finish()
		if data != null and _worker_epoch == _epoch:
			cache.publish(data)
			latest_ms = data.generation_ms
	if paused:
		return
	_elapsed += delta * clock_scale
	if _elapsed >= SIM_STEP_SECONDS:
		var intervals: int = floori(_elapsed / SIM_STEP_SECONDS)
		var seconds: float = SIM_STEP_SECONDS * intervals
		_elapsed -= seconds
		simulated_s += seconds


func request(key: Vector2i) -> Region:
	var data: Region = cache.touch(key)
	if data == null and not _worker.is_started():
		_worker_epoch = _epoch
		_request = key
		if _worker.start(Region.generate.bind(_settings, _request), Thread.PRIORITY_LOW) != OK:
			push_error("Não foi possível iniciar a geração hidrográfica.")
	return data


func weather() -> float:
	var season: float = 0.88 + 0.40 * sin(TAU * simulated_s / 86400.0)
	return maxf(0.0, precipitation * season)


func close() -> void:
	if _worker.is_started():
		_worker.wait_to_finish()
