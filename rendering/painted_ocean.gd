extends MeshInstance3D

const Geography = preload("res://procedural/terrain/world_geography.gd")
const Surface = preload("res://rendering/painted_ocean.gdshader")
const Settings = preload("res://core/configuration/terrain_settings.gd")

var _material := ShaderMaterial.new()
var _anchor := Vector2i(2147483647, 2147483647)
var _center := Vector2i(2147483647, 2147483647)


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 7500.0
	mesh = plane
	_material.shader = Surface
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func follow(center: Vector2i, anchor: Vector2i, geography: Geography) -> void:
	var absolute: Vector2 = (Vector2(center) + Vector2.ONE * 0.5) * Settings.CHUNK_SIZE
	var ocean_distance: float = (absolute / geography.half_extent).length()
	var sight: float = 3650.0 / minf(geography.half_extent.x, geography.half_extent.y)
	visible = ocean_distance + sight > Geography.INLAND
	if _center == center and _anchor == anchor:
		return
	_center = center
	_anchor = anchor
	var origin: Vector2 = Vector2(anchor) * Settings.CHUNK_SIZE
	position = Vector3(absolute.x - origin.x, Geography.SEA_LEVEL, absolute.y - origin.y)
	_material.set_shader_parameter(&"world_offset", origin)


func shade_at(direction: Vector3, daylight: float, twilight: float) -> void:
	_material.set_shader_parameter(&"sun_direction", direction)
	_material.set_shader_parameter(&"daylight", daylight)
	_material.set_shader_parameter(&"twilight", twilight)


func set_underwater_haze(color: Color) -> void:
	_material.set_shader_parameter(&"underwater_haze", color)
