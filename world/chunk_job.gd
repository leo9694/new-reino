extends RefCounted

const ContactPatch = preload("res://procedural/geometry/contact_patch.gd")
const WaterMesh = preload("res://procedural/hydrology/water_mesh_generator.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")
const Art = preload("res://core/configuration/art_settings.gd")
const GroundMaterial = preload("res://rendering/ground_material.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const Grid = preload("res://procedural/geometry/height_grid.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const Palette = preload("res://rendering/world_palette.gd")
const Biomes = preload("res://procedural/geometry/biome_materials.gd")
const Aquatic = preload("res://procedural/biomes/aquatic_habitat.gd")

const SIZE: int = Settings.CHUNK_SIZE
const CELLS: int = 32
const STEP: float = 2.0

var grid: Grid
var riverbed: Riverbed
var water_mesh: WaterMesh
var water_volume: WaterMesh.Volume
var colors := PackedColorArray()
var paint_uv := PackedVector2Array()
var uv := PackedVector2Array()
var biome_surface := PackedFloat32Array()
var aquatic_bed := PackedFloat32Array()
var _has_aquatic_bed: bool
var water_style := PackedVector4Array()
var water_glow := Vector4.ZERO
var biome_recipes := Vector3i(-1, -1, -1)
var groups: Dictionary[int, Array] = {}
var work_usec: int
var contacts := ContactPatch.new()
var _patch_batches: Array[int]
var _patch_batch: int
var _patch_index: int
var _ordered: bool
var _flora: Scatter
var _key: Vector2i
var _band: int
var _candidate: int
var _field: Field
var _origin: Vector2
var _amplitude: float
var _cursor: int
var _art: Art
var _coastal: bool
var _ecotone_weights := PackedVector3Array()
var _ecotone_paints := PackedColorArray()


func _init(field: Field, key: Vector2i, topology: PackedInt32Array, amplitude: float, flora: Scatter = null, art: Art = null, water: Riverbed = null) -> void:
	_field = field
	_key = key
	_flora = flora
	_art = art
	_amplitude = amplitude
	_origin = Vector2(key) * SIZE
	_coastal = (_origin / field.geography.half_extent).length() > Field.Geography.INLAND
	riverbed = water
	var carve: Callable = riverbed.carve if riverbed != null else Callable()
	grid = Grid.new(field, _origin, CELLS, STEP, topology, true, carve)
	colors.resize(grid.vertices.size())
	paint_uv.resize(colors.size())
	uv.resize(grid.vertices.size())
	if field.climate.atlas != null:
		var atlas: Field.Climate.Atlas = field.climate.atlas
		biome_recipes = atlas.material_regions(_origin + Vector2.ONE * SIZE * 0.5)
		if atlas.is_single_ecotone_cell(_origin, _origin + Vector2.ONE * SIZE):
			# The atlas is already bilinear here, so four exact samples give the same field.
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
				var point: Vector2 = _origin + corner * SIZE
				_ecotone_weights.append(atlas.material_weights(point, biome_recipes))
				_ecotone_paints.append(atlas.ecotone_pigment_at(point))
		biome_surface.resize(grid.vertices.size() * 4)
		if _coastal or riverbed != null:
			aquatic_bed.resize(grid.vertices.size() * 2)
		if riverbed != null:
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
				var weights: PackedFloat32Array = field.climate.atlas.influences_at(_origin + corner * SIZE)
				water_glow[water_style.size()] = weights[11]
				water_style.append(Biomes.water_style(weights))


func advance(deadline: int) -> bool:
	if not grid.advance(maxi(0, deadline - Time.get_ticks_usec())):
		return false
	if riverbed != null and water_volume == null:
		if water_mesh == null:
			water_mesh = WaterMesh.new(grid, riverbed, _origin, CELLS)
		if not water_mesh.advance(deadline):
			return false
		water_volume = water_mesh.volume()
	# A multiple of the macro wash period and all quarter-scale material repeats.
	var paint_period: float = GroundMaterial.UV_REPEAT_METERS * 32.0
	var paint_origin := Vector2(fposmod(_origin.x, paint_period), fposmod(_origin.y, paint_period))
	while _cursor < colors.size() and Time.get_ticks_usec() < deadline:
		var vertex: Vector3 = grid.vertices[_cursor]
		uv[_cursor] = (paint_origin + Vector2(vertex.x, vertex.z)) / GroundMaterial.UV_REPEAT_METERS
		var env := _field.climate.sample(_origin.x + vertex.x, _origin.y + vertex.z,
				vertex.y, grid.normals[_cursor].y)
		colors[_cursor] = Palette.ground(env, grid.tint[_cursor], _amplitude, Palette.Overlay.OFF, grid.normals[_cursor], _art)
		var trail: float = _field.trail(_origin.x + vertex.x, _origin.y + vertex.z, env.slope, env.desert)
		var moss: float = smoothstep(0.40, 0.75, env.humidity + (0.5 - grid.tint[_cursor]) * 0.27)
		moss *= 1.0 - smoothstep(_amplitude * 0.22, _amplitude * 1.10, vertex.y)
		var earth: float = maxf(trail * 0.96, smoothstep(0.09, 0.28, env.slope + (1.0 - env.humidity) * 0.074))
		var terrain_color: Color = colors[_cursor]
		var substrate: float = _field.substrate(_origin.x + vertex.x, _origin.y + vertex.z, env, trail)
		terrain_color.a = float(roundi(moss * 3.0) * 64 + roundi(earth * 3.0) * 16 + roundi(substrate * 3.0) * 4 + roundi(trail * 3.0)) / 255.0
		colors[_cursor] = terrain_color
		var paint: Color = Palette.painted_ground(env, grid.tint[_cursor], _amplitude, grid.normals[_cursor], _art, trail)
		if env.biome >= 0:
			var local := Vector2(vertex.x, vertex.z)
			var regional: Color
			var weights: Vector3
			if _ecotone_weights.is_empty():
				var point: Vector2 = _origin + local
				regional = _field.climate.atlas.ecotone_pigment_at(point)
				weights = _field.climate.atlas.material_weights(point, biome_recipes)
			else:
				var blend: Vector2 = local / SIZE
				regional = _ecotone_paints[0].lerp(_ecotone_paints[1], blend.x).lerp(_ecotone_paints[2].lerp(_ecotone_paints[3], blend.x), blend.y)
				weights = _ecotone_weights[0].lerp(_ecotone_weights[1], blend.x).lerp(_ecotone_weights[2].lerp(_ecotone_weights[3], blend.x), blend.y)
			regional = regional.lerp(Color("#a8b4c5"), smoothstep(0.15, 0.34, env.slope) * 0.55)
			var moisture: float = water_mesh.wet_ground[_cursor] if water_mesh != null else 0.0
			biome_surface[_cursor * 4] = weights.x
			biome_surface[_cursor * 4 + 1] = weights.y
			biome_surface[_cursor * 4 + 2] = weights.z
			biome_surface[_cursor * 4 + 3] = clampf(moisture, 0.0, 1.0)
			paint = paint.lerp(regional.darkened(moisture * 0.12), 0.58 - smoothstep(0.09, 0.35, env.slope) * 0.21)
			paint = Color(clampf(paint.r, 0.0, 1.0), clampf(paint.g, 0.0, 1.0), clampf(paint.b, 0.0, 1.0))
		if water_mesh != null:
			paint = Palette.wet_bank(paint, env, water_mesh.wet_ground[_cursor])
		if _coastal:
			var beach: float = 1.0 - smoothstep(0.2, 4.8, absf(vertex.y - Field.Geography.SEA_LEVEL))
			paint = paint.lerp(Color("#bfa885"), beach * (1.0 - smoothstep(0.08, 0.26, env.slope)) * 0.78)
		if not aquatic_bed.is_empty():
			var sea_depth: float = maxf(0.0, Field.Geography.SEA_LEVEL - vertex.y) if _coastal else 0.0
			var depth: float = maxf(sea_depth, water_mesh.bed_depth[_cursor] if water_mesh != null else 0.0)
			var current: float = water_mesh.bed_current[_cursor] if water_mesh != null else 0.0
			if depth > 0.0:
				_has_aquatic_bed = true
				var habitat: Aquatic.Sample = Aquatic.sample(env.biome, depth, env.slope, current < 0.01,
						sea_depth > 0.0, smoothstep(0.0, 26.0, sea_depth), current, env.temperature, env.humidity)
				var sediment: Color = Aquatic.BOTTOM_TINTS[habitat.profile]
				paint = paint.lerp(sediment, smoothstep(0.01, 0.78, depth) * 0.84)
				aquatic_bed[_cursor * 2] = depth
				aquatic_bed[_cursor * 2 + 1] = float(habitat.bed) * 0.25
		var rg: int = roundi(paint.r * 255.0) * 256 + roundi(paint.g * 255.0)
		var bd: int = roundi(paint.b * 255.0) * 256 + roundi(env.desert * 255.0)
		paint_uv[_cursor] = Vector2(float(rg), float(bd)) / 65535.0
		_cursor += 1
	if _cursor < colors.size():
		return false
	if _flora == null:
		return true
	if not _distribute(deadline):
		return false
	return _project_contacts(deadline)


func _project_contacts(deadline: int) -> bool:
	if not _ordered:
		_patch_batches = groups.keys()
		_ordered = true
	while _patch_batch < _patch_batches.size() and Time.get_ticks_usec() < deadline:
		var batch: int = _patch_batches[_patch_batch]
		var items: Array = groups[batch]
		if _patch_index == 0:
			items.sort_custom(func(a: Scatter.Placement, b: Scatter.Placement) -> bool: return a.rank < b.rank)
		var kind: int = Scatter.kind_of(batch)
		if Scatter.is_biome_detail(kind) or kind in [Scatter.Kind.GRASS, Scatter.Kind.LUMINOUS_GRASS, Scatter.Kind.FLOWER] \
				or (kind == Scatter.Kind.DRY and Scatter.variant_of(batch) == 1):
			_patch_batch += 1
			continue
		while _patch_index < items.size() and Time.get_ticks_usec() < deadline:
			contacts.stamp(grid, items[_patch_index], batch, (float(_patch_index) + 0.5) / items.size())
			_patch_index += 1
		if _patch_index < items.size():
			return false
		_patch_index = 0
		_patch_batch += 1
	return _patch_batch == _patch_batches.size()


func _distribute(deadline: int) -> bool:
	if _field.geography.oceanward(_origin + Vector2.ONE * SIZE * 0.5):
		_band = maxi(_band, 3)
	var moisture: Callable = _water_at if water_volume != null or _coastal else Callable()
	while _band < 3 and Time.get_ticks_usec() < deadline:
		var width: int = SIZE >> (3 - _band)
		@warning_ignore("integer_division")
		var cell := Vector2i(_candidate % width, _candidate / width)
		_flora.candidate(_key * width + cell, _band, _key, _field, surface_at, groups, _paint_at, moisture)
		_candidate += 1
		if _candidate == width * width:
			_candidate = 0
			_band += 1
	if _band < 3:
		return false
	if not _has_aquatic_bed:
		aquatic_bed.clear()
		return true
	const STRIDE: int = 4
	const WIDTH: int = SIZE / STRIDE
	while _candidate < WIDTH * WIDTH and Time.get_ticks_usec() < deadline:
		@warning_ignore("integer_division")
		var cell := Vector2i(_candidate % WIDTH, _candidate / WIDTH)
		_flora.aquatic_candidate(_key * WIDTH + cell, Vector2(cell) * STRIDE, _origin, _field, surface_at,
				water_volume, riverbed, groups)
		_candidate += 1
	return _candidate == WIDTH * WIDTH


func surface_at(point: Vector2) -> Vector2:
	var x: int = clampi(floori(point.x / STEP), 0, CELLS - 1)
	var z: int = clampi(floori(point.y / STEP), 0, CELLS - 1)
	var u: float = clampf(point.x / STEP - x, 0.0, 1.0)
	var v: float = clampf(point.y / STEP - z, 0.0, 1.0)
	var a: int = z * (CELLS + 1) + x
	var b: int = a + 1
	var c: int = a + CELLS + 1
	var d: int = c + 1
	if u + v <= 1.0:
		return _vertex_surface(a) * (1.0 - u - v) + _vertex_surface(b) * u + _vertex_surface(c) * v
	return _vertex_surface(d) * (u + v - 1.0) + _vertex_surface(c) * (1.0 - u) + _vertex_surface(b) * (1.0 - v)


func _vertex_surface(index: int) -> Vector2:
	return Vector2(grid.vertices[index].y, grid.normals[index].y)


func _water_at(point: Vector2) -> float:
	if _coastal and surface_at(point).x < Field.Geography.SEA_LEVEL:
		return -1.0
	if water_volume == null:
		return 0.0
	if water_volume.flooded_at(point):
		if _field.climate.atlas != null and _field.climate.atlas.region_at(_origin + point) == 10:
			var depth: float = water_volume.depth_at(Vector3(point.x, surface_at(point).x, point.y), 1.0, 1.0, 1.0)
			return -depth if depth > 0.03 else -1.0
		return -1.0
	var nearest: Vector2i = Vector2i((point / STEP).round()).clamp(Vector2i.ZERO, Vector2i(CELLS, CELLS))
	return water_mesh.wet_ground[nearest.y * (CELLS + 1) + nearest.x]


func _paint_at(point: Vector2) -> Color:
	var nearest: Vector2i = Vector2i((point / STEP).round()).clamp(Vector2i.ZERO, Vector2i(CELLS, CELLS))
	var packed: Vector2 = paint_uv[nearest.y * (CELLS + 1) + nearest.x] * 65535.0
	var rg: int = roundi(packed.x)
	var bd: int = roundi(packed.y)
	return Color(float(rg >> 8) / 255.0, float(rg & 255) / 255.0, float(bd >> 8) / 255.0)
