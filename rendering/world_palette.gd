extends RefCounted

const Climate = preload("res://procedural/biomes/climate.gd")
const Math = preload("res://core/mathematics/world_math.gd")

enum Overlay { OFF, BIOME, ALTITUDE, TEMPERATURE, HUMIDITY, GROWTH, ROCK }

const DEEP_GRASS := Color("#45632e")
const GOLD_GRASS := Color("#a1c94a")
const PALE_GRASS := Color("#cfdb79")
const FOREST_SOIL := Color("#c9ae77")
const FOREST_ROCK := Color("#74796b")
const SAND_LIGHT := Color("#f0d99a")
const SAND_GOLD := Color("#ddb66d")
const SAND_SHADE := Color("#bd8e4f")
const DESERT_ROCK := Color("#a76543")


static func ground(e: Climate.Sample, tint: float, amplitude: float, overlay: Overlay = Overlay.OFF) -> Color:
	match overlay:
		Overlay.BIOME:
			return Color("#42742f").lerp(Color("#f0b75b"), e.desert)
		Overlay.ALTITUDE:
			return Color("#405797").lerp(Color("#fff1ce"), Math.unit_range(e.altitude, -amplitude, amplitude * 1.6))
		Overlay.TEMPERATURE:
			return Color("#4655a6").lerp(Color("#f47846"), e.temperature)
		Overlay.HUMIDITY:
			return Color("#cc9439").lerp(Color("#426dc2"), e.humidity)
		Overlay.GROWTH:
			return Color("#34302a").lerp(Color("#b6f273"), e.growth)
		Overlay.ROCK:
			return Color("#29252d").lerp(Color("#efbe9e"), e.exposure)
	var grass: Color = DEEP_GRASS.lerp(GOLD_GRASS, clampf(tint * 0.73 + e.humidity * 0.36, 0.0, 1.0))
	var elevation: float = Math.smooth_range(e.altitude, amplitude * 0.15, amplitude)
	grass = grass.lerp(PALE_GRASS, elevation * 0.31)
	var bare: float = Math.smooth_range(e.slope + (1.0 - tint) * 0.036, 0.058, 0.23)
	var stone: float = Math.smooth_range(e.exposure, 0.40, 0.91)
	var wooded: Color = grass.lerp(FOREST_SOIL, bare * 0.75).lerp(FOREST_ROCK, stone * 0.83)
	var sand: Color = SAND_SHADE.lerp(SAND_GOLD, tint).lerp(SAND_LIGHT, (tint * 0.45 + elevation * 0.20))
	sand = sand.lerp(DESERT_ROCK, stone)
	return wooded.lerp(sand, e.desert)
