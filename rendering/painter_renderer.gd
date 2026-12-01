extends RefCounted

const Look = preload("res://core/configuration/painter_settings.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const GroundMaterial = preload("res://rendering/ground_material.gd")

var ground := ShaderMaterial.new()
var solid := ShaderMaterial.new()
var foliage := ShaderMaterial.new()
var grass := ShaderMaterial.new()


func _init() -> void:
	var opaque: Shader = preload("res://rendering/painterly_opaque.gdshader")
	ground.shader = opaque
	solid.shader = opaque
	foliage.shader = preload("res://rendering/painterly_foliage.gdshader")
	grass.shader = foliage.shader
	grass.set_shader_parameter(&"grass_motion", true)
	ground.set_shader_parameter(&"terrain_surface", true)
	ground.set_shader_parameter(&"brush", GroundMaterial.painter_brush())


func apply(look: Look, profile: Options.Profile) -> void:
	ground.set_shader_parameter(&"detailed_brush", profile != Options.Profile.ULTRA)
	ground.set_shader_parameter(&"micro_normals", profile != Options.Profile.ULTRA)
	ground.set_shader_parameter(&"slope_projection", profile != Options.Profile.ULTRA)
	for material: ShaderMaterial in [ground, solid, foliage, grass]:
		material.set_shader_parameter(&"strength", look.strength)
		material.set_shader_parameter(&"softness", look.softness)
		material.set_shader_parameter(&"warm_tint", look.sun_tint)
		material.set_shader_parameter(&"cool_tint", look.shadow_tint)
