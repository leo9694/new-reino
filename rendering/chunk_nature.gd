extends RefCounted

const Library = preload("res://rendering/nature_library.gd")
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
