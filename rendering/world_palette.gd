extends RefCounted

const Art = preload("res://core/configuration/art_settings.gd")
const BaseStyle = preload("res://rendering/terrain_style.gd")
const Climate = preload("res://procedural/biomes/climate.gd")
const Math = preload("res://core/mathematics/world_math.gd")
const PaintedSky = preload("res://rendering/painted_sky.gd")

enum Overlay { OFF, BIOME, ALTITUDE, TEMPERATURE, HUMIDITY, GROWTH, ROCK }

const SHADE_GRASS := Color("#3d7758")
const SUN_GRASS := Color("#99b454")
const DRY_GRASS := Color("#acaa69")
const FOREST_SOIL := Color("#a38463")
const FOREST_ROCK := Color("#697e76")
const SAND_LIGHT := Color("#f1d18e")
const SAND_GOLD := Color("#d79e5a")
const SAND_SHADE := Color("#b57c54")
const DESERT_ROCK := Color("#a25f4b")
const BARK := Color("#896449")
const CACTUS := Color("#63896b")
const DRY_LEAVES := Color("#9b865b")
const LEAVES: Array[Color] = [Color("#83a654"), Color("#75a053"), Color("#91ac5b"), Color("#6b9b62"), Color("#96aa65")]
const PAINT_GRASS_COOL := Color("#33836b")
const PAINT_GRASS_SUN := Color("#c2dc5d")
const PAINT_GREEN_DRY := Color("#a7a46b")
const PAINT_EARTH := Color("#cdb182")
const PAINT_ROCK_COOL := Color("#516f9a")
const PAINT_SAND_SHADE := Color("#b97f68")
const PAINT_SAND_LIGHT := Color("#f4d38d")
const PAINT_TERRACOTTA := Color("#ad6b5d")
const NEUTRAL := Color("#9c9b7e")
const COOL_WASH := Color("#318477")
const SUN_WASH := Color("#d2df6b")
const DAMP_EARTH := Color("#82745f")
const ROCK_LICHEN := Color("#899b77")
const FOREST_TRAIL := Color("#e0be83")
const DESERT_WASH := Color("#ae7062")
const LIGHT_AXIS := Vector3(-0.52, 0.78, 0.36)
static var defaults := Art.new()

static func ground(e: Climate.Sample, tint: float, amplitude: float, overlay: Overlay = Overlay.OFF, normal: Vector3 = Vector3.UP, art: Art = null) -> Color:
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
	var look: Art = art if art != null else defaults
	var brush: float = clampf(lerpf(0.5, tint, look.terrain_variation), 0.0, 1.0)
	var lit: float = clampf((normal.dot(LIGHT_AXIS) - 0.32) * 1.18, 0.0, 1.0)
	var crest: float = Math.smooth_range(e.altitude, amplitude * 0.19, amplitude * 1.07)
	var dry: float = Math.smooth_range(e.desert, 0.12, 0.84) * look.transition
	var grass: Color = SHADE_GRASS.lerp(SUN_GRASS, clampf(brush * 0.60 + lit * 0.27 + e.humidity * 0.17, 0.0, 1.0))
	grass = grass.lerp(DRY_GRASS, clampf(dry * 0.74 + crest * 0.17, 0.0, 1.0))
	var bare: float = Math.smooth_range(e.slope + (1.0 - brush) * 0.048 + dry * 0.042, 0.052, 0.19)
	var stone: float = Math.smooth_range(e.exposure, 0.34, 0.82)
	var woods: Color = grass.lerp(FOREST_SOIL, bare * 0.79).lerp(FOREST_ROCK, stone * 0.84)
	var sand: Color = SAND_SHADE.lerp(SAND_GOLD, brush * 0.65 + lit * 0.24)
	sand = sand.lerp(SAND_LIGHT, brush * 0.25 + lit * 0.32 + crest * 0.12).lerp(DESERT_ROCK, stone * 0.90)
	var pigment: Color = woods.lerp(sand, e.desert)
	return tone(NEUTRAL.lerp(pigment, look.biome_palette), look)


