extends RefCounted

const Art = preload("res://core/configuration/art_settings.gd")
const Palette = preload("res://rendering/world_palette.gd")
const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const Models = preload("res://procedural/geometry/vegetation_models.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const Seed = preload("res://core/seeds/world_seed.gd")

var _meshes: Dictionary[Vector3i, ArrayMesh] = {}
var _art := Art.new()
var _solid: StandardMaterial3D
var _two_sided: StandardMaterial3D


func _init() -> void:
	_solid = StandardMaterial3D.new()
	_solid.vertex_color_use_as_albedo = true
	_solid.vertex_color_is_srgb = true
	_solid.roughness = 1.0
	_two_sided = _solid.duplicate()
	_two_sided.cull_mode = BaseMaterial3D.CULL_DISABLED


func configure_art(look: Art) -> void:
	if not is_equal_approx(_art.saturation, look.saturation) or not is_equal_approx(_art.contrast, look.contrast):
		_meshes.clear()
	_art = look


func mesh_for(kind: int, tier: int = 0, variant: int = 0) -> ArrayMesh:
	var key := Vector3i(kind, tier, variant)
	if not _meshes.has(key):
		_meshes[key] = _generate(kind, tier, variant)
	return _meshes[key]


func _generate(kind: int, tier: int, variant: int) -> ArrayMesh:
	var paint := Builder.new()
	var material: Material = _solid
	match kind:
		Scatter.Kind.TREE:
			Models.tree(paint, variant, tier)
		Scatter.Kind.CACTUS:
			Models.cactus(paint, variant, tier)
		Scatter.Kind.SHRUB:
			Models.shrub(paint, variant, tier)
		Scatter.Kind.DRY:
			Models.dry(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.GRASS:
			Models.ground_cover(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.FLOWER:
			Models.flowers(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.FOREST_ROCK, Scatter.Kind.DESERT_ROCK:
			var rng: RandomNumberGenerator = Seed.generator(721, "mesh_variant", Vector2i(kind, tier), Seed.STREAM_VERSION)
			var rock_color := Palette.FOREST_ROCK if kind == Scatter.Kind.FOREST_ROCK else Palette.DESERT_ROCK
			paint.volume(Vector3(0, 0.40, 0), Vector3(0.93, 0.72, 0.78), 7 - tier, 4 if tier == 0 else 3,
					rng, rock_color, 0.29)
	return paint.surface(material, _art)
