extends RefCounted

const Palette = preload("res://rendering/world_palette.gd")
const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const MaterialIds = preload("res://procedural/geometry/procedural_material_generator.gd")

const BARK := Palette.BARK
const CACTUS := Palette.CACTUS
const DRY := Palette.DRY_LEAVES
const LEAF_SHADE := Color("#3c7560")
const LEAF_LIGHT := Color("#d2d47c")
# Height, crown span, trunk radius and signed lean for the five silhouettes.
const TREES: Array[Vector4] = [
	Vector4(3.5, 1.60, 0.21, -0.30),
	Vector4(5.4, 2.24, 0.31, 0.48),
	Vector4(4.8, 2.78, 0.31, -0.87),
	Vector4(5.6, 1.44, 0.19, 0.64),
	Vector4(2.8, 1.49, 0.15, -0.41),
]
const LEAVES = Palette.LEAVES


static func tree(mesh: Builder, variant: int, tier: int) -> void:
	mesh.material_kind = MaterialIds.Kind.BARK
	var form: Vector4 = TREES[variant]
	var h: float = form.x
	var crown: float = form.y
	var root: float = form.z
	var lean: float = form.w
	var fork := Vector3(lean * 0.40, h * 0.49, -lean * 0.26)
	var top := Vector3(lean * 1.19, h * 0.79, lean * 0.36)
	var shoulder := Vector3(lean * 0.94, h * 0.64, -lean * 0.10)
	var trunk := PackedVector3Array([Vector3(0, -0.17, 0), Vector3(-lean * 0.21, h * 0.075, 0),
			Vector3(-lean * 0.36, h * 0.26, lean * 0.14), fork, shoulder, top])
	var radii := PackedFloat32Array([root * 1.75, root * 1.10, root * 0.87, root * 0.74, root * 0.49, root * 0.13])
	if tier == 2:
		trunk = PackedVector3Array([trunk[0], trunk[2], fork, top])
		radii = PackedFloat32Array([root * 1.45, root * 0.85, root * 0.67, root * 0.13])
	mesh.tube(trunk, radii, [8, 6, 4][tier], BARK, 0.69, 0.06)

	if tier == 0:
		for index: int in range(3):
			var azimuth: float = variant * 1.17 + index * 2.39
			var root_tip := Vector3(cos(azimuth), 0.0, sin(azimuth)) * root
			mesh.tube(PackedVector3Array([Vector3.UP * root * 1.60, root_tip * 1.30,
					root_tip * 2.8 - Vector3.UP * root * 0.28]),
					PackedFloat32Array([root * 0.43, root * 0.36, root * 0.04]), 4, BARK, 0.44)

	var mass_count: int = [3, 4, 4, 4, 3][variant]
	mass_count = mini(mass_count, [4, 3, 2][tier])
	var span: float = crown * (0.72 if mass_count > 2 else 0.79)
	var main_size := Vector3(span, h * (0.187 if variant == 3 else 0.207), span * 0.92)
	var lit: Color = LEAVES[variant].lerp(LEAF_LIGHT, 0.71)
	mesh.material_kind = MaterialIds.Kind.LEAF
	_crown(mesh, top, main_size, LEAVES[variant], lit, variant * 0.91 + 0.20, tier, true)
	for i: int in range(1, mass_count):
		var angle: float = (i - 1) * 2.33 + variant * 0.92
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var reach: float = [0.57, 0.64, 0.88, 0.59, 0.63][variant] * (1.0 if i == 1 else 0.85)
		var rise: float = [0.68, 0.65, 0.65, 0.66, 0.62][variant]
		var lobe := Vector3(lean * 0.72, h * (rise + (i - 1) * 0.053), lean * 0.18) + direction * (crown * reach)
		var join: Vector3 = fork.lerp(shoulder, (i - 1) * 0.34)
		var branch: Vector3 = join.lerp(lobe, 0.56) - Vector3.UP * h * 0.054 + direction.cross(Vector3.UP) * crown * 0.09
		var points := PackedVector3Array([join, branch, lobe]) if tier < 2 else PackedVector3Array([join, lobe])
		var widths := PackedFloat32Array([root * 0.64, root * 0.39, root * 0.10]) if tier < 2 else PackedFloat32Array([root * 0.52, root * 0.11])
		mesh.material_kind = MaterialIds.Kind.BARK
		mesh.tube(points, widths, [5, 3, 3][tier], BARK.lightened(0.035), 0.62)
		mesh.material_kind = MaterialIds.Kind.LEAF
		var lobe_size := Vector3(crown * (0.61 - 0.046 * i), main_size.y * (0.70 + 0.075 * i), crown * (0.62 - 0.046 * i))
		var leaf_tint: Color = LEAVES[variant].lerp(LEAF_SHADE if i % 2 else LEAF_LIGHT, 0.21)
		_crown(mesh, lobe, lobe_size, leaf_tint, lit, angle + i * 0.8, tier, false)
		if tier == 0 and i == 1:
			var sweep: Vector3 = direction * crown * 0.26 + direction.cross(Vector3.UP) * crown * 0.29
			var side_lobe: Vector3 = lobe + sweep - Vector3.UP * main_size.y * 0.25
			_crown(mesh, side_lobe, lobe_size * Vector3(0.67, 0.69, 0.72), leaf_tint, lit, angle + 3.9, 2, false)


