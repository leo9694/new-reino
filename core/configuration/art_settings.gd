extends RefCounted

var saturation: float = 1.10
var contrast: float = 1.07
var warmth: float = 0.58
var fog: float = 0.94
var terrain_variation: float = 0.88
var biome_palette: float = 1.0
var transition: float = 1.0
var depth_enabled: bool = true


func paint_signature() -> Array[float]:
	return [saturation, contrast, terrain_variation, biome_palette, transition]


func has_same_pigments(reference: Array[float]) -> bool:
	var current: Array[float] = paint_signature()
	for i: int in range(current.size()):
		if not is_equal_approx(current[i], reference[i]):
			return false
	return true
