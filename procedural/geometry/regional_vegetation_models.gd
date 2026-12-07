extends RefCounted

const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const Models = preload("res://procedural/geometry/vegetation_models.gd")
const Kind = Models.MaterialIds.Kind
const LUMINOUS_BARK: int = 17
const DECIDUOUS_LEAF: int = 18


static func conifer(mesh: Builder, variant: int, tier: int) -> void:
	var height: float = [8.3, 10.1, 6.9][variant]
	var arc: Vector3 = Vector3(0.95, 0.0, -0.47) if variant == 2 else Vector3.ZERO
	mesh.material_kind = Kind.BARK
	mesh.tube(PackedVector3Array([Vector3.DOWN * 0.24, Vector3.UP * (height * 0.66) + arc * 0.36,
			Vector3(0.14, height, 0.0) + arc]),
			PackedFloat32Array([0.31, 0.18, 0.04]), 6 if tier == 0 else 4, Color("#5e5652"), 0.80)
	mesh.material_kind = Kind.LEAF
	for layer: int in range(4 if tier < 2 else 3):
		var base: float = height * (0.24 + layer * 0.17)
		var reach: float = [1.79, 1.34, 2.43][variant] * (1.0 - layer * (0.25 if variant == 2 else 0.20))
		var center: Vector3 = arc * (0.14 + layer * 0.18)
		var sides: int = [12, 8, 6][tier]
		var tip := Vector3(0.13, base + height * (0.25 if variant == 2 else 0.28), -0.04 * layer) + center
		for i: int in range(sides):
			var angle: float = i * TAU / sides + layer * 0.31
			var next: float = (i + 1) * TAU / sides + layer * 0.31
			var needle_a: float = 1.0 + 0.13 * cos(angle * 3.0 + layer)
			var needle_b: float = 1.0 + 0.13 * cos(next * 3.0 + layer)
			var left := Vector3(cos(angle) * reach * needle_a, base + 0.19 * cos(angle * 3.0), sin(angle) * reach * needle_a) + center
			var right := Vector3(cos(next) * reach * needle_b, base + 0.19 * cos(next * 3.0), sin(next) * reach * needle_b) + center
			var normal_a := Vector3(cos(angle), 0.63, sin(angle)).normalized()
			var normal_b := Vector3(cos(next), 0.63, sin(next)).normalized()
			var shoulder_a: Vector3 = left.lerp(tip, 0.38) + normal_a * reach * 0.11
			var shoulder_b: Vector3 = right.lerp(tip, 0.38) + normal_b * reach * 0.11
			var dark := Color("#26594b")
			var light: Color = dark.lerp(Color("#83a875"), (0.5 + 0.5 * sin(angle)) * 0.63)
			mesh.painted_triangle(left, right, shoulder_a, PackedVector3Array([normal_a, normal_b, normal_a]),
					PackedColorArray([dark, dark, light]), 0.73)
			mesh.painted_triangle(right, shoulder_b, shoulder_a, PackedVector3Array([normal_b, normal_b, normal_a]),
					PackedColorArray([dark, light, light]), 0.73)
			mesh.painted_triangle(shoulder_a, shoulder_b, tip, PackedVector3Array([normal_a, normal_b, Vector3.UP]),
					PackedColorArray([light, light, light.lightened(0.13)]), 0.73)
			mesh.triangle(left, right, Vector3.UP * (base - 0.24) + center, Vector3.DOWN, Color("#204637"))


