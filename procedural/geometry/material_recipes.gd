extends RefCounted

enum Kind { GRASS, MOSS, EARTH, SAND, ROCK, BARK, LEAF, DRY, CACTUS, LEAF_LITTER, DESERT_GRAVEL, MEADOW, SLATE, SANDSTONE, TRAIL, PETAL }

const Palette = preload("res://procedural/geometry/material_palette.gd")
const Cells = preload("res://procedural/geometry/material_cell_field.gd")

const LEAF_BED := Color("#293d35")
const DRY_BED := Color("#625042")


static func sample(kind: int, uv: Vector2, broad: float, warp: float, fine: float, cells: Cells) -> Color:
	match kind:
		Kind.GRASS, Kind.MOSS, Kind.MEADOW:
			var turf: float = smoothstep(-0.33, 0.30, broad + warp * 0.31 + fine * 0.12)
			var edge: float = smoothstep(0.07, 0.21, absf(broad + warp * 0.22))
			var pigment: Color = Palette.color_at(kind, 0.23 + turf * 0.60 + fine * 0.13)
			var exposed: float = smoothstep(0.11, 0.38, -broad + warp * 0.40 + fine * 0.19)
			var earth := Color("#827a50") if kind == Kind.MEADOW else Color("#536651")
			pigment = pigment.lerp(earth, exposed * (0.50 if kind == Kind.MOSS else 0.32))
			pigment.a = 0.32 + turf * 0.28 + (1.0 - edge) * 0.06 + fine * 0.06
			return pigment
		Kind.EARTH:
			var pebble: Vector4 = cells.sample(uv + Vector2(warp * 0.054, broad * 0.043), 0.16)
			var clay: Color = Palette.color_at(kind, 0.47 + broad * 0.50 + fine * 0.19)
			var grains: float = smoothstep(0.16, 0.51, fine + warp * 0.43)
			var stones: float = smoothstep(0.85, 1.0, pebble.x) * smoothstep(0.69, 0.92, pebble.y + broad * 0.18)
			clay = clay.lerp(Palette.color_at(kind, 0.25 + pebble.y * 0.56), stones * 0.66)
			clay = clay.lerp(Color("#dbba83"), grains * 0.23)
			clay.a = 0.37 + broad * 0.18 + fine * 0.09 + stones * 0.16
			return clay
		Kind.ROCK, Kind.SLATE, Kind.SANDSTONE:
			return _stone(kind, uv, broad, warp, fine, cells)
		Kind.TRAIL:
			var grit: Vector4 = cells.sample(uv, 0.14)
			var pebbles: float = smoothstep(0.62, 0.86, grit.x) * smoothstep(0.74, 0.93, grit.y + warp * 0.18)
			var dust: Color = Palette.color_at(kind, 0.54 + broad * 0.44 + fine * 0.16)
			dust = dust.lerp(Palette.color_at(kind, 0.20 + grit.y * 0.35), pebbles * 0.50)
			dust.a = 0.39 + broad * 0.13 + fine * 0.10 + pebbles * 0.13
			return dust
		Kind.PETAL:
			var crease: float = smoothstep(0.04, 0.36, fine + warp * 0.32)
			var bloom: Color = Palette.color_at(kind, 0.53 + broad * 0.29 + crease * 0.15)
			bloom.a = 0.49 + broad * 0.12 + crease * 0.07
			return bloom
		Kind.BARK:
			var grain := Vector2(uv.x + warp * 0.056 + broad * 0.023, uv.y + warp * 0.030)
			var flake: Vector4 = cells.sample(grain, 0.092)
			var split: float = (1.0 - flake.x) * smoothstep(0.15, 0.57, flake.y + broad * 0.71)
			var fiber: float = smoothstep(-0.16, 0.30, fine + broad * 0.29)
			var wood: Color = Palette.color_at(kind, 0.37 + flake.y * 0.28 + fiber * 0.27 - split * 0.29)
			wood.a = 0.43 + fiber * 0.16 + flake.y * 0.12 - split * 0.15
			return wood
		Kind.SAND:
			var phase: float = TAU * (uv.y * 8.0 + uv.x * 3.0) + broad * 4.1 + warp * 2.5
			var ridge: float = pow(0.5 + 0.5 * sin(phase), 2.2)
			var slip: float = sin(phase + 1.0) * (0.40 + ridge * 0.6)
			var strength: float = 0.16 + 0.66 * smoothstep(-0.28, 0.32, warp + broad * 0.36 + fine * 0.16)
			var sand: Color = Palette.color_at(kind, 0.56 + broad * 0.24 + slip * strength * 0.28 + fine * 0.07)
			sand.a = 0.37 + ridge * strength * 0.31 + broad * 0.14
			return sand
		Kind.LEAF, Kind.DRY:
			var bed: Color = LEAF_BED if kind == Kind.LEAF else DRY_BED
			bed = bed.lerp(Palette.color_at(kind, 0.35), 0.27 + broad * 0.24 + fine * 0.12)
			bed.a = 0.28 + broad * 0.16 + fine * 0.04
			return bed
		Kind.LEAF_LITTER:
			var soil: Color = Palette.color_at(kind, 0.29 + broad * 0.33 + fine * 0.11)
			soil.a = 0.30 + broad * 0.11 + fine * 0.10
			return soil
		Kind.DESERT_GRAVEL:
			var plate: Vector4 = cells.sample(uv, 0.19)
			var sand: Color = Palette.color_at(kind, 0.54 + broad * 0.36 + fine * 0.08)
			var flake: Color = Palette.color_at(kind, 0.26 + plate.y * 0.41 - plate.z * 0.18 + fine * 0.16)
			var chips: float = smoothstep(0.63, 0.92, plate.x) * smoothstep(0.35, 0.66, plate.y - broad * 0.25)
			var gravel: Color = sand.lerp(flake, chips * 0.82)
			gravel.a = 0.39 + broad * 0.12 + fine * 0.07 + chips * 0.15
			return gravel
		Kind.CACTUS:
			var rib: float = 0.5 + 0.5 * cos((uv.x * 6.0 + broad * 0.105) * TAU)
			var rows := Vector2(uv.x * 6.0 + broad * 0.20, uv.y * 11.0 + warp * 0.44 + fine * 0.14)
			var offset: float = fposmod(floorf(rows.x + 0.5), 2.0) * 0.5
			var pore := Vector2(fposmod(rows.x + 0.5, 1.0) - 0.5, fposmod(rows.y + offset, 1.0) - 0.5)
			var pore_distance: float = (pore * Vector2(1.4, 1.0)).length()
			var rim: float = (1.0 - smoothstep(0.125, 0.23, pore_distance)) * (0.68 + 0.32 * smoothstep(-0.29, 0.21, broad))
			var center: float = 1.0 - smoothstep(0.055, 0.13, pore_distance)
			var skin: Color = Palette.color_at(kind, 0.26 + rib * 0.44 + broad * 0.18 + fine * 0.07 + rim * 0.21)
			skin = skin.lerp(Color("#4c6652"), center * 0.73)
			skin.a = 0.28 + rib * 0.44 + rim * 0.085 - center * 0.09
			return skin
	return Color.WHITE


