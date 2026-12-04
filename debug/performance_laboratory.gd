extends VBoxContainer

const Scheduler = preload("res://core/time/simulation_scheduler.gd")
const Frames = preload("res://core/time/frame_history.gd")
const Ecology = preload("res://procedural/flora/world_ecology.gd")
const Clock = preload("res://core/time/world_time.gd")
const Manager = preload("res://world/chunk_manager.gd")
const Botanical = preload("res://rendering/botanical_cache.gd")
const Atmosphere = preload("res://procedural/biomes/climate_grid.gd")
const WaterBalance = preload("res://procedural/hydrology/water_balance.gd")

signal graphics_requested

var scheduler: Scheduler
var history: Frames
var stream: Manager
var botanical: Botanical
var ecology: Ecology
var clock: Clock
var climate: Atmosphere
var clock_cost: Callable
var settings: Manager.Settings
var _stats := Label.new()
var _result := Label.new()
var _budget := SpinBox.new()
var _latest: Dictionary = {}
var _previous: Dictionary = {}
var _checks: Dictionary = {}
var _validation := Label.new()
var _deadline: int
var _next_refresh: int
var _benchmark_path: float
var _last_position: Vector2


func _ready() -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var budget_label := Label.new()
	budget_label.text = "Orçamento ambiental (ms)"
	budget_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(budget_label)
	_budget.min_value = 0.25
	_budget.max_value = 6.0
	_budget.step = 0.05
	_budget.value = scheduler.budget_usec / 1000.0
	_budget.value_changed.connect(func(value: float) -> void: scheduler.budget_usec = roundi(value * 1000.0))
	row.add_child(_budget)
	for id: StringName in [&"clima", &"água", &"flora", &"projeção", &"luz", &"gravação"]:
		var toggle := CheckBox.new()
		toggle.text = "Pausar %s" % id
		toggle.toggled.connect(func(value: bool) -> void: scheduler.jobs[id].paused = value)
		add_child(toggle)
	_button("Perfis gráficos", func() -> void: graphics_requested.emit())
	_button("Validar balanço de água", _check_water)
	_button("Verificar integração atual", _check_integration)
	_button("Medir os próximos 10 s", _start)
	_button("Exportar diagnóstico JSON", _export)
	for label: Label in [_validation, _result, _stats]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
	visibility_changed.connect(_set_viewport_measurement)


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	if _deadline > 0:
		var point: Vector2 = Vector2(stream.anchor) * Manager.Job.SIZE + Vector2(stream._view.x, stream._view.z)
		_benchmark_path += point.distance_to(_last_position)
		_last_position = point
		if now >= _deadline:
			_finish()
	if not is_visible_in_tree() or ecology == null or now < _next_refresh:
		return
	_next_refresh = now + 500
	var frame: Dictionary = history.summary(240)
	var jobs: PackedStringArray = []
	for job: Scheduler.Job in scheduler.jobs.values():
		jobs.append("%s %.2f/%.2f ms%s" % [job.id, job.last_usec / 1000.0, job.peak_usec / 1000.0,
				" pausado" if job.paused else ""])
	var backlog: Vector2i = ecology.backlog(clock.day())
	var storage: Vector4i = botanical.stats()
	_stats.text = "%.1f FPS · quadro %.2f ms · p95 %.2f · p99 %.2f\nCPU do frame %.2f ms · memória Godot %.1f MiB\n" % [
			frame.fps, frame.mean_ms, frame.p95_ms, frame.p99_ms, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0]
	_stats.text += "Relógio %d µs · ambiente %.2f ms · pico %.2f ms · %d excessos\n" % [
			clock_cost.call(), scheduler.last_usec / 1000.0, scheduler.peak_usec / 1000.0, scheduler.overruns]
	_stats.text += "%s\n%d executadas / %d pendentes · atraso %d min\nEcologia %d/%d células · %d atrasadas por até %d dias\n" % [
			"\n".join(jobs), scheduler.executed, scheduler.pending, scheduler.oldest_minutes, ecology.population.cells.size(),
			Ecology.MAX_CACHED, backlog.x, backlog.y]
	_stats.text += "Chunks %d · fila %d · geração %.1f ms\nÁgua %d/%d regiões · worker %.1f ms\nBotânica %d malhas · %d bancos (%.1f MiB úteis) · fila %d\n" % [
			stream.chunks.size(), stream.pending_count(), stream.last_build_ms, stream.hydrology.cache.count(),
			stream.hydrology.cache.LIMIT, stream.hydrology.latest_ms, storage.x, storage.y, storage.z / 1048576.0, storage.w]
	_stats.text += "%.0f chamadas · %.0f primitivas · %d gravações ecológicas · %d hídricas" % [
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), ecology.saves, stream.hydrology.saves]
	_stats.text += "\nWorker botânico · geometria %.2f ms · textura %.2f ms" % [
			botanical.last_geometry_bake_usec / 1000.0, botanical.last_bake_usec / 1000.0]
	_stats.text += "\nDentro da flora · solo %d µs · recursos %d µs" % [
			ecology.population.last_soil_usec, ecology.population.last_resources_usec]
	var registry: Ecology.Catalog.Registry = ecology.population.catalog.registry
	var associations: int = 0
	for members: Array in registry.by_biome.values():
		associations += members.size()
	var active: Dictionary[int, bool] = {}
	for cell: Ecology.Population.Cell in ecology.population.cells.values():
		for id: int in cell.residents:
			active[id] = true
	_stats.text += "\nGenética · %d espécies · %d famílias · %d gêneros · %d associações\nEcótipos %d · variedades %d · consulta de fundadores %d µs\n%d espécies residentes · %d coortes na última célula processada\nAcertos em consultas · malhas %.0f%% · texturas %.0f%%" % [
			registry.by_id.size(), registry.family_traits.size(), registry.by_genus.size(), associations,
			registry.ECOTYPES.size(), registry.by_id.size() * 2, ecology.population.last_founder_usec,
			active.size(), ecology.population.last_processed_cohorts,
			100.0 * botanical.mesh_hits / maxi(1, botanical.mesh_requests),
			100.0 * botanical.texture_hits / maxi(1, botanical.texture_requests)]
	_stats.text += "\n%s · %s · clima %d/%d min · água %.1f h simuladas" % [
			clock.label(), Atmosphere.Seasons.label(Atmosphere.Seasons.progress(clock.minute, climate.year_days)),
			climate.minute, clock.minute, stream.hydrology.simulated_s / 3600.0]
	var rid: RID = get_viewport().get_viewport_rid()
	var gpu_ms: float = RenderingServer.viewport_get_measured_render_time_gpu(rid)
	if gpu_ms > 0.0:
		_stats.text += "\nGPU do viewport %.2f ms" % gpu_ms


