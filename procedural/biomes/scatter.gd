extends RefCounted

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Math = preload("res://core/mathematics/world_math.gd")
const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")

enum Kind { TREE, CACTUS, SHRUB, DRY, GRASS, FLOWER, FOREST_ROCK, DESERT_ROCK }

class Placement:
	var transform: Transform3D
	var rank: float

var _groves: FastNoiseLite
var _geology: FastNoiseLite
var _seed: int


func _init(world_seed: int) -> void:
	_seed = world_seed
	_groves = NoiseFactory.create(_seed, "groves", 0.012, 2, FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
			FastNoiseLite.FRACTAL_FBM, Seed.STREAM_VERSION)
	_geology = NoiseFactory.create(_seed, "outcrops", 0.026, 2, FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
			FastNoiseLite.FRACTAL_FBM, Seed.STREAM_VERSION)


func candidate(cell: Vector2i, band: int, key: Vector2i, field: Field, surface: Callable,
		groups: Dictionary[int, Array]) -> void:
	var stride: int = 8 >> band
	var category: String = ["canopy", "undergrowth", "ground_cover"][band]
	var rng: RandomNumberGenerator = Seed.generator(_seed, category, cell, Seed.STREAM_VERSION)
	var roll: float = rng.randf()
	if roll > [0.81, 0.53, 0.54][band]:
		return
	var origin: Vector2 = Vector2(key) * Settings.CHUNK_SIZE
	var local: Vector2 = Vector2(cell - key * (Settings.CHUNK_SIZE >> (3 - band))) * stride
	local += Vector2(rng.randf_range(0.20, 0.80), rng.randf_range(0.20, 0.80)) * stride
	var point: Vector2 = origin + local
	var geometry: Vector2 = surface.call(local)
	var info := field.climate.sample(point.x, point.y, geometry.x, geometry.y)
	var size: float
	var kind: int
	var desert: bool = rng.randf() < info.desert
	var growth: float = info.growth * lerpf(0.82, 1.12, info.temperature)
	var cluster: float = Math.smooth_range(_groves.get_noise_2d(point.x, point.y), -0.52, 0.32)
	var rocks: float = Math.smooth_range(_geology.get_noise_2d(point.x, point.y), -0.24, 0.54)
	if band == 0:
		if desert and roll < 0.27 * growth and info.slope < 0.13:
			kind = Kind.CACTUS
			size = rng.randf_range(0.67, 1.32)
		elif not desert and roll < (0.19 + cluster * 0.78) * growth and info.slope < 0.16:
			kind = Kind.TREE
			size = rng.randf_range(0.73, 1.38)
		elif roll < 0.08 + rocks * (0.11 + info.exposure * 0.40):
			kind = Kind.DESERT_ROCK if desert else Kind.FOREST_ROCK
			size = rng.randf_range(0.85, 1.95)
		else:
			return
	elif band == 1:
		if roll < growth * (0.43 if desert else 0.54):
			kind = Kind.DRY if desert else Kind.SHRUB
			size = rng.randf_range(0.65, 1.2)
		elif roll < 0.06 + rocks * (0.14 + info.exposure * 0.26):
			kind = Kind.DESERT_ROCK if desert else Kind.FOREST_ROCK
			size = rng.randf_range(0.18, 0.58)
		else:
			return
	else:
		if roll >= growth * (0.17 if desert else 0.93):
			return
		kind = Kind.DRY if desert else Kind.GRASS
		if not desert and cluster > 0.70 and rng.randf() < 0.18:
			kind = Kind.FLOWER
		size = rng.randf_range(0.22, 0.46) if desert else rng.randf_range(0.58, 1.18)
	var embed: float = size * 0.14 if kind in [Kind.FOREST_ROCK, Kind.DESERT_ROCK] else 0.045
	var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
	var proportions := Vector3(rng.randf_range(0.81, 1.13), rng.randf_range(0.84, 1.20), rng.randf_range(0.80, 1.22))
	var placement := Placement.new()
	placement.transform = Transform3D(basis.scaled_local(proportions * size),
			Vector3(local.x, geometry.x - embed, local.y))
	placement.rank = rng.randf()
	if not groups.has(kind):
		groups[kind] = []
	groups[kind].append(placement)