static func tree(mesh: Builder, form: int, variant: int, tier: int) -> void:
	var h: float = [13.5, 7.5, 5.9, 7.2, 8.6][form] * [1.0, 1.16, 0.86][variant]
	var lean: float = [0.8, 0.45, 1.1, 2.0, -1.35][form] * [1.0, -0.71, 1.77][variant]
	var stem: float = [0.69, 0.28, 0.32, 0.52, 0.42][form]
	var bark: Color = [Color("#534532"), Color("#6e4433"), Color("#7a523f"), Color("#403932"), Color("#495286")][form]
	var leaves: Color = [Color("#206b42"), Color("#9b633d"), Color("#939344"), Color("#566147"), Color("#405bab")][form]
	var lit: Color = [Color("#62af56"), Color("#cf9b4f"), Color("#c3bd69"), Color("#adb667"), Color("#92bdec")][form]
	var sides: int = 7 if tier == 0 else 5
	mesh.material_kind = LUMINOUS_BARK if form == 4 else Kind.BARK
	var fork := Vector3(lean * 0.75, h * (0.51 if variant == 2 else 0.63), 0.0)
	mesh.tube(PackedVector3Array([Vector3.DOWN * 0.30, Vector3(-lean * 0.26, h * 0.23, -0.21),
			Vector3(lean * 0.18, h * 0.43, 0.21), fork, Vector3(lean, h * 0.91, 0.0)]),
			PackedFloat32Array([stem * 1.35, stem, stem * 0.80, stem * 0.58, stem * 0.09]), sides, bark, 0.90, 0.09)
	if form in [0, 3, 4] or variant == 2:
		for i: int in range(5 if tier == 0 else 3):
			var direction := Vector3(cos(i * 2.4), 0.0, sin(i * 2.4))
			var reach: float = [3.4, 1.10, 1.37, 3.1, 2.6][form]
			var knee: Vector3 = direction * reach * 0.60 + Vector3.UP * (0.77 if form == 3 else 0.32)
			mesh.tube(PackedVector3Array([Vector3.UP * (2.2 if form == 0 else 1.25), knee,
					direction * reach + Vector3.DOWN * 0.40]),
					PackedFloat32Array([stem * 0.85, stem * 0.51, stem * 0.025]), sides, bark, 0.71)
	var limbs: int = [4, 3, 5][variant] - int(tier == 2 and variant != 1)
	for i: int in range(limbs):
		var angle: float = i * 2.39 + variant
		var ray := Vector3(cos(angle), 0.0, sin(angle))
		var span: float = [3.55, 2.0, 3.05, 2.3, 2.95][form] * [1.0, 0.60, 1.16][variant]
		var crown: Vector3 = fork + ray * span * (0.76 if i > 0 else 0.28)
		var spacing: float = [0.05, 0.093, 0.023][variant] * (0.68 if form == 2 else 1.0)
		crown.y = h * ([0.91, 0.84, 0.87, 0.75, 0.86][form] - i * spacing)
		var shoulder: Vector3 = fork.lerp(crown, 0.52) + Vector3.UP * (0.48 if form == 3 else -0.24)
		mesh.material_kind = LUMINOUS_BARK if form == 4 else Kind.BARK
		mesh.tube(PackedVector3Array([fork - Vector3.UP * (i * 0.22), shoulder, crown]),
				PackedFloat32Array([stem * 0.59, stem * 0.31, stem * 0.07]), sides, bark, 0.72)
		mesh.material_kind = DECIDUOUS_LEAF if form == 1 else Kind.LEAF
		var shape: Vector3 = [Vector3(2.7, 1.76, 2.6), Vector3(1.56, 1.88, 1.46),
				Vector3(2.2, 0.62, 1.88), Vector3(1.68, 1.15, 1.46), Vector3(1.83, 1.49, 1.75)][form]
		shape *= [Vector3.ONE, Vector3(0.71, 1.21, 0.79), Vector3(1.06, 0.67, 0.92)][variant]
		Models._crown(mesh, crown, shape * (1.11 if i == 0 else 0.91), leaves, lit, angle, tier, i == 0)
		if form in [0, 3, 4] and tier < 2:
			_hanging(mesh, crown + ray * 0.85, ray, form, i + variant, tier)


static func _hanging(mesh: Builder, tip: Vector3, ray: Vector3, form: int, index: int, tier: int) -> void:
	var drape: float = 1.55 + float(index % 3) * 0.45
	var base: Vector3 = tip - Vector3.UP * drape
	mesh.material_kind = Kind.LEAF
	if form == 4:
		mesh.material_kind = LUMINOUS_BARK
		var hook: Vector3 = base + ray * 0.42 - ray.cross(Vector3.UP) * 0.27
		mesh.tube(PackedVector3Array([tip, tip.lerp(base, 0.55) - ray * 0.24, base, hook, hook + Vector3.UP * 0.26]),
				PackedFloat32Array([0.075, 0.052, 0.041, 0.026, 0.009]), 4, Color("#376e91"), 0.69)
		mesh.material_kind = Kind.PETAL
		Models._crown(mesh, hook + Vector3.UP * 0.27, Vector3(0.19, 0.31, 0.19),
				Color("#a75bd5"), Color("#7adfdf"), ray.x, tier + 1, false)
	else:
		var moss := Color("#7c9b4c") if form == 3 else Color("#316943")
		for i: int in range(2):
			var start: Vector3 = tip + ray * i * 0.32
			var end: Vector3 = base + ray * i * 0.38 + Vector3.UP * i * 0.24
			mesh.tube(PackedVector3Array([start, start.lerp(end, 0.57) - ray * 0.17, end]),
					PackedFloat32Array([0.092, 0.075, 0.007]), 4, moss, 0.55)


