extends RefCounted
## Incremental habitat search. The laboratory may render one inspection specimen at the result.

const Genome = preload("res://procedural/flora/plant_genome.gd")
const Population = preload("res://procedural/flora/flora_population.gd")
const Habitat = preload("res://procedural/flora/habitat_suitability.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Climate = preload("res://procedural/biomes/climate.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Hydrology = preload("res://procedural/hydrology/hydrology_manager.gd")
const Watersheds = preload("res://procedural/hydrology/watershed_generator.gd")
const Region = preload("res://procedural/hydrology/hydro_region.gd")
const Rivers = preload("res://procedural/hydrology/river_network.gd")
const Lakes = preload("res://procedural/hydrology/depression_lakes.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")

const TARGET_FIT: float = 0.28
const MIN_FIT: float = 0.13

var species: Genome
var point: Vector2 = Vector2.INF
var soil: Soil
var finished: bool
var natural_population: bool
var _field: Field
var _hydrology: Hydrology
var _aquatic: bool
var _regions: Array[Vector2i] = []
var _points := PackedVector2Array()
var _cursor: int
var _region_cursor: int
var _patch_key: Vector2i
var _patch: Riverbed
var _best_fit: float = MIN_FIT
var _examined: int
var _excluded: Dictionary[Vector2i, Population.Cell]


func _init(plant: Genome, field: Field, hydrology: Hydrology, origin: Vector2, excluded: Dictionary[Vector2i, Population.Cell]) -> void:
	species = plant
	_excluded = excluded
	_field = field
	_hydrology = hydrology
	_aquatic = plant.functional_type == Genome.Type.AQUATIC
	var here := Vector2i((origin / Settings.CHUNK_SIZE).floor())
	var biome: Vector2i
	if field.climate.atlas != null and field.climate.atlas.destinations[plant.biome].is_finite():
		biome = Vector2i((field.climate.atlas.destinations[plant.biome] / Settings.CHUNK_SIZE).floor())
	else:
		biome = field.climate.locate(mini(plant.biome, 1) as Climate.Region, here)
	var transition: Vector2i = field.climate.locate(Climate.Region.TRANSITION, here)
	if _aquatic:
		for offset: Vector2i in _rings(2):
			for anchor: Vector2i in [biome, transition, here]:
				var key: Vector2i = Watersheds.key_at(Vector2(anchor) * Settings.CHUNK_SIZE) + offset
				if not _regions.has(key):
					_regions.append(key)
	else:
		var offsets: Array[Vector2i] = _rings(12)
		for i: int in range(offsets.size()):
			for anchor: Vector2i in [here, biome, transition]:
				var space: float = Soil.CELL_METERS if i < 81 else Soil.CELL_METERS * 4.0
				var position: Vector2 = (Vector2(anchor) + Vector2.ONE * 0.5) * Settings.CHUNK_SIZE + Vector2(offsets[i]) * space
				_points.append(Soil.center(Vector2i((position / Soil.CELL_METERS).floor())))


func _rings(radius: int) -> Array[Vector2i]:
	var offsets: Array[Vector2i] = [Vector2i.ZERO]
	for r: int in range(1, radius + 1):
		for pos: int in range(-r, r):
			offsets.append(Vector2i(pos, -r))
			offsets.append(Vector2i(r, pos))
			offsets.append(Vector2i(-pos, r))
			offsets.append(Vector2i(-r, -pos))
	return offsets


func advance(budget_usec: int = 1000) -> void:
	var deadline: int = Time.get_ticks_usec() + budget_usec
	while not finished and Time.get_ticks_usec() < deadline:
		if _cursor >= _points.size():
			if not _aquatic or _region_cursor >= _regions.size() or soil != null:
				finished = true
				return
			var region: Region = _hydrology.request(_regions[_region_cursor])
			if region == null:
				return
			_water_points(region)
			_region_cursor += 1
			continue
		var candidate: Vector2 = _points[_cursor]
		var cell := Vector2i((candidate / Soil.CELL_METERS).floor())
		if _excluded.has(cell):
			_cursor += 1
			continue
		if not _aquatic:
			var preliminary: Soil = Soil.sample_at(_field, candidate)
			if Habitat.score(species, preliminary, false, true) < MIN_FIT:
				_cursor += 1
				continue
		var chunk := Vector2i((candidate / Settings.CHUNK_SIZE).floor())
		if _patch == null or _patch_key != chunk:
			_patch = _hydrology.patch_for_chunk(chunk)
			if _patch == null:
				return
			_patch_key = chunk
		var sample: Soil = Soil.sample_at(_field, candidate, _patch)
		var fit: float = Habitat.score(species, sample, false, true)
		_cursor += 1
		_examined += 1
		natural_population = candidate.is_equal_approx(Soil.center(cell)) and Population.founder_roll(
				species, cell, Habitat.score(species, sample, true, true)) >= 0.0
		if natural_population or fit > _best_fit:
			_best_fit = fit
			point = candidate
			soil = sample
		finished = natural_population or (_examined >= 24 and _best_fit >= TARGET_FIT)


func _water_points(region: Region) -> void:
	_points.clear()
	_cursor = 0
	for lake: Lakes.Lake in region.lakes:
		for cell: int in lake.cells:
			var nominal: float = lake.level - 0.18 - region.heights[cell]
			if nominal > 4.4:
				continue
			var center: Vector2 = Rivers.position(region.key, cell, region.side)
			_points.append(center.snapped(Vector2.ONE * 2.0))
	for reach: Rivers.Reach in region.reaches:
		if reach.renderable and reach.discharge > 0.025:
			_points.append(((reach.a + reach.b) * 0.5).snapped(Vector2.ONE * 2.0))
