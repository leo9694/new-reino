extends RefCounted

const Seed = preload("res://core/seeds/world_seed.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")

const REGION_METERS: int = 1024
const NEIGHBORS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
const BORDER_RUNOFF: float = 0.36


class Link:
	var source: Vector2i
	var target: Vector2i
	var point: Vector2
	var level: float
	var discharge: float


var _field: Field
var _seed: int
var _ranks: Dictionary[Vector2i, float] = {}
var _outputs: Dictionary[Vector2i, Link] = {}


func _init(field: Field, settings: Settings) -> void:
	_field = field
	_seed = settings.world_seed


static func key_at(point: Vector2) -> Vector2i:
	return Vector2i((point / REGION_METERS).floor())


func links(key: Vector2i) -> Array[Link]:
	var result: Array[Link] = []
	var own: Link = outlet(key)
	if own != null:
		result.append(own)
	for direction: Vector2i in NEIGHBORS:
		var neighbor: Link = outlet(key + direction)
		if neighbor != null and neighbor.target == key:
			result.append(neighbor)
	return result


func outlet(key: Vector2i) -> Link:
	var result: Link = _candidate(key)
	if result == null:
		return null
	var next: Link = _candidate(result.target)
	if next != null and result.level <= next.level + 0.10:
		return null
	return result


func basin_at(point: Vector2) -> Vector2i:
	var key: Vector2i = key_at(point)
	# Every portal decreases regional rank. The limit bounds work in the inspector.
	for step: int in range(128):
		var link: Link = outlet(key)
		if link == null or link.level <= Field.Geography.SEA_LEVEL:
			break
		key = link.target
	return key


func _candidate(key: Vector2i) -> Link:
	if _outputs.has(key):
		return _outputs[key]
	var center: Vector2 = (Vector2(key) + Vector2.ONE * 0.5) * REGION_METERS
	if _field.geography.oceanward(center) or _rank(key) <= Field.Geography.SEA_LEVEL:
		_outputs[key] = null
		return null
	var best: float = _rank(key)
	var target: Vector2i = key
	for direction: Vector2i in NEIGHBORS:
		var neighbor: Vector2i = key + direction
		var rank: float = _rank(neighbor)
		if rank < best:
			best = rank
			target = neighbor
	if key == target:
		_outputs[key] = null
		return null
	var link := Link.new()
	link.source = key
	link.target = target
	var edge: Vector2 = Vector2(target - key)
	var corner: Vector2 = Vector2(key) * REGION_METERS + edge.max(Vector2.ZERO) * REGION_METERS
	var across := Vector2(absf(edge.y), absf(edge.x))
	var lowest: float = INF
	for i: int in range(4, 29):
		var position: Vector2 = corner + across * (i * 32.0)
		var level: float = _field.height(position.x, position.y)
		var inner: Vector2 = position - edge * 24.0
		var outer: Vector2 = position + edge * 24.0
		var cost: float = maxf(level, _field.height(inner.x, inner.y)) + maxf(0.0, _field.height(outer.x, outer.y) - level)
		if cost < lowest:
			lowest = cost
			link.point = position
			link.level = level - 0.68
	var humidity: float = _field.climate.humidity(center.x, center.y)
	var arid: float = _field.climate.desert_weight(center.x, center.y)
	link.discharge = BORDER_RUNOFF * lerpf(0.18, 1.0, humidity) * lerpf(1.0, 0.23, arid)
	_outputs[key] = link
	return link


func _rank(key: Vector2i) -> float:
	if _ranks.has(key):
		return _ranks[key]
	var base: Vector2 = Vector2(key) * REGION_METERS
	var sum: float = 0.0
	for offset: Vector2 in [Vector2(256, 256), Vector2(768, 256), Vector2(512, 512),
			Vector2(256, 768), Vector2(768, 768)]:
		sum += _field.height(base.x + offset.x, base.y + offset.y)
	var jitter: float = float(Seed.derive(_seed, "watershed_rank", key, Seed.HYDROLOGY_VERSION)) / 4294967296.0
	var rank: float = sum / 5.0 + jitter * 0.01
	_ranks[key] = rank
	return rank
