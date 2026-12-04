extends RefCounted
## Stable public IDs. Edible is a view over existing tissues. Seeds use the ecological bank.

const Genome = preload("res://procedural/flora/plant_genome.gd")
enum Kind { EDIBLE, LEAVES, GRASS, FRUIT, SEEDS, NECTAR, WOOD, ROOTS, FLOWERS, ORGANIC,
	HERBS, POLLEN, TUBERS, BARK, RESIN, FIBER, SUCCULENT }
const LABELS: Array[String] = ["Comestível", "Folhas", "Grama", "Frutos", "Sementes", "Néctar",
		"Madeira", "Raízes", "Flores", "Matéria orgânica", "Ervas", "Pólen", "Tubérculos", "Casca",
		"Resina", "Fibras", "Tecidos suculentos"]
const FOOD: Array[int] = [Kind.LEAVES, Kind.GRASS, Kind.FRUIT, Kind.HERBS, Kind.SUCCULENT]
const PERISHABLE: Array[int] = [Kind.FRUIT, Kind.FLOWERS, Kind.NECTAR, Kind.POLLEN]
const STRUCTURAL: Array[int] = [Kind.WOOD, Kind.ROOTS, Kind.BARK, Kind.TUBERS]
const FOLIAGE: Array[int] = [Kind.LEAVES, Kind.GRASS, Kind.HERBS]

var shares: PackedFloat32Array
var _active := PackedInt32Array()
var _seasonal := PackedByteArray()
var _structural := PackedByteArray()
var water: float
var access_height: float
var fiber: float
var defenses: float


static func from_genome(plant: Genome) -> RefCounted:
	var result := new()
	result.shares.resize(LABELS.size())
	var organs: PackedInt32Array = plant.visual.organs
	var type: Genome.Type = plant.functional_type
	result.shares[Kind.ROOTS] = 0.12 + plant.roots * 0.15
	if type == Genome.Type.GRASS:
		result.shares[Kind.GRASS] = 0.57
	elif type == Genome.Type.HERB:
		result.shares[Kind.HERBS] = 0.38
		result.shares[Kind.TUBERS] = plant.roots * 0.10 if plant.roots > 0.45 else 0.0
	elif type == Genome.Type.SUCCULENT:
		result.shares[Kind.SUCCULENT] = 0.49
	elif Genome.Visual.Organ.LEAF in organs:
		result.shares[Kind.LEAVES] = 0.12 + plant.visual.foliage * 0.22
	if Genome.Visual.Organ.BARK in organs:
		result.shares[Kind.WOOD] = 0.37
		result.shares[Kind.BARK] = 0.055
		result.shares[Kind.RESIN] = 0.012 + plant.visual.grain * 0.012
	result.shares[Kind.FIBER] = 0.045 if type in [Genome.Type.GRASS, Genome.Type.VINE] else 0.016
	if Genome.Visual.Organ.PETAL in organs:
		result.shares[Kind.FLOWERS] = 0.068
		result.shares[Kind.NECTAR] = 0.013
		result.shares[Kind.POLLEN] = 0.007
	if Genome.Visual.Organ.FRUIT in organs:
		result.shares[Kind.FRUIT] = 0.13
	var total: float = sum(result.shares)
	if total > 0.93:
		for i: int in range(result.shares.size()):
			result.shares[i] *= 0.93 / total
	for i: int in range(result.shares.size()):
		if result.shares[i] <= 0.0:
			continue
		result._active.append(i)
		result._seasonal.append(3 if i == Kind.FRUIT else (2 if i in PERISHABLE else (1 if i in FOLIAGE else 0)))
		result._structural.append(int(i in STRUCTURAL))
	result.water = 0.88 if type == Genome.Type.SUCCULENT else lerpf(0.38, 0.71, plant.water)
	result.access_height = plant.height_m.x * (0.48 if type == Genome.Type.TREE else 0.22)
	result.fiber = clampf(0.18 + result.shares[Kind.WOOD] + result.shares[Kind.FIBER], 0.0, 1.0)
	result.defenses = 0.7 if Genome.Visual.Organ.SPINE in organs else 0.05
	return result


static func sum(stocks: PackedFloat32Array) -> float:
	var total: float = 0.0
	for stock: float in stocks:
		total += stock
	return total


func food_profile(kind: Kind) -> Dictionary:
	var ready: bool = kind in FOOD or kind in [Kind.SEEDS, Kind.FLOWERS, Kind.NECTAR, Kind.POLLEN, Kind.ROOTS, Kind.TUBERS]
	var sugar: bool = kind in [Kind.FRUIT, Kind.NECTAR, Kind.TUBERS]
	var tag: String = ""
	match kind:
		Kind.GRASS: tag = "pastagem"
		Kind.FRUIT: tag = "frugivoria"
		Kind.SEEDS: tag = "granivoria"
		Kind.NECTAR: tag = "nectarivoria"
		Kind.ROOTS, Kind.TUBERS: tag = "raízes"
		Kind.SUCCULENT: tag = "suculência"
		Kind.LEAVES, Kind.HERBS: tag = "folivoria"
	return {"digestible_mj_kg": (13.0 if sugar else 8.2) * (1.0 - fiber * 0.45) if ready else 0.0,
			"protein": 0.17 if kind in [Kind.LEAVES, Kind.POLLEN, Kind.SEEDS] else 0.04,
			"water": water, "fiber": fiber, "height": access_height, "defenses": defenses, "food_tag": tag,
			"digestibility": 1.0 - fiber * 0.78 if ready else 0.0}


func initial(biomass: float) -> PackedFloat32Array:
	var stocks := PackedFloat32Array()
	stocks.resize(shares.size())
	for slot: int in range(_active.size()):
		if _seasonal[slot] < 2:
			var kind: int = _active[slot]
			stocks[kind] = shares[kind] * biomass * 0.87
	return stocks


func initial_stock(biomass: float, kind: int) -> float:
	return 0.0 if kind in PERISHABLE else shares[kind] * biomass * 0.87


func advance(stocks: PackedFloat32Array, biomass: float, cycle: Vector4, maturity: float, vigor: float,
		days: int) -> float:
	var total: float = 0.0
	for tissue: int in _active:
		total += stocks[tissue]
	if total > biomass and total > 0.0:
		var ratio: float = biomass / total
		for tissue: int in _active:
			stocks[tissue] *= ratio
		total = biomass
	var decayed: float = 0.0
	var free: float = maxf(0.0, biomass - total)
	var foliage: float = lerpf(0.72, 1.0, cycle.w)
	var flowers: float = cycle.y * maturity
	var fruit: float = cycle.z * maturity
	var fast_loss: float = 1.0 - exp(-days * 0.14)
	var leaf_loss: float = 1.0 - exp(-days * 0.022)
	var fast_growth: float = 1.0 - exp(-days * 0.18 * vigor)
	var slow_growth: float = 1.0 - exp(-days * 0.050 * vigor)
	for slot: int in range(_active.size()):
		var tissue: int = _active[slot]
		var form: int = _seasonal[slot]
		var factor: float = 1.0
		match form:
			1: factor = foliage
			2: factor = flowers
			3: factor = fruit
		var target: float = biomass * shares[tissue] * factor
		var stock: float = stocks[tissue]
		if stock > target and form > 0:
			var loss: float = (stock - target) * (fast_loss if form >= 2 else leaf_loss)
			stocks[tissue] = stock - loss
			decayed += loss
		else:
			var regrowth: float = slow_growth if _structural[slot] else fast_growth
			var built: float = minf(free, maxf(0.0, target - stock) * regrowth)
			stocks[tissue] = stock + built
			free -= built
	return decayed
