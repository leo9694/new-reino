extends RefCounted

const Genome = preload("res://procedural/flora/plant_genome.gd")
const DNA = preload("res://procedural/flora/visual_genome.gd")
const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const AquaticModels = preload("res://procedural/geometry/submerged_models.gd")
const Art = preload("res://core/configuration/art_settings.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const MaterialIds = preload("res://procedural/geometry/procedural_material_generator.gd").Kind
const Organ = DNA.Organ
const Form = DNA.Form
const DEFAULT_LIGHT := Vector3(-0.38, 0.82, 0.43)


class BotanicalMesh extends Builder:
	var coordinates := PackedVector2Array()

	func triangle(a: Vector3, b: Vector3, c: Vector3, outward: Vector3, shade: Color,
			gradient: float = 0.0) -> void:
		if (c - a).cross(b - a).length_squared() < 0.000000000003:
			return
		super(a, b, c, outward, shade, gradient)
		coordinates.append_array([Vector2(-1, 0), Vector2(-1, 0), Vector2(-1, 0)])

	func painted_triangle(a: Vector3, b: Vector3, c: Vector3, normals: PackedVector3Array,
			colors: PackedColorArray, smooth_weight: float) -> void:
		if (c - a).cross(b - a).length_squared() < 0.000000000003:
			return
		super(a, b, c, normals, colors, smooth_weight)
		coordinates.append_array([Vector2(-1, 0), Vector2(-1, 0), Vector2(-1, 0)])

	func mapped(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, shade: Color) -> void:
		var n: Vector3 = (c - a).cross(b - a)
		if n.length_squared() < 0.000000000003:
			return
		super.triangle(a, b, c, n, shade)
		coordinates.append_array([ua, ub, uc])

	func finish(art: Art) -> Array:
		var data: Array = surface_data(art)
		data[Mesh.ARRAY_TEX_UV2] = coordinates
		return data


static func generate(plant: Genome, look: Art, fallback: Material, tier: int = 0,
		maturity: float = 1.0, bloom: bool = true, fruiting: bool = true, individual: int = 0, strain: int = 0) -> ArrayMesh:
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, generate_data(plant, look, tier, maturity, bloom, fruiting, individual, strain))
	result.surface_set_material(0, fallback)
	return result


static func generate_data(plant: Genome, look: Art, tier: int,
		maturity: float, bloom: bool, fruiting: bool, individual: int = 0, strain: int = 0) -> Array:
	var mesh := BotanicalMesh.new()
	var dna: DNA = plant.visual
	var rng: RandomNumberGenerator = Seed.generator(plant.id, "botanical_individual", Vector2i(individual, 0), Seed.FLORA_VISUAL_VERSION)
	var phase: float = rng.randf_range(0.0, TAU)
	var detail: int = clampi(tier, 0, 2)
	if maturity <= 0.10:
		_organ(mesh, Organ.SEED)
		_lobe(mesh, Vector3.UP * 0.14, Vector3(0.10, 0.14 + dna.fruit_profile * 0.035, 0.075), phase,
				dna.palette[Organ.SEED], 7, 3)
		return mesh.finish(look)
	match plant.functional_type:
		Genome.Type.TREE, Genome.Type.SHRUB:
			_woody(mesh, dna, plant.functional_type == Genome.Type.SHRUB, phase, detail, maturity, bloom, fruiting, strain)
		Genome.Type.FLOWER:
			_flowers(mesh, dna, phase, detail, maturity, bloom)
		Genome.Type.SUCCULENT:
			_succulent(mesh, dna, phase, detail, maturity)
		Genome.Type.VINE:
			_vine(mesh, dna, phase, detail, maturity)
		Genome.Type.AQUATIC:
			if plant.aquatic_form >= 0:
				var profile: int = AquaticModels.Habitat.OCEAN_PROFILE if plant.aquatic_traits.y > 0.5 else plant.biome
				AquaticModels.generate(mesh, profile * AquaticModels.Habitat.FORM_COUNT + plant.aquatic_form, detail, Organ.AQUATIC)
			else:
				_ground(mesh, dna, plant.functional_type, phase, detail, maturity)
		Genome.Type.EXOTIC:
			if dna.form == Form.SCULPTED:
				_woody(mesh, dna, false, phase, detail, maturity, bloom, fruiting, strain)
			else:
				_flowers(mesh, dna, phase, detail, maturity, bloom)
		_:
			_ground(mesh, dna, plant.functional_type, phase, detail, maturity)
	return mesh.finish(look)


