extends RefCounted

const Painter = preload("res://rendering/painter_renderer.gd")
const Library = preload("res://rendering/nature_library.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")

const PLANT_STRIDE: int = 16 # 3 × 4 transform, then RGBA.
var batches: Dictionary[int, MultiMeshInstance3D] = {}
var _base_buffers: Dictionary[int, PackedFloat32Array] = {}
var _preview_counts: Dictionary[int, int] = {}
var _preview_revision: int = -1
var _preview_batches: Array[int] = []
var _preview_cursor: int


func create(parent: Node3D, bank: Library, batch: int, placements: Array, options: Options, gap: float) -> void:
	var kind: int = Scatter.kind_of(batch)
	var tier: int = _tier(options, gap, -1, kind)
	var node := MultiMeshInstance3D.new()
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = not Scatter.is_rock(kind)
	instances.use_custom_data = kind == Scatter.Kind.AQUATIC
	instances.mesh = bank.mesh_for(kind, tier, Scatter.variant_of(batch))
	instances.custom_aabb = _bounds(placements, instances.mesh.get_aabb(), kind)
	instances.instance_count = placements.size()
	for index: int in range(placements.size()):
		var placement: Scatter.Placement = placements[index]
		instances.set_instance_transform(index, placement.transform)
		if instances.use_colors:
			instances.set_instance_color(index, placement.tint)
		if instances.use_custom_data:
			var flow: Vector2 = placement.aquatic_flow * 0.5 + Vector2.ONE * 0.5
			instances.set_instance_custom_data(index, Color(flow.x, flow.y, placement.rank, 1.0))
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
	if kind == Scatter.Kind.FLOATING_LEAF:
		margin = 1.85
	return result.grow(margin)


static func _tier(options: Options, gap: float, previous: int, kind: int) -> int:
	if not options.lod and not Scatter.is_rock(kind):
		return 0
	if kind in [Scatter.Kind.GRASS, Scatter.Kind.LUMINOUS_GRASS]:
		var detail_range: float = [0.0, 54.0, 68.0, 84.0][options.profile]
		return 1 if options.profile == Options.Profile.ULTRA or gap > detail_range + (2.0 if previous == 0 else -2.0) else 0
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
	var ground_cover: bool = kind in [Scatter.Kind.GRASS, Scatter.Kind.FLOWER, Scatter.Kind.LUMINOUS_FLOWER,
			Scatter.Kind.GLACIAL_FLOWER, Scatter.Kind.TALL_GRASS, Scatter.Kind.FLOATING_LEAF] \
			or (kind == Scatter.Kind.DRY and variant == 1)
	var previous: int = int(node.get_meta(&"tier", -1))
	var next: int = _tier(options, gap, previous, kind)
	if previous != next:
		node.multimesh.mesh = bank.mesh_for(kind, next, variant)
		node.set_meta(&"tier", next)
	var limit: float = _density(options, kind, variant)
	var range_end: float = 70.0 + 34.0 * options.radius
	if rock:
		range_end = 75.0 + 37.0 * options.radius
	elif kind in [Scatter.Kind.GRASS, Scatter.Kind.LUMINOUS_GRASS]:
		range_end = 97.0
	elif kind == Scatter.Kind.SIGNATURE_GROUND:
		range_end = 37.0
	elif kind == Scatter.Kind.AQUATIC:
		range_end = 60.0
	elif ground_cover:
		range_end = 32.0 + 26.0 * limit
	elif Scatter.is_biome_detail(kind):
		range_end = 86.0
	elif not canopy:
		range_end = 72.0 + 14.0 * options.radius
	node.visibility_range_end = range_end
	var count: int = roundi(limit * node.multimesh.instance_count)
	if kind == Scatter.Kind.FLOATING_LEAF:
		count = mini(count, 12)
	if _preview_counts.has(batch):
		count = mini(count, _preview_counts[batch])
	if count != node.multimesh.visible_instance_count:
		node.multimesh.visible_instance_count = count
	node.visible = count > 0 and (rock or (options.vegetation and (canopy or options.secondary_vegetation)))
	var small_caster: bool = Scatter.is_biome_detail(kind) and gap < options.near_detail + 18.0 \
			and kind not in [Scatter.Kind.LUMINOUS_MUSHROOM, Scatter.Kind.LUMINOUS_FERN, Scatter.Kind.LUMINOUS_FLOWER,
				Scatter.Kind.SIGNATURE_GROUND, Scatter.Kind.AQUATIC]
	var caster: bool = rock or canopy or small_caster or (kind == Scatter.Kind.SHRUB and options.shadow_quality >= Options.Profile.BALANCED)
	node.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if options.dynamic_shadows() and gap < options.shadow_distance + 46.0 and caster
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


static func _density(options: Options, kind: int, variant: int) -> float:
	match kind:
		Scatter.Kind.FLOWER, Scatter.Kind.LUMINOUS_FLOWER, Scatter.Kind.GLACIAL_FLOWER: return options.flowers
		Scatter.Kind.GRASS, Scatter.Kind.LUMINOUS_GRASS, Scatter.Kind.REEDS, Scatter.Kind.TALL_GRASS, Scatter.Kind.FLOATING_LEAF, \
				Scatter.Kind.SIGNATURE_GROUND, Scatter.Kind.AQUATIC:
			return options.grass
		Scatter.Kind.DRY: return options.grass if variant == 1 else options.shrubs
		Scatter.Kind.SHRUB, Scatter.Kind.FERN, Scatter.Kind.MUSHROOM, Scatter.Kind.AGAVE, Scatter.Kind.PADDLE_CACTUS, \
				Scatter.Kind.LUMINOUS_FERN, Scatter.Kind.LUMINOUS_MUSHROOM, Scatter.Kind.SIGNATURE_MID:
			return options.shrubs
		_: return options.rocks if Scatter.is_rock(kind) else options.trees


