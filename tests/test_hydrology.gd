extends SceneTree

const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")
const Region = preload("res://procedural/hydrology/hydro_region.gd")
const Rivers = preload("res://procedural/hydrology/river_network.gd")
const Watersheds = preload("res://procedural/hydrology/watershed_generator.gd")
const Cache = preload("res://procedural/hydrology/hydrology_cache.gd")
const Balance = preload("res://procedural/hydrology/water_balance.gd")
const Direction = preload("res://procedural/hydrology/flow_direction.gd")
const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")

var failures: int


func _initialize() -> void:
	var seeds: Array[int] = [0, 1, -42, 28491, 2147483647]
	var linked: int = 0
	var total: int = 0
	for i: int in range(seeds.size()):
		var settings := Settings.new()
		settings.world_seed = seeds[i]
		var key := Vector2i(i - 2, 1 - i)
		var region: Region = Region.generate(settings, key, 48)
		var same: Region = Region.generate(settings, key, 48)
		check(region.flow.routed == same.flow.routed and region.discharge == same.discharge, "seed recria fluxo e vazão")
		check(region.flow.order.size() == region.heights.size() and region.accumulation[region.flow.order[0]] >= 1048575.0,
				"água acumulada em toda a região")
		var seen := PackedByteArray()
		seen.resize(region.heights.size())
		for cell: int in region.flow.order:
			var target: int = region.flow.downstream[cell]
			check(target < 0 or (seen[target] and region.flow.routed[target] <= region.flow.routed[cell]), "D8 sem subidas ou ciclos")
			check(region.heights[cell] <= region.flow.routed[cell] and region.discharge[cell] >= 0.0, "relevo original e vazão")
			seen[cell] = 1
		for reach: Rivers.Reach in region.reaches:
			check(reach.stage_a >= reach.level_at(0.25) and reach.level_at(0.25) >= reach.level_at(0.75)
					and reach.level_at(0.75) >= reach.stage_b and reach.a != reach.b and reach.depth > 0.0,
					"geometria e quedas não sobem")
		total += region.reaches.size()
		for link: Watersheds.Link in region.links:
			if link.source != key:
				continue
			var neighbor: Region = Region.generate(settings, link.target, 48)
			var inlet: Rivers.Reach = _portal(neighbor, link.point, true)
			var outlet: Rivers.Reach = _portal(region, link.point, false)
			check(inlet != null and outlet != null, "mesmo portal em regiões vizinhas")
			if inlet != null and outlet != null:
				check(inlet.stage_a == outlet.stage_b and inlet.width == outlet.width
						and inlet.discharge == outlet.discharge, "continuidade de cota, largura e vazão na fronteira")
			linked += 1
	check(total > 0 and linked > 0, "rede fluvial e portais presentes")
	_check_depression()
	_check_balance()
	_check_cache()
	_check_carving()
	print("Hidrologia: %d seeds, %d falhas." % [seeds.size(), failures])
	quit(1 if failures > 0 else 0)


func _portal(region: Region, point: Vector2, incoming: bool) -> Rivers.Reach:
	for reach: Rivers.Reach in region.reaches:
		if reach.boundary and (reach.a if incoming else reach.b) == point:
			return reach
	return null


func _check_depression() -> void:
	var terrain := PackedFloat32Array()
	terrain.resize(49)
	terrain.fill(5.0)
	for z: int in range(2, 5):
		for x: int in range(2, 5):
			terrain[z * 7 + x] = 1.0
	var flow := Direction.new()
	flow.solve(terrain, 7, 0)
	var aridity := PackedFloat32Array()
	aridity.resize(terrain.size())
	var lakes: Array[Depressions.Lake] = Depressions.find(terrain, flow, 7, 2.0, aridity)
	check(lakes.size() == 1, "depressão natural reconhecida")
	if lakes.size() == 1:
		check(lakes[0].level == 5.0 and lakes[0].area_m2 == 36.0 and lakes[0].capacity_m3 == 144.0,
				"nível no vertedouro, área e capacidade coerentes")
		lakes[0].volume_m3 = lakes[0].capacity_m3
		check(lakes[0].level_drop() == 0.0, "lago cheio chega ao vertedouro")
		lakes[0].volume_m3 *= 0.25
		check(is_equal_approx(lakes[0].level_drop(), 2.0), "nível varia com o volume")


func _check_balance() -> void:
	var drought: Balance.Balance = Balance.step(10.0, 20.0, 0.0, 2.0, 3.0, 5.0)
	check(drought.volume == 0.0 and drought.infiltration == 0.0, "seca sem volume negativo")
	var rain: Balance.Balance = Balance.step(drought.volume, 20.0, 5.0, 1.0, 1.0, 10.0)
	check(rain.volume == 20.0 and rain.overflow == 1.0, "reabastecimento com transbordamento")
	check(is_equal_approx(rain.volume, (rain.inflow - rain.evaporation - rain.infiltration - rain.overflow) * 10.0),
			"balanço conserva a água")
	check(not Balance.channel_wet(0.025, 0.95, 0.1, 2.3)
			and Balance.channel_wet(0.025, 0.95, 2.7, 0.72), "leito seco volta a correr depois da chuva")


func _check_carving() -> void:
	var reach := Rivers.Reach.new()
	reach.a = Vector2(59, 33)
	reach.b = Vector2(69, 37)
	reach.width = 4.0
	reach.depth = 0.8
	reach.stage_a = 7.0
	reach.stage_b = 6.0
	var region := Region.new()
	region.by_chunk[Vector2i.ZERO] = [reach]
	region.by_chunk[Vector2i.RIGHT] = [reach]
	var first := Riverbed.new()
	var second := Riverbed.new()
	first.add(region, Vector2i.ZERO)
	second.add(region, Vector2i.RIGHT)
	check(first.carve(64.0, 35.0, 9.0) < 7.0 and first.carve(64.0, 35.0, 9.0) == second.carve(64.0, 35.0, 9.0),
			"leito seco contínuo na costura do chunk")
	check(first.carve(64.0, 53.0, 9.0) == 9.0, "escavação limitada às margens")


func _check_cache() -> void:
	var cache := Cache.new()
	for i: int in range(Cache.LIMIT + 5):
		var region := Region.new()
		region.key = Vector2i(i, -i)
		cache.publish(region)
	check(cache.count() == Cache.LIMIT and cache.touch(Vector2i.ZERO) == null, "cache limitado")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
