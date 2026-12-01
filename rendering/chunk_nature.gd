extends RefCounted

const Painter = preload("res://rendering/painter_renderer.gd")
const Library = preload("res://rendering/nature_library.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")

var batches: Dictionary[int, MultiMeshInstance3D] = {}


func create(parent: Node3D, bank: Library, batch: int, placements: Array, options: Options, gap: float) -> void:
	var kind: int = Scatter.kind_of(batch)
	var tier: int = _tier(options, gap, -1, kind)
	var node := MultiMeshInstance3D.new()
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = not Scatter.is_rock(kind)
	instances.mesh = bank.mesh_for(kind, tier, Scatter.variant_of(batch))
	instances.custom_aabb = _bounds(placements, instances.mesh.get_aabb(), kind)
	instances.instance_count = placements.size()
	for index: int in range(placements.size()):
		var placement: Scatter.Placement = placements[index]
		instances.set_instance_transform(index, placement.transform)
		if instances.use_colors:
			instances.set_instance_color(index, placement.tint)
	node.multimesh = instances
	node.set_meta(&"tier", tier)
	batches[batch] = node
	_update_batch(node, bank, batch, options, gap)
	parent.add_child(node)


static func _bounds(placements: Array, local: AABB, kind: int) -> AABB:
	var first: Scatter.Placement = placements[0]
	var result: AABB = first.transform * local
	for i: int in range(1, placements.size()):
		var item: Scatter.Placement = placements[i]
		result = result.merge(item.transform * local)
	var margin: float = 3.3 if kind == Scatter.Kind.TREE else 0.85
	return result.grow(margin)


static func _tier(options: Options, gap: float, previous: int, kind: int) -> int:
	if not options.lod and not Scatter.is_rock(kind):
		return 0
	if kind == Scatter.Kind.GRASS:
		# At a chunk-center distance above 70 m, even its closest corner is beyond the detail fade.
		return 1 if options.profile == Options.Profile.ULTRA or gap > (70.0 if previous == 0 else 66.0) else 0
	if gap > options.far_detail + (-6.0 if previous == 2 else 6.0):
		return 2
	if options.profile == Options.Profile.ULTRA or gap > options.near_detail + (4.0 if previous == 0 else -4.0):
		return 1
	return 0


func apply(bank: Library, options: Options, gap: float) -> void:
	for batch: int in batches:
		_update_batch(batches[batch], bank, batch, options, gap)


func _update_batch(node: MultiMeshInstance3D, bank: Library, batch: int, options: Options, gap: float) -> void:
	var kind: int = Scatter.kind_of(batch)
	var variant: int = Scatter.variant_of(batch)
	var rock: bool = Scatter.is_rock(kind)
	var canopy: bool = Scatter.is_canopy(kind)
	var ground_cover: bool = kind in [Scatter.Kind.GRASS, Scatter.Kind.FLOWER] or (kind == Scatter.Kind.DRY and variant == 1)
	var previous: int = int(node.get_meta(&"tier", -1))
	var next: int = _tier(options, gap, previous, kind)
	if previous != next:
		node.multimesh.mesh = bank.mesh_for(kind, next, variant)
		node.set_meta(&"tier", next)
	var limit: float
	match kind:
		Scatter.Kind.FLOWER:
			limit = options.flowers
		Scatter.Kind.GRASS:
			limit = options.grass
		Scatter.Kind.DRY:
			limit = options.grass if ground_cover else options.shrubs
		Scatter.Kind.SHRUB, Scatter.Kind.FERN, Scatter.Kind.MUSHROOM, Scatter.Kind.AGAVE, Scatter.Kind.PADDLE_CACTUS:
			limit = options.shrubs
		_:
			limit = options.rocks if rock else options.trees
	var range_end: float = 70.0 + 34.0 * options.radius
	if rock:
		range_end = 75.0 + 37.0 * options.radius
	elif kind == Scatter.Kind.GRASS:
		range_end = 97.0
	elif ground_cover:
		range_end = 32.0 + 26.0 * limit
	elif Scatter.is_biome_detail(kind):
		range_end = [38.0, 61.0, 86.0][options.profile]
	elif not canopy:
		range_end = 72.0 + 14.0 * options.radius
	node.visibility_range_end = range_end
	var count: int = roundi(limit * node.multimesh.instance_count)
	if count != node.multimesh.visible_instance_count:
		node.multimesh.visible_instance_count = count
	node.visible = count > 0 and (rock or (options.vegetation and (canopy or options.secondary_vegetation)))
	var small_caster: bool = Scatter.is_biome_detail(kind) and gap < options.near_detail + 18.0
	var caster: bool = rock or canopy or small_caster or (kind == Scatter.Kind.SHRUB and options.shadow_quality == Options.Profile.BALANCED)
	node.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if options.dynamic_shadows() and gap < options.shadow_distance + 46.0 and caster
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func apply_materials(painter: Painter, enabled: bool) -> void:
	for batch: int in batches:
		var kind: int = Scatter.kind_of(batch)
		var blades: bool = kind in [Scatter.Kind.GRASS, Scatter.Kind.FLOWER, Scatter.Kind.DRY, Scatter.Kind.FERN, Scatter.Kind.AGAVE]
		var override: Material = null
		if kind == Scatter.Kind.GRASS and enabled:
			override = painter.grass
		elif enabled:
			override = painter.foliage if blades else painter.solid
		batches[batch].material_override = override


func count_active() -> int:
	var count: int = 0
	for node: MultiMeshInstance3D in batches.values():
		if node.visible:
			count += node.multimesh.visible_instance_count
	return count
