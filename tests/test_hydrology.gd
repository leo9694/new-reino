extends SceneTree

const ChannelTrace = preload("res://procedural/hydrology/channel_trace.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const HeightField = preload("res://procedural/terrain/height_field.gd")
const WaterMesh = preload("res://procedural/hydrology/water_mesh_generator.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")
const Region = preload("res://procedural/hydrology/hydro_region.gd")
const Rivers = preload("res://procedural/hydrology/river_network.gd")
const Watersheds = preload("res://procedural/hydrology/watershed_generator.gd")
const Cache = preload("res://procedural/hydrology/hydrology_cache.gd")
const Hydrology = preload("res://procedural/hydrology/hydrology_manager.gd")
const Balance = preload("res://procedural/hydrology/water_balance.gd")
const Direction = preload("res://procedural/hydrology/flow_direction.gd")
const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")

class TestValley extends HeightField:
	func _init() -> void:
		super(Settings.new(), false)

	func height(x: float, z: float) -> float:
		return 8.6 - x * 0.034 + absf(z - 34.0) * 0.16

	func tint(_x: float, _z: float) -> float:
		return 0.5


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
		check(region.flow.routed == same.flow.routed and region.discharge == same.discharge
				and region.baseflow == same.baseflow and region.springs == same.springs, "seed recria fluxo, vazão e nascentes")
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
			if reach.renderable:
				_check_stations(reach)
		for cell: int in region.flow.order:
			check(region.baseflow[cell] >= 0.0 and region.baseflow[cell] <= region.discharge[cell], "recarga é parte da vazão")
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
	_check_water_seam()
	_check_shore_cut()
	_check_channel_profile()
	_check_local_valley()
	_check_water_column()
	_check_confluence_partition()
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


func _check_water_seam() -> void:
	var reach := Rivers.Reach.new()
	reach.a = Vector2(52.0, 32.0)
	reach.b = Vector2(76.0, 36.0)
	reach.width = 6.8
	reach.depth = 0.60
	reach.discharge = 0.13
	reach.stage_a = 6.82
	reach.stage_b = 6.10
	var region := Region.new()
	region.by_chunk[Vector2i.ZERO] = [reach]
	region.by_chunk[Vector2i.RIGHT] = [reach]
	var first: Dictionary[Vector3, bool] = _water_edge(region, Vector2i.ZERO, 64.0)
	var second: Dictionary[Vector3, bool] = _water_edge(region, Vector2i.RIGHT, 0.0)
	check(not first.is_empty() and first == second, "água contínua no limite de dois chunks com leito em declive")


func _water_edge(region: Region, key: Vector2i, edge_x: float) -> Dictionary[Vector3, bool]:
	var patch := Riverbed.new()
	patch.add(region, key)
	var origin: Vector2 = Vector2(key) * 64.0
	var grid := Grid.new(TestValley.new(), origin, 32, 2.0, Grid.create_indices(32), true, patch.carve)
	while not grid.advance(8000):
		pass
	var water := WaterMesh.new(grid, patch, origin, 32)
	while not water.advance(Time.get_ticks_usec() + 8000):
		pass
	var edge: Dictionary[Vector3, bool] = {}
	for i: int in range(water.vertices.size()):
		var point: Vector3 = water.vertices[i]
		if absf(point.x - edge_x) < 0.0001:
			var detail: Vector2 = water.lake_slots[i]
			edge[Vector3(point.y, point.z, detail.y).snapped(Vector3.ONE * 0.0001)] = true
	return edge


func _check_shore_cut() -> void:
	var a := WaterMesh.Sample.new()
	a.position = Vector3(0.0, 5.0, 0.0)
	a.ground = 4.0
	a.margin = 0.18
	var b := WaterMesh.Sample.new()
	b.position = Vector3(2.0, 5.0, 0.0)
	b.ground = 6.0
	b.margin = 0.95
	var c := WaterMesh.Sample.new()
	c.position = Vector3(0.0, 5.0, 2.0)
	c.ground = 4.0
	c.margin = -1.0
	var footprint: Array[WaterMesh.Sample] = WaterMesh._clip([a, b, c], true)
	var clipped: Array[WaterMesh.Sample] = WaterMesh._clip(footprint, false)
	var contact: bool = false
	for point: WaterMesh.Sample in clipped:
		check(point.position.y == 5.0 and point.clearance() >= -0.0001, "lago horizontal e restrito ao terreno submerso")
		if absf(point.position.z) < 0.0001 and absf(point.clearance()) < 0.0001:
			contact = absf(point.position.x - 1.0) < 0.0001
	check(contact, "margem intercepta o terreno pela profundidade real")


func _check_channel_profile() -> void:
	var direction := Direction.new()
	direction.order = PackedInt32Array([2, 1, 0])
	direction.downstream = PackedInt32Array([1, 2, -1])
	var heights := PackedFloat32Array([5.0, 7.0, 3.0])
	var area := PackedFloat32Array([6000.0, 12000.0, 18000.0])
	var water := PackedFloat32Array([0.10, 0.20, 0.30])
	var aridity := PackedFloat32Array([0.0, 0.0, 0.0])
	var lake := PackedFloat32Array([-INF, -INF, -INF])
	var reaches: Array[Rivers.Reach] = Rivers.form(Vector2i.ZERO, direction, heights, area, water, aridity, 3, [], lake)
	check(reaches.size() == 2, "trechos do canal mantidos ao cruzar o ressalto")
	if reaches.size() != 2:
		return
	var upstream: Rivers.Reach = reaches[1]
	var downstream: Rivers.Reach = reaches[0]
	check(upstream.stage_a < heights[0] and downstream.stage_a == upstream.stage_b
			and downstream.stage_a >= downstream.stage_b, "ressalto é escavado sem elevar o rio a montante")


func _check_stations(reach: Rivers.Reach) -> void:
	check(reach.stations.size() >= 2 and reach.stations.size() == reach.stages.size(), "traçado e perfil de estação completos")
	for i: int in range(1, reach.stations.size()):
		var delta := Vector2i((reach.stations[i] - reach.stations[i - 1]) / ChannelTrace.STEP)
		check(delta in ChannelTrace.EDGES and reach.stages[i] <= reach.stages[i - 1],
				"cada passo segue uma aresta do terreno sem subida")


func _check_local_valley() -> void:
	var valley := func(x: float, z: float) -> float:
		var floor: float = 9.0 - 0.15 * x
		var turn: float = 4.0 * sin(PI * x / 16.0)
		return floor + absf(z - turn) * 0.67
	var tracer := ChannelTrace.new(valley)
	var path: Array = tracer.trace(Vector2.ZERO, Vector2(16.0, 0.0), 8.83, 6.43)
	check(not path.is_empty(), "traçado encontra o fundo curvo do vale")
	if path.is_empty():
		return
	var reach := Rivers.Reach.new()
	reach.a = Vector2.ZERO
	reach.b = Vector2(16.0, 0.0)
	reach.stations = path[0]
	reach.stages = path[1]
	reach.discharge = 0.10
	reach.width = 5.5
	reach.depth = 0.52
	_check_stations(reach)
	var deviated: bool = false
	var region := Region.new()
	region.by_chunk[Vector2i.ZERO] = [reach]
	var patch := Riverbed.new()
	patch.add(region, Vector2i.ZERO)
	for station: Vector2 in reach.stations:
		deviated = deviated or station.y > 1.5
		var soil: float = valley.call(station.x, station.y)
		var sampled: Riverbed.Surface = patch.river_at(station.x, station.y)
		var bed: float = patch.carve(station.x, station.y, soil)
		check(sampled != null and sampled.level - bed >= 0.43, "centro molhado em todas as estações do mesmo leito")
	check(deviated, "canal percorre a curva do vale")
	var ravine := func(x: float, _z: float) -> float:
		return 6.0 if x > 0.0 and x < 16.0 else 10.0
	var unsupported := ChannelTrace.new(ravine)
	check(unsupported.trace(Vector2.ZERO, Vector2(16.0, 0.0), 9.8, 9.2).is_empty(),
			"rejeita água suspensa sobre o barranco")
	check(Balance.channel_wet(0.010, 0.0, 0.05, 1.0, 0.009, 0.80), "nascente sustenta vazão durante estiagem curta")


func _check_water_column() -> void:
	var grid := Grid.new(TestValley.new(), Vector2.ZERO, 32, 2.0, Grid.create_indices(32), true)
	var volume := WaterMesh.new(grid, Riverbed.new(), Vector2.ZERO, 32)
	var a := WaterMesh.Sample.new()
	a.position = Vector3(2.0, 5.0, 2.0)
	a.ground = 4.0
	var b := WaterMesh.Sample.new()
	b.position = Vector3(6.0, 5.0, 2.0)
	b.ground = 4.35
	var c := WaterMesh.Sample.new()
	c.position = Vector3(2.0, 5.0, 5.0)
	c.ground = 4.75
	a.margin = 3.0
	b.margin = 3.0
	c.margin = 3.0
	a.pigment = Color(0.02, 0.52, 0.10, 0.35)
	b.pigment = a.pigment
	c.pigment = a.pigment
	volume._polygon([a, b, c], -1)
	check(is_equal_approx(volume.maximum_volume_m3, 3.8), "integra profundidade em metros cúbicos")
	check(volume.vertices.size() == 3 and volume.normals.size() == 3 and volume.columns.size() == 6
			and volume.mesh() != null, "a superfície guarda a profundidade sem faces verticais")
	var probe: WaterMesh.Volume = volume.volume()
	probe.ranges[34] = volume.vertices.size()
	check(probe.depth_at(Vector3(2.5, 4.5, 2.5), 1.0, 1.0, 1.0) > 0.38,
			"câmera abaixo da superfície e acima do leito entra no volume")
	check(probe.depth_at(Vector3(2.5, 3.95, 2.5), 1.0, 1.0, 1.0) == 0.0
			and probe.depth_at(Vector3(2.5, 5.1, 2.5), 1.0, 1.0, 1.0) == 0.0
			and probe.depth_at(Vector3(2.5, 4.5, 2.5), 0.0, 0.0, 1.0) == 0.0,
			"fora da coluna e no leito seco a câmera fica fora da água")
	a.margin = 0.0
	b.margin = 0.0
	var bank := WaterMesh.new(grid, Riverbed.new(), Vector2.ZERO, 32)
	bank._polygon([a, b, c], -1)
	var contacts: int = 0
	for i: int in range(bank.vertices.size()):
		if is_equal_approx(bank.vertices[i].z, a.position.z):
			check(bank.lake_slots[i].y < 0.0001, "a margem artificial encontra o leito mesmo acima de uma encosta")
			contacts += 1
	check(contacts >= 2 and bank.maximum_volume_m3 > 0.0 and bank.maximum_volume_m3 < volume.maximum_volume_m3,
			"o centro conserva água enquanto as bordas perdem profundidade")
	var low: float = Balance.channel_depth(0.9, 0.18, 0.2, 0.42, 1.0)
	var full: float = Balance.channel_depth(0.9, 0.18, 0.2, 2.0, 1.0)
	check(low > 0.0 and low < full and is_equal_approx(full, 0.9), "nível do rio acompanha a vazão dentro da capacidade")
	check(Balance.channel_depth(0.9, 0.18, 0.2, 0.0, 1.0) == 0.0, "canal seca sem suprimento")
	var simulation := Hydrology.new()
	simulation.configure(Settings.new())
	var initial: float = simulation.runoff
	simulation.precipitation = 2.0
	simulation.update(1.0)
	var first: float = simulation.runoff
	check(initial < first and first < simulation.weather(), "a resposta à chuva é gradual")
	simulation.paused = true
	simulation.update(3.0)
	check(simulation.runoff == first, "pausa mantém a vazão de superfície")


func _check_confluence_partition() -> void:
	var lake: Array[WaterMesh.Sample] = []
	var river: Array[WaterMesh.Sample] = []
	var points: Array[Vector2] = [Vector2(0, 0), Vector2(4, 0), Vector2(0, 3)]
	for i: int in range(points.size()):
		var point: Vector2 = points[i]
		var basin := WaterMesh.Sample.new()
		basin.position = Vector3(point.x, 4, point.y)
		basin.margin = [-0.8, 1.2, 0.5][i]
		basin.ground = [3.1, 3.8, 4.2][i]
		lake.append(basin)
		var channel := WaterMesh.Sample.new()
		channel.position = Vector3(point.x, 5, point.y)
		channel.margin = [2.0, 0.10, 0.68][i]
		channel.ground = basin.ground
		river.append(channel)
	var grid := Grid.new(TestValley.new(), Vector2.ZERO, 32, 2.0, Grid.create_indices(32), true)
	var mesh := WaterMesh.new(grid, Riverbed.new(), Vector2.ZERO, 32)
	var sources: Array[Array] = [river, lake]
	mesh._polygon(river, -1, sources, 0)
	var river_end: int = mesh.vertices.size()
	mesh._polygon(lake, 0, sources, 1)
	var river_area: float = _projected_area(mesh.vertices, 0, river_end)
	var lake_area: float = _projected_area(mesh.vertices, river_end, mesh.vertices.size())
	check(lake_area > 0.0 and river_area > 0.0 and absf(lake_area + river_area - 6.0) < 0.001,
			"a confluência divide a mesma área sem sobrepor duas superfícies")

	var contacts: int = 0
	for i: int in range(river_end):
		for j: int in range(river_end, mesh.vertices.size()):
			var a: Vector3 = mesh.vertices[i]
			var b: Vector3 = mesh.vertices[j]
			if Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) < 0.001:
				check(absf(a.y - b.y) < 0.001, "encontro entre rio e lago sem degrau")
				if minf(mesh.lake_slots[i].y, mesh.lake_slots[j].y) > 0.005:
					check(maxf(mesh.columns[i * 2 + 1], mesh.columns[j * 2 + 1]) < 0.001,
							"mudanças de nível independentes não abrem a junção molhada")
					contacts += 1
	check(contacts >= 2, "a confluência possui cotas compartilhadas")


static func _projected_area(vertices: PackedVector3Array, first: int, last: int) -> float:
	var area: float = 0.0
	for i: int in range(first, last, 3):
		area += (vertices[i + 2] - vertices[i]).cross(vertices[i + 1] - vertices[i]).y * 0.5
	return area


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