func preview_step(cells: Dictionary[Vector2i, PackedVector4Array], origin_cell: Vector2i,
		options: Options, bank: Library, gap: float, revision: int, deadline: int) -> bool:
	if _preview_revision != revision:
		_preview_revision = revision
		_preview_cursor = 0
		_preview_batches = batches.keys() if not cells.is_empty() else _base_buffers.keys()
	while _preview_cursor < _preview_batches.size() and Time.get_ticks_usec() < deadline:
		var batch: int = _preview_batches[_preview_cursor]
		_preview_cursor += 1
		var kind: int = Scatter.kind_of(batch)
		if Scatter.is_rock(kind) or kind in [Scatter.Kind.MUSHROOM, Scatter.Kind.LUMINOUS_MUSHROOM, Scatter.Kind.REEDS,
				Scatter.Kind.FLOATING_LEAF, Scatter.Kind.AQUATIC]:
			continue
		_preview_batch(batch, kind, cells, origin_cell, options)
		_update_batch(batches[batch], bank, batch, options, gap)
	return _preview_cursor == _preview_batches.size()


func _preview_batch(batch: int, kind: int, cells: Dictionary[Vector2i, PackedVector4Array],
		origin_cell: Vector2i, options: Options) -> void:
	var mesh: MultiMesh = batches[batch].multimesh
	var original: PackedFloat32Array = _base_buffers.get(batch, PackedFloat32Array())
	if cells.is_empty():
		mesh.buffer = original
		_base_buffers.erase(batch)
		_preview_counts.erase(batch)
		return
	if original.is_empty():
		original = mesh.buffer
	if original.size() != mesh.instance_count * PLANT_STRIDE:
		return
	var stock: int = roundi(_density(options, kind, Scatter.variant_of(batch)) * mesh.instance_count)
	var ecological_kind: int = Scatter.ecological_kind(kind, Scatter.variant_of(batch))
	var updated: PackedFloat32Array = original.duplicate()
	var count: int = 0
	for index: int in range(stock):
		var from: int = index * PLANT_STRIDE
		var x: float = original[from + 3]
		var z: float = original[from + 11]
		var key: Vector2i = origin_cell + Vector2i(floori(x / Soil.CELL_METERS), floori(z / Soil.CELL_METERS))
		var state := Vector4.ONE
		if cells.has(key):
			state = cells[key][ecological_kind]
			var rank: int = hash(Vector4i(key.x, key.y, roundi(x * 4096.0), roundi(z * 4096.0))) & 65535
			if rank >= state.x * 65536.0:
				continue
		var target: int = count * PLANT_STRIDE
		for offset: int in range(PLANT_STRIDE):
			updated[target + offset] = original[from + offset]
		for row: int in range(0, 12, 4):
			updated[target + row] *= state.z
			updated[target + row + 1] *= state.y
			updated[target + row + 2] *= state.z
		updated[target + 13] *= lerpf(0.70, 1.0, state.w)
		updated[target + 14] *= lerpf(0.46, 1.0, state.w)
		count += 1
	_base_buffers[batch] = original
	_preview_counts[batch] = count
	mesh.buffer = updated


func apply_materials(painter: Painter, enabled: bool) -> void:
	for batch: int in batches:
		apply_batch_material(batch, painter, enabled)


func apply_batch_material(batch: int, painter: Painter, enabled: bool) -> void:
	var kind: int = Scatter.kind_of(batch)
	var variant: int = Scatter.variant_of(batch)
	var node: MultiMeshInstance3D = batches[batch]
	var override: Material = null
	if kind == Scatter.Kind.AQUATIC:
		override = painter.aquatic if enabled else null
	elif kind == Scatter.Kind.CRYSTAL and Scatter.Crystals.PROFILES[variant % Scatter.Crystals.RECIPES_PER_BIOME] == Scatter.Crystals.GLASS \
			and (enabled or Scatter.Crystals.biome_of(variant) == Scatter.Crystals.BIOME_COUNT - 1):
		override = painter.crystal_glass
	elif kind in [Scatter.Kind.LUMINOUS_TREE, Scatter.Kind.LUMINOUS_FLOWER, Scatter.Kind.LUMINOUS_FERN,
			Scatter.Kind.LUMINOUS_MUSHROOM] or (kind == Scatter.Kind.CRYSTAL
			and Scatter.Crystals.biome_of(variant) == Scatter.Crystals.BIOME_COUNT - 1) \
			or (kind in [Scatter.Kind.SIGNATURE_MID, Scatter.Kind.SIGNATURE_GROUND]
			and Scatter.Signature.biome_of(variant) == 11):
		override = painter.luminous
	elif kind == Scatter.Kind.LUMINOUS_GRASS or (kind == Scatter.Kind.GRASS and enabled):
		override = painter.grass
	elif enabled:
		var base_material: BaseMaterial3D = node.multimesh.mesh.surface_get_material(0) as BaseMaterial3D
		var two_sided: bool = base_material != null and base_material.cull_mode == BaseMaterial3D.CULL_DISABLED
		override = painter.foliage if two_sided else painter.solid
	node.material_override = override


func count_active() -> int:
	var count: int = 0
	for node: MultiMeshInstance3D in batches.values():
		if node.visible:
			count += node.multimesh.visible_instance_count
	return count
