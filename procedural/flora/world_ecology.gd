extends RefCounted
## Runs compact populations on global ecological cells, independent of graphic LOD.

const Population = preload("res://procedural/flora/flora_population.gd")
const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Preview = preload("res://procedural/flora/flora_preview_data.gd")

const BUDGET_USEC: int = 1000
const NEAR_RADIUS: int = 1
const MAX_RADIUS: int = 3

var population: Population
var center := Vector2i(2147483647, 2147483647)
var radius: int = MAX_RADIUS
var last_usec: int
var last_update_day: int
var changed: bool
var _window: Array[Vector2i] = []
var _cursor: int


func _init(world_seed: int) -> void:
	population = Population.new(Catalog.new(world_seed))


func move(point: Vector2) -> void:
	var next := Vector2i((point / Soil.CELL_METERS).floor())
	var extent: int = mini(MAX_RADIUS, maxi(radius, NEAR_RADIUS))
	if next == center and _window.size() == (extent * 2 + 1) ** 2:
		return
	center = next
	_window.clear()
	for width: int in range(extent + 1):
		for z: int in range(-width, width + 1):
			for x: int in range(-width, width + 1):
				if maxi(absi(x), absi(z)) == width:
					_window.append(center + Vector2i(x, z))
	_cursor = 0
	changed = true


func update(target_day: int, rain: float, soil_at: Callable) -> void:
	if _window.is_empty():
		return
	var started: int = Time.get_ticks_usec()
	var count: int = 0
	while count < mini(8, _window.size()) and Time.get_ticks_usec() - started < BUDGET_USEC:
		var key: Vector2i = _window[_cursor]
		_cursor = (_cursor + 1) % _window.size()
		count += 1
		if not population.cells.has(key):
			var soil: Soil = soil_at.call(key)
			if soil == null:
				continue
			population.add_cell(key, soil)
		var cell: Population.Cell = population.cells[key]
		var age: int = target_day - cell.last_day
		if age <= 0:
			continue
		var near: bool = _distance(key) <= NEAR_RADIUS
		var stride: int = 1 if near else 7
		if age < stride and not near:
			continue
		var days: int = mini(age, 30 if age > 30 else stride)
		var arrivals: Dictionary[Vector2i, Dictionary] = {}
		population.step_cell(key, cell.last_day, days, rain, arrivals)
		for destination: Vector2i in arrivals:
			population.accept_seeds(destination, arrivals[destination])
		last_update_day = maxi(last_update_day, cell.last_day)
		changed = true
	last_usec = Time.get_ticks_usec() - started


func visual_state() -> Dictionary[Vector2i, PackedVector4Array]:
	var result: Dictionary[Vector2i, PackedVector4Array] = {}
	for key: Vector2i in _window:
		var cell: Population.Cell = population.cells.get(key)
		if cell != null and cell.last_day > 0:
			result[key] = Preview.cell_state(population.catalog, cell)
	changed = false
	return result


func _distance(key: Vector2i) -> int:
	var delta: Vector2i = (key - center).abs()
	return maxi(delta.x, delta.y)
