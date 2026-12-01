extends RefCounted

const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Region = preload("res://procedural/hydrology/hydro_region.gd")
const Rivers = preload("res://procedural/hydrology/river_network.gd")
const Watersheds = preload("res://procedural/hydrology/watershed_generator.gd")


class Surface:
	var level: float
	var margin: float
	var depth: float
	var flow := Vector2.ZERO
	var discharge: float
	var aridity: float
	var kind: int # Channel, lake, falling channel.
	var lake: Depressions.Lake


var _reaches: Array[Rivers.Reach] = []
var _regions: Dictionary[Vector2i, Region] = {}


func add(region: Region, chunk: Vector2i) -> void:
	_regions[region.key] = region
	if region.by_chunk.has(chunk):
		_reaches.append_array(region.by_chunk[chunk])


func has_water(chunk: Vector2i) -> bool:
	if not _reaches.is_empty():
		return true
	for region: Region in _regions.values():
		for z: int in range(-1, 2):
			for x: int in range(-1, 2):
				if region.lake_by_chunk.has(chunk + Vector2i(x, z)):
					return true
	return false


func carve(x: float, z: float, original: float) -> float:
	var cut: float = original
	var point := Vector2(x, z)
	for reach: Rivers.Reach in _reaches:
		var line: Vector2 = reach.b - reach.a
		var along: float = clampf((point - reach.a).dot(line) / line.length_squared(), 0.0, 1.0)
		var offset: float = point.distance_squared_to(reach.a + along * line)
		var outer: float = reach.width * 0.82 + 4.0
		if offset >= outer * outer:
			continue
		var distance_m: float = sqrt(offset)
		var shoulder: float = 1.0 - smoothstep(reach.width * 0.52 + 0.65, outer, distance_m)
		var side: float = smoothstep(reach.width * 0.20, reach.width * 0.58, distance_m)
		var bed: float = reach.level_at(along) - reach.depth + side * (reach.depth + 0.31)
		var depth: float = clampf(original - bed, 0.0, 8.0)
		cut = minf(cut, original - depth * shoulder)
	return cut


func channel(x: float, z: float, original: float) -> Surface:
	var point := Vector2(x, z)
	var best: Surface
	var rank: float = -INF
	for reach: Rivers.Reach in _reaches:
		if reach.discharge <= 0.0:
			continue
		var line: Vector2 = reach.b - reach.a
		var along: float = clampf((point - reach.a).dot(line) / line.length_squared(), 0.0, 1.0)
		var offset: float = point.distance_squared_to(reach.a + along * line)
		var half_width: float = reach.width * 0.5
		if offset >= (half_width + 3.2) * (half_width + 3.2):
			continue
		var margin: float = half_width - sqrt(offset)
		if margin > rank:
			rank = margin
			if best == null:
				best = Surface.new()
			best.level = reach.level_at(along)
			best.margin = margin
			best.depth = reach.depth
			best.flow = line.normalized() * reach.speed
			best.discharge = reach.discharge
			best.aridity = reach.aridity
			best.kind = 2 if reach.falls else 0
	var region: Region = _regions.get(Watersheds.key_at(point))
	if region == null:
		return best
	var cell: int = Rivers.gate_cell(region.key, point, region.side)
	var lake: float = region.lake_levels[cell]
	if lake > -INF and (best == null or lake > best.level):
		var surface := Surface.new()
		surface.level = lake
		surface.margin = minf(lake - original, region.step_m)
		surface.depth = maxf(lake - original, 0.0)
		surface.flow = Vector2.ZERO
		surface.discharge = region.discharge[cell]
		surface.aridity = region.aridity[cell]
		surface.kind = 1
		surface.lake = region.lakes[region.lake_ids[cell]]
		return surface
	return best
