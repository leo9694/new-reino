extends MultiMeshInstance3D

const LIMIT: int = 384
const ShaderFile = preload("res://rendering/painterly_rain.gdshader")
const Weather = preload("res://procedural/biomes/weather_state.gd")

var _material := ShaderMaterial.new()
var _submerged: bool


func _ready() -> void:
	hide()
	if DisplayServer.get_name() == "headless":
		return
	var drop := QuadMesh.new()
	drop.size = Vector2(0.022, 0.65)
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.use_custom_data = true
	drops.mesh = drop
	drops.instance_count = LIMIT
	drops.custom_aabb = AABB(Vector3(-17.0, -8.0, -17.0), Vector3(34.0, 16.0, 34.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 664387
	for index: int in range(LIMIT):
		drops.set_instance_transform(index, Transform3D.IDENTITY)
		drops.set_instance_custom_data(index, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	multimesh = drops
	_material.shader = ShaderFile
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func update_weather(rain: float, wind: Vector2, density: float, snow: float = 0.0) -> void:
	if multimesh == null or _submerged:
		return
	visible = rain >= Weather.VISIBLE_RAIN
	if visible:
		var amount: float = smoothstep(0.0, 2.4, rain)
		multimesh.visible_instance_count = roundi(lerpf(28.0, LIMIT, amount) * density)
		_material.set_shader_parameter(&"wind", wind)
		_material.set_shader_parameter(&"amount", amount)
		_material.set_shader_parameter(&"snow_fraction", snow)


func set_submerged(active: bool) -> void:
	_submerged = active
	_material.set_shader_parameter(&"submerged", active)
	if not active:
		hide()


func update_underwater(turbidity: float, current: float) -> void:
	if multimesh == null:
		return
	show()
	multimesh.visible_instance_count = roundi(lerpf(16.0, 48.0, turbidity))
	_material.set_shader_parameter(&"amount", turbidity)
	_material.set_shader_parameter(&"wind", Vector2(0.24, 0.1) * current)


func follow(camera: Camera3D) -> void:
	if visible:
		global_position = camera.global_position
		rotation.y = camera.global_rotation.y


func shade_at(daylight: float) -> void:
	_material.set_shader_parameter(&"daylight", daylight)
