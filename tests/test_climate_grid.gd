extends SceneTree

const Grid = preload("res://procedural/biomes/climate_grid.gd")


func _initialize() -> void:
	var failures: int = 0
	for value: int in [1, 3, 19, 28491, 930758057]:
		var settings := Grid.Field.Settings.new()
		settings.world_seed = value
		var first := Grid.new(settings, 0)
		var second := Grid.new(settings, 0)
		for i: int in range(1, 73):
			var minute: int = i * 60
			while first.minute < minute:
				first.advance(minute, 2000)
			while second.minute < minute:
				second.advance(minute, 80)
		var budget: Vector4 = first.balance
		var a: Grid.Weather = first.sample(Vector2.ZERO, 4320 + 900)
		var b: Grid.Weather = first.sample(Vector2(1.0, -1.0), 4320 + 900)
		var night: Grid.Weather = first.sample(Vector2.ZERO, 4320 + 180)
		if (first._air != second._air or first.dimensions != Vector2i(16, 16)
				or absf(budget.z) > 0.0001 or absf(budget.x - budget.y - budget.w) > 0.0001
				or a.temperature <= night.temperature or absf(a.temperature - b.temperature) > 0.12
				or not is_finite(a.rain + a.temperature) or a.rain < 0.0 or not a.wind.is_finite()):
			failures += 1
			printerr("Clima divergente na seed ", value, " balanço ", budget)
	print("Clima regional: 5 seeds, %d falhas." % failures)
	quit(int(failures > 0))
