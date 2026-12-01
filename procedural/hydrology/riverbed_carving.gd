extends RefCounted

const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")
const Region = preload("res://procedural/hydrology/hydro_region.gd")
const Rivers = preload("res://procedural/hydrology/river_network.gd")
const Watersheds = preload("res://procedural/hydrology/watershed_generator.gd")
const TILE: float = 8.0


class Span:
	var reach: Rivers.Reach
	var start: Vector2
	var axis: Vector2
	var inverse_length: float
	var level_a: float
	var level_b: float
	var flow: Vector2
	var fraction_a: float
	var fraction_b: float
	var tapers: bool

	func course_fraction(t: float) -> float:
		return lerpf(fraction_a, fraction_b, t)

	func width_at(fraction: float) -> float:
		var width: float = reach.width
		if reach.headwater:
			width *= 0.31 + 0.69 * smoothstep(0.0, 0.54, fraction)
		if tapers:
			width *= 1.0 - smoothstep(0.36, 0.98, fraction) * 0.84
		return width


class Surface:
	var level: float
	var margin: float
	var depth: float
	var flow := Vector2.ZERO
	var discharge: float
	var baseflow: float
	var aridity: float
	var kind: int # Channel, lake, falling channel.
	var lake: Depressions.Lake
	var lake_footprint: float
	var lake_rim_width: float


var _spans: Dictionary[Vector2i, Array] = {}
var _regions: Dictionary[Vector2i, Region] = {}


func add(region: Region, chunk: Vector2i, neighbors: Dictionary[Vector2i, Region] = {}) -> void:
	_regions[region.key] = region
	if not region.by_chunk.has(chunk):
		return
	var chunk_start: Vector2 = Vector2(chunk) * Rivers.CHUNK_SIZE
	var tile_first := Vector2i(((chunk_start - Vector2.ONE * 2.0) / TILE).floor())
	var tile_last := Vector2i(((chunk_start + Vector2.ONE * (Rivers.CHUNK_SIZE + 2.0)) / TILE).floor())
	var closed: Dictionary[Vector2, bool] = {}
	var bank_end: Dictionary[Vector2, bool] = {}
	for gateway: Rivers.Reach in region.portals.values():
		var outgoing: bool = gateway.link.source == region.key
		var peer: Region = neighbors.get(gateway.link.target if outgoing else gateway.link.source)
		if peer == null:
			continue
		var other: Rivers.Reach = peer.portals.get(gateway.link.point)
		if other == null or not other.renderable or not gateway.renderable:
			closed[gateway.link.point] = true
			if outgoing:
				bank_end[gateway.a] = true
	for reach: Rivers.Reach in region.by_chunk[chunk]:
		if not reach.renderable or (reach.link != null and closed.has(reach.link.point)):
			continue
		var points: PackedVector2Array = reach.stations
		var heights: PackedFloat32Array = reach.stages
		if points.is_empty():
			points = PackedVector2Array([reach.a, reach.b])
			heights = PackedFloat32Array([reach.stage_a, reach.stage_b])
		for i: int in range(points.size() - 1):
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			if a == b:
				continue
			var padding: float = reach.width * 0.82 + 4.0
			var begin := Vector2i(((a.min(b) - Vector2.ONE * padding) / TILE).floor())
			var end := Vector2i(((a.max(b) + Vector2.ONE * padding) / TILE).floor())
			var span := Span.new()
			span.reach = reach
			span.start = a
			span.axis = b - a
			span.inverse_length = 1.0 / span.axis.length_squared()
			span.level_a = heights[i]
			span.level_b = heights[i + 1]
			span.flow = span.axis.normalized() * reach.speed
			span.fraction_a = float(i) / (points.size() - 1)
			span.fraction_b = float(i + 1) / (points.size() - 1)
			span.tapers = reach.infiltrates or bank_end.has(reach.b)
			for z: int in range(maxi(begin.y, tile_first.y), mini(end.y, tile_last.y) + 1):
				for x: int in range(maxi(begin.x, tile_first.x), mini(end.x, tile_last.x) + 1):
					var tile := Vector2i(x, z)
					if not _spans.has(tile):
						_spans[tile] = []
					_spans[tile].append(span)


func has_water(chunk: Vector2i) -> bool:
	return not _spans.is_empty() or has_lakes(chunk)


