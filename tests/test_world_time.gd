extends SceneTree

const Clock = preload("res://core/time/world_time.gd")
var changes: Array[Vector2i] = []


func _initialize() -> void:
	var clock := Clock.new()
	for frame: int in range(150):
		clock.tick(1.0 / 60.0)
	var good: bool = clock.minute == 722
	clock.day_changed.connect(func(before: int, now: int) -> void: changes.append(Vector2i(before, now)))
	clock.advance(718)
	good = good and clock.label() == "02/01/0001 · 00:00" and changes == [Vector2i(0, 1)]
	clock.paused = true
	clock.tick(100.0)
	good = good and clock.minute == 1440
	var restored := Clock.new()
	good = good and restored.restore(clock.snapshot()) and restored.snapshot() == clock.snapshot()
	var slow := Clock.new()
	var fast := Clock.new()
	slow.speed = 60.0
	fast.speed = 60.0
	for step: int in range(300):
		slow.tick(1.0 / 30.0)
		for part: int in range(4):
			fast.tick(1.0 / 120.0)
	good = good and slow.minute == fast.minute and is_equal_approx(slow.hour(), fast.hour())
	print("Tempo global: %d falhas." % int(not good))
	quit(int(not good))
