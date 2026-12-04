extends SceneTree

const Demo = preload("res://scenes/world_demo.gd")
const SCENE = preload("res://scenes/world_demo.tscn")
const FloraBook = preload("res://procedural/flora/flora_catalog.gd")
const FloraSoil = preload("res://procedural/flora/soil_resources.gd")
const FloraState = preload("res://procedural/flora/flora_state.gd")
const Generator = preload("res://procedural/geometry/procedural_material_generator.gd")
const Options = preload("res://core/configuration/visual_settings.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const Job = preload("res://world/chunk_job.gd")
const CloudWeather = preload("res://procedural/sky/cloud_weather.gd")

var _demo: Demo
var _failures: int


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_demo = SCENE.instantiate()
	root.add_child(_demo)
	var start: Vector2i = _demo.stream.anchor
	_demo.travel_to(start, Vector2(32, 3.0))
	_demo.explorer.rotation.y = 0.0
	if not await _settle():
		return
	var tabs: TabContainer = _demo.laboratory.find_children("*", "TabContainer", true, false).front()
	_demo.laboratory._panel.show()
	await _check_resolution_vegetation(tabs)
	# Keep the rest of the smoke test on a small window during repeated teleports.
	tabs.current_tab = 1
	_demo.laboratory._radius.value = 2
	_demo.laboratory._radius.get_line_edit().text = "2"
	_press("Aplicar ajustes gráficos")
	tabs.current_tab = 0
	_demo.laboratory._panel.hide()
	check(_demo.stream.hydrology.cache.count() > 0 and _demo.stream.chunks.values().any(
			func(chunk: Node3D) -> bool: return chunk.get("water") != null), "chunks publicam água perto da floresta de referência")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await create_timer(0.4).timeout
	var before_time: int = _demo.world_time.minute
	var initial: Vector2 = _demo.global_flat()
	check(_demo.explorer.is_on_floor(), "explorador assentado")
	Input.action_press("forward")
	Input.action_press("run")
	await create_timer(1.3).timeout
	Input.action_release("run")
	check(not _demo.laboratory._panel.visible and _demo.world_time.minute > before_time,
			"relógio global avança durante a exploração com F1 fechado")
	Input.action_release("forward")
	check(_demo.global_flat().y < initial.y - 3.3 and _demo.stream.center != start, "corrida cruza a borda")
	check(_demo.stream.ready_to_walk(_demo.explorer.position), "colisão durante travessia")
	var clouds: MeshInstance3D = _demo.painted_sky.cloud_layer
	check(clouds != null, "camada de nuvens disponível")
	if clouds != null:
		var cloud_material: ShaderMaterial = clouds.material_override as ShaderMaterial
		var grain: Texture3D = cloud_material.get_shader_parameter(&"cloud_grain")
		check(grain != null and Vector3i(grain.get_width(), grain.get_height(), grain.get_depth()) == Vector3i(32, 32, 32),
				"textura procedural realmente tridimensional")
		check(clouds.mesh.get_aabb().size.y > 0.70 and clouds.mesh.surface_get_array_index_len(0) > 1000,
				"nuvens formam volumes com espessura em uma malha indexada")
		var low_start: Vector2 = cloud_material.get_shader_parameter(&"low_wind")
		var high_start: Vector2 = cloud_material.get_shader_parameter(&"high_wind")
		await create_timer(0.15).timeout
		var low_end: Vector2 = cloud_material.get_shader_parameter(&"low_wind")
		var high_end: Vector2 = cloud_material.get_shader_parameter(&"high_wind")
		check(low_end.x > low_start.x and high_end.x - high_start.x > (low_end.x - low_start.x)
				and clouds.global_transform.is_equal_approx(Transform3D.IDENTITY),
				"duas camadas são advectadas sem girar a malha")
		_check_cloud_observer(clouds, cloud_material)
	await create_timer(0.22).timeout
	var y: float = _demo.explorer.position.y
	Input.action_press("jump")
	await create_timer(0.14).timeout
	Input.action_release("jump")
	check(_demo.explorer.position.y > y + 0.27, "salto com entrada real do controlador")
	var key := InputEventKey.new()
	key.keycode = KEY_F1
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "F1 abre laboratório")
	tabs.current_tab = 2
	_press("Deserto")
	if not await _settle():
		return
	var absolute: Vector2 = _demo.global_flat()
	check(_demo.stream.field.climate.desert_weight(absolute.x, absolute.y) > 0.8, "teleporte para deserto")
	tabs.current_tab = 3
	_press("Centralizar e atualizar")
	var map: Control = _demo.laboratory.find_children("*", "Control", true, false).filter(
			func(node: Node) -> bool: return node.get_script() == preload("res://debug/inspection_map.gd")).front()
	var map_deadline: int = Time.get_ticks_msec() + 3000
	while map.is_processing() and Time.get_ticks_msec() < map_deadline:
		await process_frame
	check(map.is_visible_in_tree() and not map.is_processing() and map.get("_texture") != null, "mapa sob demanda")
	tabs.current_tab = 4
	for node: Node in tabs.get_tab_control(4).find_children("*", "CheckBox", true, false):
		var toggle := node as CheckBox
		toggle.button_pressed = false
	check(not _demo.stream.options.secondary_vegetation and not _demo.stream.options.lod, "controles independentes da vegetação")
	var inputs: Array[Node] = tabs.get_tab_control(4).find_children("*", "SpinBox", true, false)
	check(inputs.size() == 6, "campos da composição vegetal")
	if inputs.size() == 6:
		var scale: SpinBox = inputs[4]
		var grouping: SpinBox = inputs[5]
		scale.get_line_edit().text = "0.25"
		grouping.get_line_edit().text = "0.90"
		var before: Vector2 = _demo.global_flat()
		var old_seed: int = _demo.settings.world_seed
		_press("Regenerar composição vegetal")
		if not await _settle():
			return
		check(is_equal_approx(_demo.settings.tree_scale_variation, 0.25) and
				is_equal_approx(_demo.settings.plant_clustering, 0.90), "campos de composição aplicados")
		check(before.distance_to(_demo.global_flat()) < 0.1 and _demo.settings.world_seed == old_seed,
				"regeneração vegetal mantém posição lógica e seed")
	tabs.current_tab = 5
	var fog: CheckBox = tabs.get_tab_control(5).find_children("*", "CheckBox", true, false).front()
	var chunk_key: Vector2i = _demo.stream.center
	var mesh_before: Mesh = _demo.stream.chunks[chunk_key].terrain.mesh
	fog.button_pressed = false
	var viewport_environment: WorldEnvironment = _demo.get_node("Environment")
	check(not viewport_environment.environment.fog_enabled and _demo.stream.chunks.has(chunk_key)
			and _demo.stream.chunks[chunk_key].terrain.mesh == mesh_before,
			"profundidade muda sem reconstruir a malha")
	var art_fields: Array[Node] = tabs.get_tab_control(5).find_children("*", "SpinBox", true, false)
	check(art_fields.size() == 7, "campos de arte")
	if art_fields.size() == 7:
		var saturation: SpinBox = art_fields[0]
		saturation.get_line_edit().text = "0.00"
		var saved_location: Vector2 = _demo.global_flat()
		_press("Aplicar direção de arte")
		if not await _settle():
			return
		check(is_zero_approx(_demo.stream.art.saturation) and saved_location.distance_to(_demo.global_flat()) < 0.1,
				"paleta é reaplicada no local atual")
		_press("Restaurar direção de arte")
		if not await _settle():
			return
		check(_demo.stream.art.depth_enabled and _demo.stream.art.saturation > 1.0, "restauração da direção de arte")
	tabs.current_tab = 6
	var shadow_buttons: Array[Node] = tabs.get_tab_control(6).find_children("*", "CheckBox", true, false)
	check(shadow_buttons.size() == 3, "controles de sombra presentes")
	if shadow_buttons.size() == 3:
		var sun: DirectionalLight3D = _demo.get_node("Sun")
		var directional: CheckBox = shadow_buttons[0]
		var comparison: CheckBox = shadow_buttons[2]
		directional.button_pressed = false
		check(not sun.shadow_enabled and _demo.stream.options.visible_contacts(), "contato independente do sol")
		directional.button_pressed = true
		comparison.button_pressed = true
		check(not sun.shadow_enabled and not _demo.stream.options.visible_contacts(), "comparação desliga as camadas")
		comparison.button_pressed = false
		check(sun.shadow_enabled and _demo.stream.options.visible_contacts(), "comparação restaura as camadas")
	tabs.current_tab = 7
	var paint_button: CheckBox = tabs.get_tab_control(7).find_children("*", "CheckBox", true, false).front()
	var painter_chunk: Vector2i = _demo.stream.center
	var original_mesh: Mesh = _demo.stream.chunks[painter_chunk].terrain.mesh
	var position_before: Transform3D = _demo.explorer.camera.global_transform
	paint_button.button_pressed = false
	check(_demo.stream.chunks[painter_chunk].terrain.material_override is StandardMaterial3D,
			"comparação seleciona o material original")
	paint_button.button_pressed = true
	check(_demo.stream.chunks[painter_chunk].terrain.material_override is ShaderMaterial
			and _demo.stream.chunks[painter_chunk].terrain.mesh == original_mesh,
			"comparação restaura a pintura e reutiliza a malha")
	check(_demo.explorer.camera.global_transform == position_before and _demo.stream.options.dynamic_shadows(),
			"comparação preserva câmera e sombras")
	_demo.laboratory.hide_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var materials_key := InputEventKey.new()
	materials_key.keycode = KEY_F3
	materials_key.pressed = true
	Input.parse_input_event(materials_key)
	await process_frame
	check(tabs.is_visible_in_tree() and tabs.current_tab == 8 and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,
			"F3 abre a galeria e libera o mouse")
	tabs.current_tab = 1
	_press("Materiais (F3)")
	check(tabs.current_tab == 8, "botão abre a galeria sem rolar as abas")
	var library_ready: bool = _demo.stream.painter.bank.ready
	check(library_ready and _demo.stream.painter.bank.colors.get_layers() == Generator.NAMES.size(), "galeria com todos os materiais")
	if library_ready:
		var gallery: Control = tabs.get_tab_control(8)
		var map_picker: OptionButton = gallery.find_child("Mapa", true, false)
		var tile: TextureRect = gallery.find_child("MapaProcedural", true, false)
		check(tile.texture != null, "galeria exibe a textura de cor")
		var material_picker: OptionButton = gallery.find_child("Material", true, false)
		var form_picker: OptionButton = gallery.find_child("Forma", true, false)
		for kind: int in [Generator.Kind.LEAF_LITTER, Generator.Kind.DESERT_GRAVEL]:
			material_picker.select(kind)
			material_picker.item_selected.emit(kind)
			check(tile.texture == _demo.stream.painter.bank.preview(kind) and form_picker.selected == 1,
					"galeria exibe a textura e a placa do substrato")
		material_picker.select(Generator.Kind.GRASS)
		material_picker.item_selected.emit(Generator.Kind.GRASS)
		map_picker.select(1)
		map_picker.item_selected.emit(1)
		await RenderingServer.frame_post_draw
		var expected_height: ImageTexture = _demo.stream.painter.bank.preview(0, 1)
		check(tile.texture == expected_height, "galeria exibe o mapa de altura")
		var generate: Button = gallery.find_child("RegenerarPrevia", true, false)
		var publish: Button = gallery.find_child("AplicarMaterial", true, false)
		generate.pressed.emit()
		var deadline: int = Time.get_ticks_msec() + 9000
		while publish.disabled and Time.get_ticks_msec() < deadline:
			await process_frame
		check(not publish.disabled, "rascunho procedural disponível")
		if not publish.disabled:
			publish.pressed.emit()
			check(_demo.stream.chunks[painter_chunk].terrain.mesh == original_mesh,
					"aplicar material mantém a malha")
	_press("Hidrologia")
	await create_timer(0.35).timeout
	check(tabs.get_tab_control(tabs.current_tab).name == "Hidrologia", "laboratório abre hidrologia")
	var hydro_panel: Control = tabs.get_tab_control(tabs.current_tab)
	for node: Node in hydro_panel.find_children("*", "CheckBox", true, false):
		var flag := node as CheckBox
		if flag.text == "Exibir água":
			flag.button_pressed = false
			check(not _demo.stream.hydrology.visible, "laboratório desliga água")
			flag.button_pressed = true
	_press("Flora")
	var deadline_flora: int = Time.get_ticks_msec() + 8000
	var flora = _demo.laboratory._flora_lab
	while flora._plot == null and Time.get_ticks_msec() < deadline_flora:
		await process_frame
	check(tabs.get_tab_control(tabs.current_tab).name == "Flora" and flora._plot != null, "laboratório amostra a flora")
	if flora._plot != null:
		check(flora._species.item_count == 200 and flora._plot.cells.size() == 9, "catálogo e área experimental")
		check(flora._catalog == _demo.ecology.population.catalog and flora._genera.item_count > 20,
				"laboratório compartilha o catálogo global e lista gêneros")
		var genome_map = flora._geography_map
		genome_map.show()
		var map_limit: int = Time.get_ticks_msec() + 5000
		while genome_map._picture.texture == null and Time.get_ticks_msec() < map_limit:
			await process_frame
		check(genome_map._picture.texture != null and "potencial" in genome_map._legend.text,
				"mapa publica habitat potencial sob demanda")
		genome_map._mode.select(1)
		genome_map._mode.item_selected.emit(1)
		map_limit = Time.get_ticks_msec() + 5000
		while genome_map._picture.texture == null and Time.get_ticks_msec() < map_limit:
			await process_frame
		check(genome_map._picture.texture != null and "residentes" in genome_map._legend.text,
				"mapa distingue população simulada e habitat potencial")
		genome_map.hide()
		var plot_chunk := Vector2i((FloraSoil.center(flora._center) / Job.SIZE).floor())
		var base_plants: int = _flora_buffer_signature(plot_chunk, false)
		var base_rocks: int = _flora_buffer_signature(plot_chunk, true)
		var gallery = flora._gallery
		gallery.show()
		var deadline_gallery: int = Time.get_ticks_msec() + 8000
		while gallery._waiting and Time.get_ticks_msec() < deadline_gallery:
			await process_frame
		check(gallery._right.mesh != null and gallery._sample.texture != null, "galeria rende a anatomia e a textura")
		var adult_mesh: Mesh = gallery._right.mesh
		gallery._age.value = 0.0
		check(gallery._right.mesh != adult_mesh, "idade muda geometria")
		gallery._age.value = 0.34
		gallery._mode.select(2)
		gallery._mode.item_selected.emit(2)
		check(gallery._left.mesh != gallery._right.mesh, "comparação entre receita anterior e atual")
		gallery._mode.select(4)
		gallery._mode.item_selected.emit(4)
		check(gallery._left.mesh == gallery._right.mesh and gallery._left.scale.y > gallery._right.scale.y,
				"ecótipos comparam porte e reutilizam a anatomia")
		if OS.get_cmdline_user_args().has("--capture-genome"):
			var texture_limit: int = Time.get_ticks_msec() + 5000
			while gallery._waiting and Time.get_ticks_msec() < texture_limit:
				await process_frame
			await RenderingServer.frame_post_draw
			check(gallery._viewport.get_texture().get_image().save_png(
					ProjectSettings.globalize_path("res://docs/screenshots/genoma_ecotipos.png")) == OK,
					"captura comparação genética")
		gallery._mode.select(2)
		gallery._mode.item_selected.emit(2)
		if OS.get_cmdline_user_args().has("--capture-flora"):
			while gallery._waiting and Time.get_ticks_msec() < deadline_gallery:
				await process_frame
			await RenderingServer.frame_post_draw
			gallery._viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/flora_2_comparativo.png"))
			await _capture_botanical_families(gallery, flora._catalog)
			flora._inspect()
		gallery.hide()
		_press("+1 dia")
		check("avançando até o dia 1" in flora._clock_status.text, "relógio indica o alvo ao clicar")
		await process_frame
		await process_frame
		check(flora._plot.day == 1, "relógio do experimento avança um dia")
		check("Dia 1" in flora._clock_status.text and "Desde o dia 0" in flora._clock_status.text
				and "plantas esperadas" in flora._clock_status.text, "avanço mostra efeitos junto aos botões")
		var initial_metrics: Vector3 = flora._clock_metrics
		_press("+1 mês")
		var deadline_month: int = Time.get_ticks_msec() + 3000
		while flora._plot.day < 31 and Time.get_ticks_msec() < deadline_month:
			await process_frame
		check(flora._plot.day == 31 and flora._clock_metrics != initial_metrics
				and "Desde o dia 1" in flora._clock_status.text, "mês recalcula os indicadores da amostra")
		await _wait_flora_preview(plot_chunk)
		var month_plants: int = _flora_buffer_signature(plot_chunk, false)
		check(_demo.stream.flora_preview_day == 31 and base_plants != month_plants,
				"o avanço muda a vegetação renderizada")
		check(_flora_buffer_signature(plot_chunk, true) == base_rocks, "a projeção ecológica preserva as rochas")
		var saved: Dictionary = FloraState.snapshot(flora._plot, flora._center)
		saved.day = 6636
		for row: Array in saved.cells:
			row[5] = []
		flora._restore_plot(saved)
		await _wait_flora_preview(plot_chunk)
		check(_demo.stream.flora_preview_day == 6636 and _flora_buffer_signature(plot_chunk, false) != month_plants,
				"carregar outra população muda os lotes visíveis")
		_press("Amostrar área atual / restaurar")
		check(flora._clock_buttons[0].disabled and "Aguardando a amostra" in flora._clock_status.text,
				"espera da amostra é visível junto ao relógio")
		await process_frame
		await process_frame
		check(flora._plot.day == 0 and not flora._clock_buttons[0].disabled, "restaurar reinicia o relógio")
		await _wait_flora_preview(plot_chunk)
		check(_flora_buffer_signature(plot_chunk, false) == base_plants, "restaurar recupera a vegetação original")
		var absent: int = -1
		var nearby: int = -1
		for index: int in range(flora._species.item_count):
			flora._species.select(index)
			var plant = flora._catalog.species[flora._species.get_selected_id()]
			var target: Vector2 = flora._population_target()
			if nearby < 0 and target.is_finite():
				nearby = index
			if absent < 0 and not target.is_finite() and plant.biome == 0 and plant.functional_type == plant.Type.TREE:
				absent = index
		check(nearby >= 0 and absent >= 0, "espécie presente e espécie ausente na amostra")
		if nearby >= 0:
			flora._species.select(nearby)
			flora._species.item_selected.emit(nearby)
			var target: Vector2 = flora._population_target()
			var plant = flora._catalog.species[flora._species.get_selected_id()]
			_press("Ir até a espécie selecionada")
			check(_demo._flora_point.is_equal_approx(target) and _demo._flora_specimen.get_meta("species_id") == plant.id,
					"viagem local destaca a espécie escolhida")
			_press("Flora")
			_demo.laboratory._panel.show()
		if absent >= 0:
			flora._species.select(absent)
			flora._species.item_selected.emit(absent)
			var plant = flora._catalog.species[flora._species.get_selected_id()]
			check(not flora._travel.disabled, "espécie ausente permite busca")
			_press("Ir até a espécie selecionada")
			var deadline_search: int = Time.get_ticks_msec() + 16000
			while flora._search != null and Time.get_ticks_msec() < deadline_search:
				await process_frame
			var specimen: MeshInstance3D = _demo._flora_specimen
			var cell := Vector2i((_demo._flora_point / FloraSoil.CELL_METERS).floor())
			check(specimen != null and specimen.get_meta("species_id") == plant.id
					and not flora._plot.cells.has(cell)
					and specimen.get_child_count() == 4 and _demo.global_flat().distance_to(_demo._flora_point) < 25.0,
					"busca regional visita e seleciona o exemplar da espécie ausente")
			if specimen != null and specimen.get_meta("species_id") == plant.id:
				if not await _settle():
					return
				check(specimen.visible and specimen.mesh.get_surface_count() == 1, "exemplar pode ser observado no destino")
				if OS.get_cmdline_user_args().has("--capture-flora"):
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/screenshots/flora_2_mundo.png"))
	tabs.current_tab = 1
	var profile: OptionButton = _demo.laboratory._presets
	profile.select(Options.Profile.ULTRA)
	profile.item_selected.emit(Options.Profile.ULTRA)
	await process_frame
	check(_demo.stream.radius == Options.DEFAULT_RADIUS and _demo.stream.options.profile == Options.Profile.ULTRA, "troca de perfil")
	check(not _demo.stream.painter.ground.get_shader_parameter(&"detailed_brush"), "Ultra Leve evita amostrar o grão")
	var low_resolution: Texture2DArray = _demo.stream.painter.ground.get_shader_parameter(&"material_colors")
	check(low_resolution != null and low_resolution.get_width() == 128, "Ultra Leve usa materiais de 128")
	profile.select(Options.Profile.BALANCED)
	profile.item_selected.emit(Options.Profile.BALANCED)
	var resolution: OptionButton = _demo.laboratory._resolution
	resolution.select(3)
	_press("Aplicar ajustes gráficos")
	await RenderingServer.frame_post_draw
	check(root.content_scale_size == Vector2i(1920, 1080) and _demo.stream.options.shadows, "1080p e sombras do perfil")
	var time_lab = _demo.laboratory.time_lab
	tabs.current_tab = tabs.get_tab_count() - 1
	var previous_minute: int = _demo.world_time.minute
	_press("+1 hora")
	check(time_lab._confirmation.visible and _demo.world_time.minute == previous_minute, "avanço global pede confirmação")
	time_lab._confirmation.confirmed.emit()
	time_lab._confirmation.hide()
	check(_demo.world_time.minute == previous_minute + 60, "avanço confirmado atualiza o mundo")
	var geography = _demo.laboratory.geography_lab
	_demo.laboratory._panel.show()
	tabs.current_tab = tabs.get_tab_idx_from_control(geography.get_parent().get_parent().get_parent())
	var limit: int = Time.get_ticks_msec() + 12000
	while geography._atlas == null and Time.get_ticks_msec() < limit:
		await process_frame
	check(geography._atlas != null and geography._textures.size() == 8, "mapa mundial procedural publicado")
	var visible_minute: int = _demo.world_time.minute
	_demo.world_time.speed = 12.0
	await create_timer(0.32).timeout
	_demo.world_time.speed = 1.0
	check(_demo.world_time.minute > visible_minute, "o relógio avança com o laboratório aberto")
	await _check_minimap()
	_check_soil_laboratories()
	await _check_travel_map()
	var climate_lab: Demo.ClimateLab = _demo.laboratory.climate_lab
	_demo.laboratory._panel.show()
	tabs.current_tab = tabs.get_tab_idx_from_control(climate_lab.get_parent().get_parent().get_parent())
	await process_frame
	await process_frame
	check(climate_lab._map.texture != null and climate_lab.grid == _demo.climate_grid, "F1 Clima usa a grade do mundo")
	_demo.world_time.paused = true
	var saved_minute: int = _demo.world_time.minute
	var saved_weather: float = _demo.local_weather.rain
	var storm: Demo.ClimateLab.Scenario = Demo.ClimateLab.Scenario.HEAVY_RAIN
	climate_lab._scenario.select(storm)
	climate_lab._scenario.item_selected.emit(storm)
	climate_lab._preview.pressed.emit()
	_demo._project_weather()
	check(_demo._rain.visible and _demo._preview_weather.rain == 3.0, "prévia de chuva aparece no cenário")
	check(_demo.world_time.minute == saved_minute and _demo.local_weather.rain == saved_weather,
			"prévia mantém o relógio e o clima usados pela simulação")
	climate_lab._reset_experiment()
	_demo._project_weather()
	check(_demo._preview_weather == null and _demo._rain.visible == (saved_weather >= Demo.Atmosphere.Weather.VISIBLE_RAIN),
			"restaurar volta a renderizar o clima natural")
	_check_climate_destinations(climate_lab)
	_check_regional_rain_on_travel(climate_lab)
	var instances_before: int = _demo.stream.active_instances()
	var weather: Demo.Atmosphere.Weather = _demo.local_weather
	weather.moisture = 0.60
	weather.annual = 0.10
	_demo._project_weather(true)
	var spring: Vector3 = _demo.stream.painter.solid.get_shader_parameter(&"seasonal_canopy")
	weather.annual = 0.61
	_demo._project_weather(true)
	var autumn: Vector3 = _demo.stream.painter.solid.get_shader_parameter(&"seasonal_canopy")
	check(autumn.x > spring.x and autumn.y < spring.y and _demo.stream.active_instances() == instances_before,
			"a paleta de outono muda no mundo sem recriar instâncias")
	var performance: Demo.Laboratory.PerformanceLab = _demo.laboratory.performance_lab
	var clock_before: int = _demo.world_time.minute
	performance._check_water()
	performance._check_integration()
	check(performance._checks["balanço de água"].passed and performance._checks["integração da sessão"].passed
			and _demo.world_time.minute == clock_before, "diagnóstico do laboratório valida a sessão sem alterá-la")
	print("Teste gráfico: %d falhas." % _failures)
	quit(1 if _failures > 0 else 0)


