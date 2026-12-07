extends RefCounted

enum Type { TREE, SHRUB, GRASS, FLOWER, HERB, VINE, MOSS, AQUATIC, SUCCULENT, EXOTIC }
enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }
enum Dispersal { WIND, WATER, GRAVITY, CREEPING, VEGETATIVE }

const TYPES: Array[String] = ["Árvore", "Arbusto", "Gramínea", "Flor", "Erva", "Trepadeira",
		"Musgo", "Aquática", "Suculenta", "Exótica"]
const RARITIES: Array[String] = ["Comum", "Incomum", "Rara", "Épica", "Lendária"]

const Visual = preload("res://procedural/flora/visual_genome.gd")

var visual: Visual
var id: int
var name: String
var family: String
var biome: int
var family_id: int
var genus_id: int
var ancestry := Vector4(0.5, 0.5, 0.5, 0.5)
var biome_affinities := PackedFloat32Array()
var founder_range_key: int = -1
var light_emission: float
var aquatic_form: int = -1
var aquatic_alga: bool
var aquatic_traits: Vector4
var frost_tolerance: float
var functional_type: Type
var rarity: Rarity
var dispersal: Dispersal
var height_m: Vector2
var life_days: int
var maturity_days: int
var growth: float
var reproduction: float
var water: float
var light: float
var nutrients: float
var drought_resistance: float
var shade_tolerance: float
var temperature: Vector2
var altitude_m: Vector2
var slope_limit: float
var roots: float
var competition: float
var biomass: float
var specialization: float
var pioneer: float
var trunk: int
var branching: int
var leaf: int
var crown: int
var flower: int
var fruit: int
var pigment: Color
var material: int
var phenology := Vector4(0.30, 0.25, 0.5, 0.64)
