extends RefCounted

const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const RECIPES_PER_BIOME: int = 6
const BIOME_COUNT: int = 12
const PRISM: int = 16
const GLASS: int = 20
const ORE: int = 21
const GLOW_GLASS: int = 22

const SWATCHES := [
	["#287d79", "#9adbd4", "#edf1df", "#77b0e4"],
	["#983b37", "#f29c43", "#ffe38a", "#d16842"],
	["#17604f", "#43ae77", "#b6eda9", "#329eac"],
	["#395884", "#40c1bd", "#ffaeac", "#d782ad"],
	["#47377f", "#a591ea", "#f0e9ff", "#6ba5de"],
	["#804653", "#d88b63", "#fce3a7", "#ae7084"],
	["#3c6396", "#99c8e9", "#ecf6fa", "#65d2dd"],
	["#3965a3", "#8ae6ed", "#f0feff", "#72aee8"],
	["#454c8b", "#9185d8", "#e1d9f5", "#6e9bca"],
	["#9d4534", "#ec9a34", "#ffe485", "#cf623f"],
	["#184d62", "#459c87", "#8cd3be", "#287ca3"],
	["#5347ab", "#48dfbf", "#f0fc9b", "#e880f0"],
]
const SHAPES: Array[int] = [0, 1, 2, 3, 0, 2]
const GROUPS: Array[int] = [0, 1, 2, 2, 1, 0]
const PROFILES: Array[int] = [PRISM, GLASS, ORE, GLASS, ORE, PRISM]
# Height, breadth, stem divergence. Applied before the common family silhouette.
const HABIT: Array[Vector3] = [Vector3(0.94, 1.03, 0.95), Vector3(1.20, 0.79, 0.71), Vector3(0.82, 1.19, 1.16),
	Vector3(0.93, 0.93, 1.31), Vector3(1.36, 1.03, 0.86), Vector3(0.84, 1.15, 0.85), Vector3(1.06, 0.87, 0.69),
	Vector3(1.15, 0.74, 1.27), Vector3(0.94, 1.12, 1.02), Vector3(0.79, 1.24, 0.84), Vector3(0.72, 1.11, 1.26),
	Vector3(1.12, 0.94, 1.47)]


@warning_ignore("integer_division")
static func biome_of(variant: int) -> int:
	return variant / RECIPES_PER_BIOME


static func palette(biome: int, recipe: int) -> PackedColorArray:
	var hue := Color(SWATCHES[biome][1])
	var accent := Color(SWATCHES[biome][3])
	var light := Color(SWATCHES[biome][2])
	var dark := Color(SWATCHES[biome][0])
	return PackedColorArray([dark.lerp(accent, recipe * 0.065),
			[hue, accent, hue.lerp(dark, 0.28), accent.lerp(hue, 0.38), hue.lerp(light, 0.46), accent.lerp(light, 0.32)][recipe],
			light.lerp(hue if recipe % 2 == 0 else accent, 0.16 + float(recipe % 3) * 0.12)])


