extends RefCounted
## Global atlas for inspection. A fixed raster stays small at every world size.

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Atlas = Field.Climate.Atlas
const Basins = preload("res://procedural/hydrology/watershed_generator.gd")
const SIDE: int = 128
const TITLES: Array[String] = ["Continente", "Altitude", "Relevo", "Biomas", "Hidrologia regional",
		"Regiões ecológicas", "Potencial vegetal", "Simulação ativa"]

var maps: Array[Image] = []
var area_land_km2: float
var area_sea_km2: float


static func build_travel_map(settings: Settings, atlas: Atlas = null) -> Image:
	var field := Field.new(settings, atlas)
	atlas = field.climate.atlas
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	var half: Vector2 = field.geography.half_extent
	var step: Vector2 = half * 2.0 / SIDE
	for y: int in range(SIDE):
		for x: int in range(SIDE):
			var point: Vector2 = (Vector2(x, y) + Vector2.ONE * 0.5) * step - half
			var height: float = field.height(point.x, point.y)
			var color := Color("#203b56").lerp(Color("#4d8f9d"), smoothstep(-70.0, Field.Geography.SEA_LEVEL, height))
			if height >= Field.Geography.SEA_LEVEL and atlas != null:
				color = Atlas.COLORS[atlas.region_at(point)]
			elif height >= Field.Geography.SEA_LEVEL:
				var climate: Field.Climate.Sample = field.climate.sample(point.x, point.y, height, 1.0)
				var grass: Color = Color("#a1b77e").lerp(Color("#416e54"), climate.growth)
				var sand: Color = Color("#d7b98b").lerp(Color("#af906b"), climate.growth * 0.8)
				var ground: Color = grass.lerp(sand, climate.desert)
				ground = ground.lerp(Color("#a7aebe"), smoothstep(18.0, 48.0, height) * 0.7)
				color = Color("#e1d1a1").lerp(ground, smoothstep(Field.Geography.SEA_LEVEL, -39.0, height))
			image.set_pixel(x, y, color)
	return image


static func build(settings: Settings) -> RefCounted:
	var field := Field.new(settings)
	var atlas: Atlas = field.climate.atlas
	var result := new()
	var size: Vector2 = field.geography.half_extent * 2.0
	var step: Vector2 = size / SIDE
	var heights := PackedFloat32Array()
	heights.resize(SIDE * SIDE)
	for y: int in range(SIDE):
		for x: int in range(SIDE):
			var p: Vector2 = (Vector2(x, y) + Vector2.ONE * 0.5) * step - field.geography.half_extent
			heights[y * SIDE + x] = field.height(p.x, p.y)
	for title: String in TITLES:
		result.maps.append(Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8))
	var land: int = 0
	for y: int in range(SIDE):
		for x: int in range(SIDE):
			var pixel := Vector2i(x, y)
			var p: Vector2 = (Vector2(pixel) + Vector2.ONE * 0.5) * step - field.geography.half_extent
			var height: float = heights[y * SIDE + x]
			var sea: bool = height < Field.Geography.SEA_LEVEL
			land += int(not sea)
			var blue: Color = Color("#263e65").lerp(Color("#4b8caf"), smoothstep(-73.0, -43.0, height))
			var tone: float = smoothstep(-43.0, 64.0, height)
			var coast: Color = Color("#d2bc83").lerp(Color("#487a65"), smoothstep(-44.0, -32.0, height))
			var terrain: Color = coast.lerp(Color("#a3a5ba"), tone * 0.82) if not sea else blue
			result.maps[0].set_pixelv(pixel, terrain)
			result.maps[1].set_pixelv(pixel, Color("#566949").lerp(Color("#fff5d3"), tone) if not sea else blue)
			var dx: float = heights[y * SIDE + mini(SIDE - 1, x + 1)] - heights[y * SIDE + maxi(0, x - 1)]
			var dz: float = heights[mini(SIDE - 1, y + 1) * SIDE + x] - heights[maxi(0, y - 1) * SIDE + x]
			result.maps[2].set_pixelv(pixel, terrain.lightened(clampf((dz - dx) * 0.011, -0.48, 0.48)))
			var desert: float = field.climate.desert_weight(p.x, p.y)
			var biome_color: Color = Atlas.COLORS[atlas.region_at(p)] if atlas != null else Color("#3f9970").lerp(Color("#d9a363"), desert)
			result.maps[3].set_pixelv(pixel, biome_color if not sea else blue)
			result.maps[4].set_pixelv(pixel, terrain.darkened(0.31) if not sea else blue)
			var region := Vector2i((p / Field.Geography.ECO_METERS).floor())
			var tile: float = float(posmod(region.x + region.y, 2)) * 0.19
			result.maps[5].set_pixelv(pixel, terrain.lightened(tile) if not sea else blue)
			var wet: float = field.climate.humidity(p.x, p.y)
			var cover: float = wet * (1.0 - desert * 0.55) * (1.0 - smoothstep(44.0, 104.0, height))
			result.maps[6].set_pixelv(pixel, Color("#ae895c").lerp(Color("#61b166"), cover) if not sea else blue)
			result.maps[7].set_pixelv(pixel, terrain.darkened(0.18))
	var basins := Basins.new(field, settings)
	var first: Vector2i = Basins.key_at(-field.geography.half_extent)
	var end: Vector2i = Basins.key_at(field.geography.half_extent - Vector2.ONE)
	for z: int in range(first.y, end.y + 1):
		for x: int in range(first.x, end.x + 1):
			var key := Vector2i(x, z)
			var river: Basins.Link = basins.outlet(key)
			if river != null:
				_mark_link(result.maps[4], river, field.geography.half_extent)
	result.area_land_km2 = float(settings.width_km * settings.length_km * land) / (SIDE * SIDE)
	result.area_sea_km2 = settings.width_km * settings.length_km - result.area_land_km2
	return result


static func _mark_link(image: Image, river: Basins.Link, half_extent: Vector2) -> void:
	var from: Vector2 = (Vector2(river.source) + Vector2.ONE * 0.5) * Basins.REGION_METERS
	var to: Vector2 = (Vector2(river.target) + Vector2.ONE * 0.5) * Basins.REGION_METERS
	var ink := Color("#82e5ed") if river.level <= Field.Geography.SEA_LEVEL else Color("#458baa")
	for ratio: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var point: Vector2 = from.lerp(river.point, ratio * 2.0) if ratio < 0.5 else river.point.lerp(to, (ratio - 0.5) * 2.0)
		var pixel := Vector2i(((point + half_extent) / (half_extent * 2.0) * SIDE).floor())
		if Rect2i(0, 0, SIDE, SIDE).has_point(pixel):
			image.set_pixelv(pixel, ink)