static func _organ(mesh: BotanicalMesh, organ: int) -> void:
	mesh.material_kind = organ


static func _axis(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))


static func _leaf(mesh: BotanicalMesh, base: Vector3, tip: Vector3, side: Vector3,
		dna: DNA, color: Color, profile: int = -1) -> void:
	var shape: int = dna.leaf_profile if profile < 0 else profile
	var length: float = base.distance_to(tip)
	var normal: Vector3 = (tip - base).cross(side).normalized()
	var previous: Array[Vector3] = [base, base, base]
	const SECTIONS: int = 5
	for i: int in range(1, SECTIONS + 1):
		var t: float = float(i) / SECTIONS
		var edge: float = sin(t * PI)
		match shape:
			0: edge = pow(edge, 0.57)
			1: edge *= 0.55 + t * 0.55
			2: edge *= 0.60 + 0.35 * cos(t * TAU * 2.5)
			3: edge *= 1.28 - t * 0.76
			4: edge = pow(edge, 1.70) * 0.52
			_: edge = smoothstep(0.0, 0.32, t) * (1.0 - smoothstep(0.65, 1.0, t))
		var center: Vector3 = base.lerp(tip, t)
		var curved: Vector3 = center + normal * sin(PI * t) * length * dna.leaf_thickness * 0.31
		var current: Array[Vector3] = [center - side * edge, curved, center + side * edge]
		for j: int in range(2):
			var lower: float = float(i - 1) / SECTIONS
			var ua := Vector2(float(j) * 0.5, lower)
			var ub := Vector2(float(j + 1) * 0.5, lower)
			var uc := Vector2(float(j) * 0.5, t)
			var ud := Vector2(float(j + 1) * 0.5, t)
			var ink: Color = color.lightened(0.075 * t).darkened(0.12 if j == 0 else 0.0)
			mesh.mapped(previous[j], previous[j + 1], current[j], ua, ub, uc, ink)
			mesh.mapped(previous[j + 1], current[j + 1], current[j], ub, ud, uc, ink)
		previous = current


static func _lobe(mesh: BotanicalMesh, center: Vector3, size: Vector3, phase: float,
		color: Color, sides: int, tiers: int) -> void:
	var rings: Array[PackedVector3Array] = []
	for j: int in range(1, tiers):
		var latitude: float = PI * j / tiers
		var ring := PackedVector3Array()
		for i: int in range(sides):
			var angle: float = TAU * i / sides + phase + j * 0.17
			var bend: float = 1.0 + 0.13 * sin(angle * 3.0 + latitude * 2.0 + phase)
			ring.append(center + Vector3(cos(angle) * sin(latitude) * bend, cos(latitude) * bend,
					sin(angle) * sin(latitude) * bend) * size)
		rings.append(ring)
	for i: int in range(sides):
		var next: int = (i + 1) % sides
		_face(mesh, center + Vector3.UP * size.y, rings[0][i], rings[0][next], center, size, color)
		for j: int in range(rings.size() - 1):
			_face(mesh, rings[j][i], rings[j + 1][i], rings[j][next], center, size, color)
			_face(mesh, rings[j][next], rings[j + 1][i], rings[j + 1][next], center, size, color)
		_face(mesh, center - Vector3.UP * size.y, rings[-1][next], rings[-1][i], center, size, color)


static func _face(mesh: BotanicalMesh, a: Vector3, b: Vector3, c: Vector3, center: Vector3, size: Vector3,
		color: Color) -> void:
	var normals := PackedVector3Array()
	var paints := PackedColorArray()
	for point: Vector3 in [a, b, c]:
		var normal: Vector3 = ((point - center) / (size * size)).normalized()
		var light: float = normal.dot(DEFAULT_LIGHT)
		normals.append(normal)
		paints.append(color.lightened(maxf(0.0, light) * 0.15).darkened(maxf(0.0, -light) * 0.18))
	mesh.painted_triangle(a, b, c, normals, paints, 0.67)


