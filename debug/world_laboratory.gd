extends "res://debug/laboratory.gd"

const PerformanceLab = preload("res://debug/performance_laboratory.gd")
const GeographyLab = preload("res://debug/geography_laboratory.gd")
const ClimateLab = preload("res://debug/climate_laboratory.gd")
const ResourceLab = preload("res://debug/resource_laboratory.gd")
const EcologyLab = preload("res://debug/ecological_integration_laboratory.gd")
const RegionalLab = preload("res://debug/regional_biome_laboratory.gd")

signal graphics_requested
signal painter_requested
const PainterLook = preload("res://core/configuration/painter_settings.gd")
signal art_requested(look: Art)
signal depth_requested(enabled: bool)
signal composition_requested(scale_variation: float, clustering: float)
signal region_requested(region: Climate.Region)
signal edges_requested(enabled: bool)
signal water_travel_requested(point: Vector2)
signal dive_requested(point: Vector2)
signal boundary_requested(point: Vector2)
signal flora_travel_requested(species: FloraLaboratory.Genome, point: Vector2, soil: FloraLaboratory.Soil)

const Art = preload("res://core/configuration/art_settings.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const Climate = preload("res://procedural/biomes/climate.gd")
const Manager = preload("res://world/chunk_manager.gd")
const Palette = preload("res://rendering/world_palette.gd")
const InspectionMap = preload("res://debug/inspection_map.gd")
const Job = preload("res://world/chunk_job.gd")
const HydroLaboratory = preload("res://debug/hydrology_laboratory.gd")
const MaterialGallery = preload("res://debug/material_gallery.gd")
const FloraLaboratory = preload("res://debug/flora_laboratory.gd")
const WorldTimeLaboratory = preload("res://debug/world_time_laboratory.gd")

var stream: Manager
var botanical: FloraLaboratory.Botanical
var _options: Options
var _geography: SpinBox
var _biomes: SpinBox
var _transition: SpinBox
var _trees: SpinBox
var _shrubs: SpinBox
var _flowers: SpinBox
var _art_fields: Dictionary[StringName, SpinBox] = {}
var _art_depth: CheckBox
var _presets: OptionButton
var _art_presets: OptionButton
var _tree_scale: SpinBox
var _clustering: SpinBox
var _grass: SpinBox
var _rocks: SpinBox
var _radius: SpinBox
var _near: SpinBox
var _far: SpinBox
var _paint_enabled: CheckBox
var _paint_strength: SpinBox
var _paint_softness: SpinBox
var _paint_warm: ColorPickerButton
var _paint_cool: ColorPickerButton
var _shadows: CheckBox
var _contact_shadows: CheckBox
var _compare_shadows: CheckBox
var _shadow_distance: SpinBox
var _shadow_intensity: SpinBox
var _shadow_softness: SpinBox
var _shadow_quality: OptionButton
var _plants: CheckBox
var _secondary: CheckBox
var _lod: CheckBox
var _resolution: OptionButton
var _map_modes: OptionButton
var _map: InspectionMap
var _player: Vector2
var _settings: Settings
var _tabs: TabContainer
var _materials_tab: int
var _hydrology_tab: int
var _hydrology: HydroLaboratory
var _flora_lab: FloraLaboratory
var _flora_tab: int
var time_lab: WorldTimeLaboratory
var performance_lab: PerformanceLab
var geography_lab: GeographyLab
var climate_lab: ClimateLab
var soil_lab: ResourceLab
var resources_lab: ResourceLab
var ecology_lab: EcologyLab
var regional_lab := RegionalLab.new()
var _aquatic_report: Label
var _aquatic_panel: VBoxContainer
var _aquatic_status: Label
var _width_km: OptionButton
var _length_km: OptionButton


func _ready() -> void:
	super()
	_options = stream.options
	_panel.custom_minimum_size.x = 432.0
	_panel.position.y = 92.0
	var base: VBoxContainer = _body
	_shortcut_help = "F1 Laboratório   F2 Câmera livre   F3 Materiais   M Mapa   Esc Libera mouse"
	var tabs := TabContainer.new()
	_tabs = tabs
	tabs.custom_minimum_size = Vector2(396, 457)
	_panel.remove_child(base)
	var layout := VBoxContainer.new()
	_panel.add_child(layout)
	var materials_button := Button.new()
	materials_button.text = "Materiais (F3)"
	materials_button.pressed.connect(open_materials)
	var shortcuts := HFlowContainer.new()
	layout.add_child(shortcuts)
	shortcuts.add_child(materials_button)
	var water_button := Button.new()
	water_button.text = "Hidrologia"
	water_button.pressed.connect(func() -> void: _tabs.current_tab = _hydrology_tab)
	shortcuts.add_child(water_button)
	var flora_button := Button.new()
	flora_button.text = "Flora"
	flora_button.pressed.connect(func() -> void: _tabs.current_tab = _flora_tab)
	shortcuts.add_child(flora_button)
	var time_button := Button.new()
	time_button.text = "Tempo"
	time_button.pressed.connect(func() -> void: _tabs.current_tab = _tabs.get_tab_count() - 1)
	shortcuts.add_child(time_button)
	layout.add_child(tabs)
	_build_world(_tab(tabs, "Mundo"), base)
	_build_graphics(_tab(tabs, "Gráficos"))
	_build_data(_tab(tabs, "Dados"))
	_build_map(_tab(tabs, "Mapa"))
	_build_vegetation(_tab(tabs, "Vegetação"))
	_build_art(_tab(tabs, "Arte"))
	_build_shadows(_tab(tabs, "Sombras"))
	_build_painter(_tab(tabs, "Pintura"))
	var gallery := MaterialGallery.new()
	gallery.painter = stream.painter
	_materials_tab = tabs.get_tab_count()
	_tab(tabs, "Materiais").add_child(gallery)
	_hydrology = HydroLaboratory.new()
	_hydrology.hydrology = stream.hydrology
	_hydrology.travel_requested.connect(water_travel_requested.emit)
	_hydrology_tab = tabs.get_tab_count()
	_tab(tabs, "Hidrologia").add_child(_hydrology)
	_flora_tab = tabs.get_tab_count()
	_flora_lab = FloraLaboratory.new()
	_flora_lab.stream = stream
	_flora_lab.botanical = botanical
	_flora_lab.travel_requested.connect(flora_travel_requested.emit)
	_tab(tabs, "Flora").add_child(_flora_lab)
	var geography_tab: int = tabs.get_tab_count()
	var geography_button := Button.new()
	geography_button.text = "Geografia"
	geography_button.pressed.connect(func() -> void: tabs.current_tab = geography_tab)
	shortcuts.add_child(geography_button)
	_tab(tabs, "Geografia").add_child(geography_lab)
	performance_lab.graphics_requested.connect(func() -> void: tabs.current_tab = 1)
	var performance_tab: int = tabs.get_tab_count()
	var performance_button := Button.new()
	performance_button.text = "Desempenho"
	performance_button.pressed.connect(func() -> void: tabs.current_tab = performance_tab)
	shortcuts.add_child(performance_button)
	_tab(tabs, "Desempenho").add_child(performance_lab)
	var climate_tab: int = tabs.get_tab_count()
	var climate_button := Button.new()
	climate_button.text = "Clima"
	climate_button.pressed.connect(func() -> void: tabs.current_tab = climate_tab)
	shortcuts.add_child(climate_button)
	climate_lab = ClimateLab.new()
	_tab(tabs, "Clima").add_child(climate_lab)
	soil_lab = _resource_lab(tabs, shortcuts, "Solo", false)
	resources_lab = _resource_lab(tabs, shortcuts, "Recursos", true)
	ecology_lab = EcologyLab.new()
	_tab(tabs, "Ecologia").add_child(ecology_lab)
	var regional_tab: int = tabs.get_tab_count()
	var regional_button := Button.new()
	regional_button.text = "Biomas"
	regional_button.pressed.connect(func() -> void: tabs.current_tab = regional_tab)
	shortcuts.add_child(regional_button)
	_tab(tabs, "Biomas").add_child(regional_lab)
	_aquatic_panel = _tab(tabs, "Água e ecótonos")
	var ecology_tab: int = tabs.get_tab_count() - 1
	var aquatic_button := Button.new()
	aquatic_button.text = "Água e ecótonos"
	aquatic_button.pressed.connect(func() -> void: tabs.current_tab = ecology_tab)
	shortcuts.add_child(aquatic_button)
	_build_aquatic(_aquatic_panel)
	time_lab = WorldTimeLaboratory.new()
	_tab(tabs, "Tempo").add_child(time_lab)
	_body = base
	tabs.tab_changed.connect(func(index: int) -> void:
		if index == 3:
			_refresh_map())
	_sync_graphics()
	get_viewport().size_changed.connect(_resize_tabs)
	_resize_tabs()


func _build_aquatic(panel: VBoxContainer) -> void:
	_aquatic_report = Label.new()
	_aquatic_report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_aquatic_report)
	_button("Mergulhar na água mais próxima", _near_dive, panel)
	_button("Mergulhar no oceano", _ocean_dive, panel)
	_button("Viajar à fronteira mais próxima", _travel_boundary, panel)
	_aquatic_status = Label.new()
	_aquatic_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_aquatic_status)


