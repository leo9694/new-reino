extends Node3D
## At most nine visible cohort representatives. All population data stays in WorldEcology.

const Recruits = preload("res://procedural/flora/flora_recruits.gd")
const Genome = preload("res://procedural/flora/plant_genome.gd")
const Appearance = preload("res://procedural/flora/plant_appearance.gd")
const Botanical = preload("res://rendering/botanical_cache.gd")
const Manager = preload("res://world/chunk_manager.gd")
const Job = preload("res://world/chunk_job.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")

const MAX_ITEMS: int = 9

class Exhibit:
	var node: MeshInstance3D
	var candidate: Recruits.Recruit
	var material: ShaderMaterial
	var phase: Vector4i
	var texture_ready: bool
	var height: float
	var size: float
	var retiring: bool
	var dirty: bool

var _items: Dictionary[String, Exhibit] = {}
var _wanted: Dictionary[String, Recruits.Recruit] = {}
var tracked := Vector2.INF
var _caption: Label3D


func visible_recruits() -> Array[Recruits.Recruit]:
	var candidates: Array[Recruits.Recruit] = []
	if visible:
		for item: Exhibit in _items.values():
			if not item.retiring and item.node.visible:
				candidates.append(item.candidate)
	return candidates


func _ready() -> void:
	_caption = Label3D.new()
	_caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_caption.font_size = 30
	_caption.pixel_size = 0.008
	_caption.modulate = Color("#fff1aa")
	_caption.visibility_range_end = 38.0
	_caption.hide()
	add_child(_caption)


var _night: float


func set_night(value: float) -> void:
	if absf(value - _night) < 0.02:
		return
	_night = value
	for item: Exhibit in _items.values():
		if item.candidate.species.light_emission > 0.0:
			item.material.set_shader_parameter(&"emission_strength", item.candidate.species.light_emission * _night)


func select(candidates: Array[Recruits.Recruit]) -> void:
	_wanted.clear()
	for candidate: Recruits.Recruit in candidates:
		var cell := Vector2i((candidate.point / Soil.CELL_METERS).floor())
		var id: String = "%d/%d/%d/%d/%d" % [cell.x, cell.y, candidate.species.id, candidate.born, candidate.slot]
		_wanted[id] = candidate
		if _items.has(id):
			_items[id].dirty = true


func update(delta: float, stream: Manager, bank: Botanical) -> void:
	visible = stream.options.vegetation and stream.flora_preview_day < 0
	if not visible:
		return
	_caption.hide()
	var generated: bool = false
	for id: String in _items.keys():
		var item: Exhibit = _items[id]
		var target: Recruits.Recruit = _wanted.get(id)
		item.retiring = target == null
		if not item.retiring:
			item.candidate = target
			if not generated and item.dirty:
				generated = _refresh(item, stream, bank)
			elif not item.texture_ready:
				item.texture_ready = bank.bind_texture(item.material, item.candidate.species, 1)
		var local: Vector2 = item.candidate.point - Vector2(stream.anchor) * Job.SIZE
		item.node.position = Vector3(local.x, item.height, local.y)
		item.node.visible = item.node.mesh != null and stream.chunks.has(stream.logical_key(item.node.position)) and (
				stream.options.secondary_vegetation or item.candidate.species.functional_type == Genome.Type.TREE)
		var scale_to: float = 0.0 if item.retiring else item.size
		var size: float = lerpf(item.node.scale.y, scale_to, 1.0 - exp(-delta * 4.0))
		item.node.scale = Vector3.ONE * maxf(size, 0.001)
		if not item.retiring and item.candidate.point == tracked and item.node.visible:
			_caption.position = item.node.position + Vector3.UP * (size * item.node.mesh.get_aabb().size.y + 0.42)
			_caption.text = "%s · vigor %.0f%%" % [item.candidate.species.name, item.candidate.health * 100.0]
			_caption.show()
		if item.retiring and size < 0.01:
			item.node.queue_free()
			_items.erase(id)
	if generated or _items.size() >= MAX_ITEMS:
		return
	for id: String in _wanted:
		if _items.has(id):
			continue
		var candidate: Recruits.Recruit = _wanted[id]
		var height: float = stream.recruit_height(candidate.point, candidate.species.aquatic_form)
		if not is_finite(height):
			continue
		var item := Exhibit.new()
		item.candidate = candidate
		item.height = height
		item.phase = Vector4i(-1, -1, -1, -1)
		item.material = bank.material(candidate.species)
		if candidate.species.light_emission > 0.0:
			item.material.set_shader_parameter(&"emission_strength", candidate.species.light_emission * _night)
		item.node = MeshInstance3D.new()
		item.node.hide()
		item.node.scale = Vector3.ONE * 0.001
		item.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.node.material_override = item.material
		item.node.set_meta(&"flora_id", id)
		add_child(item.node)
		_refresh(item, stream, bank)
		_items[id] = item
		break


func _refresh(item: Exhibit, stream: Manager, bank: Botanical) -> bool:
	item.dirty = false
	var candidate: Recruits.Recruit = item.candidate
	var plant: Genome = candidate.species
	var state: Appearance = Appearance.preview(plant, candidate.age_fraction, candidate.health, candidate.stress,
			candidate.health > 0.30 and candidate.season.y > 0.32,
			candidate.health > 0.46 and candidate.season.z > 0.28, false)
	state.seasonal_foliage = lerpf(0.70, 1.0, candidate.season.w)
	state.seasonal_tint = candidate.seasonal_tint * candidate.genetic_tint
	state.fruit_ripeness = candidate.season.z
	var woody: bool = plant.functional_type in [Genome.Type.TREE, Genome.Type.SHRUB] or plant.visual.form == Genome.Visual.Form.SCULPTED
	var strain: int = candidate.strain if woody else 0
	var phase := Vector4i(state.stage, int(state.blooming), int(state.fruiting), hash([stream.art.paint_signature(), strain]))
	var remesh: bool = phase != item.phase
	if remesh:
		var prepared: ArrayMesh = bank.request_mesh(plant, stream.art, 1, state.stage, state.blooming, state.fruiting, strain)
		if prepared == null:
			item.dirty = true
			return false
		item.phase = phase
		item.node.mesh = prepared
	var target_height: float = lerpf(plant.height_m.x, plant.height_m.y, 0.43) * lerpf(0.24, 1.0, state.maturity)
	item.size = target_height * candidate.genetic_scale / maxf(item.node.mesh.get_aabb().size.y, 0.04)
	item.node.set_meta(&"individual_id", candidate.individual_id)
	item.material.set_shader_parameter(&"tissue_tint", state.pigments(plant))
	item.material.set_shader_parameter(&"seasonal_foliage", state.seasonal_foliage)
	if not item.texture_ready:
		item.texture_ready = bank.bind_texture(item.material, plant, 1)
	return remesh
