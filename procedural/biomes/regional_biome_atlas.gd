extends RefCounted
## Immutable macrogeography shared by terrain and the consumers of a world field.

const Geography = preload("res://procedural/terrain/world_geography.gd")
const Seed = Geography.Seed
const VERSION: int = Seed.REGIONAL_ATLAS_VERSION
const GRID: int = 65
const NAMES := ["Floresta Baixa", "Grande Deserto", "Floresta Equatorial", "Floresta Tropical",
	"Floresta dos Titãs", "Floresta Temperada", "Floresta Boreal", "Tundra Glacial",
	"Cordilheiras Alpinas", "Savana Dourada", "Pântano Ancestral", "Floresta Luminescente"]
const COLORS := [Color("#699765"), Color("#d39e62"), Color("#276952"), Color("#438b54"),
	Color("#36584f"), Color("#97a962"), Color("#507e76"), Color("#c5dfeb"),
	Color("#858fad"), Color("#c3ae61"), Color("#74754c"), Color("#7399c6")]
# Inland sites arranged along a climate gradient in the rotated macrograph.
const SITES := [Vector2(-0.14, 0.04), Vector2(0.51, 0.30), Vector2(-0.43, 0.44),
	Vector2(-0.32, 0.22), Vector2(-0.44, -0.03), Vector2(-0.24, -0.26),
	Vector2(0.16, -0.53), Vector2(0.04, -0.72), Vector2(0.36, -0.27),
	Vector2(0.16, 0.40), Vector2(-0.23, 0.44), Vector2(-0.25, -0.07)]
const TARGET_AREA := [0.09, 0.16, 0.14, 0.10, 0.05, 0.10, 0.10, 0.07, 0.07, 0.07, 0.03, 0.02]
# Temperature index, moisture index, elevation offset and relief amplitude (m).
const ENVIRONMENT := [Vector4(0.56, 0.62, 16, 23), Vector4(0.86, 0.17, 23, 38),
	Vector4(0.87, 0.91, 14, 24), Vector4(0.76, 0.73, 22, 32),
	Vector4(0.59, 0.81, 30, 34), Vector4(0.47, 0.65, 28, 37),
	Vector4(0.28, 0.59, 37, 38), Vector4(0.13, 0.46, 42, 24),
	Vector4(0.23, 0.49, 120, 76), Vector4(0.77, 0.42, 25, 16),
	Vector4(0.74, 0.95, -24, 6), Vector4(0.51, 0.84, 18, 24)]
const ECOTONE_WIDTH: float = 0.09
const FIELD_FORMS := [0.68, 0.85, 0.65, 0.62, 0.55, 0.74, 0.65, 0.38, 1.50, 0.33, 0.16, 0.45]
const CLIMATIC_ARIDITY := [0.05, 1.0, 0.0, 0.08, 0.03, 0.10, 0.13, 0.29, 0.20, 0.44, 0.04, 0.03]

var geography: Geography
var _rotation: float
var _sites := PackedVector2Array()
var _area_bias := PackedFloat32Array()
var _warp: FastNoiseLite
var _relief: FastNoiseLite
var _fields := PackedVector4Array()
var _landforms := PackedVector4Array()
var _tints := PackedColorArray()
var _regions := PackedByteArray()
var destinations := PackedVector2Array()
var area := PackedFloat32Array()


func _init(settings: Geography.Settings) -> void:
	geography = Geography.new(settings)
	var rng: RandomNumberGenerator = Seed.generator(settings.world_seed, "experimental_macrobiomes", Vector2i.ZERO, VERSION)
	_rotation = rng.randf_range(-PI, PI)
	_warp = Geography.NoiseFactory.create(settings.world_seed, "macrobiome_boundaries", 1.4, 2,
			FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.FRACTAL_FBM, VERSION)
	_relief = Geography.NoiseFactory.create(settings.world_seed, "macrobiome_relief", 4.0, 3,
			FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.FRACTAL_FBM, VERSION)
	for index: int in range(SITES.size()):
		_sites.append(SITES[index] + Vector2(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.03)))
		var calibration: float = [0.006, 0.006, 0.019, 0.018, -0.014, -0.008,
				0.0, 0.008, -0.032, -0.009, -0.008, 0.012][index]
		_area_bias.append(log(TARGET_AREA[index] / 0.08) * 0.011 + calibration)
	if settings.regional_version > 0:
		_build_grid()


func weights(point: Vector2) -> PackedFloat32Array:
	var position: Vector2 = (point / geography.half_extent).rotated(_rotation)
	var deformation := Vector2(_warp.get_noise_2d(position.x, position.y),
			_warp.get_noise_2d(position.x + 7.0, position.y - 4.0))
	position += deformation * 0.13
	var result := PackedFloat32Array()
	result.resize(_sites.size())
	var nearest: float = INF
	for index: int in range(_sites.size()):
		result[index] = position.distance_squared_to(_sites[index]) - _area_bias[index]
		nearest = minf(nearest, result[index])
	var total: float = 0.0
	for index: int in range(result.size()):
		result[index] = 1.0 - smoothstep(0.0, ECOTONE_WIDTH, result[index] - nearest)
		total += result[index]
	for index: int in range(result.size()):
		result[index] /= total
	return result


