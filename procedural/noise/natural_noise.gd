extends RefCounted

const Seed = preload("res://core/seeds/world_seed.gd")

static func create(world_seed: int, category: String, frequency: float, octaves: int,
		kind: FastNoiseLite.NoiseType = FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		fractal: FastNoiseLite.FractalType = FastNoiseLite.FRACTAL_FBM,
		version: int = Seed.VERSION) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	var derived: int = Seed.derive(world_seed, category, Vector2i.ZERO, version)
	noise.seed = derived if derived < 0x80000000 else derived - 0x100000000
	noise.noise_type = kind
	noise.frequency = frequency
	noise.fractal_type = fractal
	noise.fractal_octaves = octaves
	noise.fractal_gain = 0.46
	noise.fractal_lacunarity = 2.0
	return noise