func _near_dive() -> void:
	var point: Vector2 = stream.nearest_aquatic_site(_player)
	if point.is_finite():
		dive_requested.emit(point)
	else:
		_aquatic_status.text = "Nenhuma coluna de água com profundidade suficiente nos chunks carregados."


func _ocean_dive() -> void:
	var direction: Vector2 = _player.normalized() if _player.length_squared() > 0.0 else Vector2.RIGHT
	var limit: Vector2 = stream.field.geography.half_extent
	var point: Vector2 = stream.field.geography.clamp_point(direction * limit * 1.19)
	dive_requested.emit(point)


func _travel_boundary() -> void:
	if stream.field.climate.atlas == null:
		_aquatic_status.text = "Use uma partida com o atlas regional para visitar os ecótonos."
		return
	var point: Vector2 = stream.field.climate.atlas.nearest_boundary(_player)
	if point.is_finite():
		boundary_requested.emit(point)
	else:
		_aquatic_status.text = "Nenhuma fronteira terrestre disponível no atlas."


func _report_aquatic(point: Vector2) -> void:
	if not _aquatic_panel.is_visible_in_tree():
		return
	var lines := PackedStringArray()
	var atlas: Climate.Atlas = stream.field.climate.atlas
	if atlas != null:
		var weights: PackedFloat32Array = atlas.influences_at(point)
		var dominant: float = 0.0
		for i: int in range(weights.size()):
			dominant = maxf(dominant, weights[i])
			if weights[i] >= 0.025:
				lines.append("%s · %.0f%%" % [atlas.NAMES[i], weights[i] * 100.0])
		lines.append("Intensidade da transição %.0f%%" % ((1.0 - dominant) * 100.0))
	var habitat: Manager.Aquatic.Sample = stream.aquatic_at(point)
	if habitat != null:
		lines.append("\n%s · %.2f m · %s" % [Manager.Aquatic.LABELS[habitat.water], habitat.depth, Manager.Aquatic.BEDS[habitat.bed]])
		if habitat.depth > 0.035:
			lines.append("Luz %.0f%% · turbidez %.0f%% · salinidade %.0f%%\nCorrenteza %.0f%% · oxigênio %.0f%%" % [
					habitat.light * 100.0, habitat.turbidity * 100.0, habitat.salinity * 100.0,
					habitat.current * 100.0, habitat.oxygen * 100.0])
	var key := Vector2i((point / Manager.FloraSoil.CELL_METERS).floor())
	if regional_lab.ecology != null:
		var ecology := regional_lab.ecology
		var cell = ecology.population.cells.get(key)
		if cell != null:
			for id: int in cell.residents:
				var plant = ecology.population.catalog.by_id.get(id)
				if plant != null and plant.aquatic_form >= 0 and cell.residents[id].biomass > 0.0:
					lines.append("%s · %.3f kg/m²" % [plant.name, cell.residents[id].biomass])
		if habitat != null and habitat.depth > 0.035:
			lines.append("Biomassa comestível da célula %.3f kg/m²" % ecology.query_resource(key, ecology.Resources.Kind.EDIBLE))
	_aquatic_report.text = "\n".join(lines)


