extends RefCounted

enum Kind { GRASS, MOSS, EARTH, SAND, ROCK, BARK, LEAF, DRY, CACTUS }

static func sample(kind: int, uv: Vector2, broad: float, warp: float, fine: float,
		cellular: float, mark_phase: float) -> Vector2:
	var grain: float = smoothstep(-0.49, 0.53, fine)
	var pebble: float = 1.0 - smoothstep(-0.86, -0.34, cellular)
	match kind:
		Kind.GRASS:
			var clumps: float = smoothstep(-0.26, 0.36, broad + fine * 0.22)
			var blade: float = _dab(uv, Vector2(33, 27), mark_phase, 0.62)
			var bristle: float = smoothstep(0.46, 0.91, grain) * (0.39 + clumps * 0.61)
			return Vector2(0.22 + clumps * 0.35 + bristle * 0.17 + blade * clumps * 0.39,
					0.29 + clumps * 0.30 + bristle * 0.13 + blade * 0.13)
		Kind.MOSS:
			var cushion: float = smoothstep(-0.28, 0.31, broad + warp * 0.42)
			var grain_cap: float = pow(pebble, 2.0)
			return Vector2(0.24 + cushion * 0.43 + grain_cap * 0.24, 0.26 + cushion * 0.35 + grain_cap * 0.22)
		Kind.EARTH:
			var crumbs: float = smoothstep(0.26, 0.72, grain) * pebble
			return Vector2(0.43 + broad * 0.33 + fine * 0.24 + crumbs * 0.24, 0.25 + broad * 0.14 + crumbs * 0.34 + grain * 0.17)
		Kind.SAND:
			var crest: float = sin((uv.y * 7.0 + uv.x * 2.0) * TAU + broad * 4.3 + warp * 3.1)
			crest *= smoothstep(-0.26, 0.34, warp + broad * 0.23)
			var mineral: float = smoothstep(-0.08, 0.35, broad + fine * 0.23)
			return Vector2(0.45 + mineral * 0.27 + crest * 0.105 + fine * 0.12, 0.46 + crest * 0.13 + pebble * 0.12)
		Kind.ROCK:
			var banks: float = smoothstep(-0.38, 0.45, broad + fine * 0.64)
			var fracture: float = 1.0 - smoothstep(0.018, 0.125, absf(broad + warp * 0.66 + fine * 0.13))
			return Vector2(0.29 + banks * 0.53 - fracture * 0.17 + grain * 0.08, 0.28 + banks * 0.38 - fracture * 0.15)
		Kind.BARK:
			var plate: float = smoothstep(-0.21, 0.42, fine + broad * 0.47)
			var furrow: float = 1.0 - smoothstep(0.028, 0.19, absf(fine + warp * 0.70))
			return Vector2(0.36 + plate * 0.39 - furrow * 0.16 + broad * 0.20, 0.25 + plate * 0.46 - furrow * 0.16)
		Kind.LEAF:
			var sprays: float = smoothstep(-0.28, 0.46, broad + warp * 0.52 + fine * 0.38)
			var leaf: float = _dab(uv, Vector2(21, 18), mark_phase, 1.35)
			return Vector2(0.22 + sprays * 0.35 + grain * 0.12 + pebble * 0.11 + leaf * 0.23,
					0.33 + sprays * 0.18 + pebble * 0.13 + leaf * 0.10)
		Kind.DRY:
			var husks: float = smoothstep(0.48, 0.82, grain) * smoothstep(-0.37, 0.42, broad - warp)
			return Vector2(0.34 + broad * 0.24 + husks * 0.40 + pebble * 0.09, 0.32 + husks * 0.40 + grain * 0.09)
		Kind.CACTUS:
			var specks: float = pow(pebble, 3.0) * smoothstep(0.12, 0.51, grain)
			return Vector2(0.48 + broad * 0.32 + fine * 0.11 + specks * 0.26, 0.48 + broad * 0.12 + specks * 0.19)
	return Vector2(0.5, 0.5)


static func _dab(uv: Vector2, density: Vector2, phase: float, rotation_span: float) -> float:
	var position := Vector2(fposmod(uv.x, 1.0), fposmod(uv.y, 1.0)) * density
	var cell: Vector2 = position.floor()
	var random: float = fposmod(sin(cell.dot(Vector2(13.21, 47.27)) + phase) * 2174.17, 1.0)
	var center := Vector2(0.34 + random * 0.32, 0.61 - random * 0.24)
	var local: Vector2 = (position - cell - center).rotated((random - 0.5) * rotation_span * 2.0)
	var length: float = absf(local.y) / (0.15 + random * 0.19)
	var width: float = absf(local.x) / (0.07 + random * 0.075)
	var footprint: float = length * length + width * width * (1.0 + length * 0.45)
	var margin: Vector2 = (position - cell - Vector2.ONE * 0.5).abs()
	return (1.0 - smoothstep(0.30, 1.0, footprint)) * (1.0 - smoothstep(0.41, 0.5, maxf(margin.x, margin.y)))