static func _wood_radius(form: int, t: float) -> float:
	match form:
		Form.UMBRELLA: return smoothstep(0.35, 0.92, t) * 0.58 + 0.06
		Form.SPIRE: return sin(t * PI) * 0.11 + 0.09
		Form.CONE: return (1.0 - t) * 0.65 + 0.07
		Form.WEEPING: return sin(t * PI * 0.77) * 0.43 + 0.05
		Form.LAYERED: return (1.0 - t) * 0.46 + 0.21
		Form.CARPET: return 0.52 + t * 0.32
		Form.CUSHION: return sin(t * PI) * 0.31 + 0.14
		_: return sin(t * PI) * 0.35 + 0.11


static func _woody(mesh: BotanicalMesh, dna: DNA, shrub: bool, phase: float, tier: int,
		maturity: float, bloom: bool, fruiting: bool, strain: int) -> void:
	var h: float = (0.62 if shrub else 1.0) * lerpf(0.46, 1.0, maturity)
	var trunk_width: float = (0.031 if shrub else 0.049) * lerpf(0.66, 1.0, maturity)
	var bark: Color = dna.palette[Organ.BARK]
	var leaves: Color = dna.palette[Organ.LEAF]
	var crown: float = 0.23 * dna.spread
	var spreading: bool = strain == 1
	if dna.form in [Form.SPIRE, Form.CONE]:
		crown *= 0.57
	elif dna.form in [Form.CARPET, Form.UMBRELLA]:
		crown *= 1.16
	if tier < 2:
		_organ(mesh, Organ.ROOT)
		for i: int in range(dna.root_count - tier):
			var direction: Vector3 = _axis(phase + i * TAU / dna.root_count)
			var out: Vector3 = direction * trunk_width * (2.3 + 0.69 * (i % 3))
			mesh.tube(PackedVector3Array([Vector3.UP * trunk_width, out * 0.54, out - Vector3.UP * 0.022]),
					PackedFloat32Array([trunk_width * 0.6, trunk_width * 0.35, trunk_width * 0.07]), 4, dna.palette[Organ.ROOT], 0.44)
	for trunk: int in range(dna.trunk_count):
		var turn: float = phase + trunk * dna.phyllotaxis
		var axis: Vector3 = _axis(turn)
		var lean: Vector3 = axis * dna.bend * (1.0 + trunk * 0.26)
		var foot: Vector3 = axis * trunk_width * trunk * 0.54
		var height: float = h * (1.0 - trunk * 0.13)
		var fork: Vector3 = foot + Vector3.UP * height * 0.53 + lean * 0.24
		var top: Vector3 = foot + Vector3.UP * height + lean
		_organ(mesh, Organ.BARK)
		mesh.tube(PackedVector3Array([foot - Vector3.UP * 0.014, foot + Vector3.UP * height * 0.22 - lean * 0.29, fork, top]),
				PackedFloat32Array([trunk_width, trunk_width * 0.75, trunk_width * 0.60, trunk_width * 0.10]), 6 - tier, bark, 0.68)
		var branches: int = maxi(2, roundi(dna.forks * (0.66 + 0.34 * maturity)) - tier * 2 - trunk * 2 + int(spreading and tier < 2))
		for i: int in range(branches):
			var t: float = float(i + 1) / (branches + 1)
			var side: Vector3 = _axis(turn + i * dna.phyllotaxis)
			var start: Vector3 = fork.lerp(top, t * 0.74) - Vector3.UP * height * (1.0 - t) * 0.21
			var reach: float = _wood_radius(dna.form, t) * dna.spread * lerpf(0.64, 1.0, maturity)
			var lift: float = (-0.12 if dna.form == Form.WEEPING else (0.025 if dna.form == Form.LAYERED else 0.135)) * height
			if spreading:
				reach *= lerpf(1.27, 1.06, t)
				lift -= (1.0 - t) * height * 0.077
			var end: Vector3 = start + side * reach + Vector3.UP * lift
			_organ(mesh, Organ.BARK)
			mesh.tube(PackedVector3Array([start, start.lerp(end, 0.54) + Vector3.UP * height * 0.083, end]),
					PackedFloat32Array([trunk_width * 0.47, trunk_width * 0.29, trunk_width * 0.07]), 4, bark, 0.58)
			_organ(mesh, Organ.LEAF)
			var breadth: float = crown * (0.60 + dna.foliage * 0.43) * (0.75 + 0.25 * sin(PI * t))
			var volume := Vector3(breadth, crown * (0.53 if dna.form in [Form.LAYERED, Form.UMBRELLA] else 0.82), breadth * 0.84)
			_lobe(mesh, end, volume, turn + i * 0.71, leaves.lightened(0.11 * t), 8 - tier, 4 - int(tier > 0))
			if tier == 0 and dna.foliage > 0.66:
				_lobe(mesh, end - side * crown * 0.39 + Vector3.UP * crown * 0.31, volume * 0.65, t + phase, leaves, 6, 3)
			if tier == 0 and dna.form == Form.WEEPING:
				_leaf(mesh, end, end + side * 0.1 - Vector3.UP * (0.16 + dna.leaf_width), side.cross(Vector3.UP) * 0.05, dna, leaves)
			if tier < 2 and maturity > 0.62 and i % 2 == 0:
				if bloom and Organ.PETAL in dna.organs:
					_blossom(mesh, dna, end + Vector3.UP * volume.y * 0.78, 0.105, 0.045, phase + i, tier)
				if fruiting and Organ.FRUIT in dna.organs and (i + trunk) % 3 == 0:
					_fruit(mesh, dna, end + side * volume.x * 0.65 - Vector3.UP * volume.y * 0.70, phase + i)
			if tier == 0 and dna.spines > 0:
				_spine(mesh, start.lerp(end, 0.73), side.cross(Vector3.UP) * 0.13, dna)
		_organ(mesh, Organ.LEAF)
		_lobe(mesh, top, Vector3(crown, crown * 0.82, crown * 0.90), turn, leaves.lightened(0.07), 9 - tier, 4)