static func _crown(mesh: Builder, center: Vector3, size: Vector3, mid: Color, lit: Color,
		phase: float, tier: int, main: bool) -> void:
	var sides: int = [11, 6, 5][tier] + (2 if main and tier <= 1 else 0)
	var belts: int = [5, 3, 3][tier] + int(main and tier <= 1)
	var rings: Array[PackedVector3Array] = []
	for row: int in range(1, belts):
		var latitude: float = PI * row / belts
		var rise: float = cos(latitude)
		var shoulder: float = pow(sin(latitude), 0.70) * (1.0 + rise * 0.16)
		var ring := PackedVector3Array()
		for side: int in range(sides):
			var angle: float = TAU * side / sides + phase * 0.35 + (row % 2) * 0.19
			var wave: float = 1.0 + 0.105 * sin(3.0 * angle + phase + row * 0.31) + 0.032 * cos(5.0 * angle - phase)
			ring.append(center + Vector3((cos(angle) * shoulder * wave + rise * 0.15) * size.x,
					(rise + 0.078 * cos(3.0 * angle + phase) * shoulder) * size.y,
					(sin(angle) * shoulder * wave + rise * 0.08) * size.z))
		rings.append(ring)
	var cap: Vector3 = center + Vector3(size.x * 0.16, size.y, size.z * 0.09)
	var base: Vector3 = center + Vector3(-size.x * 0.06, -size.y * 0.94, 0)
	for side: int in range(sides):
		var next: int = (side + 1) % sides
		_leaf_face(mesh, cap, rings[0][side], rings[0][next], center, size, mid, lit, phase)
		for row: int in range(rings.size() - 1):
			var upper: PackedVector3Array = rings[row]
			var lower: PackedVector3Array = rings[row + 1]
			_leaf_face(mesh, upper[side], lower[side], upper[next], center, size, mid, lit, phase)
			_leaf_face(mesh, upper[next], lower[side], lower[next], center, size, mid, lit, phase)
		_leaf_face(mesh, base, rings.back()[next], rings.back()[side], center, size, mid, lit, phase)


static func _leaf_face(mesh: Builder, a: Vector3, b: Vector3, c: Vector3, center: Vector3,
		size: Vector3, mid: Color, lit: Color, phase: float) -> void:
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for point: Vector3 in [a, b, c]:
		var unit: Vector3 = (point - center) / size
		var normal: Vector3 = (unit / size).normalized()
		normals.append(normal)
		var mottling: float = (sin(unit.x * 5.1 - unit.z * 4.4 + phase) + 0.34 * cos(unit.y * 6.5 + unit.z * 4.2)) * 0.12
		var upper: float = smoothstep(-0.76, 0.74, unit.y + mottling)
		var sunny: float = smoothstep(-0.13, 0.95, normal.dot(Vector3(-0.48, 0.82, 0.31)))
		var shaded: Color = mid.lerp(LEAF_SHADE, 0.70)
		var leaf: Color = shaded.lerp(mid, upper).lerp(lit, sunny * (0.16 + upper * 0.66))
		colors.append(leaf.lerp(LEAF_LIGHT, smoothstep(0.02, 0.16, mottling) * sunny * upper * 0.10))
	mesh.painted_triangle(a, b, c, normals, colors, 0.81)


