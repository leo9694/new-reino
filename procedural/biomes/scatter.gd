extends RefCounted

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Climate = preload("res://procedural/biomes/climate.gd")
const Math = preload("res://core/mathematics/world_math.gd")
const NoiseFactory = preload("res://procedural/noise/natural_noise.gd")
const Crystals = preload("res://procedural/geometry/crystal_models.gd")
const Signature = preload("res://procedural/geometry/signature_plants.gd")
const Aquatic = preload("res://procedural/biomes/aquatic_habitat.gd")
const WaterMesh = preload("res://procedural/hydrology/water_mesh_generator.gd")

enum Kind { TREE, CACTUS, SHRUB, DRY, GRASS, FLOWER, FOREST_ROCK, DESERT_ROCK, FERN, MUSHROOM, AGAVE, PADDLE_CACTUS,
	CONIFER, TITAN, SWAMP_TREE, LUMINOUS_TREE, LUMINOUS_FLOWER, PALM, REEDS, LUMINOUS_MUSHROOM, LUMINOUS_FERN,
	CRYSTAL, EQUATORIAL_TREE, TEMPERATE_TREE, SAVANNA_TREE, FLOATING_LEAF, GLACIAL_FLOWER, TALL_GRASS, TROPICAL_TREE,
	LUMINOUS_GRASS, SIGNATURE_MID, SIGNATURE_GROUND, AQUATIC }

const VARIANTS: Array[int] = [5, 3, 2, 2, 2, 5, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 2, 2, 2, 2,
	Crystals.BIOME_COUNT * Crystals.RECIPES_PER_BIOME, 3, 3, 3, 2, 2, 2, 3, 2,
	Crystals.BIOME_COUNT * Signature.FORMS_PER_BIOME, Crystals.BIOME_COUNT * Signature.FORMS_PER_BIOME,
	(Aquatic.OCEAN_PROFILE + 1) * Aquatic.FORM_COUNT]
const LEGACY_KIND_COUNT: int = Kind.CONIFER
const CELL_CATEGORIES: Array[String] = ["canopy", "undergrowth", "ground_cover"]

class Placement:
	var transform: Transform3D
	var rank: float
	var tint := Color.WHITE
	var aquatic_flow := Vector2.ZERO

var _groves: FastNoiseLite
var _glades: FastNoiseLite
var _blooms: FastNoiseLite
var _geology: FastNoiseLite
var _seed: int
var _regional_signature_seed: int
var _ecotone_seed: int
var _scale_variation: float
var _clustering: float


func _init(world_seed: int, tree_scale_variation: float = 0.72, clustering: float = 0.70) -> void:
	_seed = world_seed
	_regional_signature_seed = Seed.category_key(world_seed, "regional_signature", Seed.REGIONAL_SIGNATURE_VERSION)
	_ecotone_seed = Seed.category_key(world_seed, "ecotone_flora", Seed.ECOTONE_VERSION)
	_scale_variation = clampf(tree_scale_variation, 0.0, 1.0)
	_clustering = clampf(clustering, 0.0, 1.0)
	# Keep the v2 noise fields so that decorative rocks keep their reserved cells.
	_groves = NoiseFactory.create(_seed, "groves", 0.012, 2, FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
			FastNoiseLite.FRACTAL_FBM, Seed.STREAM_VERSION)
	_geology = NoiseFactory.create(_seed, "outcrops", 0.026, 2, FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
			FastNoiseLite.FRACTAL_FBM, Seed.STREAM_VERSION)
	_glades = NoiseFactory.create(_seed, "glades", 0.0068, 2, FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
			FastNoiseLite.FRACTAL_FBM, Seed.VEGETATION_VERSION)
	_blooms = NoiseFactory.create(_seed, "wildflowers", 0.054, 2, FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
			FastNoiseLite.FRACTAL_FBM, Seed.UNDERGROWTH_VERSION)