static func _fruit(mesh: BotanicalMesh, dna: DNA, anchor: Vector3, phase: float) -> void:
	_organ(mesh, Organ.FRUIT)
	var pigment: Color = dna.palette[Organ.FRUIT]
	var bottom: Vector3 = anchor + Vector3.DOWN * 0.083 + _axis(phase) * 0.024
	mesh.tube(PackedVector3Array([anchor, bottom]), PackedFloat32Array([0.008, 0.005]), 4,
			dna.palette[Organ.LEAF].darkened(0.25), 0.70)
	match dna.fruit_profile:
		0:
			_lobe(mesh, bottom + Vector3.DOWN * 0.046, Vector3(0.066, 0.065, 0.052), phase, pigment, 7, 4)
		1:
			_lobe(mesh, bottom + Vector3.DOWN * 0.082, Vector3(0.060, 0.074, 0.056), phase, pigment, 7, 4)
			_lobe(mesh, bottom + Vector3.DOWN * 0.023, Vector3(0.034, 0.042, 0.030), phase, pigment, 6, 3)
		_:
			for index: int in range(4):
				var at: Vector3 = bottom + _axis(phase + index * 2.39) * (0.036 if index < 3 else 0.0)
				at.y -= 0.04 + index * 0.014
				_lobe(mesh, at, Vector3(0.031, 0.037, 0.032), phase, pigment.lightened(index * 0.035), 5, 3)