static func cactus(mesh: Builder, variant: int, tier: int) -> void:
	var h: float = [2.56, 3.65, 1.73][variant]
	var swerved: float = [0.29, -0.21, 0.34][variant]
	var width: float = [0.24, 0.26, 0.19][variant]
	var sides: int = [12, 8, 6][tier]
	var skin: Color = CACTUS.lerp(Color("#9abb75"), variant * 0.16)
	var tips := PackedVector3Array([Vector3(0, -0.045, 0), Vector3(-swerved * 0.36, h * 0.31, 0.03),
			Vector3(swerved * 0.73, h * 0.68, 0.075), Vector3(swerved, h * 0.94, 0.04), Vector3(swerved, h, 0.03)])
	mesh.tube(tips, PackedFloat32Array([width * 0.78, width, width * 0.93, width * 0.83, width * 0.27]),
			sides, skin, 0.58, 0.15)
	for i: int in range([2, 3, 3][variant]):
		var angle: float = (i - 1) * 2.45 + variant * 0.94
		var outward := Vector3(cos(angle), 0, sin(angle))
		var y: float = h * (0.34 + i * 0.105) if variant != 2 else h * (0.09 + 0.03 * i)
		var base: Vector3 = Vector3(swerved * y / h * 0.40, y, 0.025)
		var reach: float = [0.65, 0.79, 0.45][variant] * (1.0 - i * 0.12)
		var end_y: float = y + h * (0.39 - (i % 2) * 0.15)
		var end: Vector3 = base + outward * reach
		end.y = end_y
		var points := PackedVector3Array([base, base + outward * reach * 0.61 + Vector3.UP * 0.11,
				base + outward * reach + Vector3.UP * 0.34, end, end + Vector3.UP * 0.09])
		mesh.tube(points, PackedFloat32Array([width * 0.68, width * 0.66, width * 0.62, width * 0.49, width * 0.19]),
				sides - 2, skin.lightened(0.06 + 0.03 * i), 0.60, 0.14)

	if tier == 0 and variant == 2:
		mesh.material_kind = -1
		_crown(mesh, tips[tips.size() - 1] + Vector3.UP * 0.045, Vector3(0.13, 0.09, 0.13),
				Color("#d98657"), Color("#f8d77b"), 1.8, 2, false)


static func shrub(mesh: Builder, variant: int, tier: int) -> void:
	var lumps: int = 4 if tier == 0 else 2
	for i: int in range(lumps):
		var phase: float = i * 2.24 + variant * 0.9
		var spread := Vector3(cos(phase), 0, sin(phase))
		var center: Vector3 = spread * (0.32 + 0.10 * variant) + Vector3.UP * (0.29 + 0.08 * i)
		var size := Vector3(0.65 - 0.07 * i, 0.32 + 0.05 * variant + 0.034 * i, 0.55 - 0.02 * i)
		_crown(mesh, center, size, Color("#548c67").lerp(Color("#798eb1"), variant * 0.48), Color("#b3c77c"), phase, mini(2, tier + 1), false)


static func dry(mesh: Builder, variant: int, tier: int) -> void:
	if variant == 1:
		ground_cover(mesh, 1, tier, true)
		return
	for i: int in range(5 - tier):
		var angle: float = i * 2.4
		var outward := Vector3(cos(angle), 0, sin(angle))
		var elbow: Vector3 = outward * 0.25 + Vector3.UP * (0.31 + (i % 3) * 0.065)
		var head: Vector3 = elbow + outward * 0.27 + Vector3.UP * 0.23
		_blade(mesh, Vector3.ZERO, elbow, head, outward, 0.026, Color("#786547"), DRY, tier)
		if tier == 0:
			_blade(mesh, elbow * 0.75, elbow + Vector3.UP * 0.06, head + Vector3.UP * 0.10,
					outward.rotated(Vector3.UP, 0.7), 0.018, DRY, Color("#c1a77a"), tier)


