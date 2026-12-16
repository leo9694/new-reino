extends CanvasLayer

signal apply_requested(settings: Settings)
signal flight_requested

const Settings = preload("res://core/configuration/terrain_settings.gd")

var _panel: PanelContainer
var _hud: Label
var _metrics: Label
var _state: Label
var _body: VBoxContainer
var _seed: SpinBox
var _amplitude: SpinBox
var _frequency: SpinBox
var _octaves: SpinBox
var _next_update: int = 0
var _generating: bool = true
var _shortcut_help: String = "F1 Laboratório   F2 Câmera livre   Esc Libera mouse"


func _ready() -> void:
	_hud = Label.new()
	_hud.position = Vector2(20, 14)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_theme_constant_override("outline_size", 6)
	_hud.add_theme_color_override("font_outline_color", Color("#202e31"))
	add_child(_hud)

	_panel = PanelContainer.new()
	_panel.position = Vector2(20, 68)
	_panel.custom_minimum_size.x = 342
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#19282cf5")
	background.border_color = Color("#536d67")
	background.set_border_width_all(1)
	background.set_corner_radius_all(10)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		background.set_content_margin(side, 16)
	_panel.add_theme_stylebox_override("panel", background)
	add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 9)
	_panel.add_child(_body)

	var heading := Label.new()
	heading.text = "Laboratório de terreno"
	heading.add_theme_font_size_override("font_size", 22)
	_body.add_child(heading)
	_seed = _field("Seed", -2147483648.0, 2147483647.0, 1.0)
	_amplitude = _field("Altura (m)", 5.0, 70.0, 1.0)
	_frequency = _field("Frequência (1/m)", 0.003, 0.040, 0.001)
	_octaves = _field("Oitavas", 1.0, 6.0, 1.0)
	_button("Regenerar ambiente", _apply)
	var buttons := HBoxContainer.new()
	_body.add_child(buttons)
	_button("Seed aleatória", _random_seed, buttons)
	_button("Restaurar", _restore, buttons)
	_button("Alternar câmera livre", func() -> void: flight_requested.emit())
	_body.add_child(HSeparator.new())
	_state = Label.new()
	_body.add_child(_state)
	_metrics = Label.new()
	_body.add_child(_metrics)
	hide_panel()


func _field(title: String, low: float, high: float, step: float) -> SpinBox:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var input := SpinBox.new()
	input.min_value = low
	input.max_value = high
	input.step = step
	input.custom_minimum_size.x = 145
	row.add_child(input)
	_body.add_child(row)
	return input


func _button(title: String, callback: Callable, parent: Control = null) -> Button:
	var button := Button.new()
	button.text = title
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	var container: Control = _body if parent == null else parent
	container.add_child(button)
	return button


func sync_fields(settings: Settings) -> void:
	_seed.value = settings.world_seed
	_amplitude.value = settings.amplitude
	_frequency.value = settings.frequency
	_octaves.value = settings.octaves


func set_generating(generating: bool) -> void:
	_generating = generating
	_state.text = "Gerando terreno…" if generating else "Terreno pronto"
	_next_update = 0


func hide_panel() -> void:
	_panel.hide()


func toggle_panel() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func update_metrics(world_seed: int, version: int, generation_ms: float, triangles: int, flying: bool) -> void:
	var now: int = Time.get_ticks_msec()
	if now < _next_update:
		return
	_next_update = now + 200
	var fps: int = Engine.get_frames_per_second()
	var mode: String = "Câmera livre" if flying else "A pé"
	_hud.text = "Seed %d  •  %d FPS  •  %s\n%s" % [world_seed, fps, mode, _shortcut_help]
	if _generating:
		_hud.text += "\nGerando terreno…"
	var memory: float = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var frame: float = 1000.0 / fps if fps > 0 else 0.0
	_metrics.text = "Algoritmo v%d  •  Perfil Leve\nFrame médio: %.1f ms\nGeração ativa: %.1f ms\nTriângulos do terreno: %d\nMemória estática Godot: %.1f MiB" % [
		version, frame, generation_ms, triangles, memory]
	if DisplayServer.get_name() != "headless":
		_metrics.text += "\nObjetos visíveis: %d  •  Draw calls: %d" % [
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]


func _apply() -> void:
	_commit_editor_values()
	_submit()


func _commit_editor_values() -> void:
	for input: SpinBox in [_seed, _amplitude, _frequency, _octaves]:
		input.apply()


func _submit() -> void:
	apply_requested.emit(_settings_from_fields())


func _settings_from_fields() -> Settings:
	var next := Settings.new()
	next.world_seed = int(_seed.value)
	next.amplitude = _amplitude.value
	next.frequency = _frequency.value
	next.octaves = int(_octaves.value)
	return next


func _random_seed() -> void:
	_commit_editor_values()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_seed.value = rng.randi_range(-2147483648, 2147483647)
	_submit()


func _restore() -> void:
	sync_fields(Settings.new())
	_submit()
