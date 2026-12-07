extends MeshInstance3D

const CloudShapes = preload("res://procedural/sky/cloud_shapes.gd")
const CloudTexture = preload("res://procedural/sky/cloud_texture.gd")
const Weather = preload("res://procedural/sky/cloud_weather.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const NEAR_RIDGE := Color("#6187b8")
const DOME_RADIUS: float = 3420.0

static var _grain: ImageTexture3D
static var _shapes: Dictionary[int, CloudShapes.Shape] = {}

var cloud_layer: MeshInstance3D
var _cloud_material: ShaderMaterial
var _elapsed: float
var _world_seed: int
var _has_world: bool
var _climate_wind := Vector2.ZERO
var _climate_drift := Vector2.ZERO


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var dome := SphereMesh.new()
	dome.radius = DOME_RADIUS
	dome.height = DOME_RADIUS * 2.0
	dome.radial_segments = 32
	dome.rings = 16
	mesh = dome
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var background := ShaderMaterial.new()
	background.shader = preload("res://rendering/painted_sky.gdshader")
	background.render_priority = -20
	material_override = background

	if _grain == null:
		_grain = ImageTexture3D.new()
		var side: int = CloudTexture.SIDE
		_grain.create(Image.FORMAT_R8, side, side, side, false, CloudTexture.slices())
	_cloud_material = ShaderMaterial.new()
	_cloud_material.shader = preload("res://rendering/painted_clouds.gdshader")
	_cloud_material.render_priority = -19
	_cloud_material.set_shader_parameter(&"cloud_grain", _grain)
	_cloud_material.set_shader_parameter(&"field_period", float(Weather.PERIOD))
	cloud_layer = MeshInstance3D.new()
	cloud_layer.top_level = true
	cloud_layer.custom_aabb = AABB(Vector3(-5200.0, -100.0, -5200.0), Vector3(10400.0, 1550.0, 10400.0))
	cloud_layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud_layer.material_override = _cloud_material
	add_child(cloud_layer)
	cloud_layer.global_transform = Transform3D.IDENTITY


func configure(world_seed: int) -> void:
	if cloud_layer == null or (_has_world and world_seed == _world_seed):
		return
	_world_seed = world_seed
	_has_world = true
	_elapsed = 0.0
	_climate_drift = Vector2.ZERO
	cloud_layer.mesh = _build_cloud_mesh(world_seed)


func shade_at(sun_direction: Vector3, daylight: float, twilight: float) -> void:
	if cloud_layer == null:
		return
	for material: ShaderMaterial in [material_override, _cloud_material]:
		material.set_shader_parameter(&"sun_direction", sun_direction)
		material.set_shader_parameter(&"daylight", daylight)
		material.set_shader_parameter(&"twilight", twilight)


func apply_weather(cloud: float, wind: Vector2) -> void:
	_climate_wind = wind
	if cloud_layer == null:
		return
	for material: ShaderMaterial in [material_override, _cloud_material]:
		material.set_shader_parameter(&"weather_cover", cloud)


func set_submerged(active: bool) -> void:
	if cloud_layer == null:
		return
	cloud_layer.visible = not active
	material_override.set_shader_parameter(&"submerged", active)


func set_underwater_haze(color: Color) -> void:
	if material_override != null:
		material_override.set_shader_parameter(&"underwater_haze", color)


func follow(camera: Camera3D, delta: float, anchor: Vector2i) -> void:
	if cloud_layer == null:
		return
	global_position = camera.global_position
	_elapsed += delta
	_climate_drift += _climate_wind * delta * 0.35
	_climate_drift = Vector2(fposmod(_climate_drift.x, Weather.PERIOD * 2.0),
			fposmod(_climate_drift.y, Weather.PERIOD * 2.0))
	var phase := Vector2(posmod(anchor.x * Settings.CHUNK_SIZE, Weather.PERIOD),
			posmod(anchor.y * Settings.CHUNK_SIZE, Weather.PERIOD))
	_cloud_material.set_shader_parameter(&"world_origin", phase)
	_cloud_material.set_shader_parameter(&"low_wind", Weather.wind_phase(_elapsed, 0) + _climate_drift)
	_cloud_material.set_shader_parameter(&"high_wind", Weather.wind_phase(_elapsed, 1) + _climate_drift * 0.5)
	_cloud_material.set_shader_parameter(&"flex_phase", fposmod(_elapsed * 0.18, TAU))


static func _build_cloud_mesh(world_seed: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var first: int = 0
	for cloud: Weather.Cloud in Weather.field(world_seed, CloudShapes.VARIANTS):
		var key: int = cloud.stamp + cloud.layer * CloudShapes.VARIANTS
		if not _shapes.has(key):
			_shapes[key] = CloudShapes.volume(cloud.stamp, cloud.layer == 1)
		var shape: CloudShapes.Shape = _shapes[key]
		for index: int in range(shape.points.size()):
			surface.set_color(Color(cloud.heading, cloud.size, cloud.aspect, cloud.layer))
			surface.set_custom(0, Color(cloud.center.x, cloud.center.y, cloud.center.z, cloud.phase))
			surface.set_normal(shape.normals[index])
			surface.add_vertex(shape.points[index])
		for index: int in shape.indices:
			surface.add_index(first + index)
		first += shape.points.size()
	return surface.commit()
