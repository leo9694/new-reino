extends RefCounted

const Palette = preload("res://rendering/world_palette.gd")
const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const MaterialIds = preload("res://procedural/geometry/procedural_material_generator.gd")

const BARK := Palette.BARK
const CACTUS := Palette.CACTUS
const DRY := Palette.DRY_LEAVES
const LEAF_SHADE := Color("#286958")
const LEAF_LIGHT := Color("#d2d970")
# Height, crown span, trunk radius and signed lean for the five silhouettes.
const TREES: Array[Vector4] = [
	Vector4(3.5, 1.60, 0.21, -0.30),
	Vector4(5.4, 2.24, 0.31, 0.48),
	Vector4(4.8, 2.78, 0.31, -0.87),
	Vector4(5.6, 1.44, 0.19, 0.64),
	Vector4(2.8, 1.49, 0.15, -0.41),
]
const LEAVES = Palette.LEAVES


static func palm(mesh: Builder, variant: int, tier: int) -> void:
	var height: float = 6.3 + variant * 1.45
	var top := Vector3(-0.75 + variant * 1.7, height, 0.24)
	mesh.material_kind = MaterialIds.Kind.BARK
	mesh.tube(PackedVector3Array([Vector3.ZERO, top * 0.42 - Vector3.RIGHT * 0.31, top * 0.77, top]),
			PackedFloat32Array([0.28, 0.21, 0.17, 0.15]), 7 - tier, Color("#9e8060"), 0.74, 0.08)
	mesh.material_kind = MaterialIds.Kind.LEAF
	var shade := Color("#428052")
	var light := Color("#a9c36e")
	for index: int in range(8 - tier):
		var angle: float = index * 2.399
		var ray := Vector3(cos(angle), 0.0, sin(angle))
		var reach: float = 1.7 + (index % 3) * 0.43
		var elbow: Vector3 = top + ray * reach * 0.46 + Vector3.UP * (0.68 - (index % 3) * 0.12)
		var end: Vector3 = top + ray * reach - Vector3.UP * (0.25 + index % 2 * 0.40)
		_blade(mesh, top, elbow, end, ray, 0.34 if tier < 2 else 0.26, shade, light, tier)


static func regional_tree(mesh: Builder, kind: int, variant: int, tier: int) -> void:
	# 0 conifer, 1 titan, 2 swamp tree, 3 luminous.
	var height: float = [7.0, 27.0, 6.8, 6.3][kind] * (1.0 + variant * 0.14)
	var span: float = [1.7, 9.0, 3.6, 3.2][kind]
	var stem: float = [0.22, 1.35, 0.48, 0.29][kind]
	var bend: float = [0.14, 1.2, 0.95, 0.8][kind] * (1.0 if variant == 0 else -1.0)
	var shade: Color = [Color("#356862"), Color("#48714f"), Color("#52683e"), Color("#3a6593")][kind]
	var light: Color = [Color("#80a38b"), Color("#9fc573"), Color("#b0b067"), Color("#8dcfd6")][kind]
	var count: int = 4 if tier < 2 else 3
	var sides: int = 7 if tier == 0 else 5
	mesh.material_kind = MaterialIds.Kind.BARK
	mesh.tube(PackedVector3Array([Vector3.ZERO, Vector3(bend * 0.30, height * 0.37, 0.0),
			Vector3(bend, height * 0.73, 0.0), Vector3(bend * 0.63, height, 0.0)]),
			PackedFloat32Array([stem * 1.22, stem * 0.76, stem * 0.43, stem * 0.08]), sides, BARK, 0.65)
	if kind in [1, 2]:
		for i: int in range(6 if tier == 0 else 4):
			var direction := Vector3(cos(i * TAU / 6.0), 0.0, sin(i * TAU / 6.0))
			mesh.tube(PackedVector3Array([Vector3.UP * stem * 2.6, direction * span * 0.55 + Vector3.UP * stem * 0.52,
					direction * span * 0.91 - Vector3.UP * stem * 0.20]),
					PackedFloat32Array([stem * 0.68, stem * 0.42, stem * 0.07]), sides, BARK.darkened(0.10), 0.57)
	for i: int in range(count):
		var angle: float = i * 2.40 + variant
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var layer: float = float(i) / (count - 1)
		var center := Vector3(bend * 0.68, height * lerpf(0.43 if kind == 0 else 0.62, 0.94, layer), 0.0)
		if kind != 0:
			var tip: Vector3 = center + direction * span * lerpf(0.67, 0.22, layer)
			mesh.material_kind = MaterialIds.Kind.BARK
			mesh.tube(PackedVector3Array([center - Vector3.UP * height * 0.20, center.lerp(tip, 0.52), tip]),
					PackedFloat32Array([stem * 0.56, stem * 0.31, stem * 0.13]), sides, BARK, 0.66)
			center = tip
		mesh.material_kind = MaterialIds.Kind.LEAF
		var radius: float = span * lerpf(1.0, 0.35 if kind == 0 else 0.56, layer)
		_crown(mesh, center, Vector3(radius, height * (0.13 if kind == 0 else 0.11), radius * 0.89),
				shade, light, angle, tier, false)
		if kind == 3:
			mesh.material_kind = MaterialIds.Kind.PETAL
			var bud: Vector3 = center + direction * radius * 0.60 - Vector3.UP * height * 0.054
			_crown(mesh, bud, Vector3.ONE * 0.24, Color("#379fcc"), Color("#8bfbf0"), angle, tier, false)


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
	mesh.tube(trunk, radii, [10, 6, 4][tier], BARK, 1.0, 0.045)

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
		mesh.tube(points, widths, [6, 3, 3][tier], BARK.lightened(0.035), 0.76)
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
	var sides: int = [13, 6, 5][tier] + (2 if main and tier <= 1 else 0)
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
	mesh.painted_triangle(a, b, c, normals, colors, 1.0)


