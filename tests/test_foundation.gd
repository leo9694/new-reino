extends SceneTree

const Seed = preload("res://core/seeds/world_seed.gd")
const Math = preload("res://core/mathematics/world_math.gd")
const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")
const SEEDS: Array[int] = [0, 1, -42, 28491, 2147483647]
var failures: int = 0


func _initialize() -> void:
	for seed_value: int in SEEDS:
		var cell := Vector2i(-8, 16)
		var first: int = Seed.derive(seed_value, "terrain", cell)
		check(first != Seed.derive(seed_value, "trees", cell), "independent categories")
		check(first != Seed.derive(seed_value, "terrain", -cell), "independent coordinates")
		check(first == Seed.derive(seed_value, "terrain", cell), "order independence")
		var rng := Seed.generator(seed_value, "terrain", cell)
		var value: int = rng.randi()
		Seed.generator(seed_value, "trees", cell).randi()
		check(value == Seed.generator(seed_value, "terrain", cell).randi(), "repeatable RNG")
		var a := NoiseFactory.create(seed_value, "terrain", 0.014, 4)
		var b := NoiseFactory.create(seed_value, "terrain", 0.014, 4)
		b.get_noise_2d(-20.0, 612.0)
		check(a.get_noise_2d(12.5, -34.5) == b.get_noise_2d(12.5, -34.5), "repeatable noise")
	check(Seed.derive(0, "terrain") != Seed.derive(0x100000000, "terrain"), "upper seed bits")
	check(Math.smooth_range(5.0, 0.0, 10.0) == 0.5, "smooth midpoint")
	check(Math.unit_range(-1.0, 0.0, 10.0) == 0.0, "clamping")
	check(Math.surface_normal(1.0, 1.0, 1.0, 1.0, 2.0) == Vector3.UP, "flat normal")
	print("Fundação: %d seeds, %d falhas." % [SEEDS.size(), failures])
	quit(1 if failures > 0 else 0)


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr(description)