func _check_soil_laboratories() -> void:
	var ecology: Demo.Ecology = _demo.ecology
	var key: Vector2i = ecology.center
	var cell: Demo.Ecology.Population.Cell = ecology.population.cells.get(key)
	if cell == null or cell.soil.bucket == null:
		check(false, "solo ativo na célula corrente")
		return
	var snapshot: Array = Demo.Ecology.State.cell_row(key, cell)
	var lab: Demo.Laboratory.ResourceLab = _demo.laboratory.soil_lab
	lab.player = Demo.Ecology.Soil.center(key)
	lab._draw_local_map()
	lab._copy_experiment()
	lab._advance_experiment()
	check(lab._map.texture != null and lab._plot != null and lab._plot.day == cell.last_day + 7,
			"mapa regional e ensaio de solo")
	var food: Demo.Laboratory.ResourceLab = _demo.laboratory.resources_lab
	food.player = lab.player
	food._copy_experiment()
	food._advance_experiment()
	check(food._plot != null and food._plot.day == cell.last_day + 7
			and snapshot == Demo.Ecology.State.cell_row(key, cell), "ensaios de recursos isolados da sessão")
	var integration: Demo.Laboratory.EcologyLab = _demo.laboratory.ecology_lab
	integration.player = lab.player
	integration._next_sample = 0
	integration._process(0.0)
	check("Histórico observado" in integration._history.text and "biomassa" in integration._details.text
			and snapshot == Demo.Ecology.State.cell_row(key, cell), "painel integrado lê a célula sem alterá-la")


