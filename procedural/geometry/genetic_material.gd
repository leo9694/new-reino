extends RefCounted
## Paint masks are shared across life stages. No resource uploads on the generation thread.

const Genome = preload("res://procedural/flora/plant_genome.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")
const Cells = preload("res://procedural/geometry/material_cell_field.gd")
const Organ = Genome.Visual.Organ


static func bake(plant: Genome, organ: int, size: int) -> Image:
	var dna: Genome.Visual = plant.visual
	var material_seed: int = Seed.derive(plant.id, "botanical_tissue", Vector2i(organ, dna.form), Seed.FLORA_TISSUE_VERSION)
	var rng: RandomNumberGenerator = Seed.generator(material_seed, "brush")
	var wash: FastNoiseLite = NoiseFactory.create(material_seed, "botanical_wash", 0.072, 3)
	var cells: Cells
	if organ in [Organ.BARK, Organ.ROOT, Organ.MOSS]:
		cells = Cells.new(Vector2i(5, 9) if organ == Organ.MOSS else Vector2i(7, 4), rng)
	var phase: float = rng.randf_range(-PI, PI)
	var spacing: float = rng.randf_range(5.0, 11.5)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	for y: int in range(size):
		for x: int in range(size):
			var uv := Vector2(x + 0.5, y + 0.5) / size
			var p: Vector2 = uv * 97.0
			var variation: float = wash.get_noise_2d(p.x, p.y)
			var warp: float = wash.get_noise_2d(p.x * 0.74 + 85.0, p.y * 0.64 - 63.0)
			var mask: Vector3 = _tissue(organ, uv, variation, warp, phase, spacing, dna, cells)
			var offset: int = (y * size + x) * 3
			data[offset] = roundi(clampf(mask.x, 0.0, 1.0) * 255.0)
			data[offset + 1] = roundi(clampf(mask.y, 0.0, 1.0) * 255.0)
			data[offset + 2] = roundi(clampf(mask.z, 0.0, 1.0) * 255.0)
	var image := Image.create_from_data(size, size, false, Image.FORMAT_RGB8, data)
	image.generate_mipmaps()
	return image


static func _tissue(organ: int, uv: Vector2, wash: float, bend: float, phase: float, spacing: float,
		dna: Genome.Visual, cells: Cells) -> Vector3:
	var x: float = absf(uv.x - 0.5)
	var y: float = uv.y
	match organ:
		Organ.LEAF, Organ.AQUATIC:
			var center: float = 1.0 - smoothstep(0.009, 0.030 + dna.leaf_thickness * 0.04, x)
			var run: float = (y - x * (0.32 + dna.leaf_profile * 0.12) + bend * x * 0.19) * spacing
			var lateral: float = (1.0 - smoothstep(0.026, 0.14, absf(fposmod(run, 1.0) - 0.5))) * sin(PI * x * 1.85)
			var edge: float = smoothstep(0.37, 0.5, x)
			return Vector3(0.47 + wash * 0.31 + y * 0.12, maxf(center, lateral * 0.76), edge)
		Organ.PETAL:
			var fan: float = pow(0.5 + 0.5 * cos(uv.x * TAU * (spacing + dna.petals * 0.23) + bend * 2.4), 5.0)
			var rim: float = smoothstep(0.67, 0.98, y + bend * 0.06)
			var spots: float = smoothstep(0.22, 0.55, wash + cos(y * 12.0 + phase) * 0.18)
			return Vector3(0.31 + 0.53 * y + wash * 0.12, fan * y * 0.48 + rim * 0.33, spots * (1.0 - y))
		Organ.BARK, Organ.ROOT:
			var slant: Vector2 = uv + Vector2(bend * 0.075 + y * dna.bend * 0.43, wash * 0.033)
			var plate: Vector4 = cells.sample(slant, 0.068 + dna.grain * 0.04)
			var fiber: float = sin((slant.x * spacing * 2.5 + wash * 0.66) * TAU + phase)
			var crack: float = (1.0 - plate.x) * smoothstep(0.12, 0.60, plate.y + wash * 0.34)
			return Vector3(0.42 + plate.y * 0.29 + fiber * 0.066 + wash * 0.17 - crack * 0.21,
					crack, smoothstep(0.20, 0.52, bend + wash * 0.32))
		Organ.SUCCULENT, Organ.SPINE, Organ.STEM:
			var rib: float = cos(TAU * (uv.x * (4.0 + dna.spines) + bend * 0.16) + phase) * 0.5 + 0.5
			var pore := Vector2(fposmod(uv.x * (5.0 + dna.spines), 1.0) - 0.5, fposmod(y * spacing + bend * 0.61, 1.0) - 0.5)
			var spot: float = (1.0 - smoothstep(0.070, 0.22, pore.length())) * smoothstep(0.18, 0.58, rib)
			return Vector3(0.36 + rib * 0.26 + wash * 0.20, rib * 0.25, spot)
		Organ.MOSS:
			var cushion: Vector4 = cells.sample(uv + Vector2(bend, wash) * 0.093, 0.21)
			return Vector3(0.33 + cushion.y * 0.37 + wash * 0.26, cushion.x * 0.64, smoothstep(0.19, 0.65, cushion.y + bend))
		_:
			var pits: float = pow(maxf(0.0, sin(uv.x * spacing * TAU + bend) * cos(y * (spacing + 3.0) * TAU + phase)), 5.0)
			return Vector3(0.50 + wash * 0.25 + sin(y * PI) * 0.12, pits * 0.62, smoothstep(0.14, 0.43, bend))
