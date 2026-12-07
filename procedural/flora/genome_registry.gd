extends RefCounted
## Shared species definitions. Relationships and regional candidates hold references to the same genome.

const Genome = preload("res://procedural/flora/plant_genome.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const Atlas = preload("res://procedural/biomes/regional_biome_atlas.gd")
const Form = Genome.Visual.Form
const FAMILIES := ["Copas expansivas", "Árvores verticais", "Árvores pendentes", "Multitroncos", "Coníferas",
		"Arbustos lenhosos", "Arbustos floridos", "Gramíneas", "Ervas", "Rosetas", "Samambaias",
		"Trepadeiras", "Flores radiais", "Flores tubulares", "Cactos colunares", "Cactos globulares",
		"Suculentas", "Musgos", "Aquáticas", "Exóticas"]
const GENERA := ["Alva", "Bruma", "Estela", "Lua", "Âmbar"]
const ECOTYPES := ["Típico", "Xérico", "Ribeirinho"]
const BIOME_CAPACITY: int = 12
const TEMPERATURE_BINS: int = 8
const ARIDITY_BINS: int = 8
const VERSION: int = Seed.FLORA_REGISTRY_VERSION

var world_id: int
var maximum_species: int
var by_id: Dictionary[int, Genome] = {}
var by_genus: Dictionary[int, Array] = {}
var by_biome: Dictionary[int, Array] = {}
var aquatic: Array[Genome] = []
var family_traits: Dictionary[int, Vector4] = {}
var genus_traits: Dictionary[int, Vector4] = {}
var _habitat_bins: Dictionary[int, Array] = {}
var regional: bool


func _init(seed_value: int, capacity: int = 1000) -> void:
	world_id = Seed.derive(seed_value, "flora_world", Vector2i.ZERO, VERSION)
	maximum_species = maxi(1, capacity)


func species_id(serial: int) -> int:
	# Legacy IDs occupy 56 bits. This namespace accepts a stable catalog serial,
	# regardless of family, habitat or the ordering of generated definitions.
	if serial < 0 or serial > 0xffffff:
		return -1
	return (1 << 56) | (world_id << 24) | serial


func register(plant: Genome) -> bool:
	if by_id.has(plant.id) or by_id.size() >= maximum_species or plant.biome < 0 or plant.biome >= BIOME_CAPACITY:
		return false
	plant.family_id = _family(plant)
	var branch: int = Seed.derive(plant.id, "genus", Vector2i(plant.leaf, plant.branching), VERSION) % GENERA.size()
	plant.genus_id = plant.family_id * GENERA.size() + branch
	plant.founder_range_key = Seed.category_key(plant.id, "flora_range", Seed.FLORA_VERSION)
	if not family_traits.has(plant.family_id):
		family_traits[plant.family_id] = _traits(plant.family_id, "family_traits")
	if not genus_traits.has(plant.genus_id):
		genus_traits[plant.genus_id] = family_traits[plant.family_id].lerp(_traits(plant.genus_id, "genus_traits"), 0.30)
	plant.ancestry = genus_traits[plant.genus_id].lerp(_traits(plant.id, "species_traits"), 0.24)
	plant.biome_affinities.resize(BIOME_CAPACITY)
	plant.biome_affinities[plant.biome] = 1.0
	if plant.biome == 0 and plant.drought_resistance >= 0.44 and plant.specialization >= 0.70:
		plant.biome_affinities[1] = lerpf(0.57, 0.76, plant.drought_resistance)
	elif plant.biome == 1 and plant.functional_type != Genome.Type.SUCCULENT and plant.temperature.x <= 0.70:
		plant.biome_affinities[0] = lerpf(0.73, 0.60, plant.drought_resistance)
	if regional:
		var source: Vector4 = Atlas.ENVIRONMENT[plant.biome]
		for biome: int in range(BIOME_CAPACITY):
			if plant.biome_affinities[biome] > 0.0:
				continue
			var candidate: Vector4 = Atlas.ENVIRONMENT[biome]
			var difference: float = absf(source.x - candidate.x) + absf(source.y - candidate.y) * 0.70 \
					+ absf(source.z - candidate.z) * 0.0025
			var tolerance: float = 0.29 + plant.drought_resistance * 0.12
			if difference < tolerance and (plant.functional_type != Genome.Type.AQUATIC or candidate.y > 0.49):
				plant.biome_affinities[biome] = lerpf(0.87, 0.48, difference / tolerance)
	by_id[plant.id] = plant
	if plant.functional_type == Genome.Type.AQUATIC:
		aquatic.append(plant)
	_append(by_genus, plant.genus_id, plant)
	for biome: int in range(BIOME_CAPACITY):
		if plant.biome_affinities[biome] > 0.0:
			_append(by_biome, biome, plant)
	if plant.biome < 2:
		_index(plant)
	return true


static func genus_name(genus: int) -> String:
	return "%s · %s" % [FAMILIES[floori(float(genus) / GENERA.size())], GENERA[genus % GENERA.size()]]


static func biome_fit(plant: Genome, aridity: float) -> float:
	var origin: float = absf(aridity - float(plant.biome))
	var legacy: float = native_fit(plant, aridity)
	if plant.biome > 1 or plant.biome_affinities.size() < 2:
		return legacy
	var shared: float = plant.biome_affinities[1 - plant.biome] * smoothstep(0.12, 0.86, origin)
	return maxf(legacy, shared)


static func native_fit(plant: Genome, aridity: float) -> float:
	return 1.0 - smoothstep(0.15 * plant.specialization, 0.87 * plant.specialization + 0.03,
			absf(aridity - float(plant.biome)))


func candidates(temperature: float, aridity: float, aquatic: bool) -> Array:
	var heat: int = clampi(floori(temperature * TEMPERATURE_BINS), 0, TEMPERATURE_BINS - 1)
	var dry: int = clampi(floori(aridity * ARIDITY_BINS), 0, ARIDITY_BINS - 1)
	return _habitat_bins.get(_bin_key(heat, dry, aquatic), [])


static func ecotype(aridity: float, bank: float) -> int:
	if bank > 0.54:
		return 2
	return int(aridity > 0.56)


static func variety(plant: Genome, key: Vector2i) -> int:
	return Seed.derive(plant.id, "flora_variety", Vector2i(key.x >> 1, key.y >> 1), VERSION) % 2


static func individual_id(plant: Genome, key: Vector2i, birth: int, slot: int) -> int:
	var location: int = Seed.derive(plant.id, "flora_individual", key, VERSION)
	return (location << 31) | (Seed.derive(plant.id, "flora_birth", Vector2i(birth, slot), VERSION) & 0x7fffffff)


static func phenotype_scale(plant: Genome, local_type: int, individual: int = -1) -> float:
	var variation: float = lerpf(0.91, 1.09, float(individual & 255) / 255.0) if individual >= 0 else 1.0
	return variation * [1.0, 0.94, 1.05][local_type] * lerpf(0.98, 1.02, plant.ancestry.z)


static func phenotype_tint(local_type: int, strain: int) -> Color:
	var habitat: Color = [Color.WHITE, Color(1.05, 1.0, 0.91), Color(0.94, 1.02, 1.05)][local_type]
	var inherited := Color(0.96, 1.015, 1.025) if strain == 1 else Color(1.025, 1.0, 0.97)
	return habitat * inherited


func _index(plant: Genome) -> void:
	var aquatic: bool = plant.functional_type == Genome.Type.AQUATIC
	for heat: int in range(TEMPERATURE_BINS):
		var closest_heat: float = clampf(plant.temperature.x, float(heat) / TEMPERATURE_BINS, float(heat + 1) / TEMPERATURE_BINS)
		if absf(closest_heat - plant.temperature.x) > plant.temperature.y + 0.04:
			continue
		for dry: int in range(ARIDITY_BINS):
			var a: float = biome_fit(plant, float(dry) / ARIDITY_BINS)
			var b: float = biome_fit(plant, float(dry + 1) / ARIDITY_BINS)
			var nearest: float = clampf(float(plant.biome), float(dry) / ARIDITY_BINS, float(dry + 1) / ARIDITY_BINS)
			if maxf(maxf(a, b), biome_fit(plant, nearest)) >= 0.20:
				_append(_habitat_bins, _bin_key(heat, dry, aquatic), plant)


func _traits(id: int, source: String) -> Vector4:
	var rng: RandomNumberGenerator = Seed.generator(world_id ^ id, source, Vector2i.ZERO, VERSION)
	return Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf())