static func cactus(mesh: Builder, variant: int, tier: int) -> void:
	var h: float = [2.56, 3.65, 1.73][variant]
	var swerved: float = [0.29, -0.21, 0.34][variant]
	var width: float = [0.24, 0.26, 0.19][variant]
	var sides: int = [14, 8, 6][tier]
	var skin: Color = CACTUS.lerp(Color("#9abb75"), variant * 0.16)
	var tips := PackedVector3Array([Vector3(0, -0.045, 0), Vector3(-swerved * 0.36, h * 0.31, 0.03),
			Vector3(swerved * 0.73, h * 0.68, 0.075), Vector3(swerved, h * 0.94, 0.04), Vector3(swerved, h, 0.03)])
	mesh.tube(tips, PackedFloat32Array([width * 0.78, width, width * 0.93, width * 0.83, width * 0.27]),
			sides, skin, 1.0, 0.10)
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
				sides - 2, skin.lightened(0.06 + 0.03 * i), 1.0, 0.10)

	if tier == 0 and variant == 2:
		mesh.material_kind = MaterialIds.Kind.PETAL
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
		var sunlit: Color = Color("#c6ad72") if drought else Color("#aed05b").lerp(Color("#dce076"), 0.22 * (i % 3))
		var shade := Color("#866e45") if drought else Color("#39764e")
		if i >= 4 and not drought:
			shade.a = 0.40
			sunlit.a = 0.40
		var width: float = (0.055 if variant == 0 else 0.040) * (0.90 + 0.09 * (i % 3))
		_blade(mesh, base, middle, tip, outward, width, shade, sunlit, tier if i < 4 else 1)


