extends RefCounted

const Generator = preload("res://procedural/geometry/procedural_material_generator.gd")
const SIDE: int = 64
const DARK := [Color("#498345"), Color("#ac552f"), Color("#342b21"), Color("#803f39"), Color("#253f32"),
		Color("#644237"), Color("#263c3e"), Color("#667e92"), Color("#414f71"), Color("#984336"),
		Color("#182d2a"), Color("#24274a")]
const LIGHT := [Color("#a4c970"), Color("#f1ca78"), Color("#62763b"), Color("#557e50"), Color("#67824b"),
		Color("#ba8f53"), Color("#7b876e"), Color("#c5e1ec"), Color("#aebbc7"), Color("#d8bd60"),
		Color("#586746"), Color("#4e7990")]
const WATER := [Color("#59ab9b"), Color("#709990"), Color("#387d66"), Color("#4bbbb0"), Color("#427c82"),
		Color("#5e9297"), Color("#568ca5"), Color("#89bdd8"), Color("#5e96c8"), Color("#839878"),
		Color("#183b38"), Color("#4b62a2")]
const GROUND_STYLE := [0, 1, 2, 3, 2, 4, 2, 5, 6, 4, 7, 8]
const SCALE := [1.50, 1.00, 1.25, 1.75, 1.00, 1.50, 1.25, 1.25, 2.00, 1.00, 0.75, 1.25]


static func water_style(weights: PackedFloat32Array) -> Vector4:
	var style := Vector4.ZERO
	for id: int in range(weights.size()):
		var color: Color = WATER[id]
		style += Vector4(color.r, color.g, color.b, 0.72 if id == 10 else 0.35) * weights[id]
	return style


static func bake() -> Array[Image]:
	var images: Array[Image] = []
	for id: int in range(DARK.size()):
		var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		var noise: FastNoiseLite = Generator.NoiseFactory.create(6319 + id * 53, "regional_ground", 1.0, 3)
		for y: int in range(SIDE):
			for x: int in range(SIDE):
				var uv := Vector2(x, y) / SIDE
				var wash: float = Generator._periodic(noise, uv, Vector2(5, 5))
				var fine: float = Generator._periodic(noise, uv + Vector2(0.32, 0.67), Vector2(19, 15))
				var bed: float = _surface(GROUND_STYLE[id], uv, wash, fine)
				var glow: float = 0.0
				if id == 11:
					glow = smoothstep(0.07, 0.26, wash) * smoothstep(0.55, 0.83, bed)
				var color: Color = DARK[id].lerp(LIGHT[id], bed)
				color.a = glow
				image.set_pixel(x, y, color)
		image.generate_mipmaps()
		images.append(image)
	return images


static func _surface(style: int, uv: Vector2, wash: float, fine: float) -> float:
	match style:
		0: return smoothstep(-0.30, 0.37, wash + fine * 0.55)
		1: return 0.32 + 0.60 * smoothstep(-0.66, 0.79, sin(TAU * (uv.y * 6.0 + uv.x * 2.0) + wash * 6.0) + fine * 0.20)
		2: return smoothstep(-0.16, 0.44, wash * 1.15 + absf(fine) * 0.91)
		3: return clampf(0.50 + wash * 1.13 - smoothstep(0.15, 0.40, absf(fine)) * 0.34, 0.0, 1.0)
		4: return smoothstep(-0.22, 0.39, fine + wash * 0.82) * 0.62 + smoothstep(-0.31, 0.43, wash) * 0.38
		5: return 0.34 + smoothstep(-0.23, 0.39, wash - absf(fine) * 0.53) * 0.66
		6: return smoothstep(-0.41, 0.28, fine + wash * 0.46 + 0.22 * sin(TAU * (uv.x * 5.0 + uv.y * 3.0) + wash * 3.0))
		7: return 0.16 + 0.68 * smoothstep(-0.42, 0.40, wash + fine * 0.16)
		_: return smoothstep(-0.34, 0.36, wash * 0.79 + fine * 0.95)
