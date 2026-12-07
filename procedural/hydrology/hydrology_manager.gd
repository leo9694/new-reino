extends RefCounted

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Region = preload("res://procedural/hydrology/hydro_region.gd")
const Watershed = preload("res://procedural/hydrology/watershed_generator.gd")
const Cache = preload("res://procedural/hydrology/hydrology_cache.gd")
const Balance = preload("res://procedural/hydrology/water_balance.gd")
const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")
const CHUNK_SIZE: int = Settings.CHUNK_SIZE
const Field = preload("res://procedural/terrain/world_field.gd")
const State = preload("res://procedural/flora/flora_state.gd")
const AtmosphericWeather = preload("res://procedural/biomes/weather_state.gd")
const Seed = preload("res://core/seeds/world_seed.gd")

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
var _logical_minute: int
var _storage: String
var _field: Field
var _last_update_minute: int = -1
var saves: int
var lake_epoch: int
var _region_cursor: int
var regional_weather: Callable
var local_rain_factor: float = 1.0
var local_evaporation: float = 1.0


func effective_evaporation() -> float:
	return evaporation * local_evaporation


func configure(settings: Settings) -> void:
	flush()
	_epoch += 1
	_settings = settings
	_field = Field.new(settings)
	cache = Cache.new()
	simulated_s = 0.0
	groundwater = 0.88
	runoff = 0.88
	_elapsed = 0.0
	_last_update_minute = -1
	lake_epoch += 1


func set_runtime(minute: int, folder: String, runtime: Dictionary) -> void:
	_logical_minute = clampi(int(runtime.get("logical_minute", minute)), 0, minute)
	_storage = folder
	precipitation = clampf(float(runtime.get("rain", 1.0)), 0.0, 4.0)
	evaporation = clampf(float(runtime.get("evaporation", 1.0)), 0.0, 4.0)
	runoff = clampf(float(runtime.get("runoff", 0.88)), 0.0, 7.0)
	groundwater = clampf(float(runtime.get("groundwater", 0.88)), 0.0, 7.0)
	simulated_s = maxf(0.0, float(runtime.get("seconds", 0.0)))
	_elapsed = clampf(float(runtime.get("remainder", 0.0)), 0.0, simulation_interval)
	if not _storage.is_empty():
		DirAccess.make_dir_recursive_absolute(_storage)


func snapshot() -> Dictionary:
	return {"rain": precipitation, "evaporation": evaporation, "runoff": runoff, "groundwater": groundwater, "logical_minute": _logical_minute,
			"seconds": simulated_s, "remainder": _elapsed}


func advance_logical(minute: int) -> void:
	if minute <= _last_update_minute or minute < _logical_minute:
		return
	var elapsed_seconds: float = maxi(0, minute - _logical_minute) * 60.0
	_logical_minute = minute
	_last_update_minute = minute
	_apply_elapsed(elapsed_seconds, false)


func update(delta: float) -> void:
	poll()
	_apply_elapsed(delta * clock_scale)


func poll() -> void:
	if _worker.is_started() and not _worker.is_alive():
		var data: Region = _worker.wait_to_finish()
		if data != null and _worker_epoch == _epoch:
			_publish(data)


func _apply_elapsed(simulated_delta: float, simulate_all: bool = true) -> void:
	if paused:
		return
	var response: float = 9000.0 if regional_weather.is_valid() else RUNOFF_RESPONSE_SECONDS
	runoff = lerpf(runoff, weather(), 1.0 - exp(-simulated_delta / response))
	_elapsed += simulated_delta
	var interval: float = maxf(1.0, simulation_interval)
	if _elapsed >= interval:
		var started: int = Time.get_ticks_usec()
		var intervals: int = floori(_elapsed / interval)
		var seconds: float = interval * intervals
		_elapsed -= seconds
		simulated_s += seconds
		groundwater = lerpf(groundwater, weather(), 1.0 - exp(-seconds / 18000.0))
		if simulate_all:
			_simulate(seconds)
		last_sim_usec = Time.get_ticks_usec() - started


func _publish(region: Region) -> void:
	region.updated_s = simulated_s
	_restore_region(region)
	var previous: Region = cache.publish(region)
	if previous != null:
		_save_region(previous)
	latest_ms = region.generation_ms


func settle_regions(budget_usec: int) -> void:
	var started: int = Time.get_ticks_usec()
	var regions: Array = cache.regions()
	for step: int in range(regions.size()):
		if Time.get_ticks_usec() - started >= budget_usec:
			break
		_region_cursor = posmod(_region_cursor + 1, regions.size())
		var region: Region = regions[_region_cursor]
		var elapsed: float = simulated_s - region.updated_s
		if elapsed > 0.0:
			_simulate_region(region, elapsed)
			region.updated_s = simulated_s
	last_sim_usec = Time.get_ticks_usec() - started


func request(key: Vector2i) -> Region:
	var data: Region = cache.touch(key)
	if data == null and DisplayServer.get_name() == "headless":
		data = Region.generate(_settings, key, grid_resolution, _field.climate.atlas)
		_publish(data)
		return data
	if data == null and not _worker.is_started():
		_worker_epoch = _epoch
		_request = key
		if _worker.start(Region.generate.bind(_settings, _request, grid_resolution, _field.climate.atlas), Thread.PRIORITY_LOW) != OK:
			push_error("Não foi possível iniciar a geração hidrográfica.")
	return data


