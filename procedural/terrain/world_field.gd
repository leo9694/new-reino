extends "res://procedural/terrain/height_field.gd"

const Climate = preload("res://procedural/biomes/climate.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Geography = preload("res://procedural/terrain/world_geography.gd")
const TRAIL_DIRECTION := Vector2(0.65, 0.76)

var climate: Climate
var geography: Geography
var _continental: FastNoiseLite
var _ridges: FastNoiseLite
var _regional: FastNoiseLite
var _local: FastNoiseLite
var _wind: FastNoiseLite
var _warp: FastNoiseLite
var _paint: FastNoiseLite
var _substrate: FastNoiseLite
var _height_scale: float
var _trail_offset: float
var _inland_safe: float
var uses_regional_landforms: bool


func _init(settings: Settings, regional_atlas: Climate.Atlas = null) -> void:
	super(settings, false)
	geography = Geography.new(settings)
	_inland_safe = minf(geography.half_extent.x, geography.half_extent.y) * Geography.INLAND * 0.7071
	climate = Climate.new(settings)
	uses_regional_landforms = settings.regional_version >= Seed.REGIONAL_LANDSCAPE_VERSION
	if settings.regional_version > 0:
		climate.atlas = regional_atlas if regional_atlas != null else Climate.Atlas.new(settings)
	_height_scale = settings.amplitude
	var scale: float = settings.geography_scale
	_continental = _noise(settings, "continental", 0.00155 / scale, 2)
	_ridges = _noise(settings, "ranges", 0.0042 / scale, 2, FastNoiseLite.FRACTAL_RIDGED)
	_regional = _noise(settings, "foothills", settings.frequency * 0.80 / scale, settings.octaves)
	_local = _noise(settings, "surface", settings.frequency * 3.7 / scale, 1)
	_wind = _noise(settings, "sand", settings.frequency * 1.4 / scale, 2)
	_warp = _noise(settings, "bend", 0.0044 / scale, 1)
	_paint = _noise(settings, "ground_color", 0.074 / scale, 3)
	_substrate = NoiseFactory.create(settings.world_seed, "substrato", 0.038, 2,
			FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.FRACTAL_FBM, Seed.BIOME_DETAIL_VERSION)
	_trail_offset = float(Seed.derive(settings.world_seed, "footpaths", Vector2i.ZERO, Seed.LANDSCAPE_VERSION) % 8041)


func height(x: float, z: float) -> float:
	if maxf(absf(x), absf(z)) <= _inland_safe:
		return _local_height(x, z)
	if geography.oceanward(Vector2(x, z)):
		return Geography.SHELF
	return geography.surface(Vector2(x, z), _local_height(x, z))


func _local_height(x: float, z: float) -> float:
	var continental: float = _continental.get_noise_2d(x + 310.0, z - 177.0)
	var mountain: float = Math.smooth_range(continental, 0.025, 0.57)
	var span: float = _warp.get_noise_2d(x, z) * 25.0
	var regions: float = _regional.get_noise_2d(x + span, z - span * 0.72)
	var ranges: float = _ridges.get_noise_2d(x, z) * 0.5 + 0.5
	var grain: float = _local.get_noise_2d(x, z) * 0.037
	var foothill: float = Math.smooth_range(ranges, 0.25, 0.85)
	var base: float = continental * 0.91 + mountain * lerpf(ranges, foothill, 0.45) * 1.34
	var valley: float = 1.0 - Math.smooth_range(absf(regions + 0.06), 0.0, 0.20)
	var ledge: float = Math.smooth_range(ranges + regions * 0.39, 0.66, 0.77)
	var bluff: float = Math.smooth_range(continental + regions * 0.30, -0.09, 0.26)
	var meadow: float = regions * lerpf(0.37, 0.66, mountain) - valley * 0.09 + ledge * bluff * 0.28 + grain * 0.61
	var wind_x: float = x * 0.79 + z * 0.61
	var wind_z: float = z * 0.79 - x * 0.61
	var dune: float = _wind.get_noise_2d(wind_x * 1.52 + span * 1.18, wind_z * 0.24)
	var gully: float = 1.0 - Math.smooth_range(absf(regions + 0.10), 0.0, 0.16)
	var crest: float = dune + 0.44 * dune * dune
	var escarpment: float = Math.smooth_range(ranges + regions * 0.14, 0.54, 0.76)
	var mesa: float = Math.smooth_range(ranges + regions * 0.29, 0.68, 0.80)
	var desert: float = crest * 0.43 + regions * 0.15 + lerpf(escarpment, mesa, 0.67) * (0.10 + mountain * 0.29)
	desert -= gully * (0.075 + mountain * 0.32)
	desert += grain * 0.29
	var terrain_height: float = _height_scale * (base + lerpf(meadow, desert, climate.desert_weight(x, z)))
	if climate.atlas != null:
		var profile: Vector4 = climate.atlas.field_at(Vector2(x, z))
		terrain_height = terrain_height * profile.w + profile.z
		if uses_regional_landforms:
			var forms: Vector4 = climate.atlas.landforms_at(Vector2(x, z))
			if forms.y > 0.001:
				var large_dune: float = _wind.get_noise_2d(wind_x * 0.49 + span * 0.38, wind_z * 0.15)
				terrain_height += forms.y * (large_dune * 19.0 - gully * 6.5 + mesa * 6.0)
			terrain_height += forms.z * (foothill * 33.0 + ledge * 38.0 - valley * 17.0)
			terrain_height -= forms.w * (terrain_height - profile.z) * 0.54
			var channels: float = smoothstep(0.025, 0.22, absf(regions + 0.035))
			var wetland: float = -12.0 + regions * 4.0 + foothill * 4.5 + channels * 2.4
			terrain_height = lerpf(terrain_height, wetland, forms.x * 0.93)
	var shore_guard: float = Geography.SEA_LEVEL + 6.0
	if terrain_height < shore_guard:
		# Only the continental mask opens the ocean. Deep inland valleys remain above it.
		return shore_guard - 5.0 * (1.0 - exp((terrain_height - shore_guard) / 5.0))
	return terrain_height


func trail(x: float, z: float, slope: float, desert: float) -> float:
	# Global winding ribbons read as footpaths on meadows and faint washes in arid terrain.
	if slope >= 0.18:
		return 0.0
	var across: float = x * TRAIL_DIRECTION.y - z * TRAIL_DIRECTION.x + _trail_offset
	var along: float = x * TRAIL_DIRECTION.x + z * TRAIL_DIRECTION.y
	across += sin(along * 0.021 + _trail_offset) * 15.0 + sin(along * 0.059) * 3.2
	var edge: float = absf(fposmod(across + 57.0, 114.0) - 57.0)
	if edge >= 4.36:
		return 0.0
	var width: float = lerpf(2.9, 3.9, desert) + sin(along * 0.077) * 0.46
	return (1.0 - Math.smooth_range(edge, width * 0.29, width)) * (1.0 - Math.smooth_range(slope, 0.038, 0.18))


func view_heading(point: Vector2) -> Vector2:
	var eye: float = height(point.x, point.y)
	var best := Vector2.UP
	var best_score: float = -INF
	for i: int in range(16):
		var direction := Vector2.from_angle(i * TAU / 16.0)
		var side := Vector2(-direction.y, direction.x)
		var close: Vector2 = point + direction * 16.0
		var middle: Vector2 = point + direction * 44.0
		var left: Vector2 = middle - side * 27.0
		var right: Vector2 = middle + side * 27.0
		var far: Vector2 = point + direction * 96.0
		var foreground: float = height(close.x, close.y) - eye
		var opening: float = height(middle.x, middle.y)
		var banks: float = height(left.x, left.y) + height(right.x, right.y) - opening * 2.0
		var backdrop: float = height(far.x, far.y) - opening
		var score: float = clampf(banks, -12.0, 12.0) * 0.58 + clampf(backdrop, -12.0, 12.0) * 0.52
		score -= maxf(foreground, 0.0) * 1.4 + absf(foreground + 1.6) * 0.26
		if score > best_score:
			best_score = score
			best = direction
	return best


func tint(x: float, z: float) -> float:
	var broad: float = _regional.get_noise_2d(x * 0.81 - 52.0, z * 0.72 + 84.0)
	var skew: float = _warp.get_noise_2d(x + 37.0, z - 29.0)
	var wash: float = _paint.get_noise_2d(x + broad * 12.0, z + skew * 15.0)
	return Math.unit_range(wash * 0.58 + broad * 0.64, -0.40, 0.40)


func substrate(x: float, z: float, environment: Climate.Sample, trail_mask: float) -> float:
	var pocket: float = _substrate.get_noise_2d(x + 46.0, z - 71.0)
	if environment.desert > 0.5:
		var flat: float = 1.0 - smoothstep(0.08, 0.24, environment.slope)
		return smoothstep(-0.33, 0.44, pocket + trail_mask * 0.34) * flat
	var damp: float = smoothstep(0.30, 0.73, environment.humidity)
	return smoothstep(-0.18, 0.48, pocket + damp * 0.21) * (1.0 - trail_mask) * (1.0 - environment.exposure)


static func _noise(settings: Settings, category: String, frequency: float, octaves: int,
		fractal: FastNoiseLite.FractalType = FastNoiseLite.FRACTAL_FBM) -> FastNoiseLite:
	return NoiseFactory.create(settings.world_seed, category, frequency, octaves,
			FastNoiseLite.TYPE_SIMPLEX_SMOOTH, fractal, Seed.STREAM_VERSION)
