extends RefCounted

const Art = preload("res://core/configuration/art_settings.gd")

const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const Models = preload("res://procedural/geometry/vegetation_models.gd")
const Regional = preload("res://procedural/geometry/regional_vegetation_models.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const Rocks = preload("res://procedural/geometry/rock_models.gd")
const Submerged = preload("res://procedural/geometry/submerged_models.gd")
const MaterialIds = preload("res://procedural/geometry/procedural_material_generator.gd")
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
	paint.material_phase = float(variant) * 0.259 + float(kind) * 0.171
	var material: Material = _solid
	match kind:
		Scatter.Kind.TREE:
			Models.tree(paint, variant, tier)
		Scatter.Kind.CACTUS:
			paint.material_kind = MaterialIds.Kind.CACTUS
			Models.cactus(paint, variant, tier)
		Scatter.Kind.SHRUB:
			paint.material_kind = MaterialIds.Kind.LEAF
			Models.shrub(paint, variant, tier)
		Scatter.Kind.DRY:
			paint.material_kind = MaterialIds.Kind.DRY
			Models.dry(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.GRASS:
			Models.ground_cover(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.LUMINOUS_GRASS:
			Models.ground_cover(paint, variant, tier, false, true)
			material = _two_sided
		Scatter.Kind.FLOWER:
			Models.flowers(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.LUMINOUS_FLOWER:
			Models.flowers(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.GLACIAL_FLOWER:
			Models.flowers(paint, 1 + variant, tier)
			material = _two_sided
		Scatter.Kind.TALL_GRASS:
			Regional.savanna_grass(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.FLOATING_LEAF:
			Regional.floating_leaves(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.PALM:
			Models.palm(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.REEDS:
			paint.material_kind = MaterialIds.Kind.LEAF
			Models.ground_cover(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.CONIFER:
			Regional.conifer(paint, variant, tier)
		Scatter.Kind.TITAN:
			Models.titan_tree(paint, variant, tier)
		Scatter.Kind.EQUATORIAL_TREE, Scatter.Kind.TEMPERATE_TREE, Scatter.Kind.SAVANNA_TREE:
			Regional.tree(paint, kind - Scatter.Kind.EQUATORIAL_TREE, variant, tier)
		Scatter.Kind.TROPICAL_TREE:
			Regional.fruit_tree(paint, variant, tier)
		Scatter.Kind.SWAMP_TREE, Scatter.Kind.LUMINOUS_TREE:
			Regional.tree(paint, 3 + kind - Scatter.Kind.SWAMP_TREE, variant, tier)
		Scatter.Kind.SIGNATURE_MID, Scatter.Kind.SIGNATURE_GROUND:
			Scatter.Signature.generate(paint, kind == Scatter.Kind.SIGNATURE_MID, variant, tier)
			material = _two_sided
		Scatter.Kind.AQUATIC:
			Submerged.generate(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.CRYSTAL:
			Scatter.Crystals.generate(paint, variant, tier)
		Scatter.Kind.FERN, Scatter.Kind.LUMINOUS_FERN:
			paint.material_kind = MaterialIds.Kind.LEAF
			Models.fern(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.MUSHROOM:
			paint.material_kind = MaterialIds.Kind.PETAL
			Models.mushroom(paint, variant, tier)
		Scatter.Kind.LUMINOUS_MUSHROOM:
			Models.mushroom(paint, variant, tier, true)
		Scatter.Kind.AGAVE:
			paint.material_kind = MaterialIds.Kind.LEAF
			Models.agave(paint, variant, tier)
			material = _two_sided
		Scatter.Kind.PADDLE_CACTUS:
			paint.material_kind = MaterialIds.Kind.CACTUS
			Models.paddle_cactus(paint, variant, tier)
		Scatter.Kind.FOREST_ROCK, Scatter.Kind.DESERT_ROCK:
			var desert: bool = kind == Scatter.Kind.DESERT_ROCK
			paint.material_kind = MaterialIds.Kind.SANDSTONE if desert else (
					MaterialIds.Kind.SLATE if variant == 1 else MaterialIds.Kind.ROCK)
			Rocks.outcrop(paint, desert, variant, tier)
	var mesh: ArrayMesh = paint.surface(material, _art, true)
	mesh.set_meta(&"nature_mesh_version", Seed.NATURE_MESH_VERSION)
	return mesh