func _resource_lab(tabs: TabContainer, shortcuts: Control, title: String, biological: bool) -> ResourceLab:
	var page: int = tabs.get_tab_count()
	var shortcut := Button.new()
	shortcut.text = title
	shortcut.pressed.connect(func() -> void: tabs.current_tab = page)
	shortcuts.add_child(shortcut)
	var lab := ResourceLab.new()
	lab.biological = biological
	lab.stream = stream
	_tab(tabs, title).add_child(lab)
	return lab


func _resize_tabs() -> void:
	_tabs.custom_minimum_size.y = clampf(get_viewport().get_visible_rect().size.y - 182.0, 280.0, 457.0)
	_panel.reset_size()


func open_materials() -> void:
	_tabs.current_tab = _materials_tab
	_panel.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margins := MarginContainer.new()
	margins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["top", "right", "bottom", "left"]:
		margins.add_theme_constant_override("margin_" + side, 10)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	tabs.add_child(scroll)
	scroll.add_child(margins)
	margins.add_child(content)
	return content


func _build_world(container: VBoxContainer, base: VBoxContainer) -> void:
	container.add_child(base)
	var heading: Label = base.get_child(0)
	heading.text = "Geografia e clima"
	var start: int = base.get_child_count()
	_geography = _field("Escala geográfica", 0.45, 2.5, 0.05)
	_biomes = _field("Escala dos biomas", 0.55, 3.0, 0.05)
	_transition = _field("Largura da transição", 0.05, 0.40, 0.01)
	for i: int in range(3):
		base.move_child(base.get_child(start + i), 5 + i)
	var dimensions: Array[String] = []
	for size: int in Settings.WORLD_SIZES_KM:
		dimensions.append("%d km" % size)
	_width_km = _select("Largura do mundo", dimensions)
	_length_km = _select("Comprimento do mundo", dimensions)


