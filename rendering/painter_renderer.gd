extends RefCounted

const Look = preload("res://core/configuration/painter_settings.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const GroundMaterial = preload("res://rendering/ground_material.gd")

var ground := ShaderMaterial.new()
var solid := ShaderMaterial.new()
var foliage := ShaderMaterial.new()


func _init() -> void:
	var opaque: Shader = preload("res://rendering/painterly_opaque.gdshader")
	ground.shader = opaque
	solid.shader = opaque
	foliage.shader = preload("res://rendering/painterly_foliage.gdshader")
	ground.set_shader_parameter(&"terrain_surface", true)
	var brush: ImageTexture = GroundMaterial.painter_brush()
	ground.set_shader_parameter(&"brush", brush)
	solid.set_shader_parameter(&"brush", brush)


func apply(look: Look, profile: Options.Profile) -> void:
	var detail: bool = profile != Options.Profile.ULTRA
	ground.set_shader_parameter(&"detailed_brush", detail)
	solid.set_shader_parameter(&"detailed_brush", detail)
	for material: ShaderMaterial in [ground, solid, foliage]:
		material.set_shader_parameter(&"strength", look.strength)
		material.set_shader_parameter(&"softness", look.softness)
		material.set_shader_parameter(&"warm_tint", look.sun_tint)
		material.set_shader_parameter(&"cool_tint", look.shadow_tint)