static func ground_cover(mesh: Builder, variant: int, tier: int, drought: bool = false) -> void:
	var count: int = [16, 4, 3][tier] if not drought else [5, 4, 3][tier]
	for i: int in range(count):
		var angle: float = i * 2.4 + float(variant) * 0.71
		var outward := Vector3(cos(angle), 0, sin(angle))
		var base: Vector3 = outward * (0.043 + float(i % 4) * 0.070)
		var height: float = (0.32 + (i % 4) * 0.105) * (0.76 if drought else 1.0)
		if i >= 4 and not drought:
			var cluster: float = float((i - 4) % 3) * TAU / 3.0 + variant * 0.8
			base = Vector3(cos(cluster), -0.012, sin(cluster)) * (0.31 + (i % 2) * 0.13) + base * 0.56
			height *= 0.84 + (i % 3) * 0.09
		var bend: Vector3 = outward.cross(Vector3.UP) * (0.045 * sin(angle + 0.8))
		var middle: Vector3 = base + outward * (0.09 + variant * 0.028) + Vector3.UP * height * 0.67
		var tip: Vector3 = middle + outward * (0.17 + variant * 0.059) + bend + Vector3.UP * height * 0.24
		var sunlit: Color = Color("#c6ad72") if drought else Color("#9fbe5d").lerp(Color("#d5d383"), 0.22 * (i % 3))
		var shade := Color("#866e45") if drought else Color("#4c8056")
		if i >= 4 and not drought:
			shade.a = 0.40
			sunlit.a = 0.40
		var width: float = (0.055 if variant == 0 else 0.040) * (0.90 + 0.09 * (i % 3))
		_blade(mesh, base, middle, tip, outward, width, shade, sunlit, tier if i < 4 else 1)


static func flowers(mesh: Builder, variant: int, tier: int) -> void:
	var petals: Array[Color] = [Color("#ade0e8"), Color("#f6d88a"), Color("#c997d3")]
	for i: int in range(4 if tier == 0 else 3 - int(tier == 2)):
		var angle: float = i * 2.4
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var height: float = 0.38 + float(i % 3) * 0.12
		var start: Vector3 = direction * 0.10
		var blossom: Vector3 = direction * (0.22 + i * 0.034) + Vector3.UP * height
		_blade(mesh, start, blossom.lerp(start, 0.46), blossom, direction, 0.020,
				Color("#537645"), Color("#9da953"), tier)
		var radius: float = 0.14 + (i % 2) * 0.026
		var tint: Color = petals[(variant + int(i == 2)) % petals.size()]
		for j: int in range(5 if tier < 2 else 3):
			var theta: float = j * TAU / (5 if tier < 2 else 3) + angle
			var axis := Vector3(cos(theta), 0, sin(theta))
			var end: Vector3 = blossom + axis * radius + Vector3.UP * (radius * (0.27 + 0.13 * cos(theta)))
			var side: Vector3 = axis.cross(Vector3.UP) * radius * 0.43
			var rim: Color = tint.lightened(0.12 + (j % 2) * 0.07)
			mesh.painted_triangle(blossom, end + side, end - side,
					PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP]),
					PackedColorArray([tint.darkened(0.16), rim, rim]), 0.30)
		var heart: float = radius * 0.30
		mesh.triangle(blossom + Vector3(-heart, 0.018, -heart), blossom + Vector3(heart, 0.018, -heart),
				blossom + Vector3(0, 0.018, heart), Vector3.UP, Color("#f2cf77"))


static func _blade(mesh: Builder, base: Vector3, bend: Vector3, tip: Vector3, outward: Vector3,
		width: float, bottom: Color, top: Color, tier: int) -> void:
	var side: Vector3 = outward.cross(Vector3.UP) * width
	var normal: Vector3 = outward * -0.65 + Vector3.UP
	if tier > 0:
		var up := PackedVector3Array([normal.normalized(), normal.normalized(), normal.normalized()])
		mesh.painted_triangle(base - side, base + side, tip, up, PackedColorArray([bottom, bottom, top]), 0.24)
		return
	var left: Vector3 = bend - side * 0.66
	var right: Vector3 = bend + side * 0.66
	var smooth := PackedVector3Array([normal.normalized(), normal.normalized(), normal.normalized()])
	var middle: Color = bottom.lerp(top, 0.43)
	mesh.painted_triangle(base - side, base + side, left, smooth, PackedColorArray([bottom, bottom, middle]), 0.32)
	mesh.painted_triangle(left, base + side, right, smooth, PackedColorArray([middle, bottom, middle]), 0.32)
	mesh.painted_triangle(left, right, tip, smooth, PackedColorArray([middle, middle, top]), 0.32)