static func _ground(mesh: BotanicalMesh, dna: DNA, kind: Genome.Type, phase: float, tier: int, maturity: float) -> void:
	var moss: bool = kind == Genome.Type.MOSS
	var aquatic: bool = kind == Genome.Type.AQUATIC
	var organ: int = Organ.MOSS if moss else (Organ.AQUATIC if aquatic else Organ.LEAF)
	_organ(mesh, organ)
	var pigment: Color = dna.palette[organ]
	var count: int = maxi(3, dna.forks + (9 if moss else 4) - tier * 2)
	var falloff: float = lerpf(0.38, 1.0, maturity)
	for i: int in range(count):
		var angle: float = phase + i * dna.phyllotaxis
		var direction: Vector3 = _axis(angle)
		var s: float = 0.56 + 0.39 * sin(i * 2.19 + phase)
		var low: bool = dna.form in [Form.CARPET, Form.FLOATING, Form.SUBMERGED, Form.ROSETTE]
		var reach: float = dna.spread * lerpf(0.21, 0.76, s) * (1.46 if low else 0.78)
		var rise: float = lerpf(0.22, 0.96, s) * (0.34 if low else (0.58 if dna.form == Form.ARCHING else 1.0))
		var base: Vector3 = direction * (0.11 if low else 0.033)
		var tip: Vector3 = base + (direction * reach + Vector3.UP * rise) * falloff
		var side: Vector3 = direction.cross(Vector3.UP)
		if moss:
			var cushion: float = (0.11 + 0.05 * s) * dna.spread
			_lobe(mesh, tip * Vector3(0.86, 0.28, 0.86), Vector3(cushion, cushion * (0.31 + rise * 0.9), cushion * 0.77),
					angle, pigment.lightened(0.12 * s), 6 - tier, 3)
			continue
		if dna.form in [Form.COMPOUND, Form.FERN, Form.SPIRE]:
			_organ(mesh, Organ.STEM)
			mesh.tube(PackedVector3Array([base, base.lerp(tip, 0.56), tip]), PackedFloat32Array([0.017, 0.012, 0.003]), 4, dna.palette[Organ.STEM], 0.42)
			_organ(mesh, organ)
			for leaflet: int in range(3 if tier > 0 else 5):
				var at: float = (leaflet + 1.0) / 6.0
				var origin: Vector3 = base.lerp(tip, at)
				var length: float = dna.leaf_width * (1.3 - at * 0.74) * falloff
				for polarity: float in [-1.0, 1.0]:
					_leaf(mesh, origin, origin + side * polarity * length + direction * length * 0.55 + Vector3.UP * length * 0.22,
							direction * length * 0.28, dna, pigment.lightened(at * 0.10), 4 if dna.form == Form.FERN else -1)
		else:
			var width: float = dna.leaf_width * (0.35 if kind == Genome.Type.GRASS else (0.92 if low else 0.54))
			_leaf(mesh, base, tip, side * width * falloff, dna, pigment.lightened(s * 0.14), 2 if dna.form == Form.LOBED else -1)
		if dna.form in [Form.SPIKE, Form.REED] and maturity > 0.54 and i % 3 == 0:
			_organ(mesh, Organ.STEM)
			var stalk: Vector3 = tip + Vector3.UP * 0.33 * falloff
			mesh.tube(PackedVector3Array([base, tip, stalk]), PackedFloat32Array([0.021, 0.012, 0.005]), 4, dna.palette[Organ.STEM])
			_organ(mesh, Organ.SEED)
			_lobe(mesh, stalk, Vector3(0.039, 0.11 + s * 0.12, 0.036), angle, dna.palette[Organ.SEED], 6, 4)
			_organ(mesh, organ)


