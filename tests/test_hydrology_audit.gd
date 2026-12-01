extends SceneTree
## Offline audit of the production-resolution watershed and the generated shoreline.

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const WorldField = preload("res://procedural/terrain/world_field.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Hydrology = preload("res://procedural/hydrology/hydrology_manager.gd")
const Region = preload("res://procedural/hydrology/hydro_region.gd")
const Rivers = preload("res://procedural/hydrology/river_network.gd")
const Watersheds = preload("res://procedural/hydrology/watershed_generator.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")
const WaterMesh = preload("res://procedural/hydrology/water_mesh_generator.gd")
const Job = preload("res://world/chunk_job.gd")
const SEAM_TOLERANCE: float = 0.035
const OPEN_EDGE_DEPTH: float = 0.16
const DEEP_LAKE_DEPTH: float = 2.0

var _failures: int
var _seed: int
var _chunk_count: int
var _face_count: int
var _lake_steps: int
var _deep_lake_points: int
var _deepest_lake_point: float
var _open_edges: int
var _bank_plants: int
var _water_rocks: int
var _meshes: Dictionary[Vector2i, WaterMesh] = {}


func _initialize() -> void:
	var explicit_seed: bool
	var explicit_chunk: bool
	var chunk := Vector2i.ZERO
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			var value: String = arg.trim_prefix("--seed=")
			if not value.is_valid_int():
				_usage()
				return
			_seed = value.to_int()
			explicit_seed = true
		if arg.begins_with("--chunk="):
			var coords: PackedStringArray = arg.trim_prefix("--chunk=").split(",")
			if coords.size() != 2 or not coords[0].is_valid_int() or not coords[1].is_valid_int():
				_usage()
				return
			chunk = Vector2i(coords[0].to_int(), coords[1].to_int())
			explicit_chunk = true
	if explicit_seed or explicit_chunk:
		_run(_seed if explicit_seed else 28491, chunk, explicit_chunk)
	else:
		_run(28491, Vector2i(-2, 0), false)
		_run(-42, Vector2i(1, -1), false)
		_expect(_face_count > 0 and _lake_steps > 0 and _deep_lake_points > 0, "cobertura insuficiente de água ou lago profundo", Vector2.ZERO)
		_expect(_bank_plants > 0 and _water_rocks > 0, "a auditoria precisa encontrar plantas em terra e rochas na água", Vector2.ZERO)
	print("Inspeção: %d chunks, %d faces, %d bordas examinadas, %d passos de lago." % [
			_chunk_count, _face_count, _open_edges, _lake_steps])
	print("Lagos profundos: %d pontos examinados até %.2f m de profundidade." % [_deep_lake_points, _deepest_lake_point])
	print("Distribuição: %d plantas em terra e %d rochas em água." % [_bank_plants, _water_rocks])
	print("Auditoria hídrica: %d falhas." % _failures)
	quit(1 if _failures > 0 else 0)


func _usage() -> void:
	printerr("Use --seed=28491 --chunk=-2,0 com coordenadas inteiras.")
	quit(2)


func _run(seed_value: int, chunk: Vector2i, explicit_chunk: bool) -> void:
	_seed = seed_value
	_meshes.clear()
	var settings := Settings.new()
	settings.world_seed = seed_value
	var field := WorldField.new(settings)
	var simulation := Hydrology.new()
	simulation.configure(settings)
	var region: Region = simulation.request(Watersheds.key_at(Vector2(chunk) * Job.SIZE + Vector2.ONE))
	_audit_flow(region)
	_audit_balance(simulation, region)
	var keys: Array[Vector2i] = [chunk]
	if not explicit_chunk:
		for reach: Rivers.Reach in region.reaches:
			if reach.renderable and reach.discharge > 0.05:
				var middle: Vector2 = (reach.a + reach.b) * 0.5
				var river_chunk := Vector2i((middle / Job.SIZE).floor())
				if not keys.has(river_chunk):
					keys.append(river_chunk)
				if keys.size() >= 5:
					break
		for lake_id: int in range(mini(3, region.lakes.size())):
			var cell: int = region.lakes[lake_id].cells[0]
			var position: Vector2 = Rivers.position(region.key, cell, region.side)
			var lake_chunk := Vector2i((position / Job.SIZE).floor())
			if not keys.has(lake_chunk):
				keys.append(lake_chunk)
	var topology: PackedInt32Array = Grid.create_indices(Job.CELLS)
	var flora := Scatter.new(_seed)
	for key: Vector2i in keys:
		_build_chunk(simulation, field, topology, key, flora, settings.amplitude)
	for key: Vector2i in keys:
		_build_chunk(simulation, field, topology, key + Vector2i.RIGHT)
		_build_chunk(simulation, field, topology, key + Vector2i.DOWN)
	for key: Vector2i in keys:
		_audit_edges(key)
		_audit_seam(key, Vector2i.RIGHT)
		_audit_seam(key, Vector2i.DOWN)
	simulation.close()


func _audit_nature(job: Job, key: Vector2i) -> void:
	for batch: int in job.groups:
		var kind: int = Scatter.kind_of(batch)
		for item: Scatter.Placement in job.groups[batch]:
			var point := Vector2(item.transform.origin.x, item.transform.origin.z)
			var submerged: bool = _surface_at(job.water_volume, point).y > 0.0001
			if Scatter.is_rock(kind):
				_water_rocks += int(submerged)
			else:
				_bank_plants += int(not submerged)
				_expect(not submerged, "vegetação terrestre na água (tipo %d)" % kind, Vector2(key) * Job.SIZE + point)


func _audit_flow(region: Region) -> void:
	var count: int = region.heights.size()
	var origin: Vector2 = Vector2(region.key) * Watersheds.REGION_METERS
	_expect(region.flow.order.size() == count, "ordem D8 incompleta", origin)
	var visited := PackedByteArray()
	visited.resize(count)
	for cell: int in region.flow.order:
		if cell < 0 or cell >= count:
			_expect(false, "índice de célula D8 inválido: %d" % cell, origin)
			continue
		var target: int = region.flow.downstream[cell]
		var position: Vector2 = Rivers.position(region.key, cell, region.side)
		var valid: bool = target == -1
		if target >= 0 and target < count and visited[target]:
			var next: Vector2 = Rivers.position(region.key, target, region.side)
			var distance: Vector2 = (next - position).abs()
			valid = maxf(distance.x, distance.y) <= region.step_m + 0.001 and (
					region.flow.routed[target] <= region.flow.routed[cell])
		_expect(not visited[cell] and valid, "D8 com ciclo, célula repetida, salto ou subida", position)
		visited[cell] = 1
		_expect(is_finite(region.discharge[cell]) and region.baseflow[cell] >= 0.0
				and region.discharge[cell] >= region.baseflow[cell], "vazão ou recarga inválida", position)
	for reach: Rivers.Reach in region.reaches:
		if not reach.renderable:
			continue
		if reach.stations.size() != reach.stages.size() or reach.stages.size() < 2:
			# Some synthetic and boundary reaches use just the two original endpoints.
			_expect(reach.stations.is_empty() and reach.stages.is_empty() and
					is_finite(reach.stage_a) and is_finite(reach.stage_b) and reach.stage_a >= reach.stage_b,
					"perfil do canal inválido", reach.a)
			continue
		_expect(is_finite(reach.stages[0]), "cota inicial inválida", reach.stations[0])
		for i: int in range(1, reach.stages.size()):
			_expect(is_finite(reach.stages[i]) and reach.stages[i] <= reach.stages[i - 1] + 0.0001,
					"cota do canal sobe a jusante", reach.stations[i])


func _audit_balance(simulation: Hydrology, region: Region) -> void:
	simulation.clock_scale = 1.0
	for scenario: Vector2 in [Vector2(0.0, 2.5), Vector2(2.5, 0.5), Vector2(1.0, 1.0)]:
		simulation.precipitation = scenario.x
		simulation.evaporation = scenario.y
		for step: int in range(4):
			var before := PackedFloat64Array()
			for lake in region.lakes:
				before.append(lake.volume_m3)
			simulation.update(Hydrology.SIM_STEP_SECONDS)
			for i: int in range(region.lakes.size()):
				var lake = region.lakes[i]
				var balance: float = before[i] + (lake.inflow_m3s - lake.evaporation_m3s
						- lake.infiltration_m3s - lake.overflow_m3s) * Hydrology.SIM_STEP_SECONDS
				var point: Vector2 = Rivers.position(region.key, lake.spill, region.side)
				_expect(is_finite(lake.volume_m3) and lake.volume_m3 >= -0.001
						and lake.volume_m3 <= lake.capacity_m3 + 0.001
						and absf(lake.volume_m3 - balance) < 0.01,
						"balanço do lago inválido na chuva %.1f, passo %d" % [scenario.x, step], point)
				_lake_steps += 1


func _build_chunk(simulation: Hydrology, field: WorldField, topology: PackedInt32Array, key: Vector2i,
		flora: Scatter = null, amplitude: float = 0.0) -> void:
	if _meshes.has(key):
		return
	_chunk_count += 1
	var patch: Riverbed = simulation.patch_for_chunk(key)
	if not patch.has_water(key):
		_meshes[key] = null
		return
	var origin: Vector2 = Vector2(key) * Job.SIZE
	var grid: Grid
	var mesh: WaterMesh
	if flora != null:
		var job := Job.new(field, key, topology, amplitude, flora, null, patch)
		while not job.advance(Time.get_ticks_usec() + 10000):
			pass
		grid = job.grid
		mesh = job.water_mesh
		_audit_nature(job, key)
	else:
		grid = Grid.new(field, origin, Job.CELLS, Job.STEP, topology, true, patch.carve)
		while not grid.advance(10000):
			pass
		mesh = WaterMesh.new(grid, patch, origin, Job.CELLS)
		while not mesh.advance(Time.get_ticks_usec() + 10000):
			pass
	_meshes[key] = mesh
	for i: int in range(0, mesh.vertices.size(), 3):
		var a: Vector3 = mesh.vertices[i]
		var b: Vector3 = mesh.vertices[i + 1]
		var c: Vector3 = mesh.vertices[i + 2]
		var center := Vector2(a.x + b.x + c.x, a.z + b.z + c.z) / 3.0
		_expect(a.is_finite() and b.is_finite() and c.is_finite() and (c - a).cross(b - a).y > 0.0,
				"face vertical ou inválida", origin + center)
		for j: int in range(i, i + 3):
			var v: Vector3 = mesh.vertices[j]
			var point := Vector2(v.x, v.z)
			var depth: float = mesh.lake_slots[j].y
			var error: float = v.y - WaterMesh.SURFACE_OFFSET - depth - _bed_at(grid, point)
			_expect(is_finite(depth) and depth >= 0.0 and absf(error) < 0.003,
					"coluna atravessa ou se desprende do leito", origin + point)
		_face_count += 1
	_audit_deep_lake(mesh.volume(), patch, grid, origin)


func _audit_deep_lake(shape: WaterMesh.Volume, patch: Riverbed, grid: Grid, origin: Vector2) -> void:
	if not patch.has_lakes(Vector2i((origin / Job.SIZE).floor())):
		return
	# Read the stage independently of the generated mesh, half a terrain cell apart.
	var spacing: float = Job.STEP * 0.5
	for z: int in range(Job.CELLS * 2):
		for x: int in range(Job.CELLS * 2):
			var point := Vector2(x + 0.5, z + 0.5) * spacing
			var global_point: Vector2 = origin + point
			var ground: float = _bed_at(grid, point)
			var lake: Riverbed.Surface = patch.lake_at(global_point.x, global_point.y, ground)
			if lake == null or lake.depth < DEEP_LAKE_DEPTH or lake.lake_footprint < 3.0:
				continue
			_deep_lake_points += 1
			_deepest_lake_point = maxf(_deepest_lake_point, lake.depth)
			var slot: int = shape.lakes.find(lake.lake) + 1
			var actual: Vector2 = _surface_at(shape, point, slot) if slot > 0 else Vector2.ZERO
			var stage: float = lake.level + WaterMesh.SURFACE_OFFSET
			if actual.y > 0.0:
				_expect(absf(actual.x - stage) <= SEAM_TOLERANCE,
						"lago profundo sem superfície plana (cota %.2f, esperada %.2f)" % [actual.x, stage], global_point)
			else:
				# The upper surface of a river or adjacent basin may own the junction.
				actual = _surface_at(shape, point)
				_expect(actual.y > 0.0 and actual.x >= stage - SEAM_TOLERANCE,
						"lago profundo sem cobertura na cota %.2f" % stage, global_point)


static func _bed_at(grid: Grid, point: Vector2) -> float:
	var cell := Vector2i((point / Job.STEP).floor()).clamp(Vector2i.ZERO, Vector2i.ONE * (Job.CELLS - 1))
	var f: Vector2 = point / Job.STEP - Vector2(cell)
	if f.x + f.y <= 1.0:
		return grid.lattice_height(cell.x, cell.y) * (1.0 - f.x - f.y) \
				+ grid.lattice_height(cell.x + 1, cell.y) * f.x + grid.lattice_height(cell.x, cell.y + 1) * f.y
	return grid.lattice_height(cell.x + 1, cell.y + 1) * (f.x + f.y - 1.0) \
			+ grid.lattice_height(cell.x + 1, cell.y) * (1.0 - f.y) + grid.lattice_height(cell.x, cell.y + 1) * (1.0 - f.x)


func _audit_edges(key: Vector2i) -> void:
	var mesh: WaterMesh = _meshes[key]
	if mesh == null:
		return
	var shape: WaterMesh.Volume = mesh.volume()
	for i: int in range(0, shape.vertices.size(), 3):
		for edge: int in range(3):
			var j: int = i + edge
			var k: int = i + (edge + 1) % 3
			var start: Vector3 = shape.vertices[j]
			var finish: Vector3 = shape.vertices[k]
			var midpoint := Vector2(start.x + finish.x, start.z + finish.z) * 0.5
			var axis := Vector2(finish.x - start.x, finish.z - start.z)
			var depth: float = (shape.slots[j].y + shape.slots[k].y) * 0.5
			if axis.length_squared() < 0.0064 or depth <= OPEN_EDGE_DEPTH:
				continue
			var outward := Vector2(axis.y, -axis.x).normalized()
			var probe: Vector2 = midpoint + outward * 0.008
			if not Rect2(Vector2.ZERO, Vector2.ONE * Job.SIZE).has_point(probe):
				continue # The two chunks are compared separately.
			_open_edges += 1
			var neighbor: Vector2 = _surface_at(shape, probe)
			var position: Vector2 = Vector2(key) * Job.SIZE + midpoint
			_expect(neighbor.y > 0.0, "borda suspensa (%.2f m)" % depth, position)
			var stage: float = (start.y + finish.y) * 0.5
			_expect(neighbor.y <= 0.0 or absf(stage - neighbor.x) < 0.22,
					"salto abrupto entre superfícies (%.2f m)" % absf(stage - neighbor.x), position)


func _audit_seam(key: Vector2i, axis: Vector2i) -> void:
	var near_mesh: WaterMesh = _meshes[key]
	var far_mesh: WaterMesh = _meshes[key + axis]
	var near: WaterMesh.Volume = near_mesh.volume() if near_mesh != null else null
	var far: WaterMesh.Volume = far_mesh.volume() if far_mesh != null else null
	if near == null and far == null:
		return
	for i: int in range(Job.SIZE * 4):
		var lateral: float = (i + 0.5) * 0.25
		var edge := Vector2(Job.SIZE, lateral) if axis.x == 1 else Vector2(lateral, Job.SIZE)
		var first: Vector2 = _surface_at(near, edge)
		var second: Vector2 = _surface_at(far, edge - Vector2(axis) * Job.SIZE)
		if maxf(first.y, second.y) <= SEAM_TOLERANCE:
			continue
		_expect(absf(first.y - second.y) <= SEAM_TOLERANCE
				and absf(first.x - second.x) <= SEAM_TOLERANCE, "desnível ou interrupção na costura",
				Vector2(key) * Job.SIZE + edge)


static func _surface_at(shape: WaterMesh.Volume, point: Vector2, lake_slot: int = -1) -> Vector2:
	if shape == null:
		return Vector2.ZERO
	var cell := Vector2i((point / Job.STEP).floor()).clamp(Vector2i.ZERO, Vector2i.ONE * (Job.CELLS - 1))
	var index: int = cell.y * Job.CELLS + cell.x
	var surface := Vector2.ZERO
	for i: int in range(shape.ranges[index], shape.ranges[index + 1], 3):
		if lake_slot >= 0 and roundi(shape.slots[i].x) != lake_slot:
			continue
		var a: Vector3 = shape.vertices[i]
		var b: Vector3 = shape.vertices[i + 1] - a
		var c: Vector3 = shape.vertices[i + 2] - a
		var p: Vector2 = point - Vector2(a.x, a.z)
		var determinant: float = b.x * c.z - b.z * c.x
		if absf(determinant) < 0.000001:
			continue
		var u: float = (p.x * c.z - p.y * c.x) / determinant
		var v: float = (b.x * p.y - b.z * p.x) / determinant
		var w: float = 1.0 - u - v
		if minf(w, minf(u, v)) < -0.0001:
			continue
		var depth: float = shape.slots[i].y * w + shape.slots[i + 1].y * u + shape.slots[i + 2].y * v
		if depth > surface.y:
			surface = Vector2(a.y + b.y * u + c.y * v, depth)
	return surface


func _expect(condition: bool, issue: String, position: Vector2) -> void:
	if condition:
		return
	_failures += 1
	if _failures <= 24:
		var key := Vector2i((position / Job.SIZE).floor())
		printerr("seed=%d chunk=%s xz=(%.2f, %.2f): %s" % [_seed, key, position.x, position.y, issue])
