extends MeshInstance3D

const CloudShapes = preload("res://procedural/sky/cloud_shapes.gd")
const Weather = preload("res://procedural/sky/cloud_weather.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")
const NEAR_RIDGE := Color("#6187b8")
const DOME_RADIUS: float = 3420.0

static var _atlas: ImageTexture

var cloud_layer: MeshInstance3D
var _cloud_material: ShaderMaterial
var _elapsed: float
var _world_seed: int
var _has_world: bool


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

	if _atlas == null:
		_atlas = ImageTexture.create_from_image(CloudShapes.bake_atlas())
	_cloud_material = ShaderMaterial.new()
	_cloud_material.shader = preload("res://rendering/painted_clouds.gdshader")
	_cloud_material.render_priority = -19
	_cloud_material.set_shader_parameter(&"cloud_atlas", _atlas)
	_cloud_material.set_shader_parameter(&"field_period", float(Weather.PERIOD))
	cloud_layer = MeshInstance3D.new()
	cloud_layer.top_level = true
	cloud_layer.custom_aabb = AABB(Vector3(-5200.0, -100.0, -5200.0), Vector3(10400.0, 1450.0, 10400.0))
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
	cloud_layer.mesh = _build_cloud_mesh(world_seed)


func follow(camera: Camera3D, delta: float, anchor: Vector2i) -> void:
	if cloud_layer == null:
		return
	global_position = camera.global_position
	_elapsed += delta
	var phase := Vector2(posmod(anchor.x * Settings.CHUNK_SIZE, Weather.PERIOD),
			posmod(anchor.y * Settings.CHUNK_SIZE, Weather.PERIOD))
	_cloud_material.set_shader_parameter(&"world_origin", phase)
	_cloud_material.set_shader_parameter(&"low_wind", Weather.wind_phase(_elapsed, 0))
	_cloud_material.set_shader_parameter(&"high_wind", Weather.wind_phase(_elapsed, 1))
	_cloud_material.set_shader_parameter(&"flex_phase", fposmod(_elapsed * 0.18, TAU))


static func _build_cloud_mesh(world_seed: int) -> ArrayMesh:
	var atlas_grid := Vector2(CloudShapes.COLUMNS, CloudShapes.ROWS)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_custom_format(0, SurfaceTool.CUSTOM_R_FLOAT)
	for cloud: Weather.Cloud in Weather.field(world_seed, CloudShapes.COLUMNS * CloudShapes.ROWS):
		@warning_ignore("integer_division")
		var tile := Vector2(cloud.stamp % CloudShapes.COLUMNS, cloud.stamp / CloudShapes.COLUMNS)
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1),
				Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			surface.set_uv((tile + corner) / atlas_grid)
			surface.set_uv2(corner)
			surface.set_color(Color(cloud.heading, cloud.size, cloud.aspect, cloud.layer))
			surface.set_custom(0, Color(cloud.phase, 0.0, 0.0, 0.0))
			surface.add_vertex(cloud.center)
	return surface.commit()