static func _flowers(mesh: BotanicalMesh, dna: DNA, phase: float, tier: int, maturity: float, bloom: bool) -> void:
	var shoots: int = dna.inflorescence if dna.form in [Form.RACEME, Form.DAISY, Form.BELL] else 1 + int(dna.forks > 7)
	var length: float = lerpf(0.31, 0.87, maturity)
	for i: int in range(shoots):
		var turn: float = phase + i * dna.phyllotaxis
		var axis: Vector3 = _axis(turn)
		var bend: Vector3 = axis * (0.07 + absf(dna.bend) * i * 0.19)
		var foot: Vector3 = axis * 0.042 * i
		var apex: Vector3 = foot + Vector3.UP * length * (1.0 - i * 0.11) + bend
		var elbow: Vector3 = foot.lerp(apex, 0.53) - bend * 0.44
		_organ(mesh, Organ.STEM if Organ.STEM in dna.organs else Organ.BARK)
		mesh.tube(PackedVector3Array([foot, elbow, apex]), PackedFloat32Array([0.025, 0.017, 0.008]), 5 - int(tier > 0), dna.palette[Organ.STEM], 0.57)
		_organ(mesh, Organ.LEAF)
		for k: int in range(2 + int(tier == 0)):
			var origin: Vector3 = elbow.lerp(foot, 0.20 + k * 0.28)
			var leaf_axis: Vector3 = _axis(turn + k * dna.phyllotaxis)
			_leaf(mesh, origin, origin + leaf_axis * dna.spread * 0.25 + Vector3.UP * 0.13,
					leaf_axis.cross(Vector3.UP) * dna.leaf_width * 0.53, dna, dna.palette[Organ.LEAF])
		if bloom and maturity > 0.50:
			_blossom(mesh, dna, apex, (0.15 + dna.leaf_width * 0.77) * dna.spread, 0.20, turn, tier)
			if dna.form == Form.RACEME:
				for j: int in range(2 + int(tier == 0)):
					var side: Vector3 = _axis(turn + j * dna.phyllotaxis)
					_blossom(mesh, dna, apex - Vector3.UP * (j + 1) * 0.14 + side * 0.061, 0.088 + 0.017 * j, 0.070, turn + j, tier)


static func _blossom(mesh: BotanicalMesh, dna: DNA, base: Vector3, radius: float, depth: float,
		phase: float, tier: int) -> void:
	_organ(mesh, Organ.PETAL)
	var pigment: Color = dna.palette[Organ.PETAL]
	var petals: int = maxi(4, dna.petals - tier * 2)
	for i: int in range(petals):
		var axis: Vector3 = _axis(phase + TAU * i / petals)
		var span: float = radius * (0.94 + 0.06 * cos(i * dna.phyllotaxis))
		var lift: float = depth * 0.15
		var waist: float = span * 0.38
		match dna.form:
			Form.TRUMPET:
				lift = depth * 1.38
				waist *= 0.83
			Form.BELL:
				lift = depth * 0.84 + cos(i * 2.0) * depth * 0.13
				waist *= 1.29
			Form.SPIRAL:
				lift = depth * (0.18 + float(i) / petals * 0.57)
				span *= 0.62 + float(i) / petals * 0.49
			Form.ORCHID:
				span *= 1.27 if i % 3 == 0 else 0.74
				waist *= 1.35 if i % 3 == 0 else 0.72
				lift *= 2.0 if i % 3 == 0 else 0.60
		var root: Vector3 = base + axis * radius * 0.09
		var tip: Vector3 = base + axis * span + Vector3.UP * lift
		_leaf(mesh, root, tip, axis.cross(Vector3.UP) * waist, dna, pigment.lightened(float(i % 3) * 0.075), i % 3 if dna.form == Form.ORCHID else 0)
	_organ(mesh, Organ.SEED)
	_lobe(mesh, base + Vector3.UP * minf(depth * 0.25, radius * 0.20), Vector3(radius * 0.26, radius * 0.16, radius * 0.26),
			phase, dna.palette[Organ.SEED].lightened(0.19), 7 - tier, 3)


