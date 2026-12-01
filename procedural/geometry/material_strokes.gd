extends RefCounted
## Rasterizes bounded brush shapes into a periodic tile before the normal bake.

const Palette = preload("res://procedural/geometry/material_palette.gd")
const Kind = preload("res://procedural/geometry/material_recipes.gd").Kind

var side: int
var opacity: float
var colors: PackedByteArray
var height: PackedFloat32Array


func _init(size: int, detail: float, pigments: PackedByteArray, relief: PackedFloat32Array) -> void:
	side = size
	opacity = clampf(detail, 0.0, 1.0)
	colors = pigments
	height = relief


func paint(kind: int, rng: RandomNumberGenerator) -> void:
	if kind == Kind.LEAF:
		_canopy(rng)
		return
	if kind == Kind.LEAF_LITTER:
		_litter(rng)
		return
	var dry: bool = kind == Kind.DRY
	var meadow: bool = kind == Kind.MEADOW
	var moss: bool = kind == Kind.MOSS
	for clump: int in range(61 if dry else (49 if meadow else 57)):
		var root := Vector2(rng.randf(), rng.randf())
		var heading: float = rng.randf_range(-PI, PI)
		var sweep: float = rng.randf_range(-1.0, 1.0)
		var base_color: Color = Palette.color_at(kind, rng.randf_range(0.34, 0.76))
		if meadow or moss:
			var smear := Vector2.from_angle(heading)
			_stroke(root, smear, Vector2(rng.randf_range(0.041, 0.089), rng.randf_range(0.018, 0.035)),
					base_color.lerp(Palette.color_at(kind, 1.0), 0.46), sweep * 0.37, true)
		for blade: int in range(7 if moss else (9 if dry else 13)):
			var direction: float = heading + rng.randf_range(-1.17, 1.17)
			var length: float = rng.randf_range(0.030, 0.081) if dry else rng.randf_range(0.010, 0.026 if moss else 0.039)
			var width: float = rng.randf_range(0.0028, 0.0054) if dry else rng.randf_range(0.0036, 0.0065)
			var axis := Vector2.from_angle(direction)
			var start: Vector2 = root + axis.orthogonal() * rng.randf_range(-0.019, 0.019)
			var leaf: Color = base_color.lerp(Palette.color_at(kind, 0.91), rng.randf() * 0.52)
			_stroke(start + axis * length * 0.47, axis, Vector2(length * 0.57, width),
					leaf, sweep * (1.30 if dry else 0.85), moss)


func _litter(rng: RandomNumberGenerator) -> void:
	for cluster: int in range(31):
		var center := Vector2(rng.randf(), rng.randf())
		for i: int in range(7):
			var axis := Vector2.from_angle(rng.randf() * TAU)
			var drop: Vector2 = center + axis * rng.randf_range(0.014, 0.104)
			var leaf: Color = Palette.color_at(Kind.LEAF_LITTER, rng.randf_range(0.43, 0.99))
			if i % 4 == 0:
				leaf = leaf.lerp(Color("#78845a"), 0.46)
			_stroke(drop, axis, Vector2(rng.randf_range(0.012, 0.035), rng.randf_range(0.004, 0.010)),
					leaf, rng.randf_range(-0.75, 0.75), true)


func _canopy(rng: RandomNumberGenerator) -> void:
	for branch: int in range(49):
		var root := Vector2(rng.randf(), rng.randf())
		var angle: float = rng.randf_range(-PI, PI)
		var axis := Vector2.from_angle(angle)
		var length: float = rng.randf_range(0.05, 0.14)
		_stroke(root + axis * length * 0.44, axis, Vector2(length * 0.70, 0.032),
				Palette.color_at(Kind.LEAF, rng.randf_range(0.15, 0.51)), rng.randf_range(-0.46, 0.46), true)
		_stroke(root + axis * length * 0.43, axis, Vector2(length * 0.58, 0.0041),
				Color("#67634b"), rng.randf_range(-0.95, 0.95), false)
		for leaf_index: int in range(10):
			var side_sign: float = -1.0 if leaf_index % 2 else 1.0
			var distance: float = (float(leaf_index) / 10.0) * length
			var center: Vector2 = root + axis * distance + axis.orthogonal() * side_sign * rng.randf_range(0.009, 0.040)
			var direction: Vector2 = axis.rotated(side_sign * rng.randf_range(0.52, 1.51))
			var leaf: Color = Palette.color_at(Kind.LEAF, rng.randf_range(0.26, 0.99))
			_stroke(center, direction, Vector2(rng.randf_range(0.018, 0.036), rng.randf_range(0.010, 0.021)),
					leaf, rng.randf_range(-0.38, 0.38), true)


func _stroke(center: Vector2, axis: Vector2, radius: Vector2, color: Color, bend: float, leaf: bool) -> void:
	var perpendicular: Vector2 = axis.orthogonal()
	var extent: Vector2 = axis.abs() * radius.x * 1.17 + perpendicular.abs() * radius.y * (1.22 + absf(bend))
	var first := Vector2i(((center - extent) * side).floor())
	var past := Vector2i(((center + extent) * side).ceil())
	for row: int in range(first.y, past.y):
		var wrapped_y: int = posmod(row, side)
		for column: int in range(first.x, past.x):
			var p := Vector2(float(column) / side, float(row) / side)
			var direction: Vector2 = p - center
			var along: float = direction.dot(axis) / radius.x
			if absf(along) >= 1.08:
				continue
			var cross: float = direction.dot(perpendicular) / radius.y - bend * along * along
			var tip: float = clampf(along * 0.5 + 0.5, 0.0, 1.0)
			var profile: float = maxf(0.0, 1.02 - along * along) if leaf else pow(1.0 - tip, 0.62)
			var edge: float = absf(cross) - profile
			var coverage: float = 1.0 - smoothstep(-0.13, 0.16, edge)
			if coverage <= 0.0:
				continue
			var ridge: float = 1.0 - smoothstep(0.04, 0.50, absf(cross + 0.12))
			var polish: float = 0.70 + 0.28 * tip + ridge * (0.19 if leaf else 0.13)
			if leaf:
				polish -= smoothstep(0.58, 0.83, absf(cross) / maxf(profile, 0.26)) * 0.11
			_put(wrapped_y * side + posmod(column, side), color * polish, coverage * opacity,
					(0.53 + ridge * 0.20 + tip * 0.04) if leaf else (0.46 + tip * 0.19 + ridge * 0.08))


func _put(index: int, color: Color, coverage: float, relief: float) -> void:
	var at: int = index * 3
	colors[at] = roundi(lerpf(float(colors[at]), clampf(color.r, 0.0, 1.0) * 255.0, coverage))
	colors[at + 1] = roundi(lerpf(float(colors[at + 1]), clampf(color.g, 0.0, 1.0) * 255.0, coverage))
	colors[at + 2] = roundi(lerpf(float(colors[at + 2]), clampf(color.b, 0.0, 1.0) * 255.0, coverage))
	height[index] = lerpf(height[index], maxf(height[index], relief), coverage)
