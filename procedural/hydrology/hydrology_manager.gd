extends RefCounted

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Region = preload("res://procedural/hydrology/hydro_region.gd")
const Watershed = preload("res://procedural/hydrology/watershed_generator.gd")
const Cache = preload("res://procedural/hydrology/hydrology_cache.gd")
const Balance = preload("res://procedural/hydrology/water_balance.gd")
const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")
const CHUNK_SIZE: int = Settings.CHUNK_SIZE

const SIM_STEP_SECONDS: float = 900.0
const RUNOFF_RESPONSE_SECONDS: float = 420.0

var cache := Cache.new()
var grid_resolution: int = 128
var simulation_interval: float = SIM_STEP_SECONDS
var latest_ms: float
var last_sim_usec: float
var precipitation: float = 1.0
var evaporation: float = 1.0
var clock_scale: float = 60.0
var paused: bool
var visible: bool = true
var falls_visible: bool = true
var compare_material: bool
var simulated_s: float
var groundwater: float = 0.88
var runoff: float = 0.88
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
	groundwater = 0.88
	runoff = 0.88
	_elapsed = 0.0


func update(delta: float) -> void:
	if _worker.is_started() and not _worker.is_alive():
		var data: Region = _worker.wait_to_finish()
		if data != null and _worker_epoch == _epoch:
			cache.publish(data)
			latest_ms = data.generation_ms
	if paused:
		return
	var simulated_delta: float = delta * clock_scale
	runoff = lerpf(runoff, weather(), 1.0 - exp(-simulated_delta / RUNOFF_RESPONSE_SECONDS))
	_elapsed += simulated_delta
	var interval: float = maxf(1.0, simulation_interval)
	if _elapsed >= interval:
		var started: int = Time.get_ticks_usec()
		var intervals: int = floori(_elapsed / interval)
		var seconds: float = interval * intervals
		_elapsed -= seconds
		simulated_s += seconds
		groundwater = lerpf(groundwater, weather(), 1.0 - exp(-seconds / 18000.0))
		_simulate(seconds)
		last_sim_usec = Time.get_ticks_usec() - started


func request(key: Vector2i) -> Region:
	var data: Region = cache.touch(key)
	if data == null and DisplayServer.get_name() == "headless":
		data = Region.generate(_settings, key, grid_resolution)
		cache.publish(data)
		latest_ms = data.generation_ms
		return data
	if data == null and not _worker.is_started():
		_worker_epoch = _epoch
		_request = key
		if _worker.start(Region.generate.bind(_settings, _request, grid_resolution), Thread.PRIORITY_LOW) != OK:
			push_error("Não foi possível iniciar a geração hidrográfica.")
	return data


func patch_for_chunk(chunk: Vector2i) -> Riverbed:
	var origin: Vector2 = Vector2(chunk) * CHUNK_SIZE
	var begin: Vector2i = Watershed.key_at(origin - Vector2.ONE * 24.0)
	var end: Vector2i = Watershed.key_at(origin + Vector2.ONE * (CHUNK_SIZE + 24.0))
	var neighbors: Dictionary[Vector2i, Region] = {}
	for z: int in range(begin.y, end.y + 1):
		for x: int in range(begin.x, end.x + 1):
			var region: Region = request(Vector2i(x, z))
			if region == null:
				return null
			neighbors[region.key] = region
	var patch := Riverbed.new()
	for region: Region in neighbors.values():
		patch.add(region, chunk, neighbors)
	return patch


func _simulate(seconds: float) -> void:

	for region: Region in cache.regions():
		var transferred := PackedFloat32Array()
		var diverted := PackedFloat32Array()
		transferred.resize(region.lakes.size())
		diverted.resize(region.lakes.size())
		for id: int in region.lake_order:
			var lake: Depressions.Lake = region.lakes[id]
			var spring: float = region.baseflow[lake.spill]
			var nominal: float = (region.discharge[lake.spill] - spring) * runoff + spring * groundwater
			var inflow: float = maxf(0.0, nominal - diverted[id]) + transferred[id]
			var evap: float = lake.area_m2 * lerpf(0.00000010, 0.0000018, lake.aridity) * evaporation
			var seep: float = lake.area_m2 * lerpf(0.00000012, 0.0000022, lake.aridity)
			var next: Balance.Balance = Balance.step(lake.volume_m3, lake.capacity_m3, inflow, evap, seep, seconds)
			lake.volume_m3 = next.volume
			lake.inflow_m3s = next.inflow
			lake.evaporation_m3s = next.evaporation
			lake.infiltration_m3s = next.infiltration
			lake.overflow_m3s = next.overflow
			if lake.downstream_lake >= 0:
				diverted[lake.downstream_lake] += nominal
				transferred[lake.downstream_lake] += next.overflow



func weather() -> float:
	var season: float = 0.88 + 0.40 * sin(TAU * simulated_s / 86400.0)
	return maxf(0.0, precipitation * season)


func close() -> void:
	if _worker.is_started():
		_worker.wait_to_finish()
