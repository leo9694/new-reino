extends RefCounted

const Generator = preload("res://procedural/geometry/procedural_material_generator.gd")
static var _texture: ImageTexture


static func create() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://rendering/painted_water.gdshader")
	if DisplayServer.get_name() != "headless":
		if _texture == null:
			_texture = ImageTexture.create_from_image(Generator.bake_water_pattern())
		material.set_shader_parameter(&"pattern", _texture)
	return material