static func flowers(mesh: Builder, variant: int, tier: int) -> void:
	# Each form has a different petal count, width, cupping and height.
	var form: Vector4 = [Vector4(6, 0.45, 0.28, 0.44), Vector4(5, 0.28, 0.09, 0.54),
			Vector4(5, 0.54, 0.83, 0.48), Vector4(4, 0.66, 0.43, 0.43),
			Vector4(8, 0.24, 0.15, 0.61)][variant]
	var base_color: Color = [Color("#9343ae"), Color("#dd831f"), Color("#427fc7"),
			Color("#ca4052"), Color("#c4a5d6")][variant]
	var tip_color: Color = [Color("#e4a6ed"), Color("#ffdc64"), Color("#8fdaff"),
			Color("#ff967f"), Color("#fff2d3")][variant]
	var center_color: Color = [Color("#ffc568"), Color("#945136"), Color("#f9ed9b"),
			Color("#ffd476"), Color("#efb83b")][variant]
	var count: int = 3 if tier == 0 and variant != 3 else (1 if tier == 2 else 2)
	for i: int in range(count):
		var angle: float = i * 2.40 + variant * 0.71
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var height: float = form.w * [1.0, 0.72, 0.84][i]
		var radius: float = [0.156, 0.148, 0.145, 0.179, 0.141][variant] * [1.0, 0.78, 0.86][i]
		var start: Vector3 = direction * (0.06 + 0.025 * i)
		var elbow: Vector3 = start + direction * 0.046 + Vector3.UP * height * 0.58
		var blossom: Vector3 = direction * (0.18 + i * 0.073) + Vector3.UP * height
		mesh.material_kind = MaterialIds.Kind.LEAF
		_blade(mesh, start, elbow, blossom, direction, 0.015, Color("#385d48"), Color("#b0bd77"), tier)
		if tier < 2:
			var leaf_axis: Vector3 = direction.rotated(Vector3.UP, 1.04)
			_blade(mesh, elbow * 0.73, elbow + leaf_axis * radius * 0.52,
					elbow + leaf_axis * radius * 1.06 + Vector3.UP * 0.037, leaf_axis,
					0.039 if variant in [0, 3] else 0.026, Color("#477458"), Color("#a8c473"), 1)
		var normal: Vector3 = (Vector3.UP + direction * [0.32, 0.12, 0.63, 0.24, 0.17][variant]).normalized()
		var tangent: Vector3 = normal.cross(Vector3.FORWARD).normalized()
		var bitangent: Vector3 = tangent.cross(normal)
		var petals: int = int(form.x) if tier < 2 else mini(int(form.x), 5)
		mesh.material_kind = MaterialIds.Kind.PETAL
		for j: int in range(petals):
			var theta: float = TAU * j / petals + angle
			var axis: Vector3 = tangent * cos(theta) + bitangent * sin(theta)
			var petal_size: float = radius * (1.0 + 0.10 * sin(theta * 2.0 + angle))
			var rim: Color = tip_color.lerp(base_color, 0.12 * (j % 2) + 0.12 * i)
			_wildflower_petal(mesh, blossom, axis, normal, petal_size, form.y, form.z, base_color, rim, tier)
			var disk: float = radius * ([0.27, 0.23, 0.21, 0.29, 0.34][variant])
			var next: float = theta + TAU / petals
			var next_axis: Vector3 = tangent * cos(next) + bitangent * sin(next)
			var disk_center: Vector3 = blossom + normal * radius * 0.20
			var disk_rim: Vector3 = blossom + normal * radius * 0.09
			mesh.triangle(disk_center, disk_rim + axis * disk,
					disk_rim + next_axis * disk, normal, center_color.lerp(base_color, 0.11 * (j % 2)))


static func _wildflower_petal(mesh: Builder, center: Vector3, axis: Vector3, up: Vector3,
		radius: float, width: float, cup: float, base: Color, rim: Color, tier: int) -> void:
	var side: Vector3 = axis.cross(up) * (radius * width)
	var root: Vector3 = center + axis * radius * 0.13
	var shoulder: Vector3 = center + axis * radius * 0.63 + up * radius * cup * 0.52
	var tip: Vector3 = center + axis * radius + up * radius * cup
	var inner: Vector3 = shoulder - up * radius * 0.06
	var normals := PackedVector3Array([up, up, up])
	if tier == 2:
		mesh.painted_triangle(root, tip + side * 0.58, tip - side * 0.58, normals,
				PackedColorArray([base, rim, rim]), 0.36)
		return
	var left: Vector3 = shoulder + side
	var right: Vector3 = shoulder - side
	var fold: Color = base.lerp(rim, 0.64)
	if tier == 1:
		mesh.painted_triangle(root, left, right, normals, PackedColorArray([base, fold, fold]), 0.42)
		mesh.painted_triangle(left, tip, right, normals, PackedColorArray([fold, rim, fold]), 0.42)
		return
	var corner: Vector3 = center + axis * radius * 0.88 + up * radius * cup * 0.88
	var upper_width: float = 0.24 if width < 0.30 else 0.67
	mesh.painted_triangle(root, left, inner, normals, PackedColorArray([base, fold, fold.darkened(0.08)]), 0.50)
	mesh.painted_triangle(root, inner, right, normals, PackedColorArray([base, fold.darkened(0.08), fold]), 0.50)
	mesh.painted_triangle(inner, left, corner + side * upper_width, normals, PackedColorArray([fold, fold, rim]), 0.50)
	mesh.painted_triangle(inner, corner + side * upper_width, tip, normals, PackedColorArray([fold, rim, rim]), 0.50)
	mesh.painted_triangle(inner, tip, corner - side * upper_width, normals, PackedColorArray([fold, rim, rim]), 0.50)
	mesh.painted_triangle(inner, corner - side * upper_width, right, normals, PackedColorArray([fold, rim, fold]), 0.50)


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
	if width >= 0.035:
		var ridge: Vector3 = bend + smooth[0] * width * 0.31
		var lit: Color = middle.lerp(top, 0.18)
		mesh.painted_triangle(base - side, base + side, ridge, smooth, PackedColorArray([bottom, bottom, lit]), 0.46)
		mesh.painted_triangle(base - side, ridge, left, smooth, PackedColorArray([bottom, lit, middle]), 0.46)
		mesh.painted_triangle(base + side, right, ridge, smooth, PackedColorArray([bottom, middle, lit]), 0.46)
		mesh.painted_triangle(left, ridge, tip, smooth, PackedColorArray([middle, lit, top]), 0.46)
		mesh.painted_triangle(ridge, right, tip, smooth, PackedColorArray([lit, middle, top]), 0.46)
		return
	mesh.painted_triangle(base - side, base + side, left, smooth, PackedColorArray([bottom, bottom, middle]), 0.32)
	mesh.painted_triangle(left, base + side, right, smooth, PackedColorArray([middle, bottom, middle]), 0.32)
	mesh.painted_triangle(left, right, tip, smooth, PackedColorArray([middle, middle, top]), 0.32)


