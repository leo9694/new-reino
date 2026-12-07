extends RefCounted

const Seed = preload("res://core/seeds/world_seed.gd")

const DEFAULT_SEED: int = 28491
const DEFAULT_HEIGHT: float = 30.0
const DEFAULT_FREQUENCY: float = 0.011
const DEFAULT_OCTAVES: int = 4
const CELLS: int = 128
const CHUNK_SIZE: int = 64
const STEP: float = 2.0
const WORLD_SIZES_KM: Array[int] = [4, 8, 16, 32, 64, 128]
const DEFAULT_WORLD_KM: int = 64

var world_seed: int = DEFAULT_SEED
var amplitude: float = DEFAULT_HEIGHT
var frequency: float = DEFAULT_FREQUENCY
var octaves: int = DEFAULT_OCTAVES
var width_km: int = DEFAULT_WORLD_KM
var length_km: int = DEFAULT_WORLD_KM
var world_id: String
var regional_version: int

var geography_scale: float = 1.0
var biome_scale: float = 1.0
var transition_width: float = 0.17

var tree_scale_variation: float = 0.72
var plant_clustering: float = 0.70


func ecology_key() -> String:
	if not world_id.is_empty():
		return world_id
	return "%d_%d_%d" % [world_seed, Seed.LANDSCAPE_VERSION,
			hash(recipe())]


func recipe() -> Dictionary:
	var data := {"seed": world_seed, "size": Vector2i(width_km, length_km), "amplitude": amplitude,
			"frequency": frequency, "octaves": octaves, "geography": geography_scale, "biomes": biome_scale,
			"transition": transition_width}
	if regional_version > 0:
		data["regional"] = regional_version
	return data


static func from_recipe(data: Dictionary) -> RefCounted:
	if data.get("regional", 0) not in [0, Seed.REGIONAL_ATLAS_VERSION, Seed.REGIONAL_LANDSCAPE_VERSION]:
		return null
	var size = data.get("size")
	if not size is Vector2i or size.x not in WORLD_SIZES_KM or size.y not in WORLD_SIZES_KM:
		return null
	if not data.get("seed") is int or not data.get("octaves") is int or data.octaves not in range(1, 7):
		return null
	for name: String in ["amplitude", "frequency", "geography", "biomes", "transition"]:
		if not data.get(name) is float or not is_finite(data[name]) or data[name] <= 0.0:
			return null
	var result := new()
	result.width_km = size.x
	result.length_km = size.y
	result.world_seed = data.seed
	result.regional_version = data.get("regional", 0)
	result.amplitude = clampf(data.amplitude, 5.0, 70.0)
	result.frequency = clampf(data.frequency, 0.003, 0.040)
	result.octaves = data.octaves
	result.geography_scale = clampf(data.geography, 0.45, 2.5)
	result.biome_scale = clampf(data.biomes, 0.55, 3.0)
	result.transition_width = clampf(data.transition, 0.05, 0.40)
	return result