func candidate(cell: Vector2i, band: int, key: Vector2i, field: Field, surface: Callable,
		groups: Dictionary[int, Array], pigment_at: Callable, moisture_at: Callable = Callable()) -> void:
	var stride: int = 8 >> band
	var rng: RandomNumberGenerator = Seed.generator(_seed, CELL_CATEGORIES[band], cell, Seed.STREAM_VERSION)
	var roll: float = rng.randf()
	if roll > [0.81, 0.53, 0.73][band]:
		return
	var local: Vector2 = Vector2(cell - key * (Settings.CHUNK_SIZE >> (3 - band))) * stride
	local += Vector2(rng.randf_range(0.20, 0.80), rng.randf_range(0.20, 0.80)) * stride
	var point: Vector2 = Vector2(key) * Settings.CHUNK_SIZE + local
	var geometry: Vector2 = surface.call(local)
	var climate := field.climate.sample(point.x, point.y, geometry.x, geometry.y)
	var geographic_biome: int = climate.biome
	if climate.biome >= 0:
		var selection: float = float(Seed.derive_at(_ecotone_seed, cell + Vector2i(4903, 9727) * band)) / 4294967296.0
		climate.biome = field.climate.atlas.select_flora(point, climate.biome, selection, climate.slope, climate.humidity)
	var desert: bool = rng.randf() < climate.desert
	var path: float = field.trail(point.x, point.y, climate.slope, climate.desert)
	if path > 0.72:
		return

	var growth: float = climate.growth * lerpf(0.82, 1.12, climate.temperature) * (1.0 - path * 0.69)
	var grove: float = Math.smooth_range(_groves.get_noise_2d(point.x, point.y), -0.52, 0.32)
	if band < 2 and _reserved_rock(band, point, roll, desert, growth, grove, climate):
		var stone: int = Kind.DESERT_ROCK if desert else Kind.FOREST_ROCK
		var rock_size: float = rng.randf_range(0.85, 1.95) if band == 0 else rng.randf_range(0.18, 0.58)
		if band == 0:
			rock_size = lerpf(rock_size * 0.89, maxf(rock_size, 1.50), climate.exposure)
		var landmark: bool = band == 0 and (roll < 0.023 or (climate.exposure > 0.37 and roll < 0.095))
		if landmark and climate.biome >= 0:
			var vein: Vector2i = Vector2i((point / 192.0).floor())
			var province: int = Seed.derive(_seed, "crystal_vein", vein, Seed.CRYSTAL_VISUAL_VERSION)
			var rarity: int = Seed.derive(_seed, "crystal_pocket", cell, Seed.CRYSTAL_VISUAL_VERSION) % 100
			var variant: int = crystal_variant(climate.biome, province, rarity, climate.humidity, climate.exposure)
			var mineral_size: float = rock_size * (1.5 if climate.biome in [4, 8, 11] else 0.97)
			_place(groups, Kind.CRYSTAL, variant, local, geometry.x, mineral_size, rng)
		else:
			_place(groups, stone, int(landmark), local, geometry.x, rock_size, rng)
		return
	var moisture: float = moisture_at.call(local) if moisture_at.is_valid() else 0.0
	if moisture < 0.0:
		if climate.biome == 10 and band == 1 and moisture > -0.80:
			if roll < 0.18:
				_place(groups, Kind.REEDS, int(roll > 0.08), local, geometry.x, lerpf(1.0, 1.6, -moisture), rng)
			elif roll < 0.33 and moisture < -0.08 and moisture_at.is_valid():
				_place(groups, Kind.FLOATING_LEAF, int(roll > 0.24), local, geometry.x, lerpf(0.48, 1.21, -moisture), rng)
		return
	var glade: float = Math.smooth_range(_glades.get_noise_2d(point.x, point.y), -0.38, 0.45)
	var patch: float = lerpf(grove, glade, 0.55)
	var marsh: float = moisture * (1.0 - climate.desert)
	var kind: int = _plant_kind(band, point, roll, desert, growth + marsh * 0.21, patch, climate.slope,
			clampf(climate.humidity + marsh * 0.18, 0.0, 1.0), climate.desert)
	if climate.biome >= 2:
		kind = _regional_kind(climate, band, roll, patch, kind)
	var fill_grass: bool = kind == Kind.GRASS
	if band == 2 and (climate.biome == 11 or geographic_biome == 11) and kind in [Kind.GRASS, Kind.DRY]:
		kind = Kind.LUMINOUS_GRASS
	if band == 2 and not desert and path < 0.42 and climate.slope < 0.13 and climate.biome not in [7, 8, 11]:
		_add_wildflowers(groups, cell, local, point, patch, growth, kind == Kind.FLOWER,
				field, surface, moisture_at)
	var version: int = Seed.VEGETATION_VERSION if band == 0 else Seed.UNDERGROWTH_VERSION
	var category: String = CELL_CATEGORIES[band]
	if kind < 0:
		if band != 1 or climate.slope > 0.15 or path > 0.30:
			return
		kind = _biome_detail(point, roll, patch, climate)
		if kind < 0:
			return
		if (climate.biome == 11 or geographic_biome == 11) and kind == Kind.MUSHROOM:
			kind = Kind.LUMINOUS_MUSHROOM
		version = Seed.BIOME_DETAIL_VERSION
		category = "biome_detail"
	var appearance: RandomNumberGenerator = Seed.generator(_seed, category, cell, version)
	if kind == Kind.FLOWER:
		appearance = Seed.generator(_seed, "wildflower_primary", cell, Seed.WILDFLOWER_VERSION)
	elif kind in [Kind.LUMINOUS_MUSHROOM, Kind.LUMINOUS_FERN]:
		appearance = Seed.generator(_seed, "luminous_undergrowth", cell, Seed.LUMINOUS_UNDERGROWTH_VERSION)
	var variant: int = appearance.randi_range(0, VARIANTS[kind] - 1)
	if kind == Kind.DRY:
		variant = int(band == 2)
	if climate.biome >= 0 and not kind in [Kind.REEDS, Kind.FLOATING_LEAF, Kind.LUMINOUS_GRASS]:
		var habitat: float = signature_habitat(climate, patch, marsh)
		var sample_id: int = Seed.derive_at(_regional_signature_seed, cell + Vector2i(71203, -52753) * band)
		if band == 0 and VARIANTS[kind] == 3 and kind != Kind.CACTUS:
			variant = posmod(int(habitat * 3.99) + int(sample_id % 100 < 18), VARIANTS[kind])
		elif band > 0 and _signature_slot(kind, band, sample_id % 100, climate.biome):
			kind = Kind.SIGNATURE_MID if band == 1 else Kind.SIGNATURE_GROUND
			var form: int = signature_form(habitat, sample_id >> 8)
			variant = climate.biome * Signature.FORMS_PER_BIOME + form
	var size: float = _plant_size(kind, variant, patch, appearance)
	if kind == Kind.TITAN and patch > 0.67 and appearance.randf() < 0.16:
		size *= appearance.randf_range(1.68, 2.45)
	if climate.biome == 4 and kind in [Kind.FERN, Kind.FLOWER]:
		size *= 3.3 if kind == Kind.FERN else 2.8
	elif kind == Kind.EQUATORIAL_TREE:
		size *= 1.15
	elif climate.biome in [7, 8] and not is_canopy(kind):
		size *= 0.57
	var placement: Placement = _place(groups, kind, variant, local, geometry.x, size, appearance)
	if climate.biome >= 2:
		placement.tint = placement.tint.lerp(climate.pigment.lightened(0.30), 0.20)
	if kind in [Kind.SIGNATURE_MID, Kind.SIGNATURE_GROUND]:
		var wetness: float = clampf(climate.humidity + marsh * 0.30, 0.0, 1.0)
		var ecotype: Color = Color(1.0, 0.88, 0.72).lerp(Color(0.68, 0.91, 0.94), wetness)
		placement.tint = placement.tint.lerp(ecotype, 0.46)
	if kind in [Kind.GRASS, Kind.LUMINOUS_GRASS]:
		var ground: Color = pigment_at.call(local)
		var multiplier := Color(0.74 + ground.r * 0.32, 0.72 + ground.g * 0.39, 0.78 + ground.b * 0.52)
		placement.tint *= multiplier
		if fill_grass and path < 0.40:
			_fill_grass(groups, variant, local, point, size, patch, climate.desert, field, surface, appearance, multiplier, moisture_at)


