extends RefCounted
## The depth and supply are provided by terrain and hydrology. This module owns no reservoirs.

const Atlas = preload("res://procedural/biomes/regional_biome_atlas.gd")
enum Water { DRY, RIVER, LAKE, WETLAND, OASIS, COAST, OCEAN, FROZEN }
enum Substrate { SAND, SILT, GRAVEL, ORGANIC, MINERAL }
enum Form { FILAMENT, BLADE, KELP, STEM, ROSETTE, FLOATING, EMERGENT, MOSS, GRASS, FLOWER, SPIRAL, LUMINOUS }
const FORM_COUNT: int = Form.LUMINOUS + 1

const LABELS := ["Solo exposto", "Rio", "Lago", "Pântano", "Oásis", "Costa", "Oceano", "Água congelada"]
const BEDS := ["Areia", "Silte e lama", "Cascalho", "Matéria orgânica", "Mineral"]
const WATER_TINTS := [Color("#4c9290"), Color("#789f8d"), Color("#376e55"), Color("#328f99"), Color("#286e79"),
	Color("#577d72"), Color("#426c83"), Color("#588bad"), Color("#4986a3"), Color("#6c967a"), Color("#485e46"),
	Color("#414d88"), Color("#235b83")]
const BOTTOM_TINTS := [Color("#678573"), Color("#b89965"), Color("#485548"), Color("#829b78"), Color("#466068"),
	Color("#665e47"), Color("#4a5c63"), Color("#889ba8"), Color("#6b7c86"), Color("#998666"), Color("#4c503a"),
	Color("#414660"), Color("#546b75")]
const COMMUNITIES := [[8, 3, 5, 7], [0, 8, 4], [1, 3, 6, 7], [4, 5, 9, 1], [2, 1, 10, 3], [5, 8, 6, 7],
	[8, 0, 7], [0, 7], [0, 8, 4], [8, 6, 9], [6, 7, 5, 3], [11, 10, 9, 7], [2, 1, 0, 10]]
const DENSITY := [0.64, 0.24, 0.79, 0.76, 0.55, 0.59, 0.40, 0.18, 0.30, 0.49, 0.77, 0.67, 0.41]
const OCEAN_PROFILE: int = 12


class Sample:
	var water: Water
	var bed: Substrate
	var profile: int
	var depth: float
	var current: float
	var temperature: float
	var salinity: float
	var turbidity: float
	var light: float
	var oxygen: float
	var density: float
	var tint: Color


static func sample(biome: int, depth: float, slope: float, lake: bool, sea: bool, shore: float,
		current: float, temperature: float, nutrients: float, ice: float = 0.0) -> Sample:
	var result := Sample.new()
	var local: int = clampi(biome, 0, OCEAN_PROFILE - 1)
	var marine: float = smoothstep(0.0, 0.90, shore) if sea else 0.0
	result.profile = OCEAN_PROFILE if marine > 0.73 else local
	result.depth = maxf(depth, 0.0)
	result.temperature = temperature
	# Clear shallows can be saline. Current at a river mouth dilutes the nearshore water.
	result.salinity = lerpf(0.64 - clampf(current, 0.0, 1.0) * 0.46, 1.0, marine) if sea else (0.07 if local == 1 and lake else 0.0)
	result.water = Water.DRY
	if depth > 0.035:
		if sea:
			result.water = Water.OCEAN if marine > 0.73 else Water.COAST
		elif ice > 0.55:
			result.water = Water.FROZEN
		elif local == 10 and current < 0.38:
			result.water = Water.WETLAND
		elif local == 1 and lake:
			result.water = Water.OASIS
		else:
			result.water = Water.LAKE if lake else Water.RIVER
	result.current = clampf(current, 0.0, 1.0)
	var muddy: float = [0.17, 0.13, 0.40, 0.19, 0.31, 0.26, 0.18, 0.12, 0.08, 0.28, 0.63, 0.23][local]
	result.turbidity = lerpf(muddy + nutrients * 0.19 + result.current * 0.10, 0.19, marine)
	result.light = exp(-result.depth * (0.085 + result.turbidity * 0.63)) * lerpf(1.0, 0.28, ice)
	result.oxygen = clampf(0.84 - result.turbidity * 0.53 - depth * 0.012 + result.current * 0.22, 0.10, 1.0)
	result.density = lerpf(DENSITY[local], DENSITY[OCEAN_PROFILE], marine) * smoothstep(0.08, 0.59, result.light)
	result.tint = WATER_TINTS[local].lerp(WATER_TINTS[OCEAN_PROFILE], marine)
	if slope > 0.22 or result.current > 0.55:
		result.bed = Substrate.GRAVEL
	elif local in [7, 8, 11] and marine < 0.45:
		result.bed = Substrate.MINERAL
	elif muddy > 0.47:
		result.bed = Substrate.SILT
	elif muddy > 0.29 and nutrients > 0.32 and marine < 0.35:
		result.bed = Substrate.ORGANIC
	else:
		result.bed = Substrate.SAND
	return result


static func blended_tint(weights: PackedFloat32Array, shore: float, fallback: Color) -> Color:
	if weights.is_empty():
		return fallback
	var tint := Color(0.0, 0.0, 0.0, 0.0)
	for i: int in range(weights.size()):
		tint += WATER_TINTS[i] * weights[i]
	return tint.lerp(WATER_TINTS[OCEAN_PROFILE], smoothstep(0.0, 0.90, shore))
