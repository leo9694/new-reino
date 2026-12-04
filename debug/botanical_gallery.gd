extends VBoxContainer

const Genome = preload("res://procedural/flora/plant_genome.gd")
const Appearance = preload("res://procedural/flora/plant_appearance.gd")
const Cache = preload("res://rendering/botanical_cache.gd")
const Art = preload("res://core/configuration/art_settings.gd")
const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const Old = preload("res://procedural/geometry/vegetation_models.gd")
const Registry = preload("res://procedural/flora/genome_registry.gd")

var cache: Cache
var art: Art
var _selected: Genome
var _pinned: Genome
var _viewport := SubViewport.new()
var _camera := Camera3D.new()
var _left := MeshInstance3D.new()
var _right := MeshInstance3D.new()
var _titles := Label.new()
var _info := Label.new()
var _age: HSlider
var _health: HSlider
var _stress: HSlider
var _mode := OptionButton.new()
var _lod := OptionButton.new()
var _tissue := OptionButton.new()
var _show_bloom := CheckButton.new()
var _show_fruit := CheckButton.new()
var _show_dead := CheckButton.new()
var _sample := TextureRect.new()
var _swatches := HBoxContainer.new()
var _waiting: bool


func _ready() -> void:
	_titles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_titles)
	var controls := HBoxContainer.new()
	add_child(controls)
	for text: String in ["Comparar espécies", "Silhuetas", "Anterior e atual", "Variedades", "Ecótipo xérico", "Ecótipo ribeirinho"]:
		_mode.add_item(text)
	controls.add_child(_mode)
	_mode.item_selected.connect(func(_index: int) -> void: _refresh())
	var pin := Button.new()
	pin.text = "Fixar à esquerda"
	pin.pressed.connect(func() -> void:
		_pinned = _selected
		_refresh())
	controls.add_child(pin)
	for text: String in ["LOD 0", "LOD 1", "LOD 2"]:
		_lod.add_item(text)
	controls.add_child(_lod)
	_lod.item_selected.connect(func(_index: int) -> void: _refresh())
	var stage := SubViewportContainer.new()
	stage.custom_minimum_size = Vector2(370, 185)
	stage.stretch = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.add_child(_viewport)
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#44617a")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#b9d2f5")
	environment.environment.ambient_light_energy = 0.62
	_viewport.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49.0, -34.0, 0.0)
	sun.light_color = Color("#fff1d6")
	_viewport.add_child(sun)
	_viewport.add_child(_left)
	_viewport.add_child(_right)
	_viewport.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.current = true
	_age = _slider("Idade relativa", 0.34)
	_health = _slider("Saúde", 1.0)
	_stress = _slider("Estresse hídrico", 0.0)
	var toggles := HBoxContainer.new()
	add_child(toggles)
	for flag: CheckButton in [_show_bloom, _show_fruit, _show_dead]:
		toggles.add_child(flag)
		flag.toggled.connect(func(_value: bool) -> void: _refresh())
	_show_bloom.text = "Flores"
	_show_bloom.set_pressed_no_signal(true)
	_show_fruit.text = "Frutos"
	_show_fruit.set_pressed_no_signal(true)
	_show_dead.text = "Morta"
	add_child(_swatches)
	add_child(_tissue)
	_tissue.item_selected.connect(func(_index: int) -> void: _refresh_tissue())
	_sample.custom_minimum_size = Vector2(128, 112)
	_sample.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sample.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_sample)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_info)
	set_process(false)
	visibility_changed.connect(_visibility)


func select_plant(plant: Genome, look: Art) -> void:
	if _selected != plant or art != look:
		_selected = plant
		art = look
		if _pinned == null or plant == null:
			_pinned = plant
		_refresh()


func compare_relative(plant: Genome) -> void:
	_pinned = plant
	_mode.select(0)
	_refresh()


func reset_selection() -> void:
	_pinned = null
	_selected = null


func _visibility() -> void:
	if is_visible_in_tree():
		_refresh()
	else:
		set_process(false)


func _slider(label: String, initial: float) -> HSlider:
	var row := HBoxContainer.new()
	var caption := Label.new()
	caption.text = label
	row.add_child(caption)
	var dial := HSlider.new()
	dial.min_value = 0.0
	dial.max_value = 1.0
	dial.step = 0.01
	dial.value = initial
	dial.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dial.value_changed.connect(func(_value: float) -> void: _refresh())
	row.add_child(dial)
	add_child(row)
	return dial


