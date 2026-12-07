extends RefCounted
## Runs compact populations on global ecological cells, independent of graphic LOD.

const Population = preload("res://procedural/flora/flora_population.gd")
const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Preview = preload("res://procedural/flora/flora_preview_data.gd")
const State = preload("res://procedural/flora/flora_state.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Recruits = preload("res://procedural/flora/flora_recruits.gd")
const Resources = preload("res://procedural/flora/flora_resources.gd")

const BUDGET_USEC: int = 1000
const SOIL_SLICE_USEC: int = 200
const RESOURCE_SLICE_USEC: int = 100
const NEAR_RADIUS: int = 1
const MAX_RADIUS: int = 3
const MAX_CACHED: int = 81
const MAX_SEED_DAYS: int = 24
const CELL_FORMAT: int = Seed.FLORA_CELL_STATE_VERSION
const WINDOW_HYSTERESIS_M: float = 2.0
const REGION_CELLS: int = 8

var population: Population
var center := Vector2i(2147483647, 2147483647)
var radius: int = MAX_RADIUS
var last_usec: int
var last_update_day: int
var changed: bool
var unloaded: int
var saves: int
var storage: String
var weather_for_cell: Callable
var lake_supply: Callable
var integrated_resources: bool
var _window: Array[Vector2i] = []
var _distant: Array[Vector2i] = []
var _distant_cursor: int
var _distant_turn: int
var _wanted: Dictionary[Vector2i, bool] = {}
var _dirty: Dictionary[Vector2i, bool] = {}
var _pending_seed: Dictionary[Vector2i, Dictionary] = {}
var _unreadable: Dictionary[Vector2i, bool] = {}
var _save_at: int
var _cursor: int
var _extent: int
var projection_active: bool
var projected_rows: Dictionary[Vector2i, PackedVector4Array] = {}
var _projection_cursor: int


func _init(world_seed: int, folder: String = "", regional: bool = false) -> void:
	population = Population.new(Catalog.new(world_seed, Catalog.FOREST, Catalog.DESERT, regional))
	population.abundance = 0.35
	storage = folder
	if not storage.is_empty():
		DirAccess.make_dir_recursive_absolute(storage)


func move(point: Vector2, available: Callable = Callable()) -> void:
	if not storage.is_empty():
		population.allow_external_seed = available
	var next := Vector2i((point / Soil.CELL_METERS).floor())
	var extent: int = mini(MAX_RADIUS, maxi(radius, NEAR_RADIUS))
	var window := Rect2(Vector2(center) * Soil.CELL_METERS, Vector2.ONE * Soil.CELL_METERS)
	if _extent == extent and window.grow(WINDOW_HYSTERESIS_M).has_point(point):
		return
	center = next
	_extent = extent
	projection_active = false
	_window.clear()
	_wanted.clear()
	_unreadable.clear()
	for width: int in range(extent + 1):
		for z: int in range(-width, width + 1):
			for x: int in range(-width, width + 1):
				if maxi(absi(x), absi(z)) == width:
					var key := center + Vector2i(x, z)
					if available.is_valid() and not available.call(key):
						continue
					_window.append(key)
					_wanted[key] = true
	_cursor = 0
	_distant.clear()
	for key: Vector2i in population.cells:
		if not _wanted.has(key) and _distance(key) <= extent + 2:
			_distant.append(key)
	_distant.sort()
	_distant_cursor = 0
	changed = true


func update(target_day: int, rain: float, soil_at: Callable, refresh_water: Callable = Callable(),
		budget_usec: int = BUDGET_USEC) -> void:
	population.last_soil_usec = 0
	population.last_resources_usec = 0
	if _window.is_empty():
		return
	var started: int = Time.get_ticks_usec()
	_distant_turn = (_distant_turn + 1) % 12
	if _distant_turn == 0 and budget_usec > 0:
		_step_distant(target_day, rain)
	var count: int = 0
	while count < mini(8, _window.size()) and _has_time(started, budget_usec):
		var key: Vector2i = _window[_cursor]
		_cursor = (_cursor + 1) % _window.size()
		count += 1
		if not population.cells.has(key):
			if _unreadable.has(key):
				continue
			if population.cells.size() >= MAX_CACHED and not _evict():
				continue
			if not _load_cell(key):
				if _unreadable.has(key):
					continue
				var soil: Soil = soil_at.call(key)
				if soil == null:
					continue
				if integrated_resources:
					soil.activate(Soil.center(key), population.catalog.world_seed)
				population.add_cell(key, soil)
				_founder_seed_bank(key)
			changed = true
		_step_cell(key, target_day, rain, 1 if _distance(key) <= NEAR_RADIUS else 7, refresh_water)
	if _distant_turn != 0 and _has_time(started, budget_usec):
		_step_distant(target_day, rain)
	last_usec = Time.get_ticks_usec() - started


func _has_time(started: int, budget_usec: int) -> bool:
	return (Time.get_ticks_usec() - started < budget_usec and population.last_soil_usec < SOIL_SLICE_USEC
			and population.last_resources_usec < RESOURCE_SLICE_USEC)


func _step_distant(target_day: int, rain: float) -> void:
	if _distant.is_empty():
		return
	var key: Vector2i = _distant[_distant_cursor]
	_distant_cursor = (_distant_cursor + 1) % _distant.size()
	if population.cells.has(key):
		_step_cell(key, target_day, rain, 30, Callable())


func save_one() -> void:
	if not _dirty.is_empty() and not storage.is_empty() and Time.get_ticks_msec() >= _save_at:
		_save_at = Time.get_ticks_msec() + 250
		for key: Vector2i in _dirty.keys():
			if _unreadable.has(key):
				continue
			if not _save_cell(key):
				# Retry a failed write after other dirty cells have had a turn.
				_dirty.erase(key)
				_dirty[key] = true
			break


func unreadable_count() -> int:
	return _unreadable.size()


func backlog(target_day: int) -> Vector2i:
	var result := Vector2i.ZERO
	for key: Vector2i in _window:
		var cell: Population.Cell = population.cells.get(key)
		var lag: int = target_day if cell == null else target_day - cell.last_day
		var stride: int = 1 if _distance(key) <= NEAR_RADIUS else 7
		result.x += int(cell == null or lag >= stride)
		result.y = maxi(result.y, lag)
	return result


func _founder_seed_bank(key: Vector2i) -> void:
	var cell: Population.Cell = population.cells[key]
	# The initial founders share finite growing room, including space for dormant seeds.
	var share: float = minf(1.0, 0.36 / maxf(cell.pressure, 0.001))
	for id: int in cell.residents:
		var cohort: Population.Cohort = cell.residents[id]
		cohort.adults *= share
		cohort.juveniles *= share
		cohort.old *= share
		cohort.biomass *= share
		var reproduction: float = population.catalog.by_id[id].reproduction
		cohort.seeds = cohort.adults * reproduction * 0.42
	population._update_cover(cell)


func _step_cell(key: Vector2i, target_day: int, rain: float, stride: int, refresh_water: Callable) -> void:
	var cell: Population.Cell = population.cells[key]
	var age: int = target_day - cell.last_day
	if age <= 0:
		_receive_seeds(key, cell.last_day)
		return
	if age < stride:
		_receive_seeds(key, cell.last_day)
		return
	if age > 720:
		stride = 90
	elif age > 30:
		stride = 30
	var days: int = mini(age, stride - posmod(cell.last_day, stride))
	if refresh_water.is_valid() and (age <= 7 or cell.soil.biome >= 0):
		refresh_water.call(key, cell.soil)
	if cell.soil.biome >= 0 and cell.soil.bucket != null and lake_supply.is_valid():
		cell.soil.lake_supply_mm = lake_supply.call(key, cell.soil, days)
	if weather_for_cell.is_valid():
		var weather: Soil.Weather = weather_for_cell.call(Soil.center(key), cell.soil, cell.last_day + days, days)
		cell.soil.current_weather = weather
		rain = lerpf(weather.rain_factor(), weather.rain_mean * 3.0, 0.65) / maxf(0.35, weather.evaporation)
	_receive_seeds(key, cell.last_day)
	var arrivals: Dictionary[Vector2i, Dictionary] = {}
	population.step_cell(key, cell.last_day, days, rain, arrivals)
	for destination: Vector2i in arrivals:
		_queue_seeds(destination, cell.last_day, arrivals[destination])
	_receive_seeds(key, cell.last_day)
	if not cell.soil.inundated or cell.soil.biome >= 0:
		var id: int = Recruits.representative_species(cell, population.catalog)
		if id >= 0:
			cell.representative_birth = Recruits.representative_birth(cell, population.catalog.by_id[id], cell.residents[id])
			cell.representative_species = id
		else:
			cell.representative_birth = -1
	_dirty[key] = true
	last_update_day = maxi(last_update_day, cell.last_day)
	changed = true


func _queue_seeds(key: Vector2i, day: int, births: Dictionary) -> void:
	if not _pending_seed.has(key):
		_pending_seed[key] = _cell_record(key).get("pending", {}) if not population.cells.has(key) else {}
	var pending: Dictionary = _pending_seed[key]
	if not pending.has(day):
		pending[day] = {}
	var deposit: Dictionary = pending[day]
	for id: int in births:
		deposit[id] = _merge_seed_payload(key, id, deposit.get(id, 0.0), births[id])
	if pending.size() > MAX_SEED_DAYS:
		var dates: Array = pending.keys()
		dates.sort()
		var oldest: Dictionary = pending[dates[0]]
		var next: Dictionary = pending[dates[1]]
		for id: int in oldest:
			next[id] = _merge_seed_payload(key, id, next.get(id, 0.0), oldest[id])
		pending.erase(dates[0])
	_dirty[key] = true


func _merge_seed_payload(key: Vector2i, id: int, prior: Variant, incoming: Variant) -> Variant:
	if not prior is Vector2 and not incoming is Vector2:
		return float(prior) + float(incoming)
	var mixed: bool = (prior is Vector2) != (incoming is Vector2)
	var untyped: Variant = incoming if prior is Vector2 else prior
	var legacy: int = 0
	if mixed and (untyped is float or untyped is int) and untyped > 0.0:
		var species: Catalog.Genome = population.catalog.by_id.get(id)
		if species != null:
			legacy = Catalog.Registry.variety(species, key)
	return Population.combine_seeds(prior, incoming, legacy)


func _receive_seeds(key: Vector2i, day: int) -> void:
	if not _pending_seed.has(key):
		return
	var pending: Dictionary = _pending_seed[key]
	var days: Array = pending.keys()
	days.sort()
	for arrival: int in days:
		if arrival > day:
			break
		population.accept_seeds(key, pending[arrival])
		pending.erase(arrival)
		_dirty[key] = true
	if pending.is_empty():
		_pending_seed.erase(key)


func _evict() -> bool:
	var candidate: Vector2i
	var farthest: int = -1
	for key: Vector2i in population.cells:
		var gap: int = _distance(key)
		if not _wanted.has(key) and gap > farthest:
			candidate = key
			farthest = gap
	if farthest < 0 or (_dirty.has(candidate) and not _save_cell(candidate)):
		return false
	population.cells.erase(candidate)
	_pending_seed.erase(candidate)
	unloaded += 1
	return true


func _cell_path(key: Vector2i) -> String:
	return storage.path_join("%d_%d.dat" % [key.x, key.y])


func _load_cell(key: Vector2i) -> bool:
	var record: Dictionary = _cell_record(key)
	if record.is_empty():
		if not storage.is_empty() and FileAccess.file_exists(_cell_path(key)):
			_unreadable[key] = true
		return false
	var restored: Population = State.restore(population.catalog, record)
	var rows: Variant = record.get("cells")
	if restored == null and (not rows is Array or not rows.is_empty() or record.get("day") != 0):
		_unreadable[key] = true
		return false
	if not _pending_seed.has(key) and not record.pending.is_empty():
		_pending_seed[key] = record.pending
	if restored == null:
		return false
	var cell: Population.Cell = restored.cells[key]
	if integrated_resources:
		cell.soil.activate(Soil.center(key), population.catalog.world_seed)
	cell.last_day = restored.day
	var events: Vector3 = record.get("events", Vector3.ZERO)
	cell.germinated = events.x
	cell.deaths = events.y
	cell.seeds_produced = events.z
	cell.harvest_pressure = clampf(float(record.get("harvest_pressure", 0.0)), 0.0, 1.0)
	var representative: Array = record.get("representative", [])
	if (representative.size() == 2 and representative[0] is int and representative[1] is int
			and population.catalog.by_id.has(representative[0]) and representative[1] >= 0
			and representative[1] <= cell.last_day):
		cell.representative_species = representative[0]
		cell.representative_birth = representative[1]
	population.cells[key] = cell
	last_update_day = maxi(last_update_day, cell.last_day)
	return true


func _cell_record(key: Vector2i) -> Dictionary:
	if storage.is_empty():
		return {}
	var record: Dictionary = State.load_snapshot(_cell_path(key))
	if record.get("cell_format") not in [1, 2, CELL_FORMAT] or record.get("center") != key \
			or record.get("format") != State.FORMAT or record.get("flora") != Seed.FLORA_VERSION \
			or record.get("seed") != population.catalog.world_seed:
		return {}
	if not record.get("pending") is Dictionary:
		record["pending"] = {}
	return record


func _save_cell(key: Vector2i) -> bool:
	if not storage.is_empty():
		if _unreadable.has(key):
			return false
		var cell: Population.Cell = population.cells.get(key)
		var record: Dictionary = _cell_record(key) if cell == null else {}
		if cell == null and record.is_empty() and FileAccess.file_exists(_cell_path(key)):
			return false
		record.merge({"format": State.FORMAT, "flora": Seed.FLORA_VERSION,
				"seed": population.catalog.world_seed, "day": 0, "center": key, "cells": []})
		record["cell_format"] = CELL_FORMAT
		record["pending"] = _pending_seed.get(key, {})
		if cell != null:
			record["day"] = cell.last_day
			record["cells"] = [State.cell_row(key, cell)]
			record["events"] = Vector3(cell.germinated, cell.deaths, cell.seeds_produced)
			record["harvest_pressure"] = cell.harvest_pressure
			record["representative"] = [cell.representative_species, cell.representative_birth]
		if State.save(_cell_path(key), record) != OK:
			return false
		saves += 1
		if cell == null:
			_pending_seed.erase(key)
	_dirty.erase(key)
	return true


func flush() -> void:
	for key: Vector2i in _dirty.keys():
		if not _save_cell(key):
			push_warning("Falha ao salvar a célula ecológica %s." % str(key))


func query_resource(key: Vector2i, kind: Resources.Kind, species: int = 0) -> float:
	var cell: Population.Cell = population.cells.get(key)
	return Resources.stock(cell, population, kind, species) if cell != null else 0.0


func consume_resource(key: Vector2i, kind: Resources.Kind, requested: float, species: int = 0) -> float:
	var cell: Population.Cell = population.cells.get(key)
	if cell == null:
		return 0.0
	var removed: float = Resources.harvest(cell, population, kind, requested, species)
	if removed > 0.0:
		if kind in [Resources.Kind.EDIBLE, Resources.Kind.LEAVES, Resources.Kind.GRASS, Resources.Kind.HERBS,
				Resources.Kind.ROOTS, Resources.Kind.WOOD]:
			cell.harvest_pressure = clampf(cell.harvest_pressure + removed * 0.64, 0.0, 1.0)
		population._update_cover(cell)
		_dirty[key] = true
		changed = true
	return removed


func region_resources(region: Vector2i, kind: Resources.Kind, species: int = 0) -> Dictionary:
	var start: Vector2i = region * REGION_CELLS
	var stocked: float = 0.0
	var water_mm: float = 0.0
	var known: int = 0
	for y: int in range(REGION_CELLS):
		for x: int in range(REGION_CELLS):
			var key: Vector2i = start + Vector2i(x, y)
			var cell: Population.Cell = population.cells.get(key)
			if cell == null or cell.soil.bucket == null:
				continue
			known += 1
			var liquid: Vector2 = cell.soil.bucket.liquid
			water_mm += liquid.x + liquid.y
			stocked += Resources.stock(cell, population, kind, species)
	var area: float = Soil.CELL_METERS * Soil.CELL_METERS
	return {"cells": known, "possible": REGION_CELLS * REGION_CELLS,
			"available": stocked if kind == Resources.Kind.SEEDS else stocked * area, "water_liters": water_mm * area}


func individual_resource(key: Vector2i, species: int, birth: int, kind: Resources.Kind) -> float:
	var cell: Population.Cell = population.cells.get(key)
	if cell == null or birth < 0 or cell.representative_birth != birth or cell.representative_species != species:
		return 0.0
	var cohort: Population.Cohort = cell.residents.get(species)
	if cohort == null:
		return 0.0
	return query_resource(key, kind, species) / maxf(1.0, cohort.count())


func soil_tint() -> Vector4:
	var cell: Population.Cell = population.cells.get(center)
	if cell == null or cell.soil.bucket == null:
		return Vector4.ZERO
	var bucket: Soil.Bucket = cell.soil.bucket
	return Vector4(bucket.hydration(), clampf(bucket.litter.x + bucket.litter.y, 0.0, 1.0),
			bucket.profile.texture.y, 1.0)


func visual_state() -> Dictionary[Vector2i, PackedVector4Array]:
	var result: Dictionary[Vector2i, PackedVector4Array] = {}
	for key: Vector2i in _window:
		_project_cell(key, result)
	changed = false
	return result


func begin_visual_projection() -> void:
	if projection_active or not changed:
		return
	projected_rows = {}
	_projection_cursor = 0
	projection_active = true
	changed = false


func advance_visual_projection(budget_usec: int) -> bool:
	if not projection_active or budget_usec <= 0:
		return false
	var deadline: int = Time.get_ticks_usec() + budget_usec
	while _projection_cursor < _window.size() and Time.get_ticks_usec() < deadline:
		_project_cell(_window[_projection_cursor], projected_rows)
		_projection_cursor += 1
	projection_active = _projection_cursor < _window.size()
	return not projection_active


func _project_cell(key: Vector2i, result: Dictionary[Vector2i, PackedVector4Array]) -> void:
	var cell: Population.Cell = population.cells.get(key)
	if cell == null or (cell.last_day <= 0 and not cell.soil.inundated):
		return
	var rows: PackedVector4Array = Preview.cell_state(population.catalog, cell, true)
	var blend: float = smoothstep(0.0, 60.0, float(cell.last_day))
	for i: int in range(rows.size()):
		rows[i] = Vector4.ONE.lerp(rows[i], blend)
		if cell.soil.inundated:
			rows[i].x = 0.0
	result[key] = rows


func recruits() -> Array[Recruits.Recruit]:
	var result: Array[Recruits.Recruit] = []
	for key: Vector2i in _window:
		if _distance(key) > NEAR_RADIUS:
			break
		var cell: Population.Cell = population.cells.get(key)
		if cell == null or (cell.soil.inundated and cell.soil.biome < 0):
			continue
		var candidate: Recruits.Recruit = Recruits.select_candidate(key, cell, population.catalog)
		if candidate != null:
			result.append(candidate)
	return result


func _distance(key: Vector2i) -> int:
	var delta: Vector2i = (key - center).abs()
	return maxi(delta.x, delta.y)
