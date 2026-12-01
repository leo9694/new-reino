extends MeshInstance3D

const CloudShapes = preload("res://procedural/sky/cloud_shapes.gd")
const NEAR_RIDGE := Color("#6187b8")
const DOME_RADIUS: float = 3420.0
const CLOUD_RADIUS: float = 3220.0
const CLOUD_COUNT: int = 64
const GOLDEN_ANGLE: float = 2.3999632297

static var _atlas: ImageTexture
static var _cloud_mesh: ArrayMesh

var cloud_layer: MeshInstance3D
var _cloud_material: ShaderMaterial
var _elapsed: float
var _wind_angle: float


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
		_cloud_mesh = _build_cloud_mesh()
	_cloud_material = ShaderMaterial.new()
	_cloud_material.shader = preload("res://rendering/painted_clouds.gdshader")
	_cloud_material.render_priority = -19
	_cloud_material.set_shader_parameter(&"cloud_atlas", _atlas)
	cloud_layer = MeshInstance3D.new()
	cloud_layer.mesh = _cloud_mesh
	cloud_layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud_layer.material_override = _cloud_material
	add_child(cloud_layer)


func follow(camera: Camera3D, delta: float) -> void:
	if cloud_layer == null:
		return
	global_position = camera.global_position
	_elapsed = fposmod(_elapsed + delta, TAU * 20.0)
	# The whole field follows one wind. Small gusts change drift and flex the crowns.
	var gust: float = sin(_elapsed * 0.35) * 0.26 + sin(_elapsed * 0.75) * 0.09
	_wind_angle = fposmod(_wind_angle + delta * (0.0105 + gust * 0.006), TAU)
	cloud_layer.basis = Basis(Vector3.UP, _wind_angle)
	_cloud_material.set_shader_parameter(&"flow_phase", _elapsed * 0.35)
	_cloud_material.set_shader_parameter(&"gust", gust)


static func _build_cloud_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 72814
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(CLOUD_COUNT):
		var y: float = 1.0 - 2.0 * (i + 0.5) / CLOUD_COUNT + rng.randf_range(-0.030, 0.030)
		var angle: float = (i + 0.4) * GOLDEN_ANGLE + rng.randf_range(-0.15, 0.15)
		var horizontal: float = sqrt(maxf(1.0 - y * y, 0.0))
		var direction := Vector3(cos(angle) * horizontal, y, sin(angle) * horizontal)
		direction = direction.normalized()
		var right := Vector3(sin(angle), 0.0, -cos(angle))
		var up: Vector3 = direction.cross(right)
		var width: float = rng.randf_range(420.0, 735.0)
		var height: float = width * rng.randf_range(0.43, 0.68)
		var variant: int = rng.randi_range(0, CloudShapes.COLUMNS * CloudShapes.ROWS - 1)
		if variant % 3 == 0:
			width *= 1.14
			height *= 0.78
		elif variant % 3 == 2:
			width *= 0.87
			height *= 1.18
		var tile := Vector2(variant % CloudShapes.COLUMNS, floori(float(variant) / CloudShapes.COLUMNS))
		var shape_seed: float = rng.randf()
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1),
				Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			surface.set_uv((tile + corner) / Vector2(CloudShapes.COLUMNS, CloudShapes.ROWS))
			surface.set_uv2(corner)
			surface.set_color(Color(shape_seed, 0.0, 0.0))
			surface.add_vertex(direction * CLOUD_RADIUS + right * (corner.x * 2.0 - 1.0) * width
					+ up * (1.0 - 2.0 * corner.y) * height)
	return surface.commit()