static func crystal_variant(biome: int, province: int, rarity: int, humidity: float, exposure: float) -> int:
	var common: int = (province + int(humidity > 0.57) + int(exposure > 0.33)) % 4
	var recipe: int = 5 if rarity < 6 else (4 if rarity < 18 else common)
	return biome * Crystals.RECIPES_PER_BIOME + recipe


func aquatic_candidate(cell: Vector2i, corner: Vector2, origin: Vector2, field: Field, surface: Callable,
		volume: WaterMesh.Volume, bed: WaterMesh.Riverbed, groups: Dictionary[int, Array]) -> void:
	var rng: RandomNumberGenerator = Seed.generator(_seed, "aquatic_cover", cell, Seed.AQUATIC_HABITAT_VERSION)
	var rank: float = rng.randf()
	if rank > 0.79:
		return
	var local: Vector2 = corner + Vector2(rng.randf_range(0.5, 3.5), rng.randf_range(0.5, 3.5))
	var geometry: Vector2 = surface.call(local)
	var salt: bool = geometry.x < Field.Geography.SEA_LEVEL
	var depth: float = Field.Geography.SEA_LEVEL - geometry.x if salt else 0.0
	if not salt and volume != null:
		depth = volume.depth_at(Vector3(local.x, geometry.x, local.y), 1.0, 1.0, 1.0)
	if depth < 0.17 or depth > 22.0 or geometry.y < 0.57:
		return
	var point: Vector2 = origin + local
	var climate: Climate.Sample = field.climate.sample(point.x, point.y, geometry.x, geometry.y)
	var biome: int = field.climate.atlas.select_flora(point, climate.biome, rng.randf(), climate.slope, climate.humidity)
	var river: WaterMesh.Riverbed.Surface = bed.river_at(point.x, point.y) if bed != null and not salt else null
	var current: float = smoothstep(0.01, 1.2, river.discharge) if river != null and river.margin > 0.0 else 0.0
	var habitat: Aquatic.Sample = Aquatic.sample(biome, depth, climate.slope, current < 0.04, salt,
			smoothstep(0.0, 20.0, depth), current, climate.temperature, climate.humidity)
	if biome == 11 and depth > 0.9 and rank < 0.009:
		var crystal: int = biome * Crystals.RECIPES_PER_BIOME + rng.randi_range(0, Crystals.RECIPES_PER_BIOME - 1)
		_place(groups, Kind.CRYSTAL, crystal, local, geometry.x, minf(depth * 0.23, 0.76), rng)
		return
	if rank > habitat.density * 0.59:
		return
	var forms: Array = Aquatic.COMMUNITIES[habitat.profile]
	var form: int = forms[rng.randi_range(0, forms.size() - 1)]
	if form in [Aquatic.Form.FLOATING, Aquatic.Form.EMERGENT] and (depth > 0.76 or current > 0.40):
		form = Aquatic.Form.STEM
	if depth < 1.3 and form == Aquatic.Form.KELP:
		form = Aquatic.Form.BLADE
	var height: float = geometry.x
	var scale_value: float = rng.randf_range(0.63, 1.23)
	if form == Aquatic.Form.FLOATING:
		height += depth - 0.025
	elif form == Aquatic.Form.KELP:
		scale_value = minf(scale_value * lerpf(1.25, 2.1, float(habitat.profile == 4)), depth * 0.32)
	elif form != Aquatic.Form.EMERGENT:
		scale_value = minf(scale_value, depth * 0.93)
	var variant: int = habitat.profile * Aquatic.Form.size() + form
	var placement: Placement = _place(groups, Kind.AQUATIC, variant, local, height, scale_value, rng)
	placement.aquatic_flow = river.flow.normalized() * current if current > 0.04 else Vector2(0.21, 0.09) * (1.1 if salt else 0.28)