func patch_for_chunk(chunk: Vector2i) -> Riverbed:
	var origin: Vector2 = Vector2(chunk) * CHUNK_SIZE
	if _field.geography.oceanward(origin + Vector2.ONE * CHUNK_SIZE * 0.5):
		return Riverbed.new()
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
		_simulate_region(region, seconds)
		region.updated_s = simulated_s


func _simulate_region(region: Region, seconds: float) -> void:
	if not region.lakes.is_empty() and seconds > 0.0:
		region.lake_revision += 1
		lake_epoch += 1
		var transferred := PackedFloat32Array()
		var diverted := PackedFloat32Array()
		transferred.resize(region.lakes.size())
		diverted.resize(region.lakes.size())
		var regional_runoff: float = runoff
		var regional_evaporation: float = evaporation
		var regional_groundwater: float = groundwater
		var air_temperature: float = 10.0
		if regional_weather.is_valid():
			var point: Vector2 = (Vector2(region.key) + Vector2.ONE * 0.5) * Watershed.REGION_METERS
			var atmospheric: AtmosphericWeather = regional_weather.call(point, _logical_minute)
			air_temperature = atmospheric.temperature
			var supply: float = precipitation * atmospheric.rain_factor()
			region.climate_runoff = lerpf(region.climate_runoff, supply, 1.0 - exp(-seconds / 9000.0))
			region.climate_groundwater = lerpf(region.climate_groundwater, supply, 1.0 - exp(-seconds / 18000.0))
			regional_runoff = region.climate_runoff
			regional_groundwater = region.climate_groundwater
			regional_evaporation *= atmospheric.evaporation
		for id: int in region.lake_order:
			var lake: Depressions.Lake = region.lakes[id]
			if _settings.regional_version > 0:
				lake.ice_cover = Balance.ice_cover(lake.ice_cover, air_temperature, seconds)
			var spring: float = region.baseflow[lake.spill]
			var nominal: float = (region.discharge[lake.spill] - spring) * regional_runoff + spring * regional_groundwater
			var inflow: float = maxf(0.0, nominal - diverted[id]) + transferred[id]
			var evap: float = lake.area_m2 * lerpf(0.00000010, 0.0000018, lake.aridity) * regional_evaporation
			evap *= 1.0 - lake.ice_cover * 0.88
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
	if regional_weather.is_valid():
		return precipitation * local_rain_factor
	var season: float = 0.88 + 0.40 * sin(TAU * simulated_s / 86400.0)
	return maxf(0.0, precipitation * season)


func flush() -> void:
	for region: Region in cache.regions():
		_save_region(region)


func _region_path(key: Vector2i) -> String:
	return _storage.path_join("%d_%d.dat" % [key.x, key.y])


func _save_region(region: Region) -> void:
	if _storage.is_empty() or region.lakes.is_empty() or region.lake_revision == region.saved_revision:
		return
	var volumes := PackedFloat64Array()
	var winter := PackedFloat32Array()
	for lake: Depressions.Lake in region.lakes:
		volumes.append(lake.volume_m3)
		winter.append(lake.ice_cover)
	var status: Error = State.save(_region_path(region.key), {"format": Seed.HYDROLOGY_RUNTIME_VERSION, "side": region.side, "volumes": volumes,
			"climate_runoff": region.climate_runoff, "climate_groundwater": region.climate_groundwater,
			"ice_cover": winter,
			"seconds": region.updated_s})
	if status == OK:
		region.saved_revision = region.lake_revision
		saves += 1
	else:
		push_warning("Falha ao salvar a região hidrográfica %s." % region.key)


func _restore_region(region: Region) -> void:
	if _storage.is_empty() or region.lakes.is_empty():
		return
	var data: Dictionary = State.load_snapshot(_region_path(region.key))
	var volumes = data.get("volumes")
	if data.get("format") not in [1, Seed.HYDROLOGY_RUNTIME_VERSION] or data.get("side") != region.side \
			or not volumes is PackedFloat64Array or volumes.size() != region.lakes.size():
		return
	for id: int in range(volumes.size()):
		if is_finite(volumes[id]):
			region.lakes[id].volume_m3 = clampf(volumes[id], 0.0, region.lakes[id].capacity_m3)
	var winter: Variant = data.get("ice_cover")
	if winter is PackedFloat32Array and winter.size() == region.lakes.size():
		for id: int in range(winter.size()):
			if is_finite(winter[id]):
				region.lakes[id].ice_cover = clampf(winter[id], 0.0, 1.0)
	var forcing: float = float(data.get("climate_runoff", 0.88))
	if is_finite(forcing):
		region.climate_runoff = clampf(forcing, 0.0, 16.0)
	var baseflow: float = float(data.get("climate_groundwater", 0.88))
	if is_finite(baseflow):
		region.climate_groundwater = clampf(baseflow, 0.0, 16.0)
	var saved_seconds: float = float(data.get("seconds", simulated_s))
	if is_finite(saved_seconds):
		_simulate_region(region, maxf(0.0, simulated_s - saved_seconds))


func close() -> void:
	if _worker.is_started():
		_worker.wait_to_finish()