func _build_graphics(content: VBoxContainer) -> void:
	_body = content
	_presets = _select("Perfil", Options.PROFILE_NAMES)
	_presets.select(_options.profile)
	_presets.item_selected.connect(_choose_profile)
	_resolution = _select("Resolução interna", Options.RESOLUTION_NAMES)
	_radius = _field("Raio de renderização", 1, Manager.MAX_RADIUS, 1)
	_rocks = _field("Densidade de rochas", 0, 1, 0.05)
	_near = _field("LOD próximo (m)", 8, 60, 1)
	_far = _field("LOD intermediário (m)", 62, 170, 1)
	var flags := HBoxContainer.new()
	content.add_child(flags)
	_plants = _check("Vegetação", flags)
	_plants.toggled.connect(func(enabled: bool) -> void:
		_options.vegetation = enabled
		graphics_requested.emit())
	_button("Aplicar ajustes gráficos", _apply_graphics)


func _build_painter(content: VBoxContainer) -> void:
	_body = content
	_paint_enabled = _check("Painterly ativo", content)
	_paint_strength = _field("Intensidade da pintura", 0.0, 1.0, 0.01)
	_paint_softness = _field("Suavidade das rampas", 0.0, 1.0, 0.01)
	_paint_warm = _paint_color("Tinta da luz")
	_paint_cool = _paint_color("Tinta da sombra")
	_sync_painter()
	_paint_enabled.toggled.connect(func(enabled: bool) -> void:
		stream.look.enabled = enabled
		painter_requested.emit())
	for picker: ColorPickerButton in [_paint_warm, _paint_cool]:
		picker.color_changed.connect(func(_color: Color) -> void: _apply_painter())
	_button("Aplicar pintura", _apply_painter)
	_button("Restaurar pintura", func() -> void:
		stream.look = PainterLook.new()
		_sync_painter()
		painter_requested.emit())


func _paint_color(title: String) -> ColorPickerButton:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var button := ColorPickerButton.new()
	button.custom_minimum_size.x = 145
	button.edit_alpha = false
	row.add_child(label)
	row.add_child(button)
	_body.add_child(row)
	return button


func _sync_painter() -> void:
	_paint_enabled.set_pressed_no_signal(stream.look.enabled)
	_paint_strength.value = stream.look.strength
	_paint_softness.value = stream.look.softness
	_paint_warm.color = stream.look.sun_tint
	_paint_cool.color = stream.look.shadow_tint


