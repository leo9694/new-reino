extends RefCounted
## All fluxes are m³/s. Storage is m³ and simulated time is in seconds.


class Balance:
	var volume: float
	var inflow: float
	var evaporation: float
	var infiltration: float
	var overflow: float


static func ice_cover(previous: float, temperature: float, seconds: float) -> float:
	var hours: float = maxf(0.0, seconds) / 3600.0
	if temperature <= -0.5:
		return clampf(previous + (-temperature - 0.5) * 0.0035 * hours, 0.0, 1.0)
	return clampf(previous - maxf(0.0, temperature) * 0.012 * hours, 0.0, 1.0)


static func step(volume: float, capacity: float, inflow: float, evaporation: float,
		infiltration: float, seconds: float) -> Balance:
	var result := Balance.new()
	result.inflow = maxf(inflow, 0.0)
	result.volume = maxf(volume, 0.0)
	if seconds <= 0.0:
		return result
	var supplied: float = result.volume / seconds + result.inflow
	result.evaporation = minf(supplied, maxf(evaporation, 0.0))
	result.infiltration = minf(supplied - result.evaporation, maxf(infiltration, 0.0))
	result.volume = (supplied - result.evaporation - result.infiltration) * seconds
	result.overflow = maxf(0.0, result.volume - maxf(capacity, 0.0)) / seconds
	result.volume -= result.overflow * seconds
	return result


static func channel_wet(nominal: float, aridity: float, rain: float, evaporation: float,
		baseflow: float = 0.0, groundwater: float = 1.0) -> bool:
	return _available(nominal, aridity, rain, evaporation, baseflow, groundwater) >= lerpf(0.006, 0.044, aridity)


static func channel_depth(design_depth: float, nominal: float, aridity: float, rain: float,
		evaporation: float, baseflow: float = 0.0, groundwater: float = 1.0) -> float:
	var threshold: float = lerpf(0.006, 0.044, aridity)
	var design: float = clampf((nominal - baseflow) * 3.1, 0.0, 1.0) + clampf(baseflow * 3.1, 0.0, 1.0)
	var supply: float = _available(nominal, aridity, rain, evaporation, baseflow, groundwater)
	return design_depth * pow(clampf((supply - threshold) / maxf(design - threshold, 0.004), 0.0, 1.0), 0.60)


static func _available(nominal: float, aridity: float, rain: float, evaporation: float,
		baseflow: float, groundwater: float) -> float:
	return (clampf((nominal - baseflow) * 3.1, 0.0, 1.0) * rain
			+ clampf(baseflow * 3.1, 0.0, 1.0) * groundwater - aridity * 0.037 * evaporation)


static func runoff(area_m2: float, humidity: float, aridity: float) -> float:
	return rainfall(area_m2, humidity, aridity) * (1.0 - lerpf(0.38, 0.84, aridity))


static func recharge(area_m2: float, humidity: float, aridity: float) -> float:
	# A small fraction of infiltrated water returns to the channel as baseflow.
	return rainfall(area_m2, humidity, aridity) * lerpf(0.38, 0.84, aridity) * lerpf(0.21, 0.055, aridity)


static func rainfall(area_m2: float, humidity: float, aridity: float) -> float:
	var rainfall_mm_hour: float = lerpf(0.48, 13.5, humidity) * lerpf(1.0, 0.19, aridity)
	return area_m2 * rainfall_mm_hour / 3600000.0
