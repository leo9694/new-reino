extends SceneTree

const Scheduler = preload("res://core/time/simulation_scheduler.gd")


func _initialize() -> void:
	var scheduler := Scheduler.new()
	var order: Array[StringName] = []
	var water := func(_minute: int, _delta: float, _budget: int) -> void: order.append(&"water")
	var flora := func(_minute: int, _delta: float, _budget: int) -> void: order.append(&"flora")
	var good: bool = scheduler.register(&"water", water, 0, 15, 250)
	good = scheduler.register(&"flora", flora, 10, 0, 700, [&"water"]) and good
	good = not scheduler.register(&"flora", flora, 1, 0, 500) and good
	scheduler.reset(720)
	scheduler.tick(720, 0.016)
	scheduler.tick(721, 0.016)
	scheduler.tick(750, 0.016)
	good = good and order == [&"water", &"flora", &"flora", &"water", &"flora"]
	scheduler.jobs[&"water"].paused = true
	scheduler.tick(800, 0.016)
	good = good and order.back() == &"flora" and scheduler.jobs[&"water"].runs == 2
	scheduler.budget_usec = 0
	scheduler.tick(820, 0.016)
	good = good and scheduler.executed == 0 and scheduler.pending == 1 and scheduler.oldest_minutes == 20
	print("Agendador ambiental: %d falhas." % int(not good))
	quit(int(not good))