static func _append(index: Dictionary, key: int, plant: Genome) -> void:
	if not index.has(key):
		index[key] = []
	index[key].append(plant)


static func _bin_key(heat: int, dry: int, aquatic: bool) -> int:
	return (heat * ARIDITY_BINS + dry) * 2 + int(aquatic)


static func _family(plant: Genome) -> int:
	var form: int = plant.visual.form if plant.visual != null else -1
	match plant.functional_type:
		Genome.Type.TREE:
			if form == Form.CONE:
				return 4
			if form == Form.WEEPING:
				return 2
			if plant.visual != null and plant.visual.trunk_count > 1:
				return 3
			return int(form == Form.SPIRE)
		Genome.Type.SHRUB:
			return 5 + int(plant.flower >= 4)
		Genome.Type.GRASS:
			return 7
		Genome.Type.HERB:
			return 9 if form == Form.ROSETTE else (10 if form == Form.FERN else 8)
		Genome.Type.VINE:
			return 11
		Genome.Type.FLOWER:
			return 12 + int(form in [Form.TRUMPET, Form.BELL, Form.RACEME])
		Genome.Type.SUCCULENT:
			return 14 if form == Form.COLUMN else (15 if form == Form.GLOBE else 16)
		Genome.Type.MOSS:
			return 17
		Genome.Type.AQUATIC:
			return 18
	return 19
