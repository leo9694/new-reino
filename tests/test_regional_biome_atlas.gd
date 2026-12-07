extends SceneTree

const Atlas = preload("res://procedural/biomes/regional_biome_atlas.gd")
const SIDE: int = 96
const SEEDS := [3, 19, 28491, 63827, 930758057]
const OCEAN: int = -1
var _failures: int


func _initialize() -> void:
	var folder: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--atlas-output="):
			folder = argument.trim_prefix("--atlas-output=")
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
	var signatures: Dictionary[int, bool] = {}
	for seed_value: int in SEEDS:
		var settings := Atlas.Geography.Settings.new()
		settings.world_seed = seed_value
		var started: int = Time.get_ticks_usec()
		var signature: int = _audit(Atlas.new(settings), Atlas.new(settings), seed_value, folder)
		print("Auditoria do atlas seed %d · %.1f ms para %d amostras e checagens" % [
			seed_value, (Time.get_ticks_usec() - started) / 1000.0, SIDE * SIDE])
		_check(not signatures.has(signature), "seeds com distribuição distinta", seed_value)
		signatures[signature] = true
	print("Atlas regional experimental: %d seeds, %d falhas." % [SEEDS.size(), _failures])
	quit(int(_failures > 0))


func _audit(atlas: Atlas, repeat: Atlas, seed_value: int, folder: String) -> int:
	var ids := PackedInt32Array()
	var counts := PackedInt32Array()
	counts.resize(Atlas.NAMES.size())
	var environment: Array[Vector4] = []
	for id: int in range(counts.size()):
		environment.append(Vector4.ZERO)
	var picture := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	var land: int
	for y: int in range(SIDE):
		for x: int in range(SIDE):
			var pixel := Vector2i(x, y)
			var point: Vector2 = ((Vector2(pixel) + Vector2.ONE * 0.5) / SIDE * 2.0 - Vector2.ONE) * atlas.geography.half_extent
			var weights: PackedFloat32Array = atlas.weights(point)
			var local: Vector4 = atlas.environment(point, weights)
			var total: float = 0.0
			var winner: int = 0
			var color := Color(0.0, 0.0, 0.0)
			for index: int in range(weights.size()):
				total += weights[index]
				color += Atlas.COLORS[index] * weights[index]
				if weights[index] > weights[winner]:
					winner = index
			_check(is_equal_approx(total, 1.0) and local.is_finite(), "pesos normalizados e campos finitos", seed_value)
			if (x + y * SIDE) % 37 == 0:
				_check(weights == repeat.weights(point), "repetição por seed", seed_value)
				var adjacent: PackedFloat32Array = atlas.weights(point + Vector2(64, 0))
				_check(absf(weights[winner] - adjacent[winner]) < 0.12, "continuidade por chunk", seed_value)
			if local.z <= Atlas.Geography.SEA_LEVEL:
				ids.append(OCEAN)
				picture.set_pixelv(pixel, Color("#28455e"))
				continue
			ids.append(winner)
			picture.set_pixelv(pixel, color)
			counts[winner] += 1
			environment[winner] += local
			land += 1
	var largest: PackedInt32Array = _largest_components(ids)
	for index: int in range(counts.size()):
		_check(counts[index] >= 10 and largest[index] >= counts[index] * 0.85,
				"região terrestre ampla e conectada de %s (%d/%d)" % [Atlas.NAMES[index], largest[index], counts[index]], seed_value)
		environment[index] /= maxi(1, counts[index])
	_check(environment[1].y < environment[2].y and environment[7].x < environment[3].x
			and environment[8].z > environment[0].z + 35.0 and environment[10].z < environment[0].z,
			"deserto seco, tundra fria, relevo alpino e depressão de pântano", seed_value)
	var percentages: PackedStringArray = []
	for count: int in counts:
		percentages.append("%.1f" % (count * 100.0 / land))
	print("Seed %d · %d amostras terrestres · cobertura %% %s" % [seed_value, land, " / ".join(percentages)])
	if not folder.is_empty():
		var path: String = folder.path_join("atlas_%d.png" % seed_value)
		picture.resize(SIDE * 4, SIDE * 4, Image.INTERPOLATE_NEAREST)
		_check(picture.save_png(path) == OK, "exportação do mapa", seed_value)
	return hash(ids)


func _largest_components(ids: PackedInt32Array) -> PackedInt32Array:
	var largest := PackedInt32Array()
	largest.resize(Atlas.NAMES.size())
	var visited := PackedByteArray()
	visited.resize(ids.size())
	for start: int in range(ids.size()):
		var biome: int = ids[start]
		if biome == OCEAN or visited[start]:
			continue
		var queue := PackedInt32Array([start])
		visited[start] = 1
		var cursor: int = 0
		while cursor < queue.size():
			var at: int = queue[cursor]
			cursor += 1
			var x: int = at % SIDE
			var above: int = at - SIDE
			var below: int = at + SIDE
			for neighbor: int in [at - 1 if x > 0 else -1, at + 1 if x < SIDE - 1 else -1, above, below]:
				if neighbor >= 0 and neighbor < ids.size() and ids[neighbor] == biome and not visited[neighbor]:
					visited[neighbor] = 1
					queue.append(neighbor)
		largest[biome] = maxi(largest[biome], queue.size())
	return largest


func _check(condition: bool, message: String, seed_value: int) -> void:
	if not condition:
		_failures += 1
		if _failures <= 25:
			printerr("Seed %d · %s" % [seed_value, message])
