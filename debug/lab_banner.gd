extends Control

const Style = preload("res://debug/lab_style.gd")

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var sky := PackedColorArray([Color("#15323d"), Color("#275568"), Color("#f8ab78"), Color("#204657")])
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), size, Vector2(0, h)]), sky)
	var sun := Vector2(w * 0.74, h * 0.37)
	for radius: int in [49, 34, 26]:
		draw_circle(sun, radius, Color("#ffda851a"))
	draw_circle(sun, 19, Color("#ffe5ac"), true, -1, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2181
	for layer: int in 3:
		var tone: Color = [Color("#53677b"), Color("#2c5260"), Color("#12303a")][layer]
		var ridge := PackedVector2Array([Vector2(0, h)])
		for i: int in 81:
			var u: float = i / 80.0
			var y: float = h * (0.51 + layer * 0.18 + 0.16 * sin(u * 22 + layer) + 0.08 * sin(u * 41))
			y = clampf(y + rng.randf_range(-4, 4), 5, h - 1)
			ridge.append(Vector2(u * w, y))
			if layer == 2:
				for k: int in 3:
					var foot := Vector2(u * (w - 8) + k + 3, y + 3)
					foot.y = minf(foot.y, h)
					var height: float = rng.randf_range(5, 19)
					draw_colored_polygon([foot - Vector2(3, 0), foot - Vector2(0, height), foot + Vector2(3, 0)], tone)
		ridge.append(size)
		draw_colored_polygon(ridge, tone)
	var dark := Color("#0a1b26")
	draw_polygon([Vector2.ZERO, Vector2(w * 0.71, 0), Vector2(w * 0.71, h), Vector2(0, h)],
			[dark, Color.TRANSPARENT, Color.TRANSPARENT, dark])
	var center := Vector2(40, h / 2)
	draw_arc(center, 17, 0, TAU, 64, Style.GOLD, 1.3, true)
	for i: int in 8:
		var tip := Vector2.UP.rotated(i * PI / 4)
		var side := tip.orthogonal() * 3.8
		draw_colored_polygon([center + tip * (24 if i % 2 == 0 else 11), center + side, center - side], Style.GOLD)
	draw_circle(center, 3.0, dark, true, -1, true)