func _apply_painter() -> void:
	_paint_strength.apply()
	_paint_softness.apply()
	stream.look.strength = _paint_strength.value
	stream.look.softness = _paint_softness.value
	stream.look.sun_tint = _paint_warm.color
	stream.look.shadow_tint = _paint_cool.color
	painter_requested.emit()


func _build_shadows(content: VBoxContainer) -> void:
	_body = content
	_shadows = _check("Sombras dinâmicas", content)
	_contact_shadows = _check("Sombras de contato", content)
	_compare_shadows = _check("Comparar sem sombras", content)
	_shadow_distance = _field("Distância solar (m)", 12.0, 90.0, 1.0)
	_shadow_intensity = _field("Intensidade", 0.0, 1.0, 0.01)
	_shadow_softness = _field("Suavidade", 0.0, 1.0, 0.01)
	_shadow_quality = _select("Qualidade do mapa", Options.PROFILE_NAMES)
	for toggle: CheckBox in [_shadows, _contact_shadows, _compare_shadows]:
		toggle.toggled.connect(func(_enabled: bool) -> void: _apply_shadow_flags())
	_shadow_quality.item_selected.connect(func(_id: int) -> void: _apply_shadows())
	_button("Aplicar ajustes de sombra", _apply_shadows)


func _apply_shadow_flags() -> void:
	_options.shadows = _shadows.button_pressed
	_options.contact_shadows = _contact_shadows.button_pressed
	_options.compare_without_shadows = _compare_shadows.button_pressed
	graphics_requested.emit()


func _apply_shadows() -> void:
	for value: SpinBox in [_shadow_distance, _shadow_intensity, _shadow_softness]:
		value.apply()
	_options.shadow_distance = _shadow_distance.value
	_options.shadow_intensity = _shadow_intensity.value
	_options.shadow_softness = _shadow_softness.value
	_options.shadow_quality = _shadow_quality.selected as Options.Profile
	_apply_shadow_flags()


func _build_art(content: VBoxContainer) -> void:
	_body = content
	_art_presets = _select("Perfil gráfico", Options.PROFILE_NAMES)
	_art_presets.item_selected.connect(_choose_profile)
	_art_fields[&"saturation"] = _field("Saturação global", 0.0, 1.55, 0.01)
	_art_fields[&"contrast"] = _field("Contraste global", 0.65, 1.40, 0.01)
	_art_fields[&"warmth"] = _field("Temperatura solar", 0.0, 1.0, 0.01)
	_art_fields[&"fog"] = _field("Intensidade da névoa", 0.0, 1.0, 0.01)
	_art_fields[&"terrain_variation"] = _field("Variação do terreno", 0.0, 1.4, 0.01)
	_art_fields[&"biome_palette"] = _field("Força da paleta", 0.0, 1.0, 0.01)
	_art_fields[&"transition"] = _field("Visibilidade da transição", 0.0, 1.0, 0.01)
	_art_depth = _check("Profundidade atmosférica", content)
	_sync_art(stream.art)
	_art_depth.toggled.connect(func(enabled: bool) -> void: depth_requested.emit(enabled))
	_button("Aplicar direção de arte", _apply_art)
	_button("Restaurar direção de arte", func() -> void:
		var defaults := Art.new()
		_sync_art(defaults)
		art_requested.emit(defaults))


func _sync_art(look: Art) -> void:
	for key: StringName in _art_fields:
		_art_fields[key].value = float(look.get(key))
	_art_depth.set_pressed_no_signal(look.depth_enabled)


func _apply_art() -> void:
	var look := Art.new()
	for key: StringName in _art_fields:
		_art_fields[key].apply()
		look.set(key, _art_fields[key].value)
	look.depth_enabled = _art_depth.button_pressed
	art_requested.emit(look)


func _build_vegetation(content: VBoxContainer) -> void:
	_body = content
	_trees = _field("Densidade de árvores e cactos", 0, 1, 0.01)
	_shrubs = _field("Densidade de arbustos", 0, 1, 0.01)
	_flowers = _field("Densidade de flores", 0, 1, 0.01)
	_grass = _field("Densidade de vegetação baixa", 0, 1, 0.01)
	_secondary = _check("Vegetação secundária", content)
	_lod = _check("LOD da vegetação", content)
	_secondary.toggled.connect(func(enabled: bool) -> void:
		_options.secondary_vegetation = enabled
		graphics_requested.emit())
	_lod.toggled.connect(func(enabled: bool) -> void:
		_options.lod = enabled
		graphics_requested.emit())
	_button("Aplicar densidades", _apply_vegetation_densities)
	content.add_child(HSeparator.new())
	_tree_scale = _field("Variação de escala das árvores", 0, 1, 0.01)
	_clustering = _field("Intensidade de agrupamento", 0, 1, 0.01)
	_button("Regenerar composição vegetal", _apply_composition)


