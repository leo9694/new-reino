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
var _ecotones := PackedFloat32Array()
var _ecotone_tints := PackedColorArray()
var _ecotone_masks := PackedInt32Array()
var _neighbors := PackedInt32Array()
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
	var result: PackedFloat32Array = _scores(point)
	var nearest: float = INF
	for score: float in result:
		nearest = minf(nearest, score)
	var total: float = 0.0
	for index: int in range(result.size()):
		result[index] = 1.0 - smoothstep(0.0, ECOTONE_WIDTH, result[index] - nearest)
		total += result[index]
	for index: int in range(result.size()):
		result[index] /= total
	return result


func _scores(point: Vector2) -> PackedFloat32Array:
	var position: Vector2 = (point / geography.half_extent).rotated(_rotation)
	var deformation := Vector2(_warp.get_noise_2d(position.x, position.y),
			_warp.get_noise_2d(position.x + 7.0, position.y - 4.0))
	position += deformation * 0.13
	var result := PackedFloat32Array()
	result.resize(_sites.size())
	for index: int in range(_sites.size()):
		result[index] = position.distance_squared_to(_sites[index]) - _area_bias[index]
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
	_build_ecotones()


static func boundary_width(a: int, b: int) -> float:
	var first: Vector4 = ENVIRONMENT[a]
	var other: Vector4 = ENVIRONMENT[b]
	var moisture_gap: float = absf(first.y - other.y)
	var heat_gap: float = absf(first.x - other.x)
	var escarpment: float = smoothstep(30.0, 115.0, absf(first.z - other.z))
	var stretch: float = 0.053 + 0.041 * moisture_gap + 0.035 * heat_gap
	if mini(a, b) == 1 and maxi(a, b) == 9:
		stretch += 0.038
	if a == 10 or b == 10:
		stretch += 0.026
	return stretch * lerpf(1.0, 0.57, escarpment)


func _build_ecotones() -> void:
	var count: int = NAMES.size()
	_neighbors.resize(count)
	_ecotones.resize(GRID * GRID * count)
	_ecotone_tints.resize(GRID * GRID)
	_ecotone_masks.resize(GRID * GRID)
	for y: int in range(GRID):
		for x: int in range(GRID):
			var cell: int = y * GRID + x
			var first: int = _regions[cell]
			if x + 1 < GRID:
				_link_neighbors(first, _regions[cell + 1])
			if y + 1 < GRID:
				_link_neighbors(first, _regions[cell + GRID])
	var widths := PackedFloat32Array()
	widths.resize(count * count)
	for a: int in range(count):
		for b: int in range(count):
			widths[a * count + b] = boundary_width(a, b)
	for y: int in range(GRID):
		for x: int in range(GRID):
			var cell: int = y * GRID + x
			var point: Vector2 = (Vector2(x, y) * (2.0 / (GRID - 1)) - Vector2.ONE) * geography.half_extent
			var scores: PackedFloat32Array = _scores(point)
			var winner: int = _regions[cell]
			var mask: int = _neighbors[winner] | (1 << winner)
			var total: float = 0.0
			var tint := Color(0.0, 0.0, 0.0, 0.0)
			for a: int in range(count):
				if (mask & (1 << a)) == 0:
					continue
				var influence: float = 1.0
				var competitors: int = _neighbors[a] & mask
				for b: int in range(count):
					if (competitors & (1 << b)) != 0 and scores[a] > scores[b]:
						influence = minf(influence, 1.0 - smoothstep(0.0, widths[a * count + b], scores[a] - scores[b]))
				_ecotones[cell * count + a] = influence
				total += influence
			for a: int in range(count):
				var index: int = cell * count + a
				_ecotones[index] /= total
				if _ecotones[index] > 0.0:
					_ecotone_masks[cell] |= 1 << a
				var pigment: Color = COLORS[a]
				pigment.a = CLIMATIC_ARIDITY[a]
				tint += pigment * _ecotones[index]
			_ecotone_tints[cell] = tint


func _link_neighbors(a: int, b: int) -> void:
	if a != b:
		_neighbors[a] |= 1 << b
		_neighbors[b] |= 1 << a


func neighbors(biome: int) -> int:
	return _neighbors[biome]


func nearest_boundary(from: Vector2) -> Vector2:
	var nearest := Vector2.INF
	var distance: float = INF
	for y: int in range(GRID - 1):
		for x: int in range(GRID - 1):
			var index: int = y * GRID + x
			for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				if _regions[index] == _regions[index + step.y * GRID + step.x]:
					continue
				var grid: Vector2 = Vector2(x, y) + Vector2(step) * 0.5
				var point: Vector2 = (grid * (2.0 / (GRID - 1)) - Vector2.ONE) * geography.half_extent
				if geography.oceanward(point) or geography.surface(point, field_at(point).z) < Geography.SEA_LEVEL + 5.0:
					continue
				var offset: float = from.distance_squared_to(point)
				if offset < distance:
					distance = offset
					nearest = point
	return nearest


