extends RefCounted

const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const Seed = preload("res://core/seeds/world_seed.gd")

const WOOD := Color("#805637")
const LEAF := Color("#72983b")
const CACTUS := Color("#66865a")
const DRY := Color("#92915b")

var _meshes: Dictionary[Vector2i, ArrayMesh] = {}
var _solid: StandardMaterial3D
var _two_sided: StandardMaterial3D


func _init() -> void:
	_solid = StandardMaterial3D.new()
	_solid.vertex_color_use_as_albedo = true
	_solid.vertex_color_is_srgb = true
	_solid.roughness = 1.0
	_two_sided = _solid.duplicate()
	_two_sided.cull_mode = BaseMaterial3D.CULL_DISABLED


func mesh_for(kind: int, tier: int = 0) -> ArrayMesh:
	var key := Vector2i(kind, tier)
	if not _meshes.has(key):
		_meshes[key] = _generate(kind, tier)
	return _meshes[key]


func _generate(kind: int, tier: int) -> ArrayMesh:
	var paint := Builder.new()
	var rng: RandomNumberGenerator = Seed.generator(721, "mesh_variant", Vector2i(kind, tier), Seed.STREAM_VERSION)
	var material: Material = _solid
	match kind:
		Scatter.Kind.TREE:
			_tree(paint, rng, tier)
		Scatter.Kind.CACTUS:
			_cactus(paint, tier)
		Scatter.Kind.SHRUB:
			for i: int in range(3 - mini(tier, 1)):
				var angle: float = float(i) * 2.094
				paint.volume(Vector3(cos(angle) * 0.33, 0.33 + 0.13 * i, sin(angle) * 0.33),
						Vector3(0.53, 0.50, 0.48), 6 - tier, 3, rng,
						Color("#688940").lightened(i * 0.06), 0.21)
		Scatter.Kind.DRY:
			_dry(paint, tier)
			material = _two_sided
		Scatter.Kind.GRASS, Scatter.Kind.FLOWER:
			_grass(paint, rng, kind == Scatter.Kind.FLOWER, tier)
			material = _two_sided
		Scatter.Kind.FOREST_ROCK, Scatter.Kind.DESERT_ROCK:
			var rock_color := Color("#74796b") if kind == Scatter.Kind.FOREST_ROCK else Color("#a76543")
			paint.volume(Vector3(0, 0.40, 0), Vector3(0.93, 0.72, 0.78), 7 - tier, 4 if tier == 0 else 3,
					rng, rock_color, 0.29)
	return paint.surface(material)


func _tree(paint: Builder, rng: RandomNumberGenerator, tier: int) -> void:
	var trunk := PackedVector3Array([Vector3.ZERO, Vector3(0.12, 1.12, -0.07),
			Vector3(-0.13, 2.22, 0.05), Vector3(-0.22, 3.38, 0.16)])
	if tier == 2:
		trunk = PackedVector3Array([trunk[0], trunk[2], trunk[3]])
	paint.tube(trunk, PackedFloat32Array([0.29, 0.20, 0.12, 0.05] if tier != 2 else [0.29, 0.14, 0.05]), 7 - tier, WOOD)
	for i: int in range([4, 2, 1][tier]):
		var direction := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var fork: Vector3 = direction * 1.18 + Vector3.UP * (3.16 + 0.17 * i)
		if tier < 2:
			var joint := Vector3(-0.05, 1.57 + 0.21 * i, 0.0)
			paint.tube(PackedVector3Array([joint, joint.lerp(fork, 0.56) + Vector3(0, -0.15, 0), fork]),
					PackedFloat32Array([0.145, 0.086, 0.035]), 5 - tier, WOOD)
		var spread: float = 1.13 if i % 2 == 0 else 0.96
		paint.volume(fork, Vector3(spread, 0.91, 1.03), 7 - tier, 4 if tier == 0 else 3,
				rng, LEAF.darkened(0.08 * i), 0.20)
	paint.volume(Vector3(-0.28, 3.94, 0.10), Vector3(1.25, 1.14, 1.21), 8 - tier,
			5 if tier == 0 else 3, rng, Color("#91b743"), 0.18)


func _cactus(paint: Builder, tier: int) -> void:
	var sides: int = 7 - tier
	paint.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.08, 0.77, 0), Vector3(0.04, 2.35, 0.05),
			Vector3(0.025, 2.52, 0.05)]), PackedFloat32Array([0.20, 0.26, 0.22, 0.09]), sides, CACTUS)
	for i: int in range(2 if tier < 2 else 1):
		var sign_x: float = 1.0 if i == 0 else -1.0
		var y: float = 0.80 + 0.47 * i
		paint.tube(PackedVector3Array([Vector3(0, y, 0), Vector3(sign_x * 0.48, y + 0.13, 0.02),
				Vector3(sign_x * 0.66, y + 0.41, 0.03), Vector3(sign_x * 0.63, y + 0.98, 0.05)]),
				PackedFloat32Array([0.16, 0.15, 0.135, 0.065]), sides, CACTUS.lightened(0.07))


func _dry(paint: Builder, tier: int) -> void:
	for i: int in range(6 - tier):
		var angle: float = float(i) * 2.4
		var spread := Vector3(cos(angle), 0.0, sin(angle))
		var side: Vector3 = spread.cross(Vector3.UP) * 0.055
		var rise: float = 0.38 + 0.08 * float(i % 3)
		paint.triangle(side * 0.42, -side * 0.42, spread * 0.42 + Vector3.UP * rise,
				Vector3.UP, DRY.lightened(0.12 * float(i % 2)))
		paint.triangle(spread * 0.16 + Vector3.UP * rise * 0.40,
				spread * 0.22 + side + Vector3.UP * rise * 0.36,
				spread * 0.44 + side * 2.0 + Vector3.UP * rise * 0.70, Vector3.UP, Color("#b39c62"))


func _grass(paint: Builder, rng: RandomNumberGenerator, flower: bool, tier: int) -> void:
	var petals: Array[Color] = [Color("#737fd8"), Color("#edc849"), Color("#b379bb")]
	for i: int in range((3 if flower else 6) - tier):
		var ang: float = i * 2.4
		var side := Vector3(cos(ang), 0, sin(ang))
		var start: Vector3 = side * rng.randf_range(0.04, 0.20)
		var top: Vector3 = start + side * 0.10 + Vector3.UP * rng.randf_range(0.25, 0.55 if flower else 0.44)
		var normal: Vector3 = side.cross(Vector3.UP)
		paint.triangle(start - side * 0.035, start + side * 0.035, top, normal,
				Color("#779c38") if flower else Color("#91b74a"), 0.15)
		if flower:
			for p: int in range(5):
				var turn: float = p * TAU / 5.0 + ang
				var petal := Vector3(cos(turn), 0.44, sin(turn)) * 0.096
				var across := Vector3(-sin(turn), 0, cos(turn)) * 0.045
				paint.triangle(top, top + petal - across, top + petal + across, Vector3.UP, petals[i])
