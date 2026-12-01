extends RefCounted

enum Kind { GRASS, MOSS, EARTH, SAND, ROCK, BARK, LEAF, DRY, CACTUS, LEAF_LITTER, DESERT_GRAVEL }

const Palette = preload("res://procedural/geometry/material_palette.gd")
const Cells = preload("res://procedural/geometry/material_cell_field.gd")

const STONE_GROUT := Color("#39484b")
const EARTH_GROUT := Color("#654c3e")
const BARK_GROUT := Color("#443039")
const LEAF_BED := Color("#293d35")
const DRY_BED := Color("#625042")


static func sample(kind: int, uv: Vector2, broad: float, warp: float, fine: float, cells: Cells) -> Color:
	match kind:
		Kind.GRASS, Kind.MOSS:
			var stone: Color = _plates(Kind.ROCK, cells.sample(uv, 0.25), fine * 0.44)
			var green: float = smoothstep(-0.27, 0.39, broad + warp * 0.28 + fine * 0.11)
			var opening: float = smoothstep(0.075, 0.31, -broad + warp * 0.32 + fine * 0.17)
			var cover: float = 1.0 - opening * (0.78 if kind == Kind.MOSS else 0.66)
			var leaf: Color = Palette.color_at(kind, 0.25 + green * 0.48 + fine * 0.17)
			var color: Color = stone.lerp(leaf, cover)
			color.a = lerpf(stone.a * 0.73, 0.34 + green * 0.26 + fine * 0.12, cover)
			return color
		Kind.EARTH:
			return _plates(kind, cells.sample(uv, 0.12), fine * 0.75)
		Kind.ROCK:
			return _plates(kind, cells.sample(uv, 0.22), fine)
		Kind.BARK:
			return _plates(kind, cells.sample(Vector2(uv.x + warp * 0.027, uv.y), 0.17), fine * 0.8)
		Kind.SAND:
			var phase: float = TAU * (uv.y * 8.0 + uv.x * 3.0) + broad * 4.1 + warp * 2.5
			var ridge: float = pow(0.5 + 0.5 * sin(phase), 2.2)
			var slip: float = sin(phase + 1.0) * (0.40 + ridge * 0.6)
			var strength: float = 0.38 + 0.62 * smoothstep(-0.46, 0.29, warp + broad * 0.18)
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
			gravel.a = 0.37 + broad * 0.14 + fine * 0.08 + chips * 0.25
			return gravel
		Kind.CACTUS:
			var rib: float = 0.5 + 0.5 * cos((uv.x * 6.0 + broad * 0.105) * TAU)
			var rows := Vector2(uv.x * 6.0, uv.y * 11.0)
			var offset: float = fposmod(floorf(rows.x + 0.5), 2.0) * 0.5
			var pore := Vector2(fposmod(rows.x + 0.5, 1.0) - 0.5, fposmod(rows.y + offset, 1.0) - 0.5)
			var pore_distance: float = (pore * Vector2(1.4, 1.0)).length()
			var rim: float = 1.0 - smoothstep(0.125, 0.23, pore_distance)
			var center: float = 1.0 - smoothstep(0.055, 0.13, pore_distance)
			var skin: Color = Palette.color_at(kind, 0.26 + rib * 0.44 + broad * 0.18 + fine * 0.07 + rim * 0.21)
			skin = skin.lerp(Color("#4c6652"), center * 0.73)
			skin.a = 0.28 + rib * 0.44 + rim * 0.085 - center * 0.09
			return skin
	return Color.WHITE


static func _plates(kind: int, plate: Vector4, fine: float) -> Color:
	var bevel: float = plate.x
	var glint: float = sin(plate.w * 18.0 + plate.y * 9.0) * fine
	var grain: float = fine * 0.14 + glint * 0.07
	var face: Color = Palette.color_at(kind, 0.27 + plate.y * 0.49 + grain)
	var mortar: Color = STONE_GROUT
	if kind == Kind.EARTH:
		mortar = EARTH_GROUT
	elif kind == Kind.BARK:
		mortar = BARK_GROUT
	var bevel_light: float = (1.0 - smoothstep(0.32, 1.0, bevel)) * maxf(0.0, -plate.z)
	var lip: Color = face.lerp(Palette.color_at(kind, 0.92), bevel_light * 0.70)
	var color: Color = mortar.lerp(lip, bevel)
	color.a = 0.24 + bevel * (0.27 + plate.y * 0.12) + grain * bevel * 0.34
	return color