static func fern(mesh: Builder, variant: int, tier: int) -> void:
	var young := Color("#92be69") if variant == 0 else Color("#7cbea2")
	var shade := Color("#427954") if variant == 0 else Color("#387b70")
	for i: int in range([6, 5, 4][tier]):
		var angle: float = 2.39 * i + variant
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var side: Vector3 = outward.cross(Vector3.UP)
		var reach: float = (0.85 + (i % 3) * 0.19) * (1.0 - 0.13 * variant)
		var rise: float = 0.64 + (i % 3) * 0.19 + variant * 0.19
		var bend: Vector3 = outward * reach * 0.45 + Vector3.UP * rise
		var tip: Vector3 = outward * reach + Vector3.UP * rise * 0.67
		var pairs: int = [6, 4, 3][tier]
		var previous := Vector3.ZERO
		var wire: Vector3 = side * 0.016
		for row: int in range(pairs):
			var t: float = 0.15 + 0.68 * row / (pairs - 1)
			var joint: Vector3 = Vector3.ZERO.bezier_interpolate(bend, bend * 1.32, tip, t)
			mesh.triangle(previous - wire, previous + wire, joint - wire, Vector3.UP, shade)
			mesh.triangle(joint - wire, previous + wire, joint + wire, Vector3.UP, shade)
			previous = joint
			var span: float = sin(PI * (0.18 + t * 0.78)) * 0.29
			for hand: int in [-1, 1]:
				var end: Vector3 = joint + side * span * hand + outward * (0.16 + 0.04 * t) - Vector3.UP * 0.10
				var middle: Vector3 = joint.lerp(end, 0.54)
				var width: float = 0.080 * (1.0 - t * 0.46)
				var edge: Vector3 = outward * width + Vector3.UP * (width * 0.36)
				var ink: Color = shade.lerp(young, 0.38 + t * 0.25)
				mesh.triangle(joint, middle + edge, middle - edge, Vector3.UP, ink)
				mesh.triangle(middle - edge, middle + edge, end, Vector3.UP, ink.lerp(young, 0.52))
		mesh.triangle(previous - wire, previous + wire, tip, Vector3.UP, young)


static func mushroom(mesh: Builder, variant: int, tier: int, luminous: bool = false) -> void:
	var cap := Color("#d7824d") if variant == 0 else Color("#ae7c80")
	var stem := Color("#dbbd91")
	if luminous:
		cap = Color("#67e3cd") if variant == 0 else Color("#bd86fc")
		stem = Color("#72929e")
	var sides: int = [16, 9, 6][tier]
	for i: int in range(4 - tier):
		var heading: float = i * 2.39 + variant
		var outward := Vector3(cos(heading), 0.0, sin(heading))
		var foot: Vector3 = outward * 0.18 * i
		var height: float = 0.61 - 0.105 * i
		var head: Vector3 = foot + outward * (0.09 + 0.019 * i) + Vector3.UP * height
		var spread: float = (0.295 - 0.033 * i) * (1.0 - variant * 0.10)
		if luminous:
			mesh.material_kind = MaterialIds.Kind.BARK
		mesh.tube(PackedVector3Array([foot - Vector3.UP * 0.20, foot,
				foot.lerp(head, 0.53) - outward * 0.025, head]),
				PackedFloat32Array([spread * 0.26, spread * 0.26, spread * 0.17, spread * 0.15]), 6, stem, 0.70)
		if luminous:
			mesh.material_kind = MaterialIds.Kind.PETAL
		mesh.tube(PackedVector3Array([head - Vector3.UP * 0.05, head - Vector3.UP * 0.020,
				head + Vector3.UP * 0.026, head + Vector3.UP * (0.13 + 0.035 * variant),
				head + Vector3.UP * (0.18 + 0.075 * variant)]),
				PackedFloat32Array([spread * 0.15, spread * 0.89, spread, spread * 0.75, spread * 0.18]),
				sides, cap.lightened(i * 0.035), 1.0)


