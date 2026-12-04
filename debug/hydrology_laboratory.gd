extends VBoxContainer

const Balance = preload("res://procedural/hydrology/water_balance.gd")
const Manager = preload("res://procedural/hydrology/hydrology_manager.gd")
const Region = preload("res://procedural/hydrology/hydro_region.gd")
const Watersheds = preload("res://procedural/hydrology/watershed_generator.gd")
const Rivers = preload("res://procedural/hydrology/river_network.gd")
const Riverbed = preload("res://procedural/hydrology/riverbed_carving.gd")
const Depressions = preload("res://procedural/hydrology/depression_lakes.gd")

signal travel_requested(point: Vector2)

var hydrology: Manager
var _stats := Label.new()
var _map := TextureRect.new()
var _map_modes := OptionButton.new()
var _notice := Label.new()
var _last_region: Region
var _last_mode: int = -1
var _point: Vector2
var _seed: int
var _search: Array[Vector2i] = []
var _wanted: int


func _ready() -> void:
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_stats)
	_map_modes.add_item("Bacias e acumulação")
	_map_modes.add_item("Direção de fluxo")
	add_child(_map_modes)
	_map_modes.item_selected.connect(func(_mode: int) -> void: _last_mode = -1)
	_map.custom_minimum_size.y = 180.0
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_map)
	for configuration: Array in [
		["Precipitação", 0.0, 4.0, 0.05, hydrology.precipitation],
		["Evaporação", 0.0, 4.0, 0.05, hydrology.evaporation],
	]:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = configuration[0]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var spin := SpinBox.new()
		spin.min_value = configuration[1]
		spin.max_value = configuration[2]
		spin.step = configuration[3]
		spin.value = configuration[4]
		spin.name = configuration[0]
		spin.value_changed.connect(_edit_weather.bind(configuration[0]))
		row.add_child(spin)
		add_child(row)
	var presets := HBoxContainer.new()
	add_child(presets)
	_button(presets, "Estiagem", func() -> void: _preset(0.10, 2.3))
	_button(presets, "Período chuvoso", func() -> void: _preset(2.7, 0.72))
	_button(presets, "Padrão", func() -> void: _preset(1.0, 1.0))
	_toggle("Pausar simulação", false, func(value: bool) -> void: hydrology.paused = value)
	_toggle("Exibir água", true, func(value: bool) -> void: hydrology.visible = value)
	_toggle("Exibir cachoeiras", true, func(value: bool) -> void: hydrology.falls_visible = value)
	_toggle("Comparar água sem acabamento", false, func(value: bool) -> void: hydrology.compare_material = value)
	var locate := HBoxContainer.new()
	add_child(locate)
	var labels: Array[String] = ["Rio", "Lago", "Cachoeira", "Leito seco"]
	for i: int in range(labels.size()):
		_button(locate, labels[i], _start_search.bind(i))
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_notice)


func refresh(point: Vector2, world_seed: int) -> void:
	_point = point
	_seed = world_seed
	if not is_visible_in_tree():
		return
	_search_region()
	var key: Vector2i = Watersheds.key_at(point)
	var region: Region = hydrology.request(key)
	if region == null:
		_stats.text = "Seed %d · buscando bacia %s…" % [_seed, str(key)]
		return
	var cell: int = Rivers.gate_cell(key, point, region.side)
	var receive: int = region.flow.downstream[cell]
	var direction: Vector2 = (Rivers.position(key, receive, region.side) - Rivers.position(key, cell, region.side)).normalized() if receive >= 0 else Vector2.ZERO
	var reach: Riverbed.Surface = null
	var chunk := Vector2i((point / Rivers.CHUNK_SIZE).floor())
	var patch: Riverbed = hydrology.patch_for_chunk(chunk)
	if patch != null:
		reach = patch.channel(point.x, point.y, region.heights[cell])
	var flow_rate: float = (region.discharge[cell] - region.baseflow[cell]) * hydrology.runoff + region.baseflow[cell] * hydrology.groundwater
	var state: String = "sem canal neste ponto"
	if reach != null and reach.margin > -1.0:
		state = "água corrente" if Balance.channel_wet(reach.discharge, reach.aridity, hydrology.runoff, hydrology.evaporation, reach.baseflow, hydrology.groundwater) else "leito seco"
		if reach.kind == 1:
			state = "bacia lacustre"
	var text := "Seed %d · Bacia %s · %s
D8 (%.1f, %.1f) · Área %.0f m² · Vazão %.3f m³/s
" % [
		_seed, str(key), state, direction.x, direction.y, region.accumulation[cell], flow_rate]
	if reach != null:
		var depth: float = maxf(0.0, reach.depth - reach.lake.level_drop()) if reach.lake != null else Balance.channel_depth(
				reach.depth, reach.discharge, reach.aridity, hydrology.runoff, hydrology.evaporation,
				reach.baseflow, hydrology.groundwater)
		text += "Velocidade %.2f m/s · Profundidade %.2f m
