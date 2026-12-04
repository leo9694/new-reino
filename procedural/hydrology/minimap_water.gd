extends RefCounted
## A cartographic snapshot of the currently loaded hydraulic regions.

const Hydro = preload("res://procedural/hydrology/hydrology_manager.gd")
const COLOR := Color("#66b5cf")

var rivers := PackedVector2Array()
var lakes: Array[Rect2] = []


func refresh(hydro: Hydro, bounds: Rect2) -> void:
	rivers.clear()
	lakes.clear()
	for region: Hydro.Region in hydro.cache.regions():
		var origin: Vector2 = Vector2(region.key) * Hydro.Watershed.REGION_METERS
		if not bounds.intersects(Rect2(origin, Vector2.ONE * Hydro.Watershed.REGION_METERS)):
			continue
		for reach: Hydro.Region.Rivers.Reach in region.reaches:
			if reach.renderable and Hydro.Balance.channel_wet(reach.discharge, reach.aridity,
					hydro.runoff, hydro.effective_evaporation(), reach.baseflow, hydro.groundwater):
				_add_river(reach, bounds)
		for lake: Hydro.Depressions.Lake in region.lakes:
			_add_lake(region, lake, origin, bounds)


func _add_river(reach: Hydro.Region.Rivers.Reach, bounds: Rect2) -> void:
	var stations: PackedVector2Array = reach.stations
	if stations.size() < 2:
		stations = PackedVector2Array([reach.a, reach.b])
	for i: int in range(stations.size() - 1):
		var a: Vector2 = stations[i]
		var b: Vector2 = stations[i + 1]
		if bounds.has_point(a) or bounds.has_point(b) or bounds.intersects(Rect2(a.min(b), (b - a).abs()).grow(0.1)):
			rivers.append(a)
			rivers.append(b)


@warning_ignore("integer_division")
func _add_lake(region: Hydro.Region, lake: Hydro.Depressions.Lake, origin: Vector2, bounds: Rect2) -> void:
	var drop: float = lake.level_drop()
	var wet := PackedInt32Array()
	for index: int in lake.cells:
		if region.lake_levels[index] - drop > region.heights[index] + 0.035:
			wet.append(index)
	wet.sort()
	var start: int = -1
	var end: int = -1
	for index: int in wet:
		if start >= 0 and (index != end + 1 or index / region.side != end / region.side):
			_add_lake_row(start, end, region.side, region.step_m, origin, bounds)
			start = -1
		if start == -1:
			start = index
		end = index
	if start >= 0:
		_add_lake_row(start, end, region.side, region.step_m, origin, bounds)


@warning_ignore("integer_division")
func _add_lake_row(start: int, end: int, side: int, step: float, origin: Vector2, bounds: Rect2) -> void:
	var shore := Rect2(origin + Vector2(start % side, start / side) * step,
			Vector2(end - start + 1, 1) * step)
	if shore.intersects(bounds):
		lakes.append(shore)


static func clip_segment(a: Vector2, b: Vector2, area: Rect2) -> PackedVector2Array:
	var axis: Vector2 = b - a
	var first: float = 0.0
	var last: float = 1.0
	for coordinate: int in range(2):
		if is_zero_approx(axis[coordinate]):
			if a[coordinate] < area.position[coordinate] or a[coordinate] > area.end[coordinate]:
				return PackedVector2Array()
			continue
		var enter: float = (area.position[coordinate] - a[coordinate]) / axis[coordinate]
		var leave: float = (area.end[coordinate] - a[coordinate]) / axis[coordinate]
		first = maxf(first, minf(enter, leave))
		last = minf(last, maxf(enter, leave))
		if first >= last:
			return PackedVector2Array()
	return PackedVector2Array([a + axis * first, a + axis * last])