func environment(point: Vector2, composition: PackedFloat32Array) -> Vector4:
	var profile := Vector4.ZERO
	for index: int in range(composition.size()):
		profile += ENVIRONMENT[index] * composition[index]
	var normalized: Vector2 = (point / geography.half_extent).rotated(_rotation)
	var local_height: float = profile.z + _relief.get_noise_2d(normalized.x, normalized.y) * profile.w
	var altitude: float = geography.surface(point, local_height)
	var coast: float = smoothstep(0.54, 0.95, normalized.length())
	var temperature: float = clampf(profile.x - maxf(0.0, altitude - profile.z) * 0.0012, 0.0, 1.0)
	var moisture: float = clampf(profile.y + coast * 0.08, 0.0, 1.0)
	return Vector4(temperature, moisture, altitude, profile.w)


func _build_grid() -> void:
	_fields.resize(GRID * GRID)
	_landforms.resize(GRID * GRID)
	_tints.resize(GRID * GRID)
	_regions.resize(GRID * GRID)
	destinations.resize(NAMES.size())
	area.resize(NAMES.size())
	var confidence := PackedFloat32Array()
	confidence.resize(NAMES.size())
	destinations.fill(Vector2.INF)
	var land: int = 0
	for y: int in range(GRID):
		for x: int in range(GRID):
			var index: int = y * GRID + x
			var p: Vector2 = (Vector2(x, y) * (2.0 / (GRID - 1)) - Vector2.ONE) * geography.half_extent
			var composition: PackedFloat32Array = weights(p)
			var pigment := Color(0.0, 0.0, 0.0, 0.0)
			var terrain := Vector4.ZERO
			var winner: int = 0
			for region: int in range(composition.size()):
				var weight: float = composition[region]
				var profile: Vector4 = ENVIRONMENT[region]
				terrain += Vector4(profile.x, profile.y, profile.z, FIELD_FORMS[region]) * weight
				var paint: Color = COLORS[region]
				paint.a = CLIMATIC_ARIDITY[region]
				pigment += paint * weight
				if weight > composition[winner]:
					winner = region
			_fields[index] = terrain
			_landforms[index] = Vector4(composition[10], composition[1], composition[8], composition[9])
			_tints[index] = pigment
			_regions[index] = winner
			var height: float = geography.surface(p, terrain.z)
			if height <= Geography.SEA_LEVEL + 1.0:
				continue
			land += 1
			area[winner] += 1.0
			var core: Vector2 = (p / geography.half_extent).rotated(_rotation)
			var inland: float = clampf(1.0 - absf(height - terrain.z) / 55.0, 0.0, 1.0)
			var value: float = composition[winner] * 0.80 + inland * 0.34 - core.distance_squared_to(_sites[winner]) * 0.55
			if value > confidence[winner]:
				confidence[winner] = value
				destinations[winner] = p
	for index: int in range(area.size()):
		area[index] /= maxi(1, land)


func _coordinates(point: Vector2) -> Vector2:
	return ((point / geography.half_extent + Vector2.ONE) * ((GRID - 1) * 0.5)).clamp(
			Vector2.ZERO, Vector2.ONE * (GRID - 1.0001))


func region_at(point: Vector2) -> int:
	var cell := Vector2i(_coordinates(point).round()).clamp(Vector2i.ZERO, Vector2i.ONE * (GRID - 1))
	return _regions[cell.y * GRID + cell.x]


func latitude_at(point: Vector2) -> float:
	return clampf((point / geography.half_extent).rotated(_rotation).y, -1.0, 1.0)


func coverage_at(point: Vector2, biome: int) -> float:
	var grid: Vector2 = _coordinates(point)
	var cell := Vector2i(grid.floor())
	var id: int = cell.y * GRID + cell.x
	var blend: Vector2 = grid - Vector2(cell)
	return lerpf(lerpf(float(_regions[id] == biome), float(_regions[id + 1] == biome), blend.x),
			lerpf(float(_regions[id + GRID] == biome), float(_regions[id + GRID + 1] == biome), blend.x), blend.y)


func field_at(point: Vector2) -> Vector4:
	return _interpolate(_fields, point)


func landforms_at(point: Vector2) -> Vector4:
	return _interpolate(_landforms, point)


func _interpolate(values: PackedVector4Array, point: Vector2) -> Vector4:
	var grid: Vector2 = _coordinates(point)
	var cell := Vector2i(grid.floor())
	var id: int = cell.y * GRID + cell.x
	var blend: Vector2 = grid - Vector2(cell)
	return values[id].lerp(values[id + 1], blend.x).lerp(
			values[id + GRID].lerp(values[id + GRID + 1], blend.x), blend.y)


func pigment_at(point: Vector2) -> Color:
	var grid: Vector2 = _coordinates(point)
	var cell := Vector2i(grid.floor())
	var id: int = cell.y * GRID + cell.x
	var blend: Vector2 = grid - Vector2(cell)
	return _tints[id].lerp(_tints[id + 1], blend.x).lerp(
			_tints[id + GRID].lerp(_tints[id + GRID + 1], blend.x), blend.y)
