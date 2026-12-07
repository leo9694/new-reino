extends RefCounted
## Water in mm (L/m²), nutrients in g/m² and litter in kg dry matter/m².

const Profile = preload("res://procedural/flora/soil_profile.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const NPK := Vector3(16.0, 2.4, 11.0)
const NPK_BUFFER := Vector3(12.0, 3.0, 10.0)
const MAX_SNOW_WATER_MM: float = 1200.0
const FORMAT: int = Seed.SOIL_RESOURCE_VERSION

var profile: Profile
var liquid: Vector2
var minerals: Vector3
var deep_minerals: Vector3
var parent_material: Vector3
var litter: Vector2
var water_input: float
var water_export: float
var evaporation: float
var transpiration: float
var carbon_loss: float
var weathered := Vector3.ZERO
var mineralized := Vector3.ZERO
var temperature: float
var snow_mm: float
var snow_input: float
var snow_melt: float
var snow_export: float


func seasonal_precipitation(precipitation: float, air_temperature: float, days: int) -> float:
	var retained: float = maxf(0.0, precipitation) * (1.0 - smoothstep(-1.0, 2.0, air_temperature))
	snow_input += retained
	snow_mm += retained
	var melted: float = minf(snow_mm, maxf(0.0, air_temperature) * 0.75 * days)
	snow_melt += melted
	snow_mm -= melted
	var overflow: float = maxf(0.0, snow_mm - MAX_SNOW_WATER_MM)
	snow_mm -= overflow
	snow_export += overflow
	return precipitation - retained + melted


func _init(soil: Profile, hydration: float, fertility: float, organic: float) -> void:
	profile = soil
	liquid = profile.capacity * clampf(hydration, 0.0, 1.0)
	minerals = NPK_BUFFER * (0.23 + fertility)
	deep_minerals = minerals * 0.75
	parent_material = Vector3(1.0, 28.0, 75.0) * (0.35 + fertility)
	litter = Vector2(0.42, 0.68) * organic


func rainfall(days: int, precipitation_mm: float, demand: float, bank: float, air_temperature: float,
		capillary_mm: float = -1.0) -> void:
	var incoming: float = maxf(0.0, precipitation_mm)
	var capillary: float = bank * 0.26 * days if capillary_mm < 0.0 else capillary_mm
	temperature = air_temperature
	water_input += incoming + capillary
	var infiltration: float = minf(incoming * (0.44 + profile.permeability * 0.49), profile.capacity.x * 0.45 * days)
	var surface: float = liquid.x + infiltration
	var evaporation_limit: float = (0.25 + 0.50 * demand) * days
	var vapor: float = minf(surface, evaporation_limit)
	surface -= vapor
	var percolation: float = minf(surface, maxf(surface - profile.capacity.x, maxf(0.0,
			surface - profile.field_capacity.x) * (1.0 - exp(-days * profile.permeability * 0.32))))
	surface -= percolation
	var deep: float = liquid.y + percolation + capillary
	var drainage: float = maxf(deep - profile.capacity.y, maxf(0.0, deep - profile.field_capacity.y)
			* (1.0 - exp(-days * profile.permeability * 0.09)))
	liquid = Vector2(surface, deep - drainage)
	evaporation += vapor
	water_export += incoming - infiltration + drainage


func decompose(days: int) -> void:
	var saturation: float = (liquid.x + liquid.y) / (profile.capacity.x + profile.capacity.y)
	var oxygen: float = 1.0 - smoothstep(0.78, 1.0, saturation) * 0.62
	var climate: float = smoothstep(2.0, 24.0, temperature) * lerpf(0.20, 1.0, hydration()) * oxygen
	var decayed := Vector2(litter.x * (1.0 - exp(-days * climate * 0.012)),
			litter.y * (1.0 - exp(-days * climate * 0.0011)))
	litter -= decayed
	var recycled: Vector3 = NPK * (decayed.x + decayed.y)
	minerals += recycled * 0.78
	deep_minerals += recycled * 0.22
	mineralized += recycled
	carbon_loss += (decayed.x + decayed.y) * 0.48
	var released: Vector3 = parent_material * (1.0 - exp(-days * (0.000004 + climate * 0.000009)))
	parent_material -= released
	deep_minerals += released
	weathered += released


func deposit(mass: float, slow: float) -> void:
	litter += Vector2(1.0 - slow, slow) * mass


func drink(demand: Vector2) -> Vector2:
	var available: Vector2 = (liquid - profile.wilting).max(Vector2.ZERO)
	var supplied: Vector2 = demand.min(available)
	liquid -= supplied
	transpiration += supplied.x + supplied.y
	return supplied


func uptake(mass: float, deep: float) -> float:
	var reachable: Vector3 = deep_minerals * clampf(deep, 0.0, 1.0)
	var present: Vector3 = minerals + reachable
	var limit: Vector3 = present / NPK
	var supplied: float = clampf(mass, 0.0, minf(limit.x, minf(limit.y, limit.z)))
	var request: Vector3 = NPK * supplied
	var from_deep: Vector3 = (request * deep).max(request - minerals).min(reachable)
	deep_minerals = (deep_minerals - from_deep).max(Vector3.ZERO)
	minerals = (minerals - (request - from_deep)).max(Vector3.ZERO)
	return supplied


func hydration() -> float:
	var usable: Vector2 = (liquid - profile.wilting).max(Vector2.ZERO)
	var field: Vector2 = profile.field_capacity - profile.wilting
	return clampf((usable.x + usable.y) / maxf(1.0, field.x + field.y), 0.0, 1.0)


func fertility() -> float:
	var available: Vector3 = (minerals + deep_minerals * 0.50) / NPK_BUFFER
	var balanced: float = minf(available.x, minf(available.y, available.z))
	return clampf((0.10 + balanced * 0.73 + (litter.x + litter.y) * 0.18)
			* (1.0 - profile.compaction * 0.26) * (0.72 + hydration() * 0.28), 0.0, 1.0)


func snapshot() -> Dictionary:
	return {"format": FORMAT, "water": liquid, "surface": minerals, "deep": deep_minerals,
		"parent": parent_material, "litter": litter, "temperature": temperature,
		"water_fluxes": Vector4(water_input, water_export, evaporation, transpiration),
		"recycled": mineralized, "weathered": weathered, "carbon_loss": carbon_loss,
		"snow": Vector3(snow_mm, snow_input, snow_melt), "snow_export": snow_export}


func restore(data: Dictionary) -> bool:
	if data.get("format") != FORMAT:
		return false
	for key: String in ["surface", "deep", "parent"]:
		var value: Variant = data.get(key)
		if not value is Vector3 or not value.is_finite() or minf(value.x, minf(value.y, value.z)) < 0.0:
			return false
	for key: String in ["water", "litter"]:
		var value: Variant = data.get(key)
		if not value is Vector2 or not value.is_finite() or minf(value.x, value.y) < 0.0:
			return false
	liquid = data.water.min(profile.capacity)
	minerals = data.surface
	deep_minerals = data.deep
	parent_material = data.parent
	litter = data.litter
	var measured: Variant = data.get("water_fluxes")
	if measured is Vector4 and measured.is_finite():
		water_input = maxf(0.0, measured.x)
		water_export = maxf(0.0, measured.y)
		evaporation = maxf(0.0, measured.z)
		transpiration = maxf(0.0, measured.w)
	var recycled: Variant = data.get("recycled")
	if recycled is Vector3 and recycled.is_finite():
		mineralized = recycled.max(Vector3.ZERO)
	var rock_release: Variant = data.get("weathered")
	if rock_release is Vector3 and rock_release.is_finite():
		weathered = rock_release.max(Vector3.ZERO)
	var heat: Variant = data.get("temperature")
	if heat is float and is_finite(heat):
		temperature = heat
	var loss: Variant = data.get("carbon_loss")
	if loss is float and is_finite(loss):
		carbon_loss = maxf(0.0, loss)
	var winter: Variant = data.get("snow")
	if winter is Vector3 and winter.is_finite():
		snow_mm = maxf(0.0, winter.x)
		snow_input = maxf(0.0, winter.y)
		snow_melt = maxf(0.0, winter.z)
	var exported_snow: Variant = data.get("snow_export", 0.0)
	snow_export = maxf(0.0, exported_snow) if exported_snow is float and is_finite(exported_snow) else 0.0
	return true
