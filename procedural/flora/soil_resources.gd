extends RefCounted

const Field = preload("res://procedural/terrain/world_field.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")
const CELL_METERS: float = 32.0
const Weather = preload("res://procedural/biomes/weather_state.gd")
const Profile = preload("res://procedural/flora/soil_profile.gd")
const Bucket = preload("res://procedural/flora/soil_bucket.gd")
const Aquatic = preload("res://procedural/biomes/aquatic_habitat.gd")

var altitude: float
var slope: float
var temperature: float
var desert: float
var biome: int = -1
var biome_weights := PackedFloat32Array()
var humidity: float
var inundated: bool
var depth_m: float
var bank_influence: float
var retention: float = 0.65
var fertility: float = 0.55
var water: float = 0.36
var nutrients: float = 0.48
var organic: float = 0.24
var cover: float
var shade: float
var space: float = 1.0
var current_weather: Weather
var bucket: Bucket
var lake_supply_mm: float
var aquatic: Aquatic.Sample
var water_current: float
var water_lake: bool


func activate(point: Vector2, seed: int) -> void:
	if bucket == null:
		var profile: Profile = Profile.sample(point, seed, slope, desert, humidity, bank_influence, altitude, biome)
		bucket = Bucket.new(profile, water / maxf(retention, 0.01), nutrients, organic)


func sync_indices() -> void:
	water = retention * bucket.hydration()
	nutrients = bucket.fertility()
	fertility = nutrients
	organic = clampf(bucket.litter.x + bucket.litter.y, 0.0, 1.0)


func step_reservoirs(days: int, fallback_rain: float) -> void:
	var rain: float = maxf(0.0, fallback_rain) * humidity * 2.5 * days
	var demand: float = 1.0 + desert
	var air: float = lerpf(3.0, 34.0, temperature)
	if current_weather != null:
		rain = days * 24.0 * (current_weather.rain * 0.35 + current_weather.rain_mean * 0.65)
		demand = current_weather.evaporation
		air = current_weather.temperature
	if biome >= 0:
		rain = bucket.seasonal_precipitation(rain, air, days)
		update_aquatic(air, 1.0 - smoothstep(-5.0, 1.0, air))
	bucket.rainfall(days, rain, demand, bank_influence, air, lake_supply_mm if biome >= 0 else -1.0)
	lake_supply_mm = 0.0
	bucket.decompose(days)
	sync_indices()


static func center(key: Vector2i) -> Vector2:
	return (Vector2(key) + Vector2.ONE * 0.5) * CELL_METERS


static func sample(field: Field, key: Vector2i, riverbed: Riverbed = null) -> RefCounted:
	return sample_at(field, center(key), riverbed)


static func sample_at(field: Field, point: Vector2, riverbed: Riverbed = null) -> RefCounted:
	var result := new()
	var ground: float = field.height(point.x, point.y)
	var gradient := Vector2(field.height(point.x + 2.0, point.y) - field.height(point.x - 2.0, point.y),
			field.height(point.x, point.y + 2.0) - field.height(point.x, point.y - 2.0)) * 0.25
	if riverbed != null:
		ground = riverbed.carve(point.x, point.y, ground)
		var river: Riverbed.Surface = riverbed.river_at(point.x, point.y)
		var lake: Riverbed.Surface = riverbed.lake_at(point.x, point.y, ground)
		result.bank_influence = smoothstep(-3.0, 0.65, river.margin) if river != null else 0.0
		if river != null and river.margin > 0.0:
			result.depth_m = maxf(0.0, river.level - ground)
			result.water_current = smoothstep(0.01, 1.2, river.discharge)
		if lake != null:
			result.bank_influence = maxf(result.bank_influence, smoothstep(-1.5, 0.65, lake.lake_footprint))
			if lake.lake_footprint > 0.0:
				result.depth_m = maxf(result.depth_m, lake.level - ground)
				result.water_lake = true
	result.depth_m = maxf(result.depth_m, Field.Geography.SEA_LEVEL - ground)
	result.bank_influence = maxf(result.bank_influence, 1.0 - smoothstep(0.0, 2.2, absf(ground - Field.Geography.SEA_LEVEL)))
	result.inundated = result.depth_m > 0.03
	var climate = field.climate.sample(point.x, point.y, ground, 1.0 / sqrt(1.0 + gradient.length_squared()))
	result.altitude = ground
	result.slope = climate.slope
	result.temperature = climate.temperature
	result.desert = climate.desert
	result.biome = climate.biome
	if result.biome >= 0:
		result.biome_weights = field.climate.atlas.influences_at(point)
	result.humidity = climate.humidity
	result.retention = clampf(0.44 + climate.humidity * 0.37 - climate.slope * 0.47, 0.20, 0.86)
	result.fertility = clampf(0.23 + 0.43 * climate.humidity + 0.12 * climate.growth
			+ 0.16 * result.bank_influence - 0.17 * climate.desert, 0.07, 0.90)
	result.water = result.retention * clampf(0.33 + climate.humidity * 0.52 + 0.25 * result.bank_influence, 0.0, 1.0)
	result.nutrients = result.fertility
	result.update_aquatic(lerpf(0.0, 30.0, climate.temperature))
	return result


func update_aquatic(air: float, ice: float = 0.0) -> void:
	if biome < 0 or not inundated:
		aquatic = null
		return
	var marine: bool = altitude < Field.Geography.SEA_LEVEL
	aquatic = Aquatic.sample(biome, depth_m, slope, water_lake, marine,
			smoothstep(0.0, 20.0, depth_m) if marine else 0.0, water_current, air, nutrients, 0.0 if marine else ice)


func refill(days: int, rain: float, uptake: float, litter: float) -> void:
	organic = clampf(organic * exp(-0.0008 * days) + litter, 0.0, 1.0)
	var potential: float = retention * clampf(humidity * 0.72 * rain + 0.16
			+ 0.35 * bank_influence - desert * 0.13 - uptake * 0.19, 0.0, 1.0)
	water = clampf(lerpf(water, potential, 1.0 - exp(-0.066 * days)), 0.0, retention)
	var nutrient_target: float = clampf(fertility + organic * 0.25 - uptake * 0.20, 0.0, 1.0)
	nutrients = lerpf(nutrients, nutrient_target, 1.0 - exp(-0.009 * days))
