extends RefCounted
## Experimental macrogeography. No caller in the world runtime until the expansion gate passes.

const Geography = preload("res://procedural/terrain/world_geography.gd")
const Seed = Geography.Seed
const VERSION: int = 1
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

var geography: Geography
var _rotation: float
var _sites := PackedVector2Array()
var _area_bias := PackedFloat32Array()
var _warp: FastNoiseLite
var _relief: FastNoiseLite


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
		_area_bias.append(log(TARGET_AREA[index] / 0.08) * 0.011)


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