func _apply_composition() -> void:
	_tree_scale.apply()
	_clustering.apply()
	composition_requested.emit(_tree_scale.value, _clustering.value)


func _build_data(content: VBoxContainer) -> void:
	_body = content
	_state.reparent(content)
	_metrics.reparent(content)
	content.add_child(HSeparator.new())
	var heading := Label.new()
	heading.text = "Localizar no mundo"
	content.add_child(heading)
	var destinations := HBoxContainer.new()
	content.add_child(destinations)
	_button("Floresta", func() -> void: region_requested.emit(Climate.Region.FOREST), destinations)
	_button("Deserto", func() -> void: region_requested.emit(Climate.Region.DESERT), destinations)
	_button("Transição", func() -> void: region_requested.emit(Climate.Region.TRANSITION), destinations)
	var edge_toggle: CheckBox = _check("Bordas dos chunks", content)
	edge_toggle.toggled.connect(func(enabled: bool) -> void: edges_requested.emit(enabled))


func _build_map(content: VBoxContainer) -> void:
	_body = content
	_map_modes = _select("Máscara", ["Biomas", "Altitude", "Temperatura", "Umidade", "Vegetação potencial", "Exposição rochosa"])
	_map_modes.item_selected.connect(func(_item: int) -> void: _refresh_map())
	_map = InspectionMap.new()
	content.add_child(_map)
	var legend := Label.new()
	legend.text = "512 × 512 m  •  Ponto: jogador\nContorno claro: chunk ativo"
	content.add_child(legend)
	_button("Centralizar e atualizar", _refresh_map)


func sync_fields(settings: Settings) -> void:
	super(settings)
	_settings = settings
	_flora_lab.world_seed = settings.world_seed
	_flora_lab.world_signature = hash(settings.ecology_key())
	_geography.value = settings.geography_scale
	_biomes.value = settings.biome_scale
	_transition.value = settings.transition_width
	_tree_scale.value = settings.tree_scale_variation
	_clustering.value = settings.plant_clustering
	_width_km.select(Settings.WORLD_SIZES_KM.find(settings.width_km))
	_length_km.select(Settings.WORLD_SIZES_KM.find(settings.length_km))


func _commit_editor_values() -> void:
	super()
	for input: SpinBox in [_geography, _biomes, _transition, _tree_scale, _clustering]:
		input.apply()


func _settings_from_fields() -> Settings:
	var next: Settings = super()
	if _settings == null or next.world_seed != _settings.world_seed:
		next.regional_version = Settings.Seed.REGIONAL_LANDSCAPE_VERSION
	else:
		next.regional_version = _settings.regional_version
	next.geography_scale = _geography.value
	next.biome_scale = _biomes.value
	next.transition_width = _transition.value
	next.tree_scale_variation = _tree_scale.value
	next.plant_clustering = _clustering.value
	next.width_km = Settings.WORLD_SIZES_KM[_width_km.selected]
	next.length_km = Settings.WORLD_SIZES_KM[_length_km.selected]
	return next


func _select(title: String, items: Array[String]) -> OptionButton:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = title
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var list := OptionButton.new()
	list.custom_minimum_size.x = 145
	for item: String in items:
		list.add_item(item)
	row.add_child(name_label)
	row.add_child(list)
	_body.add_child(row)
	return list


func _check(title: String, parent: Control) -> CheckBox:
	var box := CheckBox.new()
	box.text = title
	parent.add_child(box)
	return box


func _choose_profile(id: int) -> void:
	_options.apply_profile(id as Options.Profile)
	_sync_graphics()
	graphics_requested.emit()


