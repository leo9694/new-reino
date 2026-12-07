extends SceneTree

const Catalog = preload("res://procedural/flora/flora_catalog.gd")
const Genome = preload("res://procedural/flora/plant_genome.gd")
const Specimen = preload("res://procedural/geometry/flora_specimen.gd")
const TextureRecipe = preload("res://procedural/geometry/genetic_material.gd")
const Appearance = preload("res://procedural/flora/plant_appearance.gd")
const Art = preload("res://core/configuration/art_settings.gd")
const Botanical = preload("res://rendering/botanical_cache.gd")

var _failures: int


func _initialize() -> void:
	var book := Catalog.new(28491)
	var repeated := Catalog.new(28491)
	var art := Art.new()
	var material := StandardMaterial3D.new()
	var silhouettes: Dictionary[int, bool] = {}
	var forms: Dictionary[int, bool] = {}
	var vertices: int
	var texture_signatures: Dictionary[int, bool] = {}
	var peak: int
	var close_pairs: int
	var mesh_usec: int
	var bake_usec: Vector2i
	var started: int = Time.get_ticks_usec()
	for i: int in range(book.species.size()):
		var plant: Genome = book.species[i]
		var a: Genome.Visual = plant.visual
		var other: Genome.Visual = repeated.species[i].visual
		_check(a.form == other.form and a.palette == other.palette and a.signature == plant.id,
				"genoma visual determinístico %s" % plant.name)
		if not forms.has(a.form):
			for tier: int in range(2):
				var side: int = Botanical.resolution(tier)
				var bake: Array = Botanical._bake(plant, side)
				bake_usec[tier] += int(bake[1])
				for organ: int in a.organs:
					var image: Image = bake[0][organ]
					_check(image.has_mipmaps() and image.get_width() == side, "máscara de tecido na resolução final")
			forms[a.form] = true
		var mature: Appearance = Appearance.preview(plant, 0.4, 1.0, 0.0, true, true, false)
		var young: Appearance = Appearance.preview(plant, 0.018, 1.0, 0.0, true, true, false)
		var frail: Appearance = Appearance.preview(plant, 0.4, 0.25, 0.86, true, true, false)
		var dead: Appearance = Appearance.preview(plant, 0.97, 0.0, 1.0, true, true, true)
		_check(young.stage < mature.stage and not young.blooming and not dead.fruiting
				and frail.pigments(plant) != mature.pigments(plant)
				and dead.pigments(plant) != frail.pigments(plant), "idade e estresse independentes")
		var tissue: int = a.organs[0]
		var tile: Image = TextureRecipe.bake(plant, tissue, 32)
		_check(tile.has_mipmaps() and tile.get_size() == Vector2i(32, 32), "máscara genética com mipmaps")
		texture_signatures[hash(tile.get_data())] = true
		if i % 29 == 0:
			_check(tile.get_data() == TextureRecipe.bake(repeated.species[i], tissue, 32).get_data(), "máscara reproduzível")
		for j: int in range(i):
			if a.similarity(book.species[j].visual) > 0.94:
				close_pairs += 1
		var mesh_started: int = Time.get_ticks_usec()
		var mesh: ArrayMesh = Specimen.generate(plant, art, material)
		mesh_usec += Time.get_ticks_usec() - mesh_started
		_check(mesh.get_surface_count() == 1 and mesh.get_aabb().size.y > 0.015, "malha válida %s" % plant.name)
		var data: Array = mesh.surface_get_arrays(0)
		var geometry: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
		_check(not geometry.is_empty() and geometry.size() == uv.size(), "UVs completos %s" % plant.name)
		var bounds: AABB = mesh.get_aabb()
		var descriptor := PackedVector3Array()
		for vertex: Vector3 in geometry:
			descriptor.append(((vertex - bounds.position) / bounds.size).snapped(Vector3.ONE * 0.005))
		silhouettes[hash(descriptor)] = true
		vertices += geometry.size()
		peak = maxi(peak, geometry.size() / 3)
		var valid: bool = true
		for j: int in range(0, geometry.size(), 3):
			var normal: Vector3 = (geometry[j + 2] - geometry[j]).cross(geometry[j + 1] - geometry[j])
			if not normal.is_finite() or normal.length_squared() < 0.000000000001:
				valid = false
				break
		_check(valid, "triângulos íntegros %s" % plant.name)
		var reduced: ArrayMesh = Specimen.generate(plant, art, material, 2)
		_check(reduced.surface_get_array_len(0) <= geometry.size(), "LOD reduz complexidade %s" % plant.name)
	_check(texture_signatures.size() == 200, "uma assinatura de textura por espécie")
	_check(silhouettes.size() == 200 and forms.size() >= 28 and close_pairs < 10, "diversidade estrutural do catálogo")
	_check_worker(book.species[0], art)
	for plant: Genome in book.species:
		if plant.functional_type == Genome.Type.TREE:
			_check_inherited_anatomy(plant, art)
			break
	print("Flora visual | %d arquiteturas, %d malhas normalizadas, %d pares próximos, %d triângulos médios, pico %d, %.2f ms" % [
			forms.size(), silhouettes.size(), close_pairs, vertices / 600, peak, (Time.get_ticks_usec() - started) / 1000.0])
	print("Flora preparo CPU | geometria adulta %.3f ms, texturas por arquitetura 128² %.2f ms / 64² %.2f ms" % [
			mesh_usec / 200000.0, bake_usec.x / (1000.0 * forms.size()), bake_usec.y / (1000.0 * forms.size())])
	print("Flora visual: %d falhas." % _failures)
	quit(int(_failures > 0))


