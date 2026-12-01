extends RefCounted
## A cloud stamp is the rounded union of overlapping puffs, with baked surface slopes.

const SIZE: int = 128
const COLUMNS: int = 4
const ROWS: int = 2
const LOBE_BLEND: float = 0.035


static func bake_atlas() -> Image:
	var atlas_width: int = SIZE * COLUMNS
	var atlas_height: int = SIZE * ROWS
	var pixels := PackedByteArray()
	pixels.resize(atlas_width * atlas_height * 4)
	for variant: int in range(COLUMNS * ROWS):
		var lobes: Array[Vector4] = _puffs(variant)
		var relief := PackedFloat32Array()
		relief.resize(SIZE * SIZE)
		var tile_x: int = (variant % COLUMNS) * SIZE
		var tile_y: int = floori(float(variant) / COLUMNS) * SIZE
		for y: int in range(1, SIZE - 1):
			for x: int in range(1, SIZE - 1):
				var point := Vector2(x + 0.5, -(y + 0.5)) * (2.0 / SIZE) + Vector2(-1.0, 1.0)
				var phase: float = variant * 1.61
				point += Vector2(sin(point.y * 13.0 + point.x * 6.0 + phase),
						sin(point.x * 15.0 - point.y * 5.0 + phase)) * 0.019
				var field: float = -1.0
				var volume: float = 0.0
				for lobe: Vector4 in lobes:
					var q := (point - Vector2(lobe.x, lobe.y)) / Vector2(lobe.z, lobe.w)
					var arc: float = 1.0 - q.length_squared()
					var distance: float = arc * minf(lobe.z, lobe.w) * 0.5
					field = _rounded_max(field, distance, LOBE_BLEND)
					volume = _rounded_max(volume, smoothstep(0.0, 0.92, arc) * lobe.w, 0.145)
				relief[y * SIZE + x] = volume
				var index: int = ((tile_y + y) * atlas_width + tile_x + x) * 4
				pixels[index] = roundi(clampf(volume * 1.7, 0.0, 1.0) * 255.0)
				pixels[index + 3] = roundi(smoothstep(-0.013, 0.008, field) * 255.0)
		for y: int in range(1, SIZE - 1):
			for x: int in range(1, SIZE - 1):
				var p: int = y * SIZE + x
				var slope := Vector3((relief[p - 1] - relief[p + 1]) * 29.0,
						(relief[p + SIZE] - relief[p - SIZE]) * 29.0, 1.0).normalized()
				var index: int = ((tile_y + y) * atlas_width + tile_x + x) * 4
				pixels[index + 1] = roundi((0.5 + 0.5 * slope.x) * 255.0)
				pixels[index + 2] = roundi((0.5 + 0.5 * slope.y) * 255.0)
	var image := Image.create_from_data(atlas_width, atlas_height, false, Image.FORMAT_RGBA8, pixels)
	image.generate_mipmaps()
	return image


static func _puffs(variant: int) -> Array[Vector4]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7611 + variant * 137
	var peak: float = rng.randf_range(-0.26, 0.18)
	var bank: bool = variant % 3 == 0
	var tower: float = rng.randf_range(0.12, 0.27) if bank else rng.randf_range(0.34, 0.49)
	var lobes: Array[Vector4] = [
		Vector4(-0.31, -0.32, 0.40, 0.22),
		Vector4(0.21, -0.34, 0.44, 0.26),
		Vector4(-0.58, -0.17, 0.27, rng.randf_range(0.20, 0.31)),
		Vector4(-0.33, 0.03, 0.33, rng.randf_range(0.26, 0.39)),
		Vector4(peak, tower, rng.randf_range(0.26, 0.35), rng.randf_range(0.28, 0.36)),
		Vector4(peak + 0.15, 0.03, 0.37, 0.39),
		Vector4(0.43, rng.randf_range(-0.15, 0.17), 0.28, rng.randf_range(0.19, 0.35)),
		Vector4(0.66, -0.25, 0.21, rng.randf_range(0.15, 0.22)),
	]
	if variant % 3 == 2:
		lobes.append(Vector4(peak + 0.22, tower - 0.09, 0.25, 0.27))
	if bank:
		lobes.append(Vector4(-0.74, -0.32, 0.14, 0.11))
	return lobes


static func _rounded_max(a: float, b: float, blend: float) -> float:
	var overlap: float = maxf(blend - absf(a - b), 0.0) / blend
	return maxf(a, b) + overlap * overlap * blend * 0.25