func influences_at(point: Vector2) -> PackedFloat32Array:
	var grid: Vector2 = _coordinates(point)
	var cell := Vector2i(grid.floor())
	var blend: Vector2 = grid - Vector2(cell)
	var count: int = NAMES.size()
	var base: int = (cell.y * GRID + cell.x) * count
	var bottom: int = base + GRID * count
	var result := PackedFloat32Array()
	result.resize(count)
	for i: int in range(count):
		result[i] = lerpf(lerpf(_ecotones[base + i], _ecotones[base + count + i], blend.x),
				lerpf(_ecotones[bottom + i], _ecotones[bottom + count + i], blend.x), blend.y)
	return result


func material_regions(point: Vector2) -> Vector3i:
	var weights_at_point: PackedFloat32Array = influences_at(point)
	var result := Vector3i(-1, -1, -1)
	for slot: int in range(3):
		var best: int = 0
		for id: int in range(1, weights_at_point.size()):
			if weights_at_point[id] > weights_at_point[best]:
				best = id
		if weights_at_point[best] <= 0.00001:
			break
		result[slot] = best
		weights_at_point[best] = 0.0
	return result


func material_weights(point: Vector2, recipes: Vector3i) -> Vector3:
	var grid: Vector2 = _coordinates(point)
	var cell := Vector2i(grid.floor())
	var blend: Vector2 = grid - Vector2(cell)
	var count: int = NAMES.size()
	var base: int = (cell.y * GRID + cell.x) * count
	var result := Vector3.ZERO
	for slot: int in range(3):
		if recipes[slot] < 0:
			break
		var index: int = base + recipes[slot]
		var bottom: int = index + GRID * count
		result[slot] = lerpf(lerpf(_ecotones[index], _ecotones[index + count], blend.x),
				lerpf(_ecotones[bottom], _ecotones[bottom + count], blend.x), blend.y)
	return result


func select_flora(point: Vector2, dominant: int, roll: float, slope: float, humidity: float) -> int:
	var grid: Vector2 = _coordinates(point)
	var cell := Vector2i(grid.floor())
	var index: int = cell.y * GRID + cell.x
	var mask: int = _ecotone_masks[index] | _ecotone_masks[index + 1] | _ecotone_masks[index + GRID] | _ecotone_masks[index + GRID + 1]
	if mask == (1 << dominant):
		return dominant
	var blend: Vector2 = grid - Vector2(cell)
	var count: int = NAMES.size()
	var base: int = index * count
	var bottom: int = base + GRID * count
	var main: float = lerpf(lerpf(_ecotones[base + dominant], _ecotones[base + count + dominant], blend.x),
			lerpf(_ecotones[bottom + dominant], _ecotones[bottom + count + dominant], blend.x), blend.y)
	if main >= 0.995:
		return dominant
	var weights := PackedFloat32Array()
	weights.resize(count)
	var total: float = 0.0
	var slope_factor: float = smoothstep(0.12, 0.50, slope)
	for id: int in range(count):
		if (mask & (1 << id)) == 0:
			continue
		var weight: float = lerpf(lerpf(_ecotones[base + id], _ecotones[base + count + id], blend.x),
				lerpf(_ecotones[bottom + id], _ecotones[bottom + count + id], blend.x), blend.y)
		var moisture_fit: float = 1.0 - absf(humidity - ENVIRONMENT[id].y) * 0.45
		var slope_fit: float = 1.0 - slope_factor * (0.15 if id == 8 else 0.37)
		weights[id] = weight * moisture_fit * slope_fit
		total += weights[id]
	var ticket: float = total * roll
	for id: int in range(count):
		ticket -= weights[id]
		if ticket < 0.0:
			return id
	return dominant


func ecotone_pigment_at(point: Vector2) -> Color:
	return _interpolate_color(_ecotone_tints, point)


func is_single_ecotone_cell(minimum: Vector2, maximum: Vector2) -> bool:
	return _coordinates(minimum).floor() == _coordinates(maximum).floor()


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
	return _interpolate_color(_tints, point)


func _interpolate_color(values: PackedColorArray, point: Vector2) -> Color:
	var grid: Vector2 = _coordinates(point)
	var cell := Vector2i(grid.floor())
	var id: int = cell.y * GRID + cell.x
	var blend: Vector2 = grid - Vector2(cell)
	return values[id].lerp(values[id + 1], blend.x).lerp(
			values[id + GRID].lerp(values[id + GRID + 1], blend.x), blend.y)
