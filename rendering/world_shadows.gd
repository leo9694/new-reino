extends RefCounted

const Options = preload("res://core/configuration/visual_settings.gd")

# Compatibility adds the shadowed directional light after converting the contribution to sRGB.
const SHADOWED_SUN_GAIN: float = 0.18

var contacts := ShaderMaterial.new()
var _atlas_size: int = -1
var _filter := -1


func _init() -> void:
	contacts.shader = preload("res://rendering/contact_shadow.gdshader")


func apply_sun(sun: DirectionalLight3D, options: Options) -> void:
	var quality: int = options.shadow_quality
	var enabled: bool = options.dynamic_shadows()
	var atlas: int = [512, 1024, 2048, 4096][quality] if enabled else 0
	if _atlas_size != atlas:
		RenderingServer.directional_shadow_atlas_set_size(atlas, true)
		_atlas_size = atlas
	var base_filter: int = RenderingServer.SHADOW_QUALITY_SOFT_LOW if options.shadow_softness >= 0.65 else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW
	if _filter != base_filter:
		RenderingServer.directional_soft_shadow_filter_set_quality(base_filter)
		_filter = base_filter
	sun.shadow_enabled = enabled
	sun.directional_shadow_mode = (DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality >= Options.Profile.BALANCED
			else DirectionalLight3D.SHADOW_ORTHOGONAL)
	sun.directional_shadow_split_1 = 0.36
	sun.directional_shadow_blend_splits = false
	sun.directional_shadow_fade_start = 0.74
	sun.directional_shadow_max_distance = options.shadow_distance
	sun.shadow_opacity = options.shadow_intensity
	sun.shadow_blur = lerpf(0.55, 1.45, options.shadow_softness)
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 0.85


static func calibrate_exposure(sun: DirectionalLight3D, options: Options) -> void:
	if options.dynamic_shadows():
		sun.light_energy *= SHADOWED_SUN_GAIN


func apply_contacts(options: Options) -> void:
	var canopy: float = options.trees if options.vegetation else 0.0
	var shrubs: float = options.shrubs if options.vegetation and options.secondary_vegetation else 0.0
	contacts.set_shader_parameter(&"density", Vector3(options.rocks, canopy, shrubs))
	contacts.set_shader_parameter(&"intensity", options.shadow_intensity)
	contacts.set_shader_parameter(&"feather", lerpf(0.48, 0.91, options.shadow_softness))
	contacts.set_shader_parameter(&"horizon", options.contact_horizon())
