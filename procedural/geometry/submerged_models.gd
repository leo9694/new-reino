extends RefCounted

const Habitat = preload("res://procedural/biomes/aquatic_habitat.gd")
const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const Models = preload("res://procedural/geometry/vegetation_models.gd")
const Kind = Models.MaterialIds.Kind
const Form = Habitat.Form
const GLOW: int = 23


@warning_ignore("integer_division")
static func generate(mesh: Builder, variant: int, tier: int, organ: int = -1) -> void:
	var profile: int = variant / Form.size()
	var form: int = variant % Form.size()
	var aquatic: Color = Habitat.WATER_TINTS[profile]
	var shade: Color = Color("#285842").lerp(aquatic, 0.63).darkened(0.16)
	var light: Color = Color("#9fbd6f").lerp(aquatic.lightened(0.32), 0.62)
	mesh.material_kind = organ if organ >= 0 else (GLOW if profile == 11 else Kind.LEAF)
	if form == Form.MOSS:
		for i: int in range(3 - int(tier > 0)):
			var center: Vector3 = _axis(i * 2.4) * i * 0.18 + Vector3.UP * 0.08
			Models._crown(mesh, center, Vector3(0.23, 0.10, 0.21), shade, light, i, mini(tier + 1, 2), false)
		return
	if form == Form.FLOATING:
		for i: int in range(3):
			var ray: Vector3 = _axis(i * 2.4)
			var center: Vector3 = ray * (0.16 + i * 0.11)
			for j: int in range(7 - tier):
				var a: float = j * TAU / (8 - tier)
				var b: float = (j + 1) * TAU / (8 - tier)
				mesh.triangle(center + Vector3.DOWN * 0.03, center + _axis(a) * 0.26, center + _axis(b) * 0.26,
						Vector3.UP, shade.lerp(light, 0.45 + 0.3 * cos(a)))
		return
	var stand: bool = form in [Form.KELP, Form.STEM, Form.EMERGENT, Form.FLOWER, Form.SPIRAL, Form.LUMINOUS]
	var length: float = [0.45, 0.78, 2.45, 0.97, 0.48, 0.0, 0.76, 0.12, 0.76, 0.73, 1.07, 1.18][form]
	var buds: int = (3 - int(tier == 2)) if stand else (8 - tier * 2)
	for shoot: int in range(buds):
		var angle: float = shoot * 2.399 + profile * 0.35
		var ray: Vector3 = _axis(angle)
		var height: float = length * (1.0 - shoot * (0.15 if stand else 0.052))
		var start: Vector3 = ray * 0.075 * shoot
		var elbow: Vector3 = start + ray * (0.23 if stand else 0.38) + Vector3.UP * height * 0.56
		var tip: Vector3 = start + ray * (0.31 if stand else 0.54) + Vector3.UP * height
		if not stand:
			var blade: float = [0.019, 0.20, 0.0, 0.0, 0.17, 0.0, 0.0, 0.0, 0.041, 0.0, 0.0, 0.0][form]
			Models._blade(mesh, start, elbow, tip, ray, blade, shade, light, tier, true)
			continue
		mesh.tube(PackedVector3Array([start, elbow, tip]), PackedFloat32Array([0.043, 0.028, 0.009]), 4, shade, 0.76)
		for leaf: int in range((7 if form == Form.KELP else 5) - tier):
			var t: float = 0.30 + leaf * (0.10 if form == Form.KELP else 0.14)
			var attach: Vector3 = start.lerp(elbow, t * 2.0) if t < 0.5 else elbow.lerp(tip, (t - 0.5) * 2.0)
			var direction: Vector3 = _axis(angle + leaf * (1.39 if form == Form.SPIRAL else 2.399))
			var reach: float = (0.54 if form == Form.KELP else 0.32) * (1.1 - t * 0.62)
			Models._blade(mesh, attach, attach + direction * reach * 0.56 + Vector3.UP * 0.11,
					attach + direction * reach, direction, 0.093 if form == Form.KELP else 0.074, shade, light, tier, true)
		if form in [Form.FLOWER, Form.EMERGENT, Form.LUMINOUS]:
			var bloom: Color = Color("#df8cbb") if form == Form.FLOWER else (Color("#be915d") if form == Form.EMERGENT else Color("#a1d9ff"))
			Models._crown(mesh, tip, Vector3(0.090, 0.12, 0.09), shade, bloom, angle, 2, false)


static func _axis(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))