func carve(x: float, z: float, original: float) -> float:
	var cut: float = original
	var bank: float = original
	var inside_channel: bool = false
	var point := Vector2(x, z)
	var tile := Vector2i((point / TILE).floor())
	if not _spans.has(tile):
		return original
	for span: Span in _spans[tile]:
		var reach: Rivers.Reach = span.reach
		var relative: Vector2 = point - span.start
		var along: float = clampf(relative.dot(span.axis) * span.inverse_length, 0.0, 1.0)
		var offset: float = relative.distance_squared_to(along * span.axis)
		var width: float = span.width_at(span.course_fraction(along))
		var outer: float = width * 0.82 + 4.0
		if offset >= outer * outer:
			continue
		var distance_m: float = sqrt(offset)
		var shoulder: float = 1.0 - smoothstep(width * 0.52 + 0.65, outer, distance_m)
		var side: float = smoothstep(width * 0.20, width * 0.58, distance_m)
		var bed: float = lerpf(span.level_a, span.level_b, along) - reach.depth + side * (reach.depth + 0.31)
		var depth: float = clampf(original - bed, 0.0, 6.5)
		cut = minf(cut, original - depth * shoulder)
		var normalized: float = distance_m / width
		inside_channel = inside_channel or normalized < 0.43
		if reach.discharge > 0.0 and normalized >= 0.43:
			var rim: float = smoothstep(0.43, 0.54, normalized) * (1.0 - smoothstep(0.57, 0.95, normalized))
			var deposit: float = clampf(bed - original, 0.0, 0.65) * rim
			bank = maxf(bank, original + deposit)
	return cut if inside_channel or cut < original else bank


func channel(x: float, z: float, ground: float) -> Surface:
	var river: Surface = river_at(x, z)
	var lake: Surface = lake_at(x, z, ground)
	return lake if lake != null and lake.margin > 0.0 and lake.lake_footprint > 0.0 and (river == null or lake.level > river.level) else river


func river_at(x: float, z: float) -> Surface:
	var point := Vector2(x, z)
	var best: Surface
	var tile := Vector2i((point / TILE).floor())
	if not _spans.has(tile):
		return null
	var rank: float = -INF
	for span: Span in _spans[tile]:
		var reach: Rivers.Reach = span.reach
		var relative: Vector2 = point - span.start
		var along: float = clampf(relative.dot(span.axis) * span.inverse_length, 0.0, 1.0)
		var offset: float = relative.distance_squared_to(along * span.axis)
		var half_width: float = reach.width * 0.5
		if offset >= (half_width + 3.2) * (half_width + 3.2):
			continue
		var distance: float = sqrt(offset)
		var fraction: float = span.course_fraction(along)
		var fade: float = 1.0 - smoothstep(0.36, 0.98, fraction) if span.tapers else 1.0
		var width: float = span.width_at(fraction) * 0.5
		var margin: float = width - distance
		var influence: float = margin / width
		if influence > rank:
			rank = influence
			if best == null:
				best = Surface.new()
			best.level = lerpf(span.level_a, span.level_b, along)
			best.margin = margin
			best.depth = reach.depth
			best.flow = span.flow
			best.discharge = lerpf(reach.discharge, reach.end_discharge, fraction) if reach.end_discharge >= 0.0 else reach.discharge
			best.baseflow = lerpf(reach.baseflow, reach.end_baseflow, fraction)
			if span.tapers and not reach.infiltrates:
				best.discharge *= fade
				best.baseflow *= fade
			best.aridity = reach.aridity
			best.kind = 2 if reach.falls and span.level_a - span.level_b > 0.37 else 0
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
	var base := Vector2i((pos - Vector2(0.5, 0.5)).round())
	var best_distance: float = 1.39 * 1.39
	var cell: int = -1
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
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
	var spill: int = region.lakes[region.lake_ids[cell]].spill
	surface.discharge = region.discharge[spill]
	surface.baseflow = region.baseflow[spill]
	surface.aridity = region.lakes[region.lake_ids[cell]].aridity
	surface.kind = 1
	surface.lake = region.lakes[region.lake_ids[cell]]
	surface.lake_footprint = (1.25 - sqrt(best_distance)) * region.step_m
	surface.lake_rim_width = region.step_m * 0.20
	return surface