static func signature_habitat(climate: Climate.Sample, shade: float, bank: float) -> float:
	var shelter: float = climate.humidity * 0.26 + shade * 0.31 + climate.growth * 0.15
	var basin: float = (1.0 - smoothstep(12.0, 85.0, climate.altitude)) * 0.13 + bank * 0.12
	var exposure: float = climate.exposure * 0.10 + climate.slope * 0.12
	return clampf(smoothstep(0.16, 0.70, shelter + basin - exposure), 0.0, 1.0)


static func signature_form(habitat: float, sample_id: int) -> int:
	var preferred: int = mini(floori(habitat * Signature.FORMS_PER_BIOME), Signature.FORMS_PER_BIOME - 1)
	if sample_id % 100 < 60:
		return [2, 3, 1, 0][preferred]
	return (sample_id >> 7) % Signature.FORMS_PER_BIOME


static func _signature_slot(kind: int, band: int, chance: int, biome: int) -> bool:
	if band == 1:
		if kind in [Kind.LUMINOUS_MUSHROOM, Kind.LUMINOUS_FERN]:
			return chance < 24
		return chance < (57 if biome in [4, 11] else 43)
	if kind == Kind.LUMINOUS_FLOWER:
		return chance < 8
	return chance < (16 if kind in [Kind.DRY, Kind.GLACIAL_FLOWER] else 6)


