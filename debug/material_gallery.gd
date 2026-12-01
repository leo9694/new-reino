extends VBoxContainer

const Generator = preload("res://procedural/geometry/procedural_material_generator.gd")
const Painter = preload("res://rendering/painter_renderer.gd")

var painter: Painter
var _materials := OptionButton.new()
var _maps := OptionButton.new()
var _forms := OptionButton.new()
var _flat := TextureRect.new()
var _viewport := SubViewport.new()
var _surface := MeshInstance3D.new()
var _material := StandardMaterial3D.new()
var _status := Label.new()
var _seed: SpinBox
var _scale: SpinBox
var _detail: SpinBox
var _resolution := OptionButton.new()
var _tint := ColorPickerButton.new()
var _generate := Button.new()
var _apply := Button.new()
var _job := Thread.new()
var _draft: Generator.Tile
var _draft_kind: int
var _draft_scale: float = 1.0
var _draft_maps: Dictionary[int, ImageTexture] = {}


func _ready() -> void:
	for title: String in Generator.NAMES:
		_materials.add_item(title)
	_materials.name = "Material"
	add_child(_materials)
	var controls := HBoxContainer.new()
	add_child(controls)
	for channel: String in ["Cor", "Altura", "Normais"]:
		_maps.add_item(channel)
	for shape: String in ["Esfera", "Placa", "Cilindro"]:
		_forms.add_item(shape)
	_maps.name = "Mapa"
	_forms.name = "Forma"
	for picker: OptionButton in [_maps, _forms]:
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		controls.add_child(picker)
		picker.item_selected.connect(_refresh)
	_materials.item_selected.connect(_choose_material)
	_status.text = "Gerando materiais…"
	add_child(_status)
	var previews := HBoxContainer.new()
	previews.add_theme_constant_override("separation", 10)
	add_child(previews)
	var flat_column: VBoxContainer = _column(previews, "Textura")
	_flat.name = "MapaProcedural"
	_flat.custom_minimum_size = Vector2(174, 184)
	_flat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flat_column.add_child(_flat)
	var stage: VBoxContainer = _column(previews, "Superfície 3D")
	_build_preview(stage)
	_build_editor()
	var compare := CheckBox.new()
	compare.text = "Comparar com o acabamento novo"
	compare.button_pressed = painter.library_enabled
	compare.tooltip_text = "Desmarque para ver o acabamento anterior na mesma câmera."
	add_child(compare)
	compare.toggled.connect(func(enabled: bool) -> void:
		painter.library_enabled = enabled
		painter.refresh_library())
	visibility_changed.connect(_opened)
	set_process(is_visible_in_tree())


func _opened() -> void:
	if is_visible_in_tree():
		if painter.bank.ready and not _job.is_started():
			_refresh(0)
		else:
			set_process(true)
	else:
		set_process(_job.is_started())


func _exit_tree() -> void:
	if _job.is_started():
		_job.wait_to_finish()


func _process(_delta: float) -> void:
	if _job.is_started() and not _job.is_alive():
		_draft = _job.wait_to_finish()
		_draft_maps.clear()
		_generate.disabled = false
		_apply.disabled = false
		_materials.disabled = false
	if painter.bank.ready and not _job.is_started():
		set_process(false)
		_refresh(0)


func _build_editor() -> void:
	var controls := GridContainer.new()
	controls.columns = 2
	add_child(controls)
	_seed = _number(controls, "Seed", -2147483648, 2147483647, 1.0, 0.0)
	_scale = _number(controls, "Escala", 0.5, 4.0, 0.25, 1.0)
	_detail = _number(controls, "Intensidade dos detalhes", 0.15, 1.75, 0.05, 1.0)
	_field(controls, "Resolução da prévia", _resolution)
	for side: int in [128, 256, 512]:
		_resolution.add_item("%d × %d" % [side, side], side)
	_resolution.select(1)
	_tint.color = Color.WHITE
	_tint.edit_alpha = false
	_field(controls, "Tinta da paleta", _tint)
	var memory: SpinBox = _number(controls, "Cache de prévias (MiB)", 1, 32, 1, painter.bank.preview_budget_mib)
	memory.value_changed.connect(func(value: float) -> void: painter.bank.preview_budget_mib = int(value))
	var buttons := HBoxContainer.new()
	add_child(buttons)
	_generate.text = "Regenerar prévia"
	_generate.name = "RegenerarPrevia"
	_generate.pressed.connect(_regenerate)
	_apply.text = "Aplicar ao mundo"
	_apply.name = "AplicarMaterial"
	_apply.disabled = true
	_apply.pressed.connect(_publish)
	buttons.add_child(_generate)
	buttons.add_child(_apply)


