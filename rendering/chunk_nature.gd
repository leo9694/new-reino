extends RefCounted

const Library = preload("res://rendering/nature_library.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")

var batches: Dictionary[int, MultiMeshInstance3D] = {}


func create(parent: Node3D, bank: Library, kind: int, placements: Array) -> void:
	var node := MultiMeshInstance3D.new()
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = bank.mesh_for(kind)
	instances.custom_aabb = _bounds(placements, instances.mesh.get_aabb())
	placements.sort_custom(func(a: Scatter.Placement, b: Scatter.Placement) -> bool: return a.rank < b.rank)
	instances.instance_count = placements.size()
	for index: int in range(placements.size()):
		var placement: Scatter.Placement = placements[index]
		instances.set_instance_transform(index, placement.transform)
	node.multimesh = instances
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	match kind:
		Scatter.Kind.GRASS, Scatter.Kind.FLOWER:
			node.visibility_range_end = 52.0
		Scatter.Kind.SHRUB, Scatter.Kind.DRY:
			node.visibility_range_end = 118.0
		_:
			node.visibility_range_end = 180.0
	batches[kind] = node
	parent.add_child(node)


static func _bounds(placements: Array, local: AABB) -> AABB:
	var first: Scatter.Placement = placements[0]
	var result: AABB = first.transform * local
	for i: int in range(1, placements.size()):
		var item: Scatter.Placement = placements[i]
		result = result.merge(item.transform * local)
	return result.grow(0.8)


func apply(bank: Library, options: Options, gap: float) -> void:
	for kind: int in batches:
		var node: MultiMeshInstance3D = batches[kind]
		var is_rock: bool = kind in [Scatter.Kind.FOREST_ROCK, Scatter.Kind.DESERT_ROCK]
		var is_ground: bool = kind in [Scatter.Kind.GRASS, Scatter.Kind.FLOWER]
		var current_tier: int = int(node.get_meta(&"tier", -1))
		var margin: float = 4.0 if current_tier == 0 else -4.0
		var tier: int = 0
		if options.lod:
			if gap > options.far_detail + (6.0 if current_tier < 2 else -6.0):
				tier = 2
			elif gap > options.near_detail + margin:
				tier = 1
			if options.profile == Options.Profile.ULTRA:
				tier = maxi(1, tier)
		var limit: float = options.trees
		if is_ground:
			limit = options.grass
			node.visibility_range_end = 36.0 + options.grass * 36.0
		elif is_rock:
			limit = options.rocks
			node.visibility_range_end = 75.0 + 37.0 * options.radius
		else:
			node.visibility_range_end = 70.0 + 34.0 * options.radius
		if current_tier != tier:
			node.multimesh.mesh = bank.mesh_for(kind, tier)
			node.set_meta(&"tier", tier)
		node.multimesh.visible_instance_count = ceili(limit * node.multimesh.instance_count)
		node.visible = (options.vegetation or is_rock) and limit > 0.0
		node.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if options.shadows and not is_ground
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func count_active() -> int:
	var count: int = 0
	for node: MultiMeshInstance3D in batches.values():
		if node.visible:
			count += node.multimesh.visible_instance_count if node.multimesh.visible_instance_count >= 0 else node.multimesh.instance_count
	return count