static func _regional_kind(climate: Climate.Sample, band: int, roll: float, patch: float, fallback: int) -> int:
	var region: int = climate.biome
	var slope_limit: float = 0.31 if region == 3 else 0.20
	if climate.slope > slope_limit:
		return -1
	if band == 0:
		var canopy: float = [0.83, 0.79, 0.42, 0.49, 0.69, 0.0, 0.08, 0.21, 0.45, 0.54][region - 2]
		if roll >= canopy * lerpf(0.30, 0.95, patch):
			return -1
		match region:
			2: return Kind.EQUATORIAL_TREE
			3: return Kind.PALM if roll < 0.27 else Kind.TROPICAL_TREE
			4: return Kind.TITAN
			5: return Kind.TEMPERATE_TREE
			6, 8: return Kind.CONIFER
			9: return Kind.SAVANNA_TREE
			10: return Kind.SWAMP_TREE
			11: return Kind.LUMINOUS_TREE
			_: return Kind.TREE
	if band == 1 and region == 11:
		if roll < lerpf(0.09, 0.32, patch):
			return Kind.LUMINOUS_MUSHROOM
		if roll < lerpf(0.18, 0.43, patch):
			return Kind.LUMINOUS_FERN
	if band == 1 and roll < lerpf(0.07, 0.25, patch):
		match region:
			2, 3, 4, 10: return Kind.FERN
			6, 7, 8: return Kind.SHRUB if roll < 0.08 else -1
	if band == 2:
		if region == 11 and roll < lerpf(0.23, 0.37, 1.0 - patch):
			return Kind.LUMINOUS_FLOWER
		if region in [7, 8]:
			return Kind.GLACIAL_FLOWER if roll < 0.09 else (Kind.DRY if roll < 0.15 else -1)
		if region == 9 and roll < lerpf(0.24, 0.46, patch):
			return Kind.TALL_GRASS
		if region == 3 and roll < 0.25:
			return Kind.FLOWER
	return fallback


