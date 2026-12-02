extends RefCounted
## Two deterministic cloud layers advected in a repeating world-space field.

const Seed = preload("res://core/seeds/world_seed.gd")
const PERIOD: int = 7600
const DRIFT := [Vector2(11.0, 3.2), Vector2(17.0, 7.5)]
const GRID := [7, 6]

class Cloud:
	var center: Vector3
	var heading: float
	var size: float
	var aspect: float
	var phase: float
	var layer: int
	var stamp: int


static func wind_phase(elapsed: float, layer: int) -> Vector2:
	var crosswind := Vector2(-0.35, 1.0)
	var along: Vector2 = DRIFT[layer].normalized()
	var gust: Vector2 = (along * ((1.0 - cos(elapsed * 0.061)) * 29.0)
			+ crosswind * (sin(elapsed * 0.032 + layer * 0.5) - sin(layer * 0.5)) * 42.0)
	return Vector2(fposmod(DRIFT[layer].x * elapsed + gust.x, PERIOD),
			fposmod(DRIFT[layer].y * elapsed + gust.y, PERIOD))


static func field(world_seed: int, stamp_count: int) -> Array[Cloud]:
	var result: Array[Cloud] = []
	for layer: int in range(GRID.size()):
		var dimension: int = GRID[layer]
		var spacing: float = float(PERIOD) / dimension
		for z: int in range(dimension):
			for x: int in range(dimension):
				var rng: RandomNumberGenerator = Seed.generator(world_seed, "cloud_bank_%d" % layer,
						Vector2i(x, z), Seed.SKY_VERSION)
				if rng.randf() < 0.19 + layer * 0.20:
					continue
				var center := Vector2(x + rng.randf_range(0.20, 0.80), z + rng.randf_range(0.20, 0.80)) * spacing
				var cloud := Cloud.new()
				cloud.center = Vector3(center.x, rng.randf_range(420.0, 570.0) + layer * 390.0, center.y)
				cloud.heading = rng.randf()
				cloud.size = rng.randf_range(0.14, 0.91)
				cloud.aspect = rng.randf()
				cloud.phase = rng.randf()
				cloud.layer = layer
				cloud.stamp = rng.randi_range(0, stamp_count - 1)
				result.append(cloud)
	return result