static func _stone(kind: int, uv: Vector2, broad: float, warp: float, fine: float, cells: Cells) -> Color:
	var seam_width: float = 0.075 if kind == Kind.ROCK else 0.051
	var face: Vector4 = cells.sample(uv, seam_width)
	var atmospheric: float = smoothstep(-0.32, 0.27, broad + warp * 0.37)
	var plane: float = smoothstep(0.15, 0.86, face.y + warp * 0.33)
	var shade: float = 0.25 + atmospheric * 0.30 + plane * 0.29 + fine * 0.10
	if kind != Kind.ROCK:
		var alignment: float = uv.y * (8.0 if kind == Kind.SLATE else 11.0) + uv.x * (5.0 if kind == Kind.SLATE else 2.0)
		var fragment: float = sin(TAU * alignment + broad * 5.8 + warp * 2.8)
		var interrupted: float = smoothstep(-0.32, 0.37, warp - fine * 0.26)
		shade += fragment * interrupted * (0.14 if kind == Kind.SLATE else 0.105)
	var crack: float = (1.0 - face.x) * smoothstep(0.05, 0.58, face.y + broad * 0.57)
	var chipped: float = (1.0 - smoothstep(0.84, 1.0, face.x)) * maxf(0.0, -face.z)
	var pigment: Color = Palette.color_at(kind, shade - crack * 0.23 + chipped * 0.17)
	pigment.a = 0.39 + atmospheric * 0.13 + plane * 0.18 + fine * 0.08 - crack * 0.12
	return pigment