static func agave(mesh: Builder, variant: int, tier: int) -> void:
	var shade := Color("#4e7f83") if variant == 0 else Color("#597f69")
	var light := Color("#b0d3b1") if variant == 0 else Color("#d5cf92")
	for i: int in range([10, 7, 5][tier]):
		var angle: float = i * 2.40 + variant * 0.79
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var reach: float = 0.46 + (i % 4) * 0.24
		var height: float = 1.0 - (i % 4) * 0.18 + variant * 0.13
		var root: Vector3 = outward * 0.021
		var elbow: Vector3 = outward * reach * 0.50 + Vector3.UP * height * 0.58
		var tip: Vector3 = outward * reach + Vector3.UP * height
		var edge: Vector3 = outward.cross(Vector3.UP) * (0.087 + (i % 3) * 0.018)
		var crease: Vector3 = elbow + Vector3.UP * 0.075
		if tier == 0:
			var shoulder: Vector3 = elbow.lerp(tip, 0.42) + Vector3.UP * 0.055
			var rib: Vector3 = shoulder + Vector3.UP * 0.068
			var normal: Vector3 = (Vector3.UP - outward * 0.68).normalized()
			var lit: Color = shade.lerp(light, 0.66)
			for hand: float in [-1.0, 1.0]:
				var outer: Vector3 = elbow + edge * hand
				var rim: Vector3 = shoulder + edge * hand * 0.67
				var flank: Color = shade.lerp(light, 0.27 + hand * 0.13)
				var normals := PackedVector3Array([normal, normal, normal])
				mesh.painted_triangle(root, outer, crease, normals, PackedColorArray([shade, flank, lit]), 0.52)
				mesh.painted_triangle(outer, rim, crease, normals, PackedColorArray([flank, flank, lit]), 0.52)
				mesh.painted_triangle(crease, rim, rib, normals, PackedColorArray([lit, flank, lit]), 0.52)
				mesh.painted_triangle(rib, rim, tip, normals, PackedColorArray([lit, flank, light]), 0.52)
			continue
		mesh.triangle(root, elbow + edge, crease, Vector3.UP, shade.lerp(light, 0.37))
		mesh.triangle(crease, elbow + edge, tip, Vector3.UP, shade.lerp(light, 0.56))
		mesh.triangle(root, crease, elbow - edge, Vector3.UP, shade)
		mesh.triangle(crease, tip, elbow - edge, Vector3.UP, shade.lerp(light, 0.22))



static func paddle_cactus(mesh: Builder, variant: int, tier: int) -> void:
	var mid := Color("#769b77") if variant == 0 else Color("#8c9e64")
	var light := Color("#b6c986") if variant == 0 else Color("#cbc580")
	_crown(mesh, Vector3(0.0, 0.31, 0.0), Vector3(0.35, 0.43, 0.20), mid, light, 0.36, tier, false)
	for arm: int in range([3, 3, 2][tier]):
		var sign_x: float = -1.0 if arm % 2 == 0 else 1.0
		var x: float = sign_x * (0.39 + 0.15 * int(arm == 2))
		var y: float = 0.72 + arm * 0.21 + variant * (0.19 if arm == 1 else 0.0)
		var center := Vector3(x, y, 0.09 - 0.13 * arm)
		var lower := Vector3(sign_x * (0.18 + 0.08 * int(arm == 2)), y - 0.32, center.z * 0.8)
		mesh.tube(PackedVector3Array([lower, center]), PackedFloat32Array([0.12, 0.09]), 4, mid, 0.66)
		_crown(mesh, center, Vector3(0.26 - arm * 0.011, 0.39 - arm * 0.025, 0.14),
				mid.lightened(arm * 0.05), light, arm * 2.4 + 0.27, tier, false)
		if tier == 0 and arm == variant:
			mesh.material_kind = MaterialIds.Kind.PETAL
			_crown(mesh, center + Vector3.UP * 0.37, Vector3(0.10, 0.11, 0.10),
					Color("#c26b72"), Color("#f5b57a"), 1.3, 2, false)
			mesh.material_kind = MaterialIds.Kind.CACTUS