func _sync_graphics() -> void:
	_presets.select(_options.profile)
	_art_presets.select(_options.profile)
	_resolution.select(maxi(0, Options.RESOLUTION_HEIGHTS.find(_options.height)))
	_sync_number(_radius, _options.radius)
	_sync_number(_trees, _options.trees)
	_sync_number(_shrubs, _options.shrubs)
	_sync_number(_flowers, _options.flowers)
	_sync_number(_grass, _options.grass)
	_sync_number(_rocks, _options.rocks)
	_sync_number(_near, _options.near_detail)
	_sync_number(_far, _options.far_detail)
	_shadows.set_pressed_no_signal(_options.shadows)
	_contact_shadows.set_pressed_no_signal(_options.contact_shadows)
	_compare_shadows.set_pressed_no_signal(_options.compare_without_shadows)
	_shadow_distance.value = _options.shadow_distance
	_shadow_intensity.value = _options.shadow_intensity
	_shadow_softness.value = _options.shadow_softness
	_shadow_quality.select(_options.shadow_quality)
	_plants.set_pressed_no_signal(_options.vegetation)
	_secondary.set_pressed_no_signal(_options.secondary_vegetation)
	_lod.set_pressed_no_signal(_options.lod)


static func _sync_number(input: SpinBox, value: float) -> void:
	input.value = value
	# A hidden SpinBox can retain its old editor text until the first draw.
	input.get_line_edit().text = str(input.value)


func _apply_graphics() -> void:
	for input: SpinBox in [_radius, _rocks, _near, _far]:
		input.apply()
	_options.radius = int(_radius.value)
	_options.height = Options.RESOLUTION_HEIGHTS[_resolution.selected]
	_options.rocks = _rocks.value
	_options.near_detail = _near.value
	_options.far_detail = _far.value
	graphics_requested.emit()


func _apply_vegetation_densities() -> void:
	for input: SpinBox in [_trees, _shrubs, _flowers, _grass]:
		input.apply()
	_options.trees = _trees.value
	_options.shrubs = _shrubs.value
	_options.flowers = _flowers.value
	_options.grass = _grass.value
	graphics_requested.emit()


func update_world(settings: Settings, absolute: Vector2, altitude: float, version: int, flying: bool) -> void:
	climate_lab.player = absolute
	soil_lab.player = absolute
	resources_lab.player = absolute
	ecology_lab.player = absolute
	if Time.get_ticks_msec() < _next_update:
		return
	_player = absolute
	geography_lab.player = absolute
	_flora_lab.position_global = absolute
	var active: Array[Vector2i] = stream.active_keys()
	update_metrics(settings.world_seed, version, stream.last_build_ms,
			active.size() * Job.CELLS * Job.CELLS * 2, flying)
	var climate := stream.field.climate.sample(absolute.x, absolute.y,
			stream.field.height(absolute.x, absolute.y), 1.0)
	var biome_name: String = Climate.Atlas.NAMES[climate.biome] if climate.biome >= 0 else Climate.label(climate.desert)
	if climate.biome >= 0:
		_hud.text += "\n" + biome_name
	_state.text = "Preparando região…" if _generating else "%s  •  %s" % [
		biome_name, Options.PROFILE_NAMES[_options.profile]]
	_metrics.text += "\nMundo: %.1f, %.1f, %.1f m  •  Chunk %s\nTemperatura: %.0f%%  •  Umidade: %.0f%%\nFloresta / deserto: %.0f%% / %.0f%%\nChunks ativos / em fila: %d / %d\nInstâncias ativas: %d" % [
		absolute.x, altitude, absolute.y, str(stream.center), climate.temperature * 100.0,
		climate.humidity * 100.0, (1.0 - climate.desert) * 100.0, climate.desert * 100.0,
		active.size(), stream.pending_count(), stream.active_instances()]
	_metrics.text = _metrics.text.replace("Perfil Leve", Options.PROFILE_NAMES[_options.profile])
	_map.track(absolute, active)
	_hydrology.refresh(absolute, settings.world_seed)
	_report_aquatic(absolute)


func _refresh_map() -> void:
	if stream.field != null:
		_map.request(stream.field, _player, (_map_modes.selected + 1) as Palette.Overlay, _settings.amplitude)


func world_changed(absolute: Vector2) -> void:
	_player = absolute
	_flora_lab.position_global = absolute
	if _map.is_visible_in_tree():
		_refresh_map()