func _add_wildflowers(groups: Dictionary[int, Array], cell: Vector2i, local: Vector2, point: Vector2,
		patch: float, growth: float, existing_bloom: bool, field: Field,
		surface: Callable, moisture_at: Callable) -> void:
	var bloom: float = _blooms.get_noise_2d(point.x, point.y)
	var light: float = 1.0 - smoothstep(0.57, 0.80, patch)
	var pocket: float = smoothstep(0.02, 0.42, bloom)
	var chance: float = growth * pocket * light * 0.48
	if existing_bloom:
		chance = maxf(chance, 0.47 * light)
	if chance <= 0.01:
		return
	var rng: RandomNumberGenerator = Seed.generator(_seed, "wildflower_pocket", cell, Seed.WILDFLOWER_VERSION)
	if rng.randf() >= chance:
		return
	# An independent slot inside the same 2 m cell preserves the grass and base flowers.
	var center: Vector2 = (local / 2.0).floor() * 2.0 + Vector2.ONE
	var angle: float = rng.randf_range(0.0, TAU)
	var neighbor: Vector2 = center + Vector2(cos(angle), sin(angle)) * 0.76
	if local.distance_squared_to(neighbor) < 0.18:
		neighbor = center * 2.0 - neighbor
	var ground: Vector2 = surface.call(neighbor)
	var absolute: Vector2 = point + neighbor - local
	var climate := field.climate.sample(absolute.x, absolute.y, ground.x, ground.y)
	if climate.slope >= 0.13 or climate.desert > 0.48:
		return
	if field.trail(absolute.x, absolute.y, climate.slope, climate.desert) > 0.42:
		return
	var moisture: float = moisture_at.call(neighbor) if moisture_at.is_valid() else 0.0
	if moisture < 0.0 or climate.humidity + moisture * 0.18 < 0.34:
		return
	var variant: int = rng.randi_range(0, VARIANTS[Kind.FLOWER] - 1)
	var size: float = _plant_size(Kind.FLOWER, variant, patch, rng) * rng.randf_range(0.83, 1.02)
	_place(groups, Kind.FLOWER, variant, neighbor, ground.x, size, rng)


func _fill_grass(groups: Dictionary[int, Array], variant: int, local: Vector2, point: Vector2,
		size: float, patch: float, aridity: float, field: Field, surface: Callable,
		rng: RandomNumberGenerator, multiplier: Color, moisture_at: Callable) -> void:
	var meadow: float = smoothstep(0.23, 0.70, field.tint(point.x, point.y))
	var extra: int = 1 + roundi(meadow * (2.3 - patch * 0.84))
	var cell_origin: Vector2 = (local / 2.0).floor() * 2.0
	var corner: int = rng.randi_range(0, 3)
	for i: int in range(extra):
		var slot: int = (corner + i) % 4
		var spread := Vector2(0.37 + (slot % 2) * 1.26, 0.37 + float(slot >= 2) * 1.26)
		var neighbor: Vector2 = cell_origin + spread + Vector2(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.15, 0.15))
		if local.distance_squared_to(neighbor) < 0.16:
			continue
		var sample: Vector2 = surface.call(neighbor)
		var absolute: Vector2 = point + neighbor - local
		if sample.y < 0.89 or field.trail(absolute.x, absolute.y, 1.0 - sample.y, aridity) > 0.52:
			continue
		var blade_size: float = size * rng.randf_range(0.83, 1.18)
		# Each slot consumes the same random stream even if its tuft is flooded.
		var blade: Placement = _make_placement(Kind.GRASS, variant, neighbor, sample.x, blade_size, rng)
		if moisture_at.is_valid() and float(moisture_at.call(neighbor)) < 0.0:
			continue
		var nearby_kind: int = Kind.GRASS
		if field.climate.atlas != null and field.climate.atlas.region_at(absolute) == 11:
			nearby_kind = Kind.LUMINOUS_GRASS
		_append_placement(groups, nearby_kind, variant, blade)
		blade.tint *= multiplier


func _reserved_rock(band: int, point: Vector2, roll: float, desert: bool, growth: float,
		cluster: float, climate: Climate.Sample) -> bool:
	var rocks: float = Math.smooth_range(_geology.get_noise_2d(point.x, point.y), -0.24, 0.54)
	if band == 0:
		var former_cactus: bool = desert and roll < 0.27 * growth and climate.slope < 0.13
		var former_tree: bool = not desert and roll < (0.19 + cluster * 0.78) * growth and climate.slope < 0.16
		return not former_cactus and not former_tree and roll < 0.08 + rocks * (0.11 + climate.exposure * 0.40)
	return roll >= growth * (0.43 if desert else 0.54) and roll < 0.045 + rocks * rocks * (0.17 + climate.exposure * 0.28)