" % [reach.flow.length(), depth]
	var lake_id: int = region.lake_ids[cell]
	if lake_id >= 0:
		var lake: Depressions.Lake = region.lakes[lake_id]
		text += "Lago %.0f / %.0f m³ · Nível %.1f m · Evap. %.3f · Infiltr. %.3f m³/s
" % [
			lake.volume_m3, lake.capacity_m3, lake.level - lake.level_drop(), lake.evaporation_m3s, lake.infiltration_m3s]
	_stats.text = text + "Chuva ×%.2f · Escoamento ×%.2f · Evap. ×%.2f · %d regiões · %.1f ms" % [
		hydrology.weather(), hydrology.runoff, hydrology.evaporation, hydrology.cache.count(), region.generation_ms]
	if _last_region != region or _last_mode != _map_modes.selected:
		_last_region = region
		_last_mode = _map_modes.selected
		_paint_map(region)


func _paint_map(region: Region) -> void:
	var image := Image.create_empty(region.side, region.side, false, Image.FORMAT_RGB8)
	for at: int in range(region.heights.size()):
		@warning_ignore("integer_division")
		var pixel := Vector2i(at % region.side, at / region.side)
		var base: Color = Color("#384e57").lerp(Color("#d6b280"), region.aridity[at])
		base = base.lightened(smoothstep(-18.0, 64.0, region.heights[at]) * 0.37)
		var amount: float = smoothstep(1500.0, 18000.0, region.accumulation[at])
		var ink := Color("#63c4e6")
		var target: int = region.flow.downstream[at]
		if _last_mode == 1 and target >= 0:
			var direction: Vector2 = Rivers.position(region.key, target, region.side) - Rivers.position(region.key, at, region.side)
			ink = Color.from_hsv(fposmod(direction.angle() / TAU + 0.5, 1.0), 0.55, 0.89)
			amount = 0.30 + amount * 0.63
		var color: Color = base.lerp(ink, amount)
		if region.lake_levels[at] > -INF:
			color = Color("#43a2ba")
		if region.springs.has(at):
			color = Color("#d0eac1")
		image.set_pixelv(pixel, color)
	_map.texture = ImageTexture.create_from_image(image)


func _button(parent: Control, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)


func _toggle(title: String, value: bool, action: Callable) -> void:
	var check := CheckBox.new()
	check.text = title
	check.button_pressed = value
	check.toggled.connect(action)
	add_child(check)


func _edit_weather(value: float, label: String) -> void:
	match label:
		"Precipitação": hydrology.precipitation = value
		"Evaporação": hydrology.evaporation = value


func sync_weather() -> void:
	for row: Node in get_children():
		var rain: SpinBox = row.get_node_or_null("Precipitação")
		var loss: SpinBox = row.get_node_or_null("Evaporação")
		if rain != null:
			rain.set_value_no_signal(hydrology.precipitation)
		if loss != null:
			loss.set_value_no_signal(hydrology.evaporation)


func _preset(rain: float, dry: float) -> void:
	for row: Node in get_children():
		var rainfall: SpinBox = row.get_node_or_null("Precipitação")
		if rainfall != null:
			rainfall.value = rain
		var losses: SpinBox = row.get_node_or_null("Evaporação")
		if losses != null:
			losses.value = dry


func _start_search(kind: int) -> void:
	_wanted = kind
	var center: Vector2i = Watersheds.key_at(_point)
	_search.assign([center, center + Vector2i.LEFT, center + Vector2i.RIGHT, center + Vector2i.UP, center + Vector2i.DOWN])
	_notice.text = "Buscando na bacia e nos quatro vizinhos…"


func _search_region() -> void:
	if _search.is_empty():
		return
	var region: Region = hydrology.request(_search[0])
	if region == null:
		return
	_search.pop_front()
	var best: float = INF
	var destination := Vector2.ZERO
	if _wanted == 1:
		for lake: Depressions.Lake in region.lakes:
			if lake.volume_m3 < 0.08 * lake.capacity_m3:
				continue
			var point: Vector2 = Rivers.position(region.key, lake.spill, region.side)
			var distance: float = _point.distance_squared_to(point)
			if distance < best:
				best = distance
				destination = point
	else:
		for reach: Rivers.Reach in region.reaches:
			if not reach.renderable:
				continue
			var wet: bool = Balance.channel_wet(reach.discharge, reach.aridity, hydrology.runoff, hydrology.evaporation, reach.baseflow, hydrology.groundwater)
			if (_wanted == 2 and not (wet and reach.falls)) or (_wanted == 3 and wet) or (_wanted == 0 and not wet):
				continue
			var point: Vector2 = reach.a.lerp(reach.b, 0.5)
			var distance: float = _point.distance_squared_to(point)
			if distance < best:
				best = distance
				destination = point
	if best < INF:
		_search.clear()
		_notice.text = "Destino localizado."
		travel_requested.emit(destination)
	elif _search.is_empty():
		_notice.text = "Nenhum exemplar encontrado nas cinco regiões."