func _check_inherited_anatomy(plant: Genome, art: Art) -> void:
	var compact: Array = Specimen.generate_data(plant, art, 1, 1.0, false, false, 0, 0)
	var spreading: Array = Specimen.generate_data(plant, art, 1, 1.0, false, false, 0, 1)
	var ripe: Array = Specimen.generate_data(plant, art, 1, 1.0, false, true, 0, 1)
	var woody_uv: PackedVector2Array = spreading[Mesh.ARRAY_TEX_UV]
	var fruit_uv: PackedVector2Array = ripe[Mesh.ARRAY_TEX_UV]
	var present: bool = false
	for organ: Vector2 in woody_uv:
		_check(int(organ.x) != Genome.Visual.Organ.FRUIT, "sem fruto no estado vegetativo")
	for organ: Vector2 in fruit_uv:
		present = present or int(organ.x) == Genome.Visual.Organ.FRUIT
	_check(compact[Mesh.ARRAY_VERTEX] != spreading[Mesh.ARRAY_VERTEX] and present,
			"linhagens lenhosas diferem na anatomia e produzem formas reconhecíveis de fruto")


func _check_worker(plant: Genome, art: Art) -> void:
	var cache := Botanical.new()
	var built: ArrayMesh = cache.request_mesh(plant, art, 1, 3, true, false)
	_check(built == null, "malha de exploração é preparada pelo worker")
	var deadline: int = Time.get_ticks_msec() + 2000
	while built == null and Time.get_ticks_msec() < deadline:
		cache.poll()
		built = cache.request_mesh(plant, art, 1, 3, true, false)
		OS.delay_usec(200)
	var direct: ArrayMesh = Specimen.generate(plant, art, null, 1, 1.0, true, false)
	_check(built != null and built.surface_get_arrays(0) == direct.surface_get_arrays(0)
			and cache.stats().x == 1 and cache.last_geometry_bake_usec > 0,
			"publicação da malha reaproveita o mesmo genoma e materiais")
	cache.close()


func _check(value: bool, message: String) -> void:
	if not value:
		_failures += 1
		if _failures <= 12:
			printerr(message)