func _plant_kind(band: int, point: Vector2, roll: float, desert: bool, growth: float,
		patch: float, slope: float, humidity: float, aridity: float) -> int:
	match band:
		0:
			if desert:
				growth *= lerpf(0.50, 1.0, aridity)
				return Kind.CACTUS if slope < 0.13 and roll < growth * lerpf(0.17, 0.42, patch) else -1
			var grove_weight: float = Math.smooth_range(patch, 0.38, 0.79)
			var canopy: float = lerpf(0.60, lerpf(0.025, 1.64, grove_weight), _clustering)
			return Kind.TREE if slope < 0.14 and roll < growth * canopy * (1.0 - aridity * 0.44) else -1
		1:
			var edge: float = 1.0 - smoothstep(0.10, 0.39, absf(patch - 0.55))
			var scrub: float = lerpf(0.08, 0.19, aridity) if desert else lerpf(0.39, 0.12 + edge * 0.51, _clustering)
			if roll < growth * scrub:
				return Kind.DRY if desert else Kind.SHRUB
		2:
			if desert:
				return Kind.DRY if roll < growth * (0.07 + patch * 0.13) * lerpf(0.55, 1.0, aridity) else -1
			var bloom: float = _blooms.get_noise_2d(point.x, point.y)
			var flower_patch: float = smoothstep(0.09, 0.50, bloom)
			var light: float = 1.0 - smoothstep(0.65, 0.84, patch)
			if slope < 0.14 and humidity > 0.35 and roll < growth * flower_patch * light * 0.87:
				return Kind.FLOWER
			var meadow_growth: float = growth * lerpf(1.66, 0.78, patch)
			meadow_growth += (1.0 - smoothstep(0.03, 0.11, slope)) * humidity * 0.15
			if roll < meadow_growth:
				return Kind.GRASS
	return -1


func _biome_detail(point: Vector2, roll: float, patch: float, climate: Climate.Sample) -> int:
	var pocket: float = _blooms.get_noise_2d(point.x - 173.0, point.y + 63.0)
	if climate.desert < 0.38:
		var shade: float = smoothstep(0.31, 0.76, patch)
		var fern: float = smoothstep(0.35, 0.64, climate.humidity) * shade
		var fungi: float = smoothstep(-0.14, 0.28, pocket) * shade
		if roll < 0.28 * fungi * (1.0 - climate.desert):
			return Kind.MUSHROOM
		if roll < (0.10 + fern * 0.32) * (1.0 - climate.desert) and pocket > -0.12:
			return Kind.FERN
	elif climate.desert > 0.62:
		var edge: float = smoothstep(0.06, 0.30, climate.exposure)
		var basin: float = smoothstep(-0.33, 0.27, pocket + patch * 0.24)
		if roll < (0.11 + edge * 0.20) * climate.desert and pocket < 0.16:
			return Kind.AGAVE
		if roll < (0.05 + basin * 0.26) * climate.desert and climate.slope < 0.10:
			return Kind.PADDLE_CACTUS
	return -1


func _plant_size(kind: int, variant: int, patch: float, rng: RandomNumberGenerator) -> float:
	match kind:
		Kind.TREE:
			return 1.0 + rng.randf_range(-0.28, 0.27) * _scale_variation
		Kind.CACTUS:
			return rng.randf_range(0.73, 1.33)
		Kind.SHRUB:
			return rng.randf_range(0.57, 1.28)
		Kind.FERN, Kind.MUSHROOM, Kind.LUMINOUS_FERN, Kind.LUMINOUS_MUSHROOM:
			return rng.randf_range(0.72, 1.25)
		Kind.AGAVE, Kind.PADDLE_CACTUS:
			return rng.randf_range(0.68, 1.27)
		Kind.DRY:
			return rng.randf_range(0.38, 0.76) if variant == 1 else rng.randf_range(0.76, 1.25)
		_:
			return rng.randf_range(0.72, 1.23) * lerpf(0.67, 1.10, patch)


