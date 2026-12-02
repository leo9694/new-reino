extends RefCounted

const Seed = preload("res://core/seeds/world_seed.gd")

const DEFAULT_SEED: int = 28491
const DEFAULT_HEIGHT: float = 30.0
const DEFAULT_FREQUENCY: float = 0.011
const DEFAULT_OCTAVES: int = 4
const CELLS: int = 128
const CHUNK_SIZE: int = 64
const STEP: float = 2.0

var world_seed: int = DEFAULT_SEED
var amplitude: float = DEFAULT_HEIGHT
var frequency: float = DEFAULT_FREQUENCY
var octaves: int = DEFAULT_OCTAVES

var geography_scale: float = 1.0
var biome_scale: float = 1.0
var transition_width: float = 0.17

var tree_scale_variation: float = 0.72
var plant_clustering: float = 0.70


func ecology_key() -> String:
	return "%d_%d_%d" % [world_seed, Seed.LANDSCAPE_VERSION,
			hash([amplitude, frequency, octaves, geography_scale, biome_scale, transition_width])]
