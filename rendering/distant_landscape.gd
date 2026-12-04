extends MeshInstance3D
## Visual-only terrain beyond the streamed chunks, sampled from the same world field.

const Hydrology = preload("res://procedural/hydrology/hydrology_manager.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const SIZE: int = Settings.CHUNK_SIZE
const RING_STEPS: Array[int] = [8, 14, 20, 25, 32, 40, 50, 64, 82, 107, 139, 175, 215, 265, 323, 380]
const FAR_PLANE: float = 3650.0

var _job := Thread.new()
var _requested_radius: int
var _requested_field: Field
var _building_center := Vector2i.ZERO
var _building_radius: int
var _building_field: Field
var _visible_center := Vector2i.ZERO


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var backdrop := StandardMaterial3D.new()
	backdrop.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	backdrop.vertex_color_use_as_albedo = true
	backdrop.vertex_color_is_srgb = true
	backdrop.disable_fog = true
	material_override = backdrop


func shade_at(daylight: float, twilight: float) -> void:
	var backdrop: StandardMaterial3D = material_override as StandardMaterial3D
	if backdrop != null:
		backdrop.albedo_color = Color("#536487").lerp(Color.WHITE, daylight).lerp(Color("#ffe0b6"), twilight * 0.16)


func update_region(field: Field, center: Vector2i, anchor: Vector2i, radius: int, hydrology: Hydrology = null) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if field != _requested_field or radius != _requested_radius:
		mesh = null
	if distance(center, _visible_center) > 2:
		mesh = null
	if _job.is_started() and not _job.is_alive():
		var arrays: Array = _job.wait_to_finish()
		if field == _building_field and radius == _building_radius and distance(center, _building_center) <= 1:
			var landscape := ArrayMesh.new()
			landscape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh = landscape
			_visible_center = _building_center
	if mesh != null:
		var offset: Vector2 = Vector2(_visible_center - anchor) * SIZE + Vector2.ONE * (SIZE * 0.5)
		position = Vector3(offset.x, 0.0, offset.y)
	if _job.is_started() or (mesh != null and _visible_center == center and field == _requested_field and radius == _requested_radius):
		return
	var border: Dictionary[Vector2i, Riverbed] = {}
	if hydrology != null:
		for offset: int in range(-radius, radius + 1):
			for side: Vector2i in [Vector2i(offset, -radius), Vector2i(offset, radius),
					Vector2i(radius, offset), Vector2i(-radius, offset)]:
				var key: Vector2i = center + side
				if border.has(key) or not field.geography.contains_chunk(key):
					continue
				var patch: Riverbed = hydrology.patch_for_chunk(key)
				if patch == null:
					return
				border[key] = patch
	_requested_radius = radius
	_requested_field = field
	_building_center = center
	_building_radius = radius
	_building_field = field
	_job.start(build.bind(field, center, radius, border))


func _exit_tree() -> void:
	if _job.is_started():
		_job.wait_to_finish()


static func distance(a: Vector2i, b: Vector2i) -> int:
	var delta: Vector2i = (a - b).abs()
	return maxi(delta.x, delta.y)


static func build(field: Field, center: Vector2i, radius: int,
		border: Dictionary[Vector2i, Riverbed] = {}) -> Array:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var world_center: Vector2 = Vector2(center) * SIZE + Vector2.ONE * (SIZE * 0.5)
	var edge: float = (radius + 0.5) * SIZE
	var span: float = edge
	var divisions: int = (radius * 2 + 1) * 32
	var inner_start: int
	var inner_divisions: int
	# Consecutive rings share corners; a transition connects two inner segments to one outer segment.
	for ring: int in range(RING_STEPS.size() + 1):
		if ring > 0:
			span += RING_STEPS[ring - 1]
			var target: int = 80 if span < 420.0 else (40 if span < 960.0 else 20)
			if divisions >= target * 2 and divisions % 2 == 0:
				@warning_ignore("integer_division")
				divisions /= 2
		var start: int = vertices.size()
		for side: int in range(4):
			for i: int in range(divisions):
				var axis: float = lerpf(-span, span, float(i) / divisions)
				var local: Vector2 = _edge_point(side, axis, span)
				var at: Vector2 = world_center + local
				var elevation: float = field.height(at.x, at.y)
				if ring == 0 and not border.is_empty():
					var inset: Vector2 = at.lerp(world_center, 0.0001)
					var chunk := Vector2i((inset / SIZE).floor())
					if border.has(chunk):
						elevation = border[chunk].carve(at.x, at.y, elevation)
				var depth: float = local.length()
				var desert: float = field.climate.desert_weight(at.x, at.y)
				var sample_step: float = lerpf(7.0, 48.0, smoothstep(280.0, 1500.0, depth))
				var exposure: float = clampf((elevation - field.height(at.x - sample_step, at.y + sample_step)) / sample_step, -1.0, 1.0)
				var crest: float = smoothstep(-15.0, 52.0, elevation)
				var green: Color = Color("#355e91").lerp(Color("#93ac77"), clampf(crest * 0.32 + 0.45 - 0.42 * exposure, 0.0, 1.0))
				var sand: Color = Color("#766e87").lerp(Color("#c3a17c"), clampf(0.49 + crest * 0.20 - exposure * 0.43, 0.0, 1.0))
				var haze: Color = Color("#5486c5").lerp(Color("#9fc5e8"), smoothstep(320.0, 2350.0, depth))
				sand = sand.lerp(Color("#5276ac"), smoothstep(240.0, 900.0, depth) * (0.30 + maxf(0.0, exposure) * 0.18))
				haze = haze.lerp(Color("#92abce"), desert * 0.10)
				var mist: float = 0.51 + 0.46 * smoothstep(edge + 40.0, 1550.0, depth)
				var color: Color = green.lerp(sand, desert).lerp(haze, mist)
				vertices.append(Vector3(local.x, elevation, local.y))
				colors.append(color)
		if ring > 0:
			@warning_ignore("integer_division")
			var ratio: int = inner_divisions / divisions
			for i: int in range(divisions * 4):
				var a: int = inner_start + i * ratio
				var b: int = inner_start + ((i + 1) * ratio) % (inner_divisions * 4)
				var c: int = start + i
				var d: int = start + (i + 1) % (divisions * 4)
				if ratio == 2:
					indices.append_array(PackedInt32Array([a, c, a + 1, a + 1, c, d, a + 1, d, b]))
				else:
					indices.append_array(PackedInt32Array([a, c, d, a, d, b]))
		inner_start = start
		inner_divisions = divisions
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


static func _edge_point(side: int, axis: float, span: float) -> Vector2:
	match side:
		0: return Vector2(axis, -span)
		1: return Vector2(span, axis)
		2: return Vector2(-axis, span)
	return Vector2(-span, -axis)