func _check_climate_destinations(lab: Demo.ClimateLab) -> void:
	var start: Vector2 = _demo.global_flat()
	var climate: Demo.Atmosphere = _demo.climate_grid
	var minute: int = mini(_demo.world_time.minute, climate.minute + 59)
	var destinations: Dictionary[int, Vector2] = {}
	for index: int in range(climate.dimensions.x * climate.dimensions.y):
		var point: Vector2 = climate.center(index)
		var data: Demo.Atmosphere.Weather = climate.sample(point, minute)
		for scenario: int in range(1, Demo.ClimateLab.SCENARIOS.size()):
			if not Demo.ClimateLab.matches_scenario(data, scenario):
				continue
			if not destinations.has(scenario) or start.distance_squared_to(point) < start.distance_squared_to(destinations[scenario]):
				destinations[scenario] = point
	var found: bool = false
	var confirmed_unavailable: bool = false
	for scenario: int in range(1, Demo.ClimateLab.SCENARIOS.size()):
		if not destinations.has(scenario):
			lab._scenario.select(scenario)
			lab._travel_event.pressed.emit()
			confirmed_unavailable = lab._status.text.begins_with("Nenhuma região") and _demo.global_flat() == start
			break
	for scenario: int in destinations:
		lab._scenario.select(scenario)
		lab._travel_event.pressed.emit()
		found = _demo.global_flat().is_equal_approx(destinations[scenario]) and lab._map.selection == destinations[scenario]
		break
	check(found, "atalho climático viaja para a região correspondente mais próxima")
	check(confirmed_unavailable, "evento ausente mantém a posição e apresenta mensagem")
	var marked: Vector2 = climate.center(0)
	lab._map.selection = marked
	lab._map.picked.emit(marked)
	lab._travel_on_map.pressed.emit()
	check(_demo.global_flat().is_equal_approx(marked), "botão do mapa climático viaja ao ponto marcado")


