extends RefCounted

const Seed = preload("res://core/seeds/world_seed.gd")

enum Form { UMBRELLA, SPIRE, CONE, WEEPING, ROUND, LAYERED, SCULPTED,
		CUSHION, CARPET, THICKET, SPIKY, ARCHING, BLADE, SPIKE, ROSETTE, COMPOUND, FERN, LOBED,
		DAISY, TRUMPET, BELL, SPIRAL, RACEME, ORCHID, COLUMN, GLOBE, PADDLES, AGAVE, CREEPER,
		HELIX, CURTAIN, FLOATING, REED, SUBMERGED }
enum Organ { LEAF, BARK, STEM, ROOT, PETAL, FRUIT, SEED, SPINE, SUCCULENT, MOSS, AQUATIC }

const FORM_NAMES := ["Guarda-sol", "Coluna", "Cone", "Pendente", "Arredondada", "Em andares", "Assimétrica",
		"Almofada", "Tapete", "Moita", "Espinhosa", "Arqueada", "Lâmina", "Espiga", "Roseta", "Composta",
		"Samambaia", "Lobada", "Radial", "Trombeta", "Campânula", "Espiral", "Cacho", "Assimétrica floral",
		"Colunar", "Globular", "Segmentada", "Agave", "Rasteira", "Helicoidal", "Cortina",
		"Flutuante", "Emergente", "Submersa"]
const ORGAN_NAMES := ["Folha", "Casca", "Caule", "Raiz", "Pétala", "Fruto", "Semente",
		"Espinho", "Tecido suculento", "Musgo", "Estrutura aquática"]
# Indexed by the biological functional type, whose ordering is versioned independently.
const FORMS := [
	[Form.UMBRELLA, Form.SPIRE, Form.CONE, Form.WEEPING, Form.ROUND, Form.LAYERED, Form.SCULPTED],
	[Form.CUSHION, Form.CARPET, Form.THICKET, Form.SPIKY, Form.ARCHING, Form.SPIRE, Form.WEEPING],
	[Form.BLADE, Form.ARCHING, Form.SPIKE, Form.CARPET],
	[Form.DAISY, Form.TRUMPET, Form.BELL, Form.SPIRAL, Form.RACEME, Form.ORCHID],
	[Form.ROSETTE, Form.COMPOUND, Form.FERN, Form.LOBED, Form.SPIRE],
	[Form.CREEPER, Form.HELIX, Form.CURTAIN],
	[Form.CUSHION, Form.CARPET, Form.LOBED],
	[Form.FLOATING, Form.REED, Form.SUBMERGED],
	[Form.COLUMN, Form.GLOBE, Form.PADDLES, Form.AGAVE, Form.CREEPER],
	[Form.SCULPTED, Form.ORCHID, Form.SPIRAL, Form.TRUMPET, Form.CURTAIN],
]

var signature: int
var form: Form
var trunk_count: int
var forks: int
var bend: float
var spread: float
var leaf_profile: int
var leaf_width: float
var leaf_thickness: float
var phyllotaxis: float
var foliage: float
var petals: int
var inflorescence: int
var fruit_profile: int
var root_count: int
var spines: int
var grain: float
var roughness: float
var aging: float
var palette: PackedColorArray
var organs: PackedInt32Array