func _number(parent: Control, title: String, minimum: float, maximum: float, step: float, value: float) -> SpinBox:
	var control := SpinBox.new()
	control.min_value = minimum
	control.max_value = maximum
	control.step = step
	control.value = value
	_field(parent, title, control)
	return control


func _field(parent: Control, title: String, control: Control) -> void:
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	parent.add_child(control)


func _regenerate() -> void:
	if not painter.bank.ready or _job.is_started():
		return
	for field: SpinBox in [_seed, _detail, _scale]:
		field.apply()
	_draft_kind = _materials.selected
	_draft_scale = _scale.value
	var resolution: int = _resolution.get_selected_id()
	var task: Callable = Generator.bake.bind(_draft_kind, resolution, int(_seed.value), _detail.value, _tint.color)
	if _job.start(task) != OK:
		_status.text = "A prévia não pôde ser gerada."
		return
	_status.text = "Gerando prévia…"
	_generate.disabled = true
	_apply.disabled = true
	_materials.disabled = true
	set_process(true)


func _publish() -> void:
	if _draft == null or _job.is_started():
		return
	painter.bank.replace_layer(_draft_kind, _draft)
	painter.set_material_scale(_draft_kind, _draft_scale)
	_draft = null
	_draft_maps.clear()
	_apply.disabled = true
	_refresh(0)
	_status.text = "Material aplicado ao mundo."


func _column(parent: HBoxContainer, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	var label := Label.new()
	label.text = title
	column.add_child(label)
	return column


func _build_preview(stage: VBoxContainer) -> void:
	var canvas := SubViewportContainer.new()
	canvas.custom_minimum_size = Vector2(174, 184)
	canvas.stretch = true
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(canvas)
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	canvas.add_child(_viewport)
	_viewport.add_child(_surface)
	_surface.material_override = _material
	_material.roughness = 1.0
	_material.metallic_specular = 0.0
	_material.normal_enabled = true
	_material.normal_scale = 0.65
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.65
	_viewport.add_child(camera)
	camera.position = Vector3(2.15, 1.65, 3.15)
	camera.look_at(Vector3.ZERO)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#203041")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#b4c7ed")
	environment.environment.ambient_light_energy = 0.62
	_viewport.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -22, 0)
	sun.light_color = Color("#ffe8c9")
	sun.light_energy = 1.22
	_viewport.add_child(sun)


func _choose_material(kind: int) -> void:
	_draft = null
	_draft_maps.clear()
	_apply.disabled = true
	_scale.value = painter.scales[kind]
	if kind in [Generator.Kind.LEAF_LITTER, Generator.Kind.DESERT_GRAVEL]:
		_forms.select(1)
	else:
		_forms.select(2 if kind in [Generator.Kind.BARK, Generator.Kind.CACTUS] else 0)
	_refresh(kind)


func _refresh(_index: int) -> void:
	if not painter.bank.ready:
		return
	if _job.is_started():
		return
	var kind: int = _materials.selected
	var side: int = _draft.albedo.get_width() if _draft != null else 256
	_status.text = "%d × %d · %s" % [side, side, "prévia" if _draft != null else "material compartilhado"]
	_flat.texture = _map_for(kind, _maps.selected)
	_material.albedo_texture = _map_for(kind, 0)
	_material.normal_texture = _map_for(kind, 2)
	var scale: float = _draft_scale if _draft != null else painter.scales[kind]
	_material.uv1_scale = Vector3(scale, scale, 1.0)
	match _forms.selected:
		1:
			var plane := BoxMesh.new()
			plane.size = Vector3(1.62, 0.29, 1.62)
			_surface.mesh = plane
		2:
			var cylinder := CylinderMesh.new()
			cylinder.height = 1.89
			cylinder.top_radius = 0.55
			cylinder.bottom_radius = 0.65
			_surface.mesh = cylinder
		_:
			var sphere := SphereMesh.new()
			sphere.radius = 0.94
			sphere.height = 1.88
			_surface.mesh = sphere
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _map_for(kind: int, channel: int) -> ImageTexture:
	if _draft == null:
		return painter.bank.preview(kind, channel)
	if not _draft_maps.has(channel):
		_draft_maps[channel] = painter.bank.texture_for(_draft, channel)
	return _draft_maps[channel]