func _refresh() -> void:
	if _selected == null or not is_visible_in_tree() or art == null:
		return
	var other: Genome = _pinned if _pinned != null else _selected
	var silhouette: bool = _mode.selected == 1
	var legacy: bool = _mode.selected == 2
	var adaptation: bool = _mode.selected >= 3
	var left_plant: Genome = _selected if legacy or adaptation else other
	var left_height: float = _place(_left, left_plant, silhouette, legacy)
	var right_height: float = _place(_right, _selected, silhouette, false)
	if adaptation:
		_apply_phenotype(_left, 0, 0)
		_apply_phenotype(_right, maxi(0, _mode.selected - 3), int(_mode.selected == 3))
	var height: float = maxf(left_height, right_height)
	var width: float = maxf(_left.mesh.get_aabb().size.x * _left.scale.x, _right.mesh.get_aabb().size.x * _right.scale.x)
	var separation: float = maxf(width * 0.65, height * 0.30)
	_left.position = Vector3(-separation, 0.0, 0.0)
	_right.position = Vector3(separation, 0.0, 0.0)
	var aspect: float = float(maxi(370, _viewport.size.x)) / maxi(185, _viewport.size.y)
	var extent: float = maxf(height * 1.24, (separation * 2.0 + width) * 1.19 / aspect)
	_camera.size = extent
	_camera.position = Vector3(0, height * 0.80, extent * 3.8)
	_camera.look_at(Vector3(0, height * 0.48, 0))
	var selected_tissue: int = _tissue.get_selected_id()
	_tissue.clear()
	for node: Node in _swatches.get_children():
		_swatches.remove_child(node)
		node.queue_free()
	for organ: int in _selected.visual.organs:
		_tissue.add_item(Genome.Visual.ORGAN_NAMES[organ], organ)
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(20, 15)
		swatch.color = _selected.visual.palette[organ]
		swatch.tooltip_text = Genome.Visual.ORGAN_NAMES[organ]
		_swatches.add_child(swatch)
		if selected_tissue == organ:
			_tissue.select(_tissue.item_count - 1)
	_titles.text = "%s  |  %s" % ["Receita anterior" if legacy else left_plant.name, _selected.name]
	if adaptation:
		var comparison: String = "Variedade A / B" if _mode.selected == 3 else "Típico / %s" % Registry.ECOTYPES[_mode.selected - 3]
		_titles.text = "%s · %s" % [_selected.name, comparison]
	_waiting = not silhouette
	set_process(_waiting)
	_refresh_tissue()


func _apply_phenotype(node: MeshInstance3D, local_type: int, strain: int) -> void:
	var colors: PackedColorArray = node.material_override.get_shader_parameter(&"tissue_tint")
	var tint: Color = Registry.phenotype_tint(local_type, strain)
	for organ: int in [Genome.Visual.Organ.LEAF, Genome.Visual.Organ.SUCCULENT, Genome.Visual.Organ.PETAL]:
		colors[organ] *= tint
	node.material_override.set_shader_parameter(&"tissue_tint", colors)
	node.scale *= Registry.phenotype_scale(_selected, local_type)


func _place(node: MeshInstance3D, plant: Genome, silhouette: bool, legacy: bool) -> float:
	var state: Appearance = Appearance.preview(plant, _age.value, _health.value, _stress.value,
			_show_bloom.button_pressed, _show_fruit.button_pressed, _show_dead.button_pressed)
	if legacy:
		node.mesh = _old_mesh(plant)
		node.material_override = null
	else:
		node.mesh = cache.mesh(plant, art, _lod.selected, state.stage, state.blooming, state.fruiting)
		var surface: ShaderMaterial = cache.material(plant, silhouette)
		surface.set_shader_parameter(&"tissue_tint", state.pigments(plant))
		node.material_override = surface
	var full: float = lerpf(plant.height_m.x, plant.height_m.y, 0.72)
	var height: float = maxf(0.029, full * lerpf(0.12, 1.0, state.maturity))
	var scale_factor: float = height / maxf(0.02, node.mesh.get_aabb().end.y)
	node.scale = Vector3.ONE * scale_factor
	return height


func _process(_delta: float) -> void:
	if not _waiting:
		set_process(false)
		return
	var ready: bool = cache.bind_texture(_right.material_override, _selected, _lod.selected)
	if _mode.selected != 2:
		var left_plant: Genome = _pinned if _pinned != null and _mode.selected < 3 else _selected
		ready = cache.bind_texture(_left.material_override, left_plant, _lod.selected) and ready
	if ready:
		_waiting = false
		set_process(false)
		_refresh_tissue()


func _refresh_tissue() -> void:
	if _selected == null or _right.mesh == null:
		return
	var surface: ShaderMaterial = _right.material_override
	var texture: Texture2DArray = surface.get_shader_parameter(&"tissue_masks")
	_sample.texture = ImageTexture.create_from_image(texture.get_layer_data(_tissue.get_selected_id())) if texture != null and _tissue.selected >= 0 else null
	_sample.visible = _sample.texture != null
	var side: int = Cache.resolution(_lod.selected)
	var bytes: float = side * side * 3.0 * Genome.Visual.ORGAN_NAMES.size() * (4.0 / 3.0)
	_info.text = "%s • %d ramificações • perfil foliar %d\n%d triângulos • %d receitas • %d² • %.0f KiB de máscaras • LOD %d\nMalha %.2f ms • texturas %.2f ms • %d bancos em cache" % [
			Genome.Visual.FORM_NAMES[_selected.visual.form], _selected.visual.forks, _selected.visual.leaf_profile + 1,
			floori(_right.mesh.surface_get_array_len(0) / 3.0), _selected.visual.organs.size(), side, bytes / 1024.0,
			_lod.selected, cache.last_mesh_usec / 1000.0, cache.last_bake_usec / 1000.0, cache.texture_count()]


func _old_mesh(plant: Genome) -> ArrayMesh:
	var paint := Builder.new()
	match plant.functional_type:
		Genome.Type.TREE, Genome.Type.EXOTIC: Old.tree(paint, (plant.crown + plant.trunk) % 5, 0)
		Genome.Type.SHRUB: Old.shrub(paint, plant.crown % 2, 0)
		Genome.Type.FLOWER: Old.flowers(paint, plant.flower % 3, 0)
		Genome.Type.SUCCULENT: Old.cactus(paint, plant.branching % 3, 0)
		_: Old.ground_cover(paint, plant.leaf % 2, 0)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return paint.surface(material, art)
