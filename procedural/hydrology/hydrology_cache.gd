extends RefCounted

const Region = preload("res://procedural/hydrology/hydro_region.gd")
const LIMIT: int = 12

var _regions: Dictionary[Vector2i, Region] = {}
var _lru: Array[Vector2i] = []


func touch(key: Vector2i) -> Region:
	var region: Region = _regions.get(key)
	if region != null:
		_lru.erase(key)
		_lru.append(key)
	return region


func publish(region: Region) -> void:
	if _regions.has(region.key):
		touch(region.key)
		return
	_regions[region.key] = region
	_lru.append(region.key)
	if _lru.size() > LIMIT:
		_regions.erase(_lru.pop_front())


func regions() -> Array:
	return _regions.values()


func count() -> int:
	return _regions.size()
