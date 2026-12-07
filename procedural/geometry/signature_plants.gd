extends RefCounted

const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const Models = preload("res://procedural/geometry/vegetation_models.gd")
const Kind = Models.MaterialIds.Kind
const FORMS_PER_BIOME: int = 4
const PALETTES := [
	["#3e6950", "#a8bf65", "#f2cf82"], ["#696141", "#acaa70", "#edaa5d"],
	["#265d50", "#72af6b", "#f1935e"], ["#286957", "#8bbf6c", "#f88fa0"],
	["#3b6460", "#93bb91", "#bd9bdb"], ["#4c6d46", "#adad6a", "#de9b70"],
	["#335d5c", "#8aab85", "#bddce5"], ["#46605e", "#8ba795", "#e6d4e5"],
	["#496260", "#9ba783", "#b7b5e9"], ["#615f38", "#b5b16a", "#f0a759"],
	["#28574f", "#75a18b", "#8ecdc6"], ["#2c5274", "#77d9cc", "#c39af7"],
]


@warning_ignore("integer_division")
static func biome_of(variant: int) -> int:
	return variant / FORMS_PER_BIOME


static func generate(mesh: Builder, middle: bool, variant: int, tier: int) -> void:
	var biome: int = biome_of(variant)
	var form: int = variant % FORMS_PER_BIOME
	var phase: float = float(biome % 4) * 0.64 + form * 1.31
	var shade := Color(PALETTES[biome][0])
	var light := Color(PALETTES[biome][1])
	var accent := Color(PALETTES[biome][2])
	if not middle:
		_ground(mesh, form, phase, tier, shade, light, accent, biome == 11)
		return
	match form:
		0:
			var lift: float = 1.37 if biome in [4, 11] else (0.43 if biome in [1, 7, 8] else 0.81)
			var top := Vector3(0.18, lift, -0.06)
			mesh.material_kind = 17 if biome == 11 else Kind.BARK
			_stem(mesh, Vector3.ZERO, top, Vector3(-0.11, lift * 0.5, 0.03), 0.135, shade)
			_crown_fern(mesh, top, phase, tier, shade, light)
		1:
			_spires(mesh, phase, tier, shade, light, accent, biome == 11)
		2:
			_rosette(mesh, Vector3.ZERO, phase, tier, 0.99, shade, light)
			_rosette(mesh, Vector3(0.06, 0.38, -0.02), phase + 0.78, tier, 0.66, shade, light)
		_:
			mesh.material_kind = Kind.BARK
			for index: int in range(3 if tier < 2 else 2):
				var ray: Vector3 = _ray(phase + index * 2.4)
				var top: Vector3 = ray * 0.58 + Vector3.UP * (0.57 + index * 0.17)
				_stem(mesh, Vector3.ZERO, top, top * 0.33 + Vector3.UP * 0.14, 0.052, shade.darkened(0.24))
				mesh.material_kind = Kind.LEAF
				Models._crown(mesh, top, Vector3(0.44, 0.26 + index * 0.05, 0.39), shade, light, phase + index, mini(tier + 1, 2), false)
				mesh.material_kind = Kind.BARK


static func _ground(mesh: Builder, form: int, phase: float, tier: int,
		shade: Color, light: Color, accent: Color, luminous: bool) -> void:
	match form:
		0:
			_rosette(mesh, Vector3.ZERO, phase, tier, 0.52, shade, light)
		1:
			mesh.material_kind = Kind.LEAF
			for sprig: int in range(3 if tier < 2 else 2):
				var ray: Vector3 = _ray(phase + sprig * 2.4)
				var top: Vector3 = ray * 0.23 + Vector3.UP * (0.18 + sprig * 0.07)
				_stem(mesh, Vector3.ZERO, top, top * 0.55, 0.018, shade)
				for leaf: int in range(3):
					var blade: Vector3 = _ray(phase + leaf * TAU / 3.0)
					Models._blade(mesh, top, top + blade * 0.11 + Vector3.UP * 0.025,
							top + blade * 0.22 + Vector3.UP * 0.02, blade, 0.092, shade, light, tier, true)
		2:
			mesh.material_kind = Kind.PETAL if luminous else Kind.LEAF
			for head: int in range(4 - tier):
				var ray: Vector3 = _ray(phase + head * 2.4)
				var crown: Vector3 = ray * head * 0.098 + Vector3.UP * 0.10
				Models._crown(mesh, crown, Vector3(0.21, 0.085 + head * 0.013, 0.16), shade,
						light.lerp(accent, 0.30), phase + head, mini(tier + 1, 2), false)
		_:
			_rosette(mesh, Vector3.ZERO, phase, tier, 0.30, shade, light)
			mesh.material_kind = Kind.LEAF
			_stem(mesh, Vector3.ZERO, Vector3.UP * 0.39, Vector3(0.053, 0.22, 0.0), 0.024, shade)
			mesh.material_kind = Kind.PETAL
			for index: int in range(5 - tier):
				var ray: Vector3 = _ray(phase + index * TAU / float(5 - tier))
				_petal(mesh, Vector3.UP * 0.39, ray, 0.15, 0.075, accent)


