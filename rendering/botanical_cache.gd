extends RefCounted

const Genome = preload("res://procedural/flora/plant_genome.gd")
const TextureRecipe = preload("res://procedural/geometry/genetic_material.gd")
const Morphology = preload("res://procedural/geometry/flora_specimen.gd")
const Art = preload("res://core/configuration/art_settings.gd")
const TissueShader = preload("res://rendering/botanical.gdshader")
const Seed = preload("res://core/seeds/world_seed.gd")
const MAX_TEXTURES: int = 8
const MAX_MESHES: int = 18
const MAX_PENDING: int = 4

var last_mesh_usec: int
var last_bake_usec: int
var last_geometry_bake_usec: int
var mesh_hits: int
var texture_hits: int
var mesh_requests: int
var texture_requests: int
var _textures: Dictionary[String, Texture2DArray] = {}
var _meshes: Dictionary[String, ArrayMesh] = {}
var _recent_textures: Array[String] = []
var _recent_meshes: Array[String] = []
var _pending: Dictionary[String, Array] = {}
var _pending_meshes: Dictionary[String, Array] = {}
var _worker := Thread.new()
var _active: String
var _active_mesh: bool


static func resolution(tier: int) -> int:
	return 128 if tier == 0 else 64


func material(plant: Genome, silhouette: bool = false) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = TissueShader
	result.set_shader_parameter(&"silhouette", silhouette)
	result.set_shader_parameter(&"bark_roughness", plant.visual.roughness)
	var neutral := PackedColorArray()
	neutral.resize(Genome.Visual.ORGAN_NAMES.size())
	neutral.fill(Color.WHITE)
	result.set_shader_parameter(&"tissue_tint", neutral)
	return result


func mesh(plant: Genome, art: Art, tier: int, stage: int, bloom: bool, fruit: bool,
		individual: int = 0) -> ArrayMesh:
	mesh_requests += 1
	var key: String = _mesh_key(plant, art, tier, stage, bloom, fruit, individual)
	if not _meshes.has(key):
		var start: int = Time.get_ticks_usec()
		_meshes[key] = Morphology.generate(plant, art, null, tier, [0.04, 0.35, 0.74, 1.0][stage], bloom, fruit, individual)
		last_mesh_usec = Time.get_ticks_usec() - start
	else:
		mesh_hits += 1
	_touch_mesh(key)
	return _meshes[key]


func request_mesh(plant: Genome, art: Art, tier: int, stage: int, bloom: bool, fruit: bool, strain: int = 0) -> ArrayMesh:
	mesh_requests += 1
	var key: String = _mesh_key(plant, art, tier, stage, bloom, fruit, 0, strain)
	if _meshes.has(key):
		mesh_hits += 1
		_touch_mesh(key)
		return _meshes[key]
	if _active != key and not _pending_meshes.has(key) and _pending.size() + _pending_meshes.size() < MAX_PENDING:
		var pigment := Art.new()
		pigment.saturation = art.saturation
		pigment.contrast = art.contrast
		_pending_meshes[key] = [plant, pigment, tier, [0.04, 0.35, 0.74, 1.0][stage], bloom, fruit, strain]
	return null


static func _mesh_key(plant: Genome, art: Art, tier: int, stage: int, bloom: bool, fruit: bool, individual: int, strain: int = 0) -> String:
	return "%d/%d/%d/%d/%d/%d/%d/%d/%d/%d" % [plant.id, Seed.FLORA_VISUAL_VERSION, Seed.FLORA_ANATOMY_VERSION,
			hash(art.paint_signature()), tier, stage, int(bloom), int(fruit), individual, strain]


func _touch_mesh(key: String) -> void:
	_recent_meshes.erase(key)
	_recent_meshes.append(key)
	if _meshes.size() > MAX_MESHES:
		_meshes.erase(_recent_meshes.pop_front())


func bind_texture(surface: ShaderMaterial, plant: Genome, tier: int) -> bool:
	texture_requests += 1
	var side: int = resolution(tier)
	var key: String = "%d/%d/%d" % [plant.id, Seed.FLORA_TISSUE_VERSION, side]
	if _textures.has(key):
		texture_hits += 1
		_recent_textures.erase(key)
		_recent_textures.append(key)
		surface.set_shader_parameter(&"tissue_masks", _textures[key])
		surface.set_shader_parameter(&"textured", true)
		return true
	if _active != key and not _pending.has(key) and _pending.size() + _pending_meshes.size() < MAX_PENDING:
		_pending[key] = [plant, side]
	return false


func poll() -> void:
	if _worker.is_started():
		if _worker.is_alive():
			return
		var data: Array = _worker.wait_to_finish()
		if _active_mesh:
			var started: int = Time.get_ticks_usec()
			var prepared := ArrayMesh.new()
			prepared.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data[0])
			_meshes[_active] = prepared
			_touch_mesh(_active)
			last_mesh_usec = Time.get_ticks_usec() - started
			last_geometry_bake_usec = data[1]
		else:
			var texture := Texture2DArray.new()
			if texture.create_from_images(data[0]) == OK:
				_textures[_active] = texture
				last_bake_usec = data[1]
				_recent_textures.append(_active)
				if _textures.size() > MAX_TEXTURES:
					_textures.erase(_recent_textures.pop_front())
		_active = ""
	if not _pending_meshes.is_empty() and (_pending.is_empty() or not _active_mesh):
		_active = _pending_meshes.keys()[0]
		var job: Array = _pending_meshes[_active]
		_pending_meshes.erase(_active)
		_active_mesh = true
		if _worker.start(_prepare_mesh.bind(job), Thread.PRIORITY_LOW) != OK:
			_active = ""
	elif not _pending.is_empty():
		_active = _pending.keys()[0]
		var job: Array = _pending[_active]
		_pending.erase(_active)
		_active_mesh = false
		if _worker.start(_bake.bind(job[0], job[1]), Thread.PRIORITY_LOW) != OK:
			_active = ""


func close() -> void:
	if _worker.is_started():
		_worker.wait_to_finish()
	_pending.clear()
	_pending_meshes.clear()


func texture_count() -> int:
	return _textures.size()


func stats() -> Vector4i:
	var texture_bytes: int = 0
	for texture: Texture2DArray in _textures.values():
		# RGB8 with mipmaps. Drivers may pad the allocation.
		texture_bytes += texture.get_width() * texture.get_height() * texture.get_layers() * 4
	return Vector4i(_meshes.size(), _textures.size(), texture_bytes,
			_pending.size() + _pending_meshes.size() + int(not _active.is_empty()))


static func _prepare_mesh(job: Array) -> Array:
	var start: int = Time.get_ticks_usec()
	var data: Array = Morphology.generate_data(job[0], job[1], job[2], job[3], job[4], job[5], 0, job[6])
	return [data, Time.get_ticks_usec() - start]


static func _bake(plant: Genome, size: int) -> Array:
	var start: int = Time.get_ticks_usec()
	var empty := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	empty.fill(Color(0.57, 0.0, 0.0))
	empty.generate_mipmaps()
	var images: Array[Image] = []
	for organ: int in range(Genome.Visual.ORGAN_NAMES.size()):
		images.append(TextureRecipe.bake(plant, organ, size) if organ in plant.visual.organs else empty)
	return [images, Time.get_ticks_usec() - start]