func _place(groups: Dictionary[int, Array], kind: int, variant: int, local: Vector2,
		height: float, size: float, rng: RandomNumberGenerator) -> Placement:
	var placement: Placement = _make_placement(kind, variant, local, height, size, rng)
	_append_placement(groups, kind, variant, placement)
	return placement


func _make_placement(kind: int, variant: int, local: Vector2, height: float, size: float,
		rng: RandomNumberGenerator) -> Placement:
	var rock: bool = is_rock(kind)
	var embed: float = size * 0.14 if rock else 0.045
	var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
	var proportions := Vector3(rng.randf_range(0.81, 1.13), rng.randf_range(0.84, 1.20), rng.randf_range(0.80, 1.22))
	var placement := Placement.new()
	placement.rank = rng.randf()
	if not rock:
		var leaning: float = _scale_variation if kind == Kind.TREE else (0.71 if kind == Kind.GRASS else 0.33)
		basis = basis.rotated(basis.x, rng.randf_range(-0.13, 0.13) * leaning)
		if kind == Kind.TREE:
			proportions = Vector3.ONE.lerp(proportions, _scale_variation)
		placement.tint = Color(rng.randf_range(0.86, 1.0), rng.randf_range(0.89, 1.0), rng.randf_range(0.84, 1.0))
		if kind == Kind.GRASS:
			placement.tint = placement.tint.lerp(Color("#abc879") if variant == 0 else Color("#83aa85"), placement.rank * 0.36)
	placement.transform = Transform3D(basis.scaled_local(proportions * size), Vector3(local.x, height - embed, local.y))
	return placement


static func _append_placement(groups: Dictionary[int, Array], kind: int, variant: int, placement: Placement) -> void:
	var batch: int = kind + variant * VARIANTS.size()
	if not groups.has(batch):
		groups[batch] = []
	groups[batch].append(placement)


static func kind_of(batch: int) -> int:
	return batch % VARIANTS.size()


@warning_ignore("integer_division")
static func variant_of(batch: int) -> int:
	return batch / VARIANTS.size()


static func is_rock(kind: int) -> bool:
	return kind in [Kind.FOREST_ROCK, Kind.DESERT_ROCK, Kind.CRYSTAL]


static func is_biome_detail(kind: int) -> bool:
	return kind >= Kind.FERN and kind != Kind.LUMINOUS_GRASS and not is_canopy(kind)


static func is_canopy(kind: int) -> bool:
	return kind in [Kind.TREE, Kind.CACTUS, Kind.CONIFER, Kind.TITAN, Kind.SWAMP_TREE, Kind.LUMINOUS_TREE,
			Kind.PALM, Kind.EQUATORIAL_TREE, Kind.TEMPERATE_TREE, Kind.SAVANNA_TREE, Kind.TROPICAL_TREE]


static func ecological_kind(kind: int, variant: int = 0) -> int:
	if kind == Kind.SIGNATURE_MID:
		return [Kind.FERN, Kind.FLOWER, Kind.SHRUB, Kind.SHRUB][variant % Signature.FORMS_PER_BIOME]
	if kind == Kind.SIGNATURE_GROUND:
		return Kind.FLOWER if variant % Signature.FORMS_PER_BIOME == 3 else Kind.GRASS
	if kind == Kind.LUMINOUS_FERN:
		return Kind.FERN
	if kind >= Kind.CONIFER:
		if kind in [Kind.TALL_GRASS, Kind.LUMINOUS_GRASS]:
			return Kind.GRASS
		return Kind.FLOWER if kind in [Kind.LUMINOUS_FLOWER, Kind.GLACIAL_FLOWER] else Kind.TREE
	return kind
