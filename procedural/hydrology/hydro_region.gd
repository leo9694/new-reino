extends RefCounted

const Seed = preload("res://core/seeds/world_seed.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Direction = preload("res://procedural/hydrology/flow_direction.gd")
const Accumulation = preload("res://procedural/hydrology/flow_accumulation.gd")
const Watersheds = preload("res://procedural/hydrology/watershed_generator.gd")
const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Rivers = preload("res://procedural/hydrology/river_network.gd")
const Balance = preload("res://procedural/hydrology/water_balance.gd")

var key: Vector2i
var side: int
var step_m: float
var generation_ms: float
var lake_revision: int
var saved_revision: int
var updated_s: float
var climate_runoff: float = 0.88
var climate_groundwater: float = 0.88
var heights := PackedFloat32Array()
var aridity := PackedFloat32Array()
var lake_levels := PackedFloat32Array()
var lake_ids := PackedInt32Array()
var lake_order: Array[int] = []
var accumulation := PackedFloat32Array()
var discharge := PackedFloat32Array()
var baseflow := PackedFloat32Array()
var springs: Dictionary[int, float] = {}
var flow := Direction.new()
var links: Array[Watersheds.Link] = []
var lakes: Array[Depressions.Lake] = []
var reaches: Array[Rivers.Reach] = []
var by_chunk: Dictionary[Vector2i, Array] = {}
var portals: Dictionary[Vector2, Rivers.Reach] = {}
var lake_by_chunk: Dictionary[Vector2i, Array] = {}


static func generate(settings: Settings, region_key: Vector2i, resolution: int = 128,
		atlas: Field.Climate.Atlas = null) -> RefCounted:
	var started: int = Time.get_ticks_usec()
	var field := Field.new(settings, atlas)
	var watersheds := Watersheds.new(field, settings)
	var region := new()
	region.key = region_key
	region.side = clampi(resolution, 24, 160)
	region.step_m = float(Watersheds.REGION_METERS) / region.side
	region.links = watersheds.links(region_key)
	region._build(field, watersheds.outlet(region_key), settings.world_seed)
	region.generation_ms = (Time.get_ticks_usec() - started) / 1000.0
	return region


func _build(field: Field, outlet: Watersheds.Link, seed_value: int) -> void:
	var count: int = side * side
	var runoff := PackedFloat32Array()
	var groundwater := PackedFloat32Array()
	var area := PackedFloat32Array()
	var retained := PackedFloat32Array()
	var no_loss := PackedFloat32Array()

	heights.resize(count)
	aridity.resize(count)
	lake_levels.resize(count)
	lake_levels.fill(-INF)
	lake_ids.resize(count)
	lake_ids.fill(-1)
	runoff.resize(count)
	groundwater.resize(count)
	area.resize(count)
	area.fill(step_m * step_m)
	retained.resize(count)
	no_loss.resize(count)
	no_loss.fill(1.0)
	var lowest: int = 0
	var coastal: bool = false
	for cell: int in range(count):
		var point: Vector2 = Rivers.position(key, cell, side)
		heights[cell] = field.height(point.x, point.y)
		coastal = coastal or heights[cell] < Field.Geography.SEA_LEVEL
		aridity[cell] = field.climate.desert_weight(point.x, point.y)
		var humidity: float = field.climate.humidity(point.x, point.y)
		runoff[cell] = Balance.runoff(step_m * step_m, humidity, aridity[cell])
		groundwater[cell] = Balance.recharge(step_m * step_m, humidity, aridity[cell])
		retained[cell] = lerpf(0.999, 0.976, aridity[cell])
		if heights[cell] < heights[lowest]:
			lowest = cell
	var drain: int = Rivers.gate_cell(key, outlet.point, side) if outlet != null else lowest
	flow.solve(heights, side, drain)
	for link: Watersheds.Link in links:
		if link.target == key:
			var cell: int = Rivers.gate_cell(key, link.point, side)
			runoff[cell] += link.discharge
			area[cell] += Rivers.MIN_DRAINAGE_M2
	accumulation = Accumulation.accumulate(flow.order, flow.downstream, area, no_loss)
	var emergence: PackedFloat32Array = _spring_sources(groundwater, seed_value)
	baseflow = Accumulation.accumulate(flow.order, flow.downstream, emergence, retained)
	discharge = Accumulation.accumulate(flow.order, flow.downstream, runoff, retained)
	for cell: int in range(count):
		discharge[cell] += baseflow[cell]
	var middle: Vector2 = Rivers.position(key, floori(side * 0.5) * (side + 1), side)
	var wetland: bool = field.uses_regional_landforms and field.climate.atlas.landforms_at(middle).x > 0.55
	lakes = Depressions.find(heights, flow, side, step_m, aridity, wetland)
	if outlet == null and not coastal:
		var closed: Depressions.Lake = Depressions.terminal(heights, side, step_m, lowest, aridity)
		if closed != null:
			lakes.append(closed)
	for id: int in range(lakes.size()):
		var lake: Depressions.Lake = lakes[id]
		lake_order.append(id)
		lake.volume_m3 = lake.capacity_m3 * lerpf(0.93, 0.22, lake.aridity)
		for cell: int in lake.cells:
			lake_ids[cell] = id
			lake_levels[cell] = lake.level - 0.18
			var point: Vector2 = Rivers.position(key, cell, side)
			var chunk := Vector2i((point / Rivers.CHUNK_SIZE).floor())
			if not lake_by_chunk.has(chunk):
				lake_by_chunk[chunk] = []
			lake_by_chunk[chunk].append(cell)
	var order_index := PackedInt32Array()
	order_index.resize(heights.size())
	for i: int in range(flow.order.size()):
		order_index[flow.order[i]] = i
	lake_order.sort_custom(func(a: int, b: int) -> bool: return order_index[lakes[a].spill] > order_index[lakes[b].spill])
	for id: int in lake_order:
		var outlet_cell: int = flow.downstream[lakes[id].spill]
		while outlet_cell >= 0:
			var other: int = lake_ids[outlet_cell]
			if other >= 0 and other != id:
				lakes[id].downstream_lake = other
				break
			outlet_cell = flow.downstream[outlet_cell]
	reaches = Rivers.form(key, flow, heights, accumulation, discharge, aridity, side, links, lake_levels, field.height, baseflow)
	for reach: Rivers.Reach in reaches:
		if reach.link != null:
			portals[reach.link.point] = reach
		var first := Vector2i(((reach.a.min(reach.b) - Vector2.ONE * 23.0) / Rivers.CHUNK_SIZE).floor())
		var last := Vector2i(((reach.a.max(reach.b) + Vector2.ONE * 23.0) / Rivers.CHUNK_SIZE).floor())
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				var chunk := Vector2i(x, z)
				if not by_chunk.has(chunk):
					by_chunk[chunk] = []
				by_chunk[chunk].append(reach)



func _spring_sources(groundwater: PackedFloat32Array, seed_value: int) -> PackedFloat32Array:
	var sources := PackedFloat32Array()
	sources.resize(groundwater.size())
	for i: int in range(flow.order.size() - 1, -1, -1):
		var cell: int = flow.order[i]
		var target: int = flow.downstream[cell]
		if groundwater[cell] > 0.0014 and accumulation[cell] >= 3200.0 and aridity[cell] < 0.83:
			@warning_ignore("integer_division")
			var coordinate := Vector2i(cell % side, cell / side) + key * side
			var selection: int = Seed.derive(seed_value, "spring", coordinate, Seed.HYDROLOGY_CHANNEL_VERSION)
			if selection % 11 == 0:
				var neighbors: PackedInt32Array = Direction._neighbors(cell, side)
				var surrounding: float = 0.0
				for neighbor: int in neighbors:
					surrounding += heights[neighbor]
				var concavity: float = surrounding / neighbors.size() - heights[cell]
				if concavity > 0.055:
					var released: float = groundwater[cell] * lerpf(0.57, 0.17, aridity[cell])
					groundwater[cell] -= released
					sources[cell] = released
					springs[cell] = released
		if target >= 0:
			groundwater[target] += groundwater[cell] * lerpf(0.997, 0.976, aridity[cell])
	return sources
