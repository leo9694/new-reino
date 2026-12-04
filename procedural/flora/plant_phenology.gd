extends RefCounted

const Genome = preload("res://procedural/flora/plant_genome.gd")
const Weather = preload("res://procedural/biomes/weather_state.gd")


## Activity, flowering, fruiting, and retained leaves, each from zero to one.
static func response(plant: Genome, sky: Weather, water: float, individual_phase: float = 0.0) -> Vector4:
	if sky == null:
		return Vector4.ONE
	var genes: Vector4 = plant.phenology
	var phase: float = fposmod(sky.annual - genes.x - individual_phase, 1.0)
	var relief: float = water + (0.16 + sky.rain_mean * 0.08) * plant.drought_resistance
	var wet: float = smoothstep(0.025, maxf(0.06, plant.water), relief)
	var warmth: float = smoothstep(1.0 + plant.temperature.x * 6.0, 10.0 + plant.temperature.x * 11.0, sky.temperature)
	var heat_stress: float = smoothstep(29.0 + plant.drought_resistance * 9.0, 46.0, sky.temperature)
	var daylight: float = smoothstep(8.0, 13.0, sky.daylight_hours)
	var activity: float = clampf(lerpf(0.10, 1.0, wet * warmth) * (1.0 - heat_stress * (1.0 - plant.drought_resistance) * 0.86)
			* lerpf(0.65, 1.0, daylight), 0.0, 1.0)
	var bloom: float = (1.0 - smoothstep(0.07, genes.y, minf(phase, 1.0 - phase))) * wet * warmth
	var maturity: float = 1.0 - smoothstep(0.07, genes.y, absf(phase - 0.19))
	var leaves: float = 1.0 - genes.z * maxf(1.0 - warmth, (1.0 - daylight) * 0.73) * 0.72
	return Vector4(activity, bloom, maturity * wet * warmth, leaves)


static func canopy_tint(sky: Weather) -> Color:
	if sky == null:
		return Color.WHITE
	var spring: float = _season_weight(sky.annual, 0.10)
	var autumn: float = _season_weight(sky.annual, 0.61)
	var winter: float = _season_weight(sky.annual, 0.87)
	var dry: float = 1.0 - smoothstep(0.24, 0.54, sky.moisture)
	var tint := Color(1.0 + spring * 0.04 + autumn * 0.30 + dry * 0.14,
			1.0 + spring * 0.10 - autumn * 0.07 - winter * 0.11 - dry * 0.06,
			1.0 - spring * 0.05 - autumn * 0.17 + winter * 0.14 - dry * 0.13)
	return tint


static func _season_weight(annual: float, peak: float) -> float:
	var distance: float = absf(fposmod(annual - peak + 0.5, 1.0) - 0.5)
	return 1.0 - smoothstep(0.02, 0.27, distance)