static func _crown_fern(mesh: Builder, top: Vector3, phase: float, tier: int, shade: Color, light: Color) -> void:
	mesh.material_kind = Kind.LEAF
	for index: int in range([7, 5, 4][tier]):
		var ray: Vector3 = _ray(phase + index * 2.4)
		var side: Vector3 = ray.cross(Vector3.UP)
		var elbow: Vector3 = top + ray * 0.39 + Vector3.UP * (0.38 + 0.08 * (index % 3))
		var tip: Vector3 = top + ray * (0.82 + 0.07 * (index % 3)) + Vector3.UP * 0.17
		Models._blade(mesh, top, elbow, tip, ray, 0.048, shade, light, tier, true)
		for row: int in range([5, 4, 2][tier]):
			var t: float = 0.19 + float(row) * 0.63 / float([4, 3, 1][tier])
			var joint: Vector3 = top.bezier_interpolate(elbow, elbow.lerp(tip, 0.53), tip, t)
			for sign_value: float in [-1.0, 1.0]:
				var line: Vector3 = (side * sign_value + ray * 0.65).normalized()
				_petal(mesh, joint, line, (1.0 - t) * 0.29, 0.055, shade.lerp(light, t))


static func _spires(mesh: Builder, phase: float, tier: int, shade: Color, light: Color, accent: Color, luminous: bool) -> void:
	_rosette(mesh, Vector3.ZERO, phase, tier, 0.55, shade, light)
	for index: int in range(3 if tier < 2 else 2):
		var ray: Vector3 = _ray(phase + index * 2.4)
		var tip: Vector3 = ray * 0.24 + Vector3.UP * (0.80 + index * 0.18)
		var bend: Vector3 = tip * 0.55 - ray * 0.06
		mesh.material_kind = 17 if luminous else Kind.LEAF
		_stem(mesh, Vector3.ZERO, tip, bend, 0.035, shade)
		mesh.material_kind = Kind.PETAL
		for level: int in range(4 - tier):
			var center: Vector3 = tip.lerp(bend, clampf(level * 0.12 / (tip.y - bend.y), 0.0, 1.0))
			var leaf: Vector3 = _ray(phase + level * 2.4)
			_bell(mesh, center, leaf, 0.079 + level * 0.01, accent.darkened(level * 0.063), tier)


static func _rosette(mesh: Builder, base: Vector3, phase: float, tier: int, size: float, shade: Color, light: Color) -> void:
	mesh.material_kind = Kind.LEAF
	for index: int in range([7, 5, 4][tier]):
		var ray: Vector3 = _ray(phase + index * 2.4)
		var lift: float = 0.34 + (index % 3) * 0.14
		Models._blade(mesh, base, base + (ray * 0.37 + Vector3.UP * lift) * size,
				base + (ray * 0.81 + Vector3.UP * lift * 0.41) * size, ray, size * 0.14, shade, light, tier, true)


static func _stem(mesh: Builder, a: Vector3, b: Vector3, bend: Vector3, width: float, shade: Color) -> void:
	mesh.tube(PackedVector3Array([a, bend, b]), PackedFloat32Array([width, width * 0.68, width * 0.26]), 5, shade, 0.74)


static func _petal(mesh: Builder, root: Vector3, ray: Vector3, reach: float, width: float, tint: Color) -> void:
	var axis: Vector3 = ray.cross(Vector3.UP) * width
	var pad: Vector3 = root + ray * reach * 0.48 + Vector3.UP * reach * 0.22
	var shoulder: Vector3 = root + ray * reach * 0.79 + Vector3.UP * reach * 0.14
	var end: Vector3 = root + (ray + Vector3.UP * 0.08) * reach
	for sign_value: float in [-1.0, 1.0]:
		var edge: Vector3 = axis * sign_value
		mesh.triangle(root, pad + edge * 0.78, pad, Vector3.UP, tint.darkened(0.22))
		mesh.triangle(pad, pad + edge * 0.78, shoulder + edge * 0.54, Vector3.UP, tint.darkened(0.08))
		mesh.triangle(pad, shoulder + edge * 0.54, end, Vector3.UP, tint.lightened(0.13))


static func _bell(mesh: Builder, base: Vector3, ray: Vector3, size: float, tint: Color, tier: int) -> void:
	var throat: Vector3 = base + ray * size * 0.72 + Vector3.DOWN * size * 0.44
	var lip: Vector3 = throat + (ray + Vector3.DOWN) * size * 0.65
	var side: Vector3 = ray.cross(Vector3.UP)
	var up: Vector3 = (ray + Vector3.UP).normalized()
	var sides: int = 6 - tier
	for index: int in range(sides):
		var a: float = TAU * index / sides
		var b: float = TAU * (index + 1) / sides
		var left: Vector3 = side * cos(a) + up * sin(a)
		var right: Vector3 = side * cos(b) + up * sin(b)
		var outward: Vector3 = left + right
		var narrow_a: Vector3 = throat + left * size * 0.39
		var narrow_b: Vector3 = throat + right * size * 0.39
		var rim_a: Vector3 = lip + left * size * 0.91
		var rim_b: Vector3 = lip + right * size * 0.91
		if tier < 2:
			mesh.triangle(base, narrow_a, narrow_b, outward, tint.darkened(0.31))
			mesh.triangle(rim_a, narrow_a, narrow_b, outward, tint)
		else:
			narrow_b = base
		mesh.triangle(rim_a, narrow_b, rim_b, outward, tint.lightened(0.17))


static func _ray(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))