static func painted_ground(e: Climate.Sample, tint: float, amplitude: float, normal: Vector3,
		art: Art = null, trail: float = 0.0) -> Color:
	var look: Art = art if art != null else defaults
	var wash: float = clampf(0.5 + (tint - 0.5) * look.terrain_variation, 0.0, 1.0)
	var sunlight: float = Math.smooth_range(normal.dot(LIGHT_AXIS), 0.46, 0.95)
	var hills: float = Math.smooth_range(e.altitude, -amplitude * 0.25, amplitude * 0.80)
	var dry_grass: float = Math.smooth_range(e.desert, 0.09, 0.82) * look.transition
	var meadow: Color = PAINT_GRASS_COOL.lerp(PAINT_GRASS_SUN,
			clampf(wash * 0.62 + sunlight * 0.38 + hills * 0.12 - e.humidity * 0.07, 0.0, 1.0))
	var pools: float = Math.smooth_range(wash, 0.28, 0.73)
	meadow = meadow.lerp(COOL_WASH, (1.0 - pools) * (0.28 + (1.0 - sunlight) * 0.31))
	meadow = meadow.lerp(SUN_WASH, pools * (0.13 + sunlight * 0.28))
	var bare: float = e.slope + (1.0 - wash) * 0.08 + dry_grass * 0.046 + (1.0 - e.humidity) * 0.039
	var soil: float = Math.smooth_range(bare, 0.10, 0.28)
	var outcrop: float = Math.smooth_range(e.exposure + (wash - 0.5) * 0.12, 0.34, 0.90)
	var earth: Color = DAMP_EARTH.lerp(PAINT_EARTH, wash * 0.54 + sunlight * 0.40)
	var rock: Color = PAINT_ROCK_COOL.lerp(Color("#c2c5b0"), sunlight * 0.62)
	rock = rock.lerp(ROCK_LICHEN, sunlight * pools * e.humidity * 0.22)
	meadow = meadow.lerp(PAINT_GREEN_DRY, dry_grass * 0.70).lerp(earth, soil * 0.86)
	meadow = meadow.lerp(rock, outcrop * 0.87)
	var dune: Color = PAINT_SAND_SHADE.lerp(PAINT_SAND_LIGHT, wash * 0.57 + sunlight * 0.29 + hills * 0.09)
	var mineral_wash: float = (1.0 - pools) * (0.48 - sunlight * 0.22)
	dune = dune.lerp(Color("#f8dd9c"), pools * sunlight * 0.33)
	dune = dune.lerp(PAINT_TERRACOTTA, maxf(outcrop * 0.86, mineral_wash))
	var terrain: Color = meadow.lerp(dune, e.desert)
	if trail > 0.0:
		terrain = terrain.lerp(FOREST_TRAIL.lerp(DESERT_WASH, e.desert), trail * lerpf(0.87, 0.34, e.desert))
	return tone(NEUTRAL.lerp(terrain, look.biome_palette), look)


static func wet_bank(pigment: Color, environment: Climate.Sample, water: float) -> Color:
	if water <= 0.0:
		return pigment
	var clay: Color = Color("#595b4b").lerp(Color("#89644e"), environment.desert)
	var saturated_soil: Color = Color("#627965").lerp(Color("#a37c57"), environment.desert)
	var mud: Color = saturated_soil.lerp(clay, smoothstep(0.40, 0.84, water))
	var wet_rock: Color = Color("#536777").lerp(Color("#7d635f"), environment.desert)
	var bank: Color = mud.lerp(wet_rock, smoothstep(0.28, 0.78, environment.exposure))
	return pigment.lerp(bank, water * 0.70)


static func tone(color: Color, look: Art) -> Color:
	var lightness: float = color.r * 0.299 + color.g * 0.587 + color.b * 0.114
	var chroma := Color(lightness, lightness, lightness).lerp(color, look.saturation)
	return Color(clampf(0.5 + (chroma.r - 0.5) * look.contrast, 0.0, 1.0),
			clampf(0.5 + (chroma.g - 0.5) * look.contrast, 0.0, 1.0),
			clampf(0.5 + (chroma.b - 0.5) * look.contrast, 0.0, 1.0), color.a)


static func atmosphere(environment: Environment, sun: DirectionalLight3D) -> void:
	BaseStyle.configure(environment, sun)
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#a6c9e1")
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_curve = 1.45
	environment.fog_sky_affect = 0.0
	sun.rotation_degrees = Vector3(-36.0, -53.0, 0.0)


static func light_and_depth(environment: Environment, sun: DirectionalLight3D, look: Art, horizon: float) -> void:
	var haze: Color = PaintedSky.NEAR_RIDGE.lerp(Color("#98abc3"), look.warmth * 0.42)
	environment.ambient_light_color = Color("#aac8f2").lerp(Color("#d9bfde"), look.warmth * 0.24)
	environment.ambient_light_energy = 0.64
	environment.fog_enabled = look.depth_enabled and look.fog > 0.0
	environment.fog_density = look.fog * 0.86
	environment.fog_light_color = haze
	environment.fog_depth_begin = horizon * 0.39
	environment.fog_depth_end = horizon * 1.38
	sun.light_color = Color("#e4e8ff").lerp(Color("#ffc788"), look.warmth)
	sun.light_energy = 0.99
