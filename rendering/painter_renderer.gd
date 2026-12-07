extends RefCounted

const Look = preload("res://core/configuration/painter_settings.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const GroundMaterial = preload("res://rendering/ground_material.gd")
const Generator = preload("res://procedural/geometry/procedural_material_generator.gd")

var ground := ShaderMaterial.new()
var solid := ShaderMaterial.new()
var foliage := ShaderMaterial.new()
var grass := ShaderMaterial.new()
var luminous := ShaderMaterial.new()
var crystal_glass := ShaderMaterial.new()
var aquatic := ShaderMaterial.new()
var bank := preload("res://rendering/procedural_material_bank.gd").new()
var library_enabled: bool = true
var scales := PackedFloat32Array()
var _profile: Options.Profile = Options.Profile.LIGHT


func _init() -> void:
	scales.resize(Generator.NAMES.size())
	scales.fill(1.0)
	var opaque: Shader = preload("res://rendering/painterly_opaque.gdshader")
	ground.shader = preload("res://rendering/painterly_terrain.gdshader")
	solid.shader = opaque
	foliage.shader = preload("res://rendering/painterly_foliage.gdshader")
	grass.shader = foliage.shader
	luminous.shader = foliage.shader
	crystal_glass.shader = preload("res://rendering/painterly_crystal.gdshader")
	aquatic.shader = foliage.shader
	aquatic.set_shader_parameter(&"aquatic_motion", true)
	luminous.set_shader_parameter(&"luminous_plant", true)
	grass.set_shader_parameter(&"grass_motion", true)
	ground.set_shader_parameter(&"terrain_surface", true)
	var brush: Texture2D = GroundMaterial.painter_brush()
	ground.set_shader_parameter(&"brush", brush)
	luminous.set_shader_parameter(&"brush", brush)


func poll_materials() -> void:
	if bank.poll():
		_bind_library()


func _bind_library() -> void:
	var simple: bool = _profile == Options.Profile.ULTRA
	ground.set_shader_parameter(&"biome_colors", bank.biome_colors)
	ground.set_shader_parameter(&"bed_patterns", bank.bed_patterns)
	for material: ShaderMaterial in [ground, solid, foliage, luminous]:
		material.set_shader_parameter(&"material_colors", bank.small_colors if simple else bank.colors)
		material.set_shader_parameter(&"material_surfaces", bank.small_surfaces if simple else bank.surfaces)
	refresh_library()


func set_material_scale(kind: int, value: float) -> void:
	# Four texture repeats fit each chunk. A quarter step keeps edited layers periodic across its edges.
	scales[kind] = clampf(snappedf(value, 0.25), 0.5, 4.0)
	refresh_library()


func refresh_library() -> void:
	var enabled: bool = bank.ready and library_enabled
	for material: ShaderMaterial in [ground, solid, foliage, luminous]:
		material.set_shader_parameter(&"use_material_library", enabled)
		if bank.ready:
			material.set_shader_parameter(&"material_scale", scales)
	ground.set_shader_parameter(&"low_cost_library", _profile == Options.Profile.ULTRA)


func apply(look: Look, profile: Options.Profile) -> void:
	_profile = profile
	if bank.ready:
		_bind_library()
	else:
		refresh_library()
	ground.set_shader_parameter(&"detailed_brush", profile != Options.Profile.ULTRA)
	ground.set_shader_parameter(&"micro_normals", profile != Options.Profile.ULTRA)
	ground.set_shader_parameter(&"slope_projection", profile != Options.Profile.ULTRA)
	for material: ShaderMaterial in [ground, solid, foliage, grass, luminous, crystal_glass, aquatic]:
		material.set_shader_parameter(&"strength", look.strength)
		material.set_shader_parameter(&"softness", look.softness)
		material.set_shader_parameter(&"warm_tint", look.sun_tint)
		material.set_shader_parameter(&"cool_tint", look.shadow_tint)
