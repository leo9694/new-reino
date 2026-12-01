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
	return not _reaches.is_empty() or has_lakes(chunk)


func carve(x: float, z: float, original: float) -> float:
	var cut: float = original
	var bank: float = original
	var inside_channel: bool = false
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
		var normalized: float = distance_m / reach.width
		inside_channel = inside_channel or normalized < 0.43
		if reach.discharge > 0.0 and normalized >= 0.43:
			var rim: float = smoothstep(0.43, 0.54, normalized) * (1.0 - smoothstep(0.57, 0.95, normalized))
			var deposit: float = clampf(bed - original, 0.0, 0.65) * rim
			bank = maxf(bank, original + deposit)
	return cut if inside_channel or cut < original else bank


func channel(x: float, z: float, ground: float) -> Surface:
	var river: Surface = river_at(x, z)
	var lake: Surface = lake_at(x, z, ground)
	return lake if lake != null and lake.margin > 0.0 and (river == null or lake.level > river.level) else river


func river_at(x: float, z: float) -> Surface:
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
	return best


func has_lakes(chunk: Vector2i) -> bool:
	for region: Region in _regions.values():
		for z: int in range(-1, 2):
			for x: int in range(-1, 2):
				if region.lake_by_chunk.has(chunk + Vector2i(x, z)):
					return true
	return false


func lake_at(x: float, z: float, ground: float) -> Surface:
	var point := Vector2(x, z)
	var region: Region = _regions.get(Watersheds.key_at(point))
	if region == null or region.lakes.is_empty():
		return null
	var pos: Vector2 = (point - Vector2(region.key) * Watersheds.REGION_METERS) / region.step_m
	var base := Vector2i((pos - Vector2(0.5, 0.5)).floor())
	var best_distance: float = 0.82 * 0.82
	var cell: int = -1
	for dz: int in range(2):
		for dx: int in range(2):
			var sample: Vector2i = base + Vector2i(dx, dz)
			if sample.x < 0 or sample.y < 0 or sample.x >= region.side or sample.y >= region.side:
				continue
			var index: int = sample.y * region.side + sample.x
			var distance: float = pos.distance_squared_to(Vector2(sample) + Vector2(0.5, 0.5))
			if region.lake_ids[index] >= 0 and distance < best_distance:
				best_distance = distance
				cell = index
	if cell < 0:
		return null
	var surface := Surface.new()
	surface.level = region.lake_levels[cell]
	surface.margin = minf(surface.level - ground, region.step_m)
	surface.depth = maxf(surface.level - ground, 0.0)
	surface.discharge = region.discharge[region.lakes[region.lake_ids[cell]].spill]
	surface.aridity = region.lakes[region.lake_ids[cell]].aridity
	surface.kind = 1
	surface.lake = region.lakes[region.lake_ids[cell]]
	return surface