func _check_regional_rain_on_travel(lab: Demo.ClimateLab) -> void:
	var climate: Demo.Atmosphere = _demo.climate_grid
	var instant: int = maxi(climate.minute, 1080)
	while climate.minute < instant:
		climate.advance(instant, 5000)
	_demo.world_time.advance(instant - _demo.world_time.minute)
	var wet := Vector2.INF
	var dry := Vector2.INF
	for index: int in range(climate.dimensions.x * climate.dimensions.y):
		var point: Vector2 = climate.center(index)
		var data: Demo.Atmosphere.Weather = climate.sample(point, instant)
		if data.has_visible_rain():
			wet = point
		else:
			dry = point
		if wet.is_finite() and dry.is_finite():
			break
	check(wet.is_finite() and dry.is_finite(), "grade de referência contém destinos secos e chuvosos")
	if not wet.is_finite() or not dry.is_finite():
		return
	_demo._travel_from_map(wet)
	check(_demo._rain.visible and _demo.local_weather.has_visible_rain(), "teleporte aplica a chuva natural do destino na hora")
	lab._scenario.select(Demo.ClimateLab.Scenario.HEAVY_RAIN)
	lab._preview.pressed.emit()
	_demo._project_weather()
	check(_demo._preview_weather != null, "prévia ativa antes de viajar pelo mapa mundial")
	_demo._travel_from_map(dry)
	check(not _demo._rain.visible and _demo._preview_weather == null and _demo._cloud_cover == _demo.local_weather.cloud,
			"teleporte para região seca encerra a prévia e remove chuva e nebulosidade antigas")