func _set_viewport_measurement() -> void:
	var viewport: Viewport = get_viewport()
	if viewport != null:
		RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), is_visible_in_tree())


func _start() -> void:
	history.reset()
	_deadline = Time.get_ticks_msec() + 10000
	_last_position = Vector2(stream.anchor) * Manager.Job.SIZE + Vector2(stream._view.x, stream._view.z)
	_benchmark_path = 0.0
	_result.text = "Medindo a vista e o percurso atuais…"


func _finish() -> void:
	_deadline = 0
	_previous = _latest
	_latest = history.summary()
	_latest.merge({"seed": settings.world_seed, "world": settings.world_id, "date": clock.label(),
			"engine": Engine.get_version_info().string, "graphics": OS.get_video_adapter_driver_info(),
			"processor": OS.get_processor_name(), "profile": Manager.Options.PROFILE_NAMES[stream.options.profile],
			"radius": stream.radius, "resolution": str(get_viewport().get_visible_rect().size),
			"route_m": _benchmark_path, "budget_ms": scheduler.budget_usec / 1000.0,
			"wood_cache": botanical.stats().y, "chunks": stream.chunks.size(),
			"world_generation_ms": stream.build_total_ms / maxi(stream.completed, 1)})
	_result.text = "Última medição %.1f FPS · p95 %.2f ms · p99 %.2f ms" % [_latest.fps, _latest.p95_ms, _latest.p99_ms]
	if not _previous.is_empty():
		_result.text += "\nAnterior %.1f FPS · p95 %.2f ms · p99 %.2f ms" % [_previous.fps, _previous.p95_ms, _previous.p99_ms]


func _check_water() -> void:
	var result: WaterBalance.Balance = WaterBalance.step(11.0, 12.0, 0.8, 0.07, 0.12, 90.0)
	var conserved: bool = is_equal_approx(83.0, result.volume + 90.0 * (result.evaporation + result.infiltration + result.overflow))
	_store_check("balanço de água", conserved and result.volume >= 0.0 and result.volume <= 12.0)


func _check_integration() -> void:
	var connected: bool = (climate != null and ecology != null and ecology.weather_for_cell.is_valid()
			and stream.hydrology.regional_weather.get_object() == climate)
	if not connected:
		_store_check("integração da sessão", false)
		return
	var clock_aligned: bool = climate.minute <= clock.minute and stream.hydrology._logical_minute <= clock.minute
	var finite: bool = is_finite(stream.hydrology.groundwater) and stream.hydrology.groundwater >= 0.0
	var bounded: bool = ecology.population.cells.size() <= Ecology.MAX_CACHED and stream.hydrology.cache.count() <= stream.hydrology.cache.LIMIT
	_store_check("integração da sessão", clock_aligned and finite and bounded)


func _store_check(title: String, passed: bool) -> void:
	_checks[title] = {"passed": passed, "seed": settings.world_seed, "minute": clock.minute}
	_validation.text = "%s · %s" % [title.capitalize(), "passou" if passed else "inconsistência"]


func _export() -> void:
	if _latest.is_empty() and _checks.is_empty():
		_result.text = "Faça uma verificação ou medição para exportar."
		return
	var path: String = "user://desempenho_%d.json" % int(Time.get_unix_time_from_system() * 1000.0)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_result.text = "Falha ao abrir o relatório."
		return
	file.store_string(JSON.stringify({"latest": _latest, "previous": _previous, "checks": _checks}, "\t"))
	file.close()
	_result.text = "Exportado em %s" % ProjectSettings.globalize_path(path)


func _button(title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	add_child(button)
