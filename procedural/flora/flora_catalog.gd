extends RefCounted

const Genome = preload("res://procedural/flora/plant_genome.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Registry = preload("res://procedural/flora/genome_registry.gd")
const Materials = preload("res://procedural/geometry/procedural_material_generator.gd").Kind

const FOREST := [20, 15, 15, 20, 10, 5, 5, 5, 0, 5]
const DESERT := [8, 18, 12, 14, 8, 2, 2, 4, 27, 5]
const QUOTAS := [40, 30, 20, 8, 2]
const FAMILIES := ["Silvárias", "Ramáceas", "Graminárias", "Coroláceas", "Terráceas",
		"Lianárias", "Briófitas", "Ninfáceas", "Crassárias", "Auroráceas"]
const ROOTS := ["Alva", "Bruma", "Cera", "Duna", "Estela", "Fio", "Gema", "Íris", "Lua", "Néctar"]
const EPITHETS := ["serena", "do poente", "de vidro", "da aurora", "cinérea", "do vale",
		"dourada", "do vento", "rubra", "azulada"]

var species: Array[Genome] = []
var by_id: Dictionary[int, Genome]
var world_seed: int
var registry: Registry


func _init(seed_value: int, forest: Array = FOREST, desert: Array = DESERT) -> void:
	world_seed = seed_value
	registry = Registry.new(seed_value)
	by_id = registry.by_id
	_generate(0, forest)
	_generate(1, desert)


func _generate(biome: int, counts: Array) -> void:
	var total: int
	for type: int in range(FAMILIES.size()):
		total += maxi(0, int(counts[type])) if type < counts.size() else 0
	var ranks := PackedInt32Array()
	var cumulative: int
	for rank: int in range(QUOTAS.size()):
		var previous: int = roundi(total * cumulative / 100.0)
		cumulative += QUOTAS[rank]
		for i: int in range(previous, roundi(total * cumulative / 100.0)):
			ranks.append(rank)
	var rng: RandomNumberGenerator = Seed.generator(world_seed, "flora_rarity", Vector2i(biome, 0), Seed.FLORA_VERSION)
	for i: int in range(ranks.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var saved: int = ranks[i]
		ranks[i] = ranks[j]
		ranks[j] = saved
	var index: int
	for type: int in range(mini(counts.size(), FAMILIES.size())):
		for ordinal: int in range(maxi(0, int(counts[type]))):
			var genome: Genome = _genome(biome, type, ordinal, ranks[index])
			if registry.register(genome):
				species.append(genome)
			index += 1


func _genome(biome: int, type: int, ordinal: int, rank: int) -> Genome:
	var coordinate := Vector2i(biome * FAMILIES.size() + type, ordinal)
	var rng: RandomNumberGenerator = Seed.generator(world_seed, "flora_genome", coordinate, Seed.FLORA_VERSION)
	var plant := Genome.new()
	# Use an index payload along with the seed-derived prefix to avoid collisions within the catalog.
	plant.id = (Seed.derive(world_seed, "flora_species", Vector2i(biome, 0), Seed.FLORA_VERSION) << 24) | (coordinate.x << 16) | ordinal
	plant.family = FAMILIES[type]
	plant.name = "%s %s · %s %02d" % [ROOTS[rng.randi_range(0, ROOTS.size() - 1)],
			EPITHETS[rng.randi_range(0, EPITHETS.size() - 1)], plant.family, ordinal + 1]
	plant.biome = biome
	plant.functional_type = type as Genome.Type
	plant.rarity = rank as Genome.Rarity
	var heights: Array[Vector2] = [Vector2(3, 11), Vector2(0.6, 2.5), Vector2(0.15, 0.7), Vector2(0.15, 0.8),
			Vector2(0.09, 0.60), Vector2(0.4, 3), Vector2(0.01, 0.12), Vector2(0.08, 1.3), Vector2(0.3, 5), Vector2(0.5, 4)]
	plant.height_m = heights[type] * rng.randf_range(0.65, 1.45)
	var longevity: Array[int] = [22000, 4800, 700, 610, 770, 3250, 1700, 1100, 8100, 3700]
	plant.life_days = roundi(longevity[type] * rng.randf_range(0.72, 1.61))
	plant.maturity_days = maxi(8, roundi(plant.life_days * rng.randf_range(0.075, 0.19)))
	plant.growth = rng.randf_range(0.7, 1.3)
	plant.reproduction = rng.randf_range(0.65, 1.35)
	plant.specialization = lerpf(1.0, 0.51, float(rank) / 4.0)
	var aquatic: bool = type == Genome.Type.AQUATIC
	var succulent: bool = type == Genome.Type.SUCCULENT
	plant.water = rng.randf_range(0.28, 0.61) - biome * (0.13 if not aquatic else 0.0)
	if succulent:
		plant.water *= 0.65
	plant.light = rng.randf_range(0.40, 0.78) if type != Genome.Type.MOSS else rng.randf_range(0.22, 0.44)
	plant.nutrients = rng.randf_range(0.19, 0.58)
	plant.drought_resistance = clampf(rng.randf_range(0.19, 0.61) + biome * 0.24 + float(succulent) * 0.19, 0.0, 1.0)
	plant.shade_tolerance = rng.randf_range(0.15, 0.44) + (0.40 if type == Genome.Type.MOSS else 0.0)
	var heat: float = rng.randf_range(0.34, 0.63) + biome * 0.13
	plant.temperature = Vector2(heat, rng.randf_range(0.32, 0.54) * plant.specialization)
	plant.altitude_m = Vector2(rng.randf_range(-12, 32), rng.randf_range(65, 135) * plant.specialization)
	plant.slope_limit = rng.randf_range(0.10, 0.37) * lerpf(0.72, 1, plant.specialization)
	plant.roots = rng.randf_range(0.33, 0.97) if type == Genome.Type.TREE or succulent else rng.randf_range(0.08, 0.55)
	plant.competition = rng.randf_range(0.39, 0.85)
	plant.biomass = clampf(pow(plant.height_m.y, 1.15) * 0.47, 0.07, 9.0)
	var routes: Array[int] = [Genome.Dispersal.WIND, Genome.Dispersal.GRAVITY, Genome.Dispersal.VEGETATIVE]
	plant.dispersal = (Genome.Dispersal.WATER if aquatic else (Genome.Dispersal.CREEPING
			if type in [Genome.Type.VINE, Genome.Type.MOSS] else routes[rng.randi_range(0, routes.size() - 1)])) as Genome.Dispersal
	plant.pioneer = 0.84 if type in [Genome.Type.GRASS, Genome.Type.FLOWER, Genome.Type.HERB] else rng.randf_range(0.1, 0.48)
	plant.trunk = rng.randi_range(0, 3) if type in [Genome.Type.TREE, Genome.Type.SHRUB, Genome.Type.EXOTIC] else 0
	plant.branching = rng.randi_range(1, 6)
	plant.leaf = rng.randi_range(0, 5)
	plant.crown = rng.randi_range(0, 4)
	plant.flower = rng.randi_range(0, 6)
	plant.fruit = rng.randi_range(0, 4) if type in [Genome.Type.TREE, Genome.Type.SHRUB, Genome.Type.EXOTIC, Genome.Type.SUCCULENT] else 0
	plant.pigment = Color.from_hsv(rng.randf_range(0.18, 0.40), rng.randf_range(0.34, 0.67), rng.randf_range(0.42, 0.81))
	plant.material = [Materials.LEAF, Materials.LEAF, Materials.GRASS, Materials.PETAL, Materials.LEAF,
			Materials.LEAF, Materials.MOSS, Materials.LEAF, Materials.CACTUS, Materials.LEAF][type]
	plant.visual = Genome.Visual.derive(world_seed, plant.id, type, biome, ordinal,
			plant.roots, plant.leaf, plant.branching, plant.pigment)
	var seasonal: RandomNumberGenerator = Seed.generator(plant.id, "phenology", Vector2i.ZERO, Seed.FLORA_PHENOLOGY_VERSION)
	plant.phenology = Vector4(seasonal.randf_range(0.07, 0.57), seasonal.randf_range(0.15, 0.40),
			seasonal.randf_range(0.20, 0.98) * (0.24 if biome == 1 else 1.0), seasonal.randf_range(0.35, 0.86))
	return plant