static func _succulent(mesh: BotanicalMesh, dna: DNA, phase: float, tier: int, maturity: float) -> void:
	var height: float = lerpf(0.38, 1.0, maturity)
	var pigment: Color = dna.palette[Organ.SUCCULENT]
	var stems: int = maxi(3, dna.forks - tier)
	for i: int in range(stems):
		var angle: float = phase + i * dna.phyllotaxis
		var axis: Vector3 = _axis(angle)
		var spread: float = dna.spread * (0.31 + 0.045 * float(i))
		var rise: float = height * (1.0 - float(i) * 0.068)
		var center: Vector3 = axis * spread * 0.49 + Vector3.UP * rise * 0.49
		_organ(mesh, Organ.SUCCULENT)
		match dna.form:
			Form.COLUMN:
				if i > 3:
					break
				var base: Vector3 = Vector3.UP * rise * 0.18 if i > 0 else Vector3.ZERO
				var arm: Vector3 = axis * spread if i > 0 else Vector3.ZERO
				mesh.tube(PackedVector3Array([base, center * 0.43 + arm * 0.71, arm + Vector3.UP * rise * 0.82, arm + Vector3.UP * rise]),
						PackedFloat32Array([0.075, 0.093, 0.081, 0.046]), 8 - tier, pigment, 0.65, dna.grain * 0.17)
			Form.GLOBE:
				center = axis * spread * (0.19 + i * 0.11) + Vector3.UP * rise * (0.43 if i == 0 else 0.22)
				var width: float = 0.25 if i == 0 else 0.16
				_lobe(mesh, center, Vector3(width, rise * (0.43 if i == 0 else 0.22), width * 0.90), angle, pigment, 9 - tier, 5)
			Form.PADDLES:
				var width: float = 0.13 + dna.leaf_width * 0.29
				_lobe(mesh, center, Vector3(width, rise * 0.36, width * (0.51 + i % 2 * 0.31)), angle, pigment.lightened(i * 0.012), 8 - tier, 4)
				if i % 2 == 0:
					_lobe(mesh, center + axis * 0.14 + Vector3.UP * rise * 0.39, Vector3(width * 0.72, rise * 0.24, width * 0.42),
							angle + 0.6, pigment, 7 - tier, 4)
			_:
				var tip: Vector3 = axis * spread * 1.37 + Vector3.UP * rise * (0.77 if dna.form == Form.AGAVE else 0.34)
				_leaf(mesh, Vector3.ZERO, tip, axis.cross(Vector3.UP) * dna.leaf_width * 0.55, dna, pigment, 3)
		if tier == 0 and i < dna.spines:
			for j: int in range(3):
				var start: Vector3 = center + axis * (0.04 + j * 0.034) + Vector3.UP * j * 0.12
				_spine(mesh, start, axis * (0.10 + dna.grain * 0.12) + Vector3.UP * 0.043, dna)


static func _spine(mesh: BotanicalMesh, root: Vector3, direction: Vector3, dna: DNA) -> void:
	_organ(mesh, Organ.SPINE)
	mesh.tube(PackedVector3Array([root, root + direction]), PackedFloat32Array([0.012, 0.0017]), 3, dna.palette[Organ.SPINE])


static func _vine(mesh: BotanicalMesh, dna: DNA, phase: float, tier: int, maturity: float) -> void:
	var reach: float = dna.spread * lerpf(0.47, 1.15, maturity)
	var segments: int = 9 - tier * 2
	for stem: int in range(1 + dna.forks / 3):
		_organ(mesh, Organ.STEM)
		var path := PackedVector3Array()
		var thickness := PackedFloat32Array()
		for i: int in range(segments + 1):
			var t: float = float(i) / segments
			var axis: Vector3 = _axis(phase + stem * dna.phyllotaxis + t * (12.5 if dna.form == Form.HELIX else 2.1))
			var width: float = 0.13 + t * 0.18 if dna.form == Form.HELIX else t * reach
			var vertical: float = t * reach if dna.form == Form.HELIX else (sin(t * PI) * 0.48 if dna.form == Form.CURTAIN else 0.055 + t * 0.11)
			path.append(axis * width + Vector3.UP * vertical)
			thickness.append(lerpf(0.026, 0.004, t))
		mesh.tube(path, thickness, 5 - int(tier > 0), dna.palette[Organ.STEM], 0.56)
		_organ(mesh, Organ.LEAF)
		for i: int in range(1, path.size(), 1 + int(tier > 0)):
			var axis: Vector3 = _axis(phase + i * dna.phyllotaxis + stem)
			_leaf(mesh, path[i], path[i] + axis * dna.spread * 0.23 + Vector3.UP * (-0.17 if dna.form == Form.CURTAIN else 0.09),
					axis.cross(Vector3.UP) * dna.leaf_width * 0.62, dna, dna.palette[Organ.LEAF])
