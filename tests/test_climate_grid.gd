extends SceneTree

const Grid = preload("res://procedural/biomes/climate_grid.gd")
const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const Phenology = preload("res://procedural/flora/plant_phenology.gd")
const Hydro = preload("res://procedural/hydrology/hydrology_manager.gd")


func _initialize() -> void:
	var failures: int = int(not _regional_water())
	failures += int(not _watershed_water_conservation())
	for value: int in [1, 3, 19, 28491, 930758057]:
		var settings := Grid.Field.Settings.new()
		settings.world_seed = value
		var first := Grid.new(settings, 0)
		var second := Grid.new(settings, 0)
		for i: int in range(1, 73):
			var minute: int = i * 60
			while first.minute < minute:
				first.advance(minute, 2000)
			while second.minute < minute:
				second.advance(minute, 80)
		var budget: Vector4 = first.balance
		var a: Grid.Weather = first.sample(Vector2.ZERO, 4320 + 900)
		var b: Grid.Weather = first.sample(Vector2(1.0, -1.0), 4320 + 900)
		var night: Grid.Weather = first.sample(Vector2.ZERO, 4320 + 180)
		if (first._air != second._air or first.dimensions != Vector2i(16, 16)
				or absf(budget.z) > 0.0001 or absf(budget.x - budget.y - budget.w) > 0.0001
				or a.temperature <= night.temperature or absf(a.temperature - b.temperature) > 0.12
				or not is_finite(a.rain + a.temperature) or a.rain < 0.0 or not a.wind.is_finite()):
			failures += 1
			printerr("Clima divergente na seed ", value, " balanço ", budget)
		if not _long_run(settings):
			failures += 1
			printerr("Histórico climático ou resposta sazonal inválida na seed ", value)
	print("Clima regional: 5 seeds, %d falhas." % failures)
	quit(int(failures > 0))


func _regional_water() -> bool:
	var hydro := Hydro.new()
	hydro.configure(Grid.Field.Settings.new())
	hydro.set_runtime(0, "", {})
	hydro.regional_weather = func(point: Vector2, _minute: int) -> Grid.Weather:
		var result := Grid.Weather.new()
		result.rain = 1.6 if point.x > 1024.0 else 0.0
		result.evaporation = 1.0
		return result
	var dry: Hydro.Depressions.Lake = _fixture_lake(hydro, Vector2i.ZERO)
	var wet: Hydro.Depressions.Lake = _fixture_lake(hydro, Vector2i.RIGHT)
	hydro.local_rain_factor = 3.0
	hydro.advance_logical(15)
	hydro.settle_regions(100000)
	var delayed: bool = hydro.runoff > 0.88 and hydro.runoff < 1.3
	hydro.advance_logical(60)
	hydro.settle_regions(100000)
	var stationary: float = dry.volume_m3
	var dry_region: Hydro.Region = hydro.cache.touch(Vector2i.ZERO)
	dry.volume_m3 = 100.0
	dry_region.climate_runoff = 0.88
	dry_region.climate_groundwater = 0.88
	hydro.groundwater = 6.0
	hydro.runoff = 6.0
	hydro._simulate_region(dry_region, 900.0)
	hydro._simulate_region(dry_region, 2700.0)
	var independent: bool = is_equal_approx(dry.volume_m3, stationary)
	if not independent:
		printerr("A posição do observador influenciou o volume hídrico regional.")
	hydro.close()
	return delayed and wet.volume_m3 > dry.volume_m3 and dry.volume_m3 >= 0.0 and independent


func _fixture_lake(hydro: Hydro, key: Vector2i) -> Hydro.Depressions.Lake:
	var region := Hydro.Region.new()
	region.key = key
	region.baseflow = PackedFloat32Array([0.04])
	region.discharge = PackedFloat32Array([0.16])
	var lake := Hydro.Depressions.Lake.new()
	lake.capacity_m3 = 4000.0
	lake.volume_m3 = 100.0
	lake.area_m2 = 256.0
	region.lakes.append(lake)
	region.lake_order.append(0)
	hydro.cache.publish(region)
	return lake


func _watershed_water_conservation() -> bool:
	var good: bool = true
	for started: float in [0.0, 5.0, 19.0]:
		for inflow: float in [0.0, 0.4, 2.0]:
			var delta: float = 23.0
			var net: Hydro.Balance.Balance = Hydro.Balance.step(started, 14.0, inflow, 0.18, 0.23, delta)
			var accounted: float = net.volume + (net.evaporation + net.infiltration + net.overflow) * delta
			good = good and is_equal_approx(accounted, started + inflow * delta) and net.volume >= 0.0 and net.volume <= 14.0
	if not good:
		printerr("O balanço do lago divergiu entre entrada, volume final e perdas.")
	return good


func _long_run(settings: Grid.Field.Settings) -> bool:
	settings.width_km = 4
	settings.length_km = 4
	var climate := Grid.new(settings, 720, 2000)
	var catalog := Catalog.new(settings.world_seed)
	var different_profiles: bool = false
	for years: int in [1, 10, 100]:
		var instant: int = years * 360 * 1440 + 720
		while climate.minute < instant:
			climate.advance(instant, 5000)
		var copy := Grid.new(settings, 0, 2000)
		if not copy.restore(climate.snapshot()) or copy.snapshot() != climate.snapshot():
			return false
		for index: int in range(4):
			var point: Vector2 = climate.center(index)
			var summer: Grid.Weather = climate.sample(point, instant + 136 * 1440)
			var winter: Grid.Weather = copy.sample(point, instant + 315 * 1440)
			if (summer.daylight_hours <= winter.daylight_hours or not is_finite(summer.temperature + winter.temperature)
					or summer.rain < 0.0 or winter.rain < 0.0 or absf(climate.balance.z) > 0.0001):
				return false
			var forest: Catalog.Genome = catalog.species.front()
			var desert: Catalog.Genome = catalog.species.back()
			var bloom: Vector4 = Phenology.response(forest, summer, 0.6)
			var dry: Vector4 = Phenology.response(forest, summer, 0.025)
			var other: Vector4 = Phenology.response(desert, summer, 0.6)
			if bloom.x + 0.0001 < dry.x:
				return false
			different_profiles = different_profiles or (bloom != other)
	return different_profiles