static func floating_leaves(mesh: Builder, variant: int, tier: int) -> void:
	mesh.material_kind = Kind.LEAF
	var sides: int = 10 if tier == 0 else 6
	for leaf: int in range(3 if tier < 2 else 2):
		var angle: float = leaf * 2.39 + variant
		var center := Vector3(cos(angle) * leaf * 0.22, 0.016 + leaf * 0.009, sin(angle) * leaf * 0.22)
		var radius: float = 0.26 - leaf * 0.048
		for i: int in range(sides - 1):
			var a: float = angle + TAU * i / sides
			var b: float = angle + TAU * (i + 1) / sides
			mesh.triangle(center, center + Vector3(cos(a), 0.08, sin(a)) * radius,
					center + Vector3(cos(b), 0.07, sin(b)) * radius, Vector3.UP,
					Color("#438653").lerp(Color("#afc867"), 0.45 + cos(a) * 0.35))


static func savanna_grass(mesh: Builder, variant: int, tier: int) -> void:
	mesh.material_kind = Kind.DRY
	for i: int in range([9, 6, 4][tier]):
		var angle: float = i * 2.39 + variant * 0.67
		var ray := Vector3(cos(angle), 0.0, sin(angle))
		var height: float = 0.68 + (i % 4) * 0.23
		var middle: Vector3 = ray * 0.21 + Vector3.UP * height * 0.66
		var edge: Vector3 = ray.cross(Vector3.UP) * 0.044
		var tip: Vector3 = ray * 0.44 + Vector3.UP * height
		mesh.triangle(-edge * 0.47, edge * 0.47, middle + edge, Vector3.UP, Color("#8c7c40"))
		mesh.triangle(-edge * 0.47, middle + edge, middle - edge, Vector3.UP, Color("#b19b50"))
		mesh.triangle(middle - edge, middle + edge, tip, Vector3.UP, Color("#ecd18b"))


static func fruit_tree(mesh: Builder, variant: int, tier: int) -> void:
	var crown := Vector3([0.41, -0.29, 0.62][variant], [5.83, 6.67, 4.54][variant], -0.16)
	mesh.material_kind = Kind.BARK
	mesh.tube(PackedVector3Array([Vector3.DOWN * 0.23, Vector3(-0.28, 2.4, 0.3), crown]),
			PackedFloat32Array([0.43, 0.26, 0.10]), 7 if tier == 0 else 5, Color("#714848"), 0.85)
	for arm: int in range([4, 3, 5][variant] - int(tier == 2)):
		var heading: float = arm * 2.39 + variant * 0.22
		var ray := Vector3(cos(heading), 0.0, sin(heading))
		var tip: Vector3 = crown + ray * ([1.3, 0.66, 1.52][variant] + arm * 0.29) - Vector3.UP * arm * 0.42
		mesh.material_kind = Kind.BARK
		mesh.tube(PackedVector3Array([crown - Vector3.UP * 2.0, tip - ray * 0.59 - Vector3.UP * 0.52, tip]),
				PackedFloat32Array([0.15, 0.10, 0.02]), 5, Color("#714848"), 0.64)
		mesh.material_kind = Kind.LEAF
		var foliage: Vector3 = [Vector3(1.47, 1.23, 1.46), Vector3(1.05, 1.67, 1.11), Vector3(1.64, 0.78, 1.57)][variant]
		Models._crown(mesh, tip, foliage, Color("#39834f"), Color("#82c872"), heading, tier, arm == 0)