func _check_minimap() -> void:
	var minimap: Demo.MiniMap = _demo._minimap
	var deadline: int = Time.get_ticks_msec() + 9000
	while minimap._tiles.size() < minimap._wanted.size() and Time.get_ticks_msec() < deadline:
		await process_frame
	check(minimap.visible and not minimap._wanted.is_empty() and minimap._tiles.size() >= minimap._wanted.size(),
			"minimapa carrega o relevo da vizinhança sob demanda")
	check(minimap._player.is_equal_approx(_demo.global_flat()) and Demo.MiniMap.SPAN == 1000.0,
			"minimapa de 1 km acompanha a posição global")
	check(minimap._clock == _demo.world_time and minimap._clock.time_label().length() == 5,
			"horário do minimapa usa o relógio global")


func _check_travel_map() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_M
	key.pressed = true
	root.push_input(key, true)
	var overlay: Demo.TravelMap = _demo._travel_map
	check(overlay.visible and not _demo._minimap.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,
			"M abre o mapa com o cursor livre e oculta o minimapa")
	var deadline: int = Time.get_ticks_msec() + 7000
	while overlay._map.texture == null and Time.get_ticks_msec() < deadline:
		await process_frame
	if overlay._map.texture == null:
		check(false, "mapa rápido publica a textura")
		return
	check(overlay._map.player.is_equal_approx(_demo.global_flat()), "mapa rápido marca a posição global")
	var north: Vector2 = overlay._map._project(Vector2(0.0, -1000.0))
	var east: Vector2 = overlay._map._project(Vector2(1000.0, 0.0))
	var center: Vector2 = overlay._map._project(Vector2.ZERO)
	check(overlay._map.show_compass and north.y < center.y and east.x > center.x,
			"mapa mundial usa norte −Z e leste +X como o minimapa")
	root.push_input(key, true)
	check(not overlay.visible and _demo._minimap.visible, "M fecha o mapa rápido e restaura o minimapa")
	root.push_input(key, true)
	check(overlay._map.texture != null, "reabrir reaproveita o mapa")
	var destination := Vector2(4200.0, -3100.0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = overlay._map.get_global_transform_with_canvas() * overlay._map._project(destination)
	root.push_input(click, true)
	check(not overlay.visible and _demo.global_flat().distance_to(destination) < 1.0,
			"clicar no mapa teleporta para a coordenada selecionada")
	await process_frame
	await process_frame
	check(_demo._minimap._player.distance_to(destination) < 1.0, "minimapa muda de região após teleporte")


func _capture_botanical_families(gallery: Control, book: FloraBook) -> void:
	var tile := Vector2i(gallery._viewport.size)
	var sheet := Image.create_empty(tile.x * 2, tile.y * 5, false, Image.FORMAT_RGB8)
	for family: int in range(FloraBook.FAMILIES.size()):
		for plant in book.species:
			if plant.functional_type != family:
				continue
			gallery.select_plant(plant, _demo.stream.art)
			var deadline: int = Time.get_ticks_msec() + 2800
			while gallery._waiting and Time.get_ticks_msec() < deadline:
				await process_frame
			await RenderingServer.frame_post_draw
			var image: Image = gallery._viewport.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(image, Rect2i(Vector2i.ZERO, tile), Vector2i(family % 2, floori(family / 2.0)) * tile)
			break
	sheet.save_png(ProjectSettings.globalize_path("res://docs/screenshots/flora_2_familias.png"))


func _check_cloud_observer(clouds: MeshInstance3D, material: ShaderMaterial) -> void:
	var sky = _demo.painted_sky
	var camera: Camera3D = _demo.explorer.camera
	var camera_pose: Transform3D = camera.global_transform
	var visible_mesh: Mesh = clouds.mesh
	var wind: Vector2 = material.get_shader_parameter(&"low_wind")
	var anchor: Vector2i = _demo.stream.anchor
	camera.rotate_object_local(Vector3.RIGHT, 0.8)
	camera.global_position += Vector3(60.0, 17.0, -29.0)
	sky.follow(camera, 0.0, anchor)
	check(clouds.global_transform.is_equal_approx(Transform3D.IDENTITY) and clouds.mesh == visible_mesh
			and material.get_shader_parameter(&"low_wind") == wind and sky.global_position == camera.global_position,
			"mover e inclinar a câmera não altera transformações, seed ou vento das nuvens")
	var shift := Vector2i(16, -16)
	camera.global_position -= Vector3(shift.x, 0.0, shift.y) * Job.SIZE
	sky.follow(camera, 0.0, anchor + shift)
	var phase: Vector2 = material.get_shader_parameter(&"world_origin")
	var logical: Vector2 = phase + Vector2(camera.global_position.x, camera.global_position.z)
	var expected: Vector2 = Vector2(anchor) * Job.SIZE + Vector2(camera_pose.origin.x + 60.0, camera_pose.origin.z - 29.0)
	check(is_equal_approx(fposmod(logical.x, CloudWeather.PERIOD), fposmod(expected.x, CloudWeather.PERIOD))
			and is_equal_approx(fposmod(logical.y, CloudWeather.PERIOD), fposmod(expected.y, CloudWeather.PERIOD)),
			"rebase conserva as coordenadas das nuvens relativas à câmera")
	camera.global_transform = camera_pose
	sky.follow(camera, 0.0, anchor)


func _wait_flora_preview(key: Vector2i) -> void:
	var deadline: int = Time.get_ticks_msec() + 3500
	while _demo.stream._flora_preview_targets.has(key) and Time.get_ticks_msec() < deadline:
		var nature = _demo.stream.chunks[key].nature
		if (nature._preview_revision == _demo.stream._flora_preview_revision
				and nature._preview_cursor == nature._preview_batches.size()):
			return
		await process_frame


func _flora_buffer_signature(key: Vector2i, rocks: bool) -> int:
	var data: Array[int] = []
	for batch: int in _demo.stream.chunks[key].nature.batches:
		if Scatter.is_rock(Scatter.kind_of(batch)) != rocks:
			continue
		var mesh: MultiMesh = _demo.stream.chunks[key].nature.batches[batch].multimesh
		data.append(hash([batch, mesh.visible_instance_count, mesh.buffer]))
	return hash(data)


func _check_resolution_vegetation(tabs: TabContainer) -> void:
	tabs.current_tab = 1
	var lab = _demo.laboratory
	var options: Options = _demo.stream.options
	var initial_densities := Vector4(options.trees, options.shrubs, options.flowers, options.grass)
	var initial_rocks: float = options.rocks
	var initial_distances := Vector3(options.radius, options.near_detail, options.far_detail)
	var initial: Vector2i = _plant_instances()
	check(initial.x > 0 and initial.y > 0, "floresta tem árvores e flores antes de trocar a resolução")
	var all_instances: int = _demo.stream.active_instances()
	for preset: Options.Profile in [Options.Profile.ULTRA, Options.Profile.BALANCED, Options.Profile.HIGH, Options.Profile.LIGHT]:
		lab._presets.item_selected.emit(preset)
		await RenderingServer.frame_post_draw
		var height: int = Options.RESOLUTION_HEIGHTS[preset]
		check(root.content_scale_size.y == height and options.radius == Options.DEFAULT_RADIUS,
				"cada perfil aplica resolução própria com o mesmo raio")
		check(options.trees == 1.0 and options.flowers == 1.0 and options.grass == 1.0
				and options.shrubs == 1.0 and options.rocks == 1.0
				and _demo.stream.active_instances() == all_instances and _plant_instances() == initial,
				"os quatro perfis mantêm a abundância e as instâncias na mesma posição")
	for selection: int in [0, 2, 3, 1]:
		lab._resolution.select(selection)
		_press("Aplicar ajustes gráficos")
		await RenderingServer.frame_post_draw
		var height: int = Options.RESOLUTION_HEIGHTS[selection]
		check(root.content_scale_size == Vector2i(roundi(height * 16.0 / 9.0), height), "resolução interna aplicada")
		var densities := Vector4(options.trees, options.shrubs, options.flowers, options.grass)
		check(densities.is_equal_approx(initial_densities) and is_equal_approx(options.rocks, initial_rocks)
				and options.vegetation and options.secondary_vegetation and options.lod,
				"resolução preserva as opções de vegetação")
		check(Vector3(options.radius, options.near_detail, options.far_detail) == initial_distances,
				"resolução preserva raio e distâncias de LOD")
		check(_plant_instances() == initial, "resolução preserva instâncias de árvores e flores")
	tabs.current_tab = 4
	await RenderingServer.frame_post_draw
	lab._flowers.get_line_edit().text = "0.20"
	_press("Aplicar densidades")
	check(is_equal_approx(options.flowers, 0.20) and options.height == 720, "aba Vegetação aplica a própria densidade")
	lab._flowers.get_line_edit().text = str(initial_densities.z)
	_press("Aplicar densidades")


func _plant_instances() -> Vector2i:
	var count := Vector2i.ZERO
	for key: Vector2i in _demo.stream.active_keys():
		var chunk = _demo.stream.chunks[key]
		for batch: int in chunk.nature.batches:
			var node: MultiMeshInstance3D = chunk.nature.batches[batch]
			if not node.visible:
				continue
			match Scatter.kind_of(batch):
				Scatter.Kind.TREE: count.x += node.multimesh.visible_instance_count
				Scatter.Kind.FLOWER: count.y += node.multimesh.visible_instance_count
	return count


func _press(label: String) -> void:
	for node: Node in _demo.laboratory.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == label:
			button.pressed.emit()
			return
	check(false, "botão " + label)


func _settle() -> bool:
	var progress: int = Time.get_ticks_msec()
	var deadline: int = progress + 90000
	var published: int = _demo.stream.completed
	while _demo.waiting or _demo.stream.busy():
		await process_frame
		var now: int = Time.get_ticks_msec()
		if _demo.stream.completed != published:
			published = _demo.stream.completed
			progress = now
		if now > deadline or now - progress > 10000:
			printerr("Tempo limite na preparação da região %s: %d FPS, %d chunks, %d na fila, pronto=%s." % [
				_demo.stream.center, Engine.get_frames_per_second(), _demo.stream.chunks.size(),
				_demo.stream.pending_count(), not _demo.waiting])
			quit(1)
			return false
	return true


func check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		printerr(description)