static func derive(world_seed: int, id: int, type: int, biome: int, ordinal: int,
		roots: float, leaves: int, branching: int, base: Color) -> RefCounted:
	var result := new()
	var rng: RandomNumberGenerator = Seed.generator(world_seed ^ id, "botanical_anatomy",
			Vector2i(type, ordinal), Seed.FLORA_VISUAL_VERSION)
	result.signature = id
	var forms: Array = FORMS[type]
	result.form = forms[(ordinal + posmod(world_seed, forms.size()) + biome) % forms.size()] as Form
	result.trunk_count = 1 + rng.randi_range(0, 3) if type == 1 else (1 + int(ordinal % 4 == 0) if type == 0 or type == 9 else 1)
	result.forks = clampi(branching + rng.randi_range(1, 4), 3, 9)
	result.bend = rng.randf_range(-0.33, 0.33)
	result.spread = rng.randf_range(0.72, 1.34)
	result.leaf_profile = (leaves + ordinal) % 6
	result.leaf_width = rng.randf_range(0.11, 0.29)
	result.leaf_thickness = rng.randf_range(0.05, 0.29)
	result.phyllotaxis = rng.randf_range(2.16, 2.64)
	result.foliage = rng.randf_range(0.45, 0.92)
	result.petals = rng.randi_range(4, 11)
	result.inflorescence = rng.randi_range(2, 5)
	result.fruit_profile = rng.randi_range(0, 2)
	result.root_count = 2 + roundi(roots * 5.0)
	result.spines = rng.randi_range(2, 8) if type == 8 or result.form == Form.SPIKY else 0
	result.grain = rng.randf_range(0.12, 0.84)
	result.roughness = rng.randf_range(0.58, 0.94) - (0.16 if type == 8 else 0.0)
	result.aging = rng.randf_range(0.65, 1.7)
	result._palette(base, type, biome, rng)
	result.organs = PackedInt32Array([Organ.LEAF])
	if type in [0, 1, 9]:
		result.organs.append_array([Organ.BARK, Organ.ROOT, Organ.FRUIT])
	elif type != 6:
		result.organs.append(Organ.STEM)
	if type in [3, 9] or (type == 1 and result.form in [Form.THICKET, Form.ARCHING]):
		result.organs.append(Organ.PETAL)
	if type == 8:
		result.organs.append(Organ.SUCCULENT)
	if result.spines > 0:
		result.organs.append(Organ.SPINE)
	if type == 6:
		result.organs = PackedInt32Array([Organ.MOSS])
	if type == 7:
		result.organs.erase(Organ.LEAF)
		result.organs.append(Organ.AQUATIC)
	if type == 9 and result.form != Form.SCULPTED:
		result.organs = PackedInt32Array([Organ.LEAF, Organ.STEM, Organ.PETAL])
	if type == 8:
		result.organs.erase(Organ.LEAF)
		result.organs.erase(Organ.STEM)
	result.organs.append(Organ.SEED)
	return result


func _palette(base: Color, type: int, biome: int, rng: RandomNumberGenerator) -> void:
	var foliage_color := Color.from_hsv(fposmod(base.h + rng.randf_range(-0.035, 0.035) - biome * 0.02, 1.0),
			clampf(base.s + 0.11, 0.34, 0.72), clampf(base.v + 0.08, 0.45, 0.83))
	var bark: Color = Color("#654b48").lerp(Color("#b98b5d"), rng.randf_range(0.18, 0.73))
	var accent_hues: Array[float] = [0.045, 0.12, 0.47, 0.57, 0.77, 0.89, 0.96]
	var bloom_hue: float = accent_hues[rng.randi_range(0, accent_hues.size() - 1)]
	var flower := Color.from_hsv(bloom_hue + rng.randf_range(-0.018, 0.018), rng.randf_range(0.35, 0.74), rng.randf_range(0.78, 0.95))
	var fruit := Color.from_hsv(fposmod(bloom_hue + 0.07, 1.0), 0.67, rng.randf_range(0.52, 0.76))
	var skin: Color = foliage_color.lerp(Color("#4b8e86"), 0.41 if type == 8 else 0.26)
	palette = PackedColorArray([foliage_color, bark, foliage_color.darkened(0.16), bark.darkened(0.20),
			flower, fruit, Color("#aa8054").lerp(bark, 0.51), Color("#dec394").lerp(bark, 0.28),
			skin, foliage_color.lerp(Color("#718c45"), 0.38), skin.lerp(Color("#398f86"), 0.44)])


func similarity(other: RefCounted) -> float:
	if form != other.form:
		return 0.0
	var structural: float = absf(spread - other.spread) + absf(bend - other.bend)
	structural += float(absi(trunk_count - other.trunk_count)) * 0.24 + float(absi(forks - other.forks)) * 0.085
	structural += float(absi(leaf_profile - other.leaf_profile)) * 0.085 + absf(foliage - other.foliage) * 0.38
	if Organ.PETAL in organs:
		structural += float(absi(petals - other.petals)) * 0.06 + float(absi(inflorescence - other.inflorescence)) * 0.07
	return clampf(1.0 - structural, 0.0, 1.0)