static func generate(mesh: Builder, variant: int, tier: int) -> void:
	var biome: int = biome_of(variant)
	var recipe: int = variant % RECIPES_PER_BIOME
	var shape: int = SHAPES[recipe]
	var group: int = GROUPS[recipe]
	var habit: Vector3 = HABIT[biome]
	var colors: PackedColorArray = palette(biome, recipe)
	mesh.material_kind = 13 if biome in [1, 9] else 4
	var bed: Color = Color("#685044") if biome in [1, 9] else Color("#434a59")
	_shard(mesh, Vector3.DOWN * 0.65, Vector3.UP, Vector2(0.94, 1.03 if group == 1 else 0.87),
			6 if tier == 0 else 5, 2, recipe * 0.7, PackedColorArray([bed.darkened(0.24), bed, bed.lightened(0.14)]), false)
	mesh.material_kind = GLOW_GLASS if biome == BIOME_COUNT - 1 and PROFILES[recipe] == GLASS else PROFILES[recipe]
	var pieces: int = [5, 6, 4][group] - tier
	if biome == 4:
		pieces += 1
	for index: int in range(pieces):
		var angle: float = index * 2.399 + recipe * 0.53
		var ray := Vector3(cos(angle), 0.0, sin(angle))
		var spacing: float = (0.44 + index * 0.15) if index > 0 else 0.0
		var offset: Vector3 = ray * spacing
		if group == 1:
			offset = Vector3((1.0 if index % 2 == 0 else -1.0) * spacing, 0.0, sin(index * 1.4) * spacing * 0.35)
		elif group == 2:
			offset *= 0.63
		var relative: float = 1.0 if index == 0 else 0.74 - index * 0.08
		var height: float = [2.75, 1.19, 2.07, 3.12][shape] * relative * habit.x
		var width: float = [0.43, 0.84, 0.68, 0.40][shape] * lerpf(0.40, 1.0, relative) * habit.y
		var axis: Vector3 = (Vector3.UP + ray * ((0.10 + spacing * (0.61 if group == 0 else 0.37)) * habit.z)).normalized()
		var phase: float = angle + float(biome % 3) * 0.37
		var origin: Vector3 = offset - Vector3.UP * (0.26 + spacing * 0.24)
		var sides: int = [6, 5, 5 + index % 3, 5][shape] - int(tier == 2)
		_shard(mesh, origin, axis, Vector2(height, width), sides, shape, phase, colors, tier == 0)
		if shape == 3 and index == 0:
			for branch: int in range(2 if tier < 2 else 1):
				var bearing: float = angle + float(branch) * 2.75
				var direction := Vector3(cos(bearing), 0.0, sin(bearing))
				_shard(mesh, origin + axis * height * (0.37 + branch * 0.13),
						(axis * 0.63 + direction * 0.79).normalized(), Vector2(height * 0.57, width * 0.56),
						sides, 0, bearing, colors, tier == 0)


static func _shard(mesh: Builder, origin: Vector3, axis: Vector3, size: Vector2, sides: int,
		shape: int, phase: float, colors: PackedColorArray, detail: bool) -> void:
	var across: Vector3 = axis.cross(Vector3.FORWARD).normalized()
	var depth: Vector3 = axis.cross(across)
	var levels := PackedFloat32Array([0.0, 0.34, 0.79] if detail else [0.0, 0.79])
	var rings: Array[PackedVector3Array] = []
	for level: float in levels:
		var ring := PackedVector3Array()
		var flare: float = lerpf(0.76, 1.0, smoothstep(0.0, 0.34, level))
		if shape == 2:
			flare *= 1.0 + 0.24 * sin(PI * level)
		for side: int in range(sides):
			var angle: float = TAU * side / sides + phase + level * (0.38 if shape == 2 else 0.0)
			var uneven: float = 1.0 + (0.30 if shape == 2 else 0.07) * sin(side * 2.61 + phase)
			var offset: Vector3 = across * cos(angle) + depth * sin(angle) * (0.57 if shape == 1 else 1.0)
			ring.append(origin + axis * size.x * (level + 0.09 * level * sin(angle * 2.0))
					+ offset * size.y * uneven * flare)
		rings.append(ring)
	var cap: Vector3 = origin + axis * size.x + across * size.y * (0.54 if shape == 1 else 0.22) * cos(phase)
	var last: PackedVector3Array = rings.back()
	for side: int in range(sides):
		var next: int = (side + 1) % sides
		var outward: Vector3 = (last[side] + last[next]) * 0.5 - origin - axis * size.x * 0.79
		var facet: float = 0.15 + 0.27 * (0.5 + 0.5 * sin(side * 1.75 + phase))
		var root: Color = colors[0].lerp(colors[1], facet)
		var core: Color = colors[1].lerp(colors[2], facet * 0.54)
		var ridge: Color = colors[1].lerp(colors[2], facet + 0.27)
		for row: int in range(rings.size() - 1):
			var low: PackedVector3Array = rings[row]
			var high: PackedVector3Array = rings[row + 1]
			var bottom: Color = root if row == 0 else core
			var top: Color = core if row == 0 and detail else ridge
			_face(mesh, low[side], low[next], high[side], outward, PackedColorArray([bottom, bottom, top]))
			_face(mesh, low[next], high[next], high[side], outward, PackedColorArray([bottom, top, top]))
		_face(mesh, last[side], last[next], cap, outward + axis, PackedColorArray([ridge, ridge, colors[2]]))


static func _face(mesh: Builder, a: Vector3, b: Vector3, c: Vector3, outward: Vector3, colors: PackedColorArray) -> void:
	var normal: Vector3 = outward.normalized()
	mesh.painted_triangle(a, b, c, PackedVector3Array([normal, normal, normal]), colors, 0.0)
