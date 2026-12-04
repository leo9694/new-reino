extends RefCounted

const Genome = preload("res://procedural/flora/plant_genome.gd")
const Life = preload("res://procedural/flora/plant_lifecycle.gd")
const Habitat = preload("res://procedural/flora/habitat_suitability.gd")
const Soil = preload("res://procedural/flora/soil_resources.gd")
const Organ = Genome.Visual.Organ

var stage: int
var maturity: float
var age_fraction: float
var health: float = 1.0
var stress: float
var blooming: bool
var fruiting: bool
var dead: bool
var decomposition: float
var seasonal_foliage: float = 1.0
var seasonal_tint := Color.WHITE
var fruit_ripeness: float = 0.5


static func adult_in(plant: Genome, soil: Soil) -> RefCounted:
	var result := new()
	result.stage = 3
	result.age_fraction = 0.34
	result.maturity = 1.0
	result.health = clampf(Habitat.score(plant, soil), 0.0, 1.0)
	result.stress = 1.0 - smoothstep(0.055, plant.water, soil.water + plant.drought_resistance * 0.20)
	if plant.functional_type == Genome.Type.AQUATIC:
		result.stress = 0.0
	result.blooming = result.health > 0.20
	result.fruiting = result.health > 0.34
	return result


static func preview(plant: Genome, age: float, health_value: float, stress_value: float, bloom: bool, fruit: bool,
		dead_value: bool) -> RefCounted:
	var result := new()
	result.age_fraction = clampf(age, 0.0, 1.0)
	result.health = clampf(health_value, 0.0, 1.0)
	result.stress = clampf(stress_value, 0.0, 1.0)
	result.dead = dead_value
	var full: float = float(plant.maturity_days) / plant.life_days
	result.maturity = smoothstep(0.0, full, result.age_fraction)
	result.stage = 0 if result.maturity < 0.05 else (1 if result.maturity < 0.44 else (2 if result.maturity < 0.89 else 3))
	result.blooming = bloom and not result.dead and result.maturity > 0.62
	result.fruiting = fruit and not result.dead and result.maturity > 0.72
	result.decomposition = smoothstep(0.70, 1.0, result.age_fraction) if result.dead else 0.0
	return result


static func from_life(plant: Genome, life: Life, bloom: bool, fruit: bool) -> RefCounted:
	var result := new()
	result.age_fraction = clampf(float(life.age_days) / plant.life_days, 0.0, 1.0)
	result.maturity = clampf(life.development_days / plant.maturity_days, 0.0, 1.0)
	result.health = life.health
	result.stress = life.water_stress
	result.dead = life.stage >= Life.Stage.DEAD
	result.decomposition = (1.0 - clampf(life.biomass / plant.biomass, 0.0, 1.0)) if life.stage == Life.Stage.DECOMPOSITION else 0.0
	match life.stage:
		Life.Stage.SEED: result.stage = 0
		Life.Stage.GERMINATION: result.stage = 1
		Life.Stage.YOUNG: result.stage = 2
		_: result.stage = 3
	result.blooming = bloom and life.reproductive
	result.fruiting = fruit and life.reproductive
	return result


func pigments(plant: Genome) -> PackedColorArray:
	var dna: Genome.Visual = plant.visual
	var mature: PackedColorArray = dna.palette
	var result := PackedColorArray()
	var old: float = smoothstep(0.60, 0.95, pow(age_fraction, dna.aging))
	var strain: float = clampf(stress * (1.0 - plant.drought_resistance * 0.48) + (1.0 - health) * 0.48, 0.0, 1.0)
	for organ: int in range(mature.size()):
		var base: Color = mature[organ]
		var woody: bool = organ in [Organ.STEM, Organ.ROOT, Organ.BARK]
		var young := Color.from_hsv(fposmod(base.h + (dna.leaf_profile - 2.5) * 0.010, 1.0),
				clampf(base.s * (0.79 if woody else 0.91), 0.0, 1.0), minf(1.0, base.v * (1.13 if woody else 1.18)))
		var season := Color.from_hsv(fposmod(base.h + (dna.grain - 0.47) * 0.28, 1.0),
				base.s * (0.85 if woody else 0.73), base.v * (0.83 + dna.foliage * 0.29))
		var color: Color = young.lerp(base, maturity).lerp(season, old * (0.44 if woody else 0.78))
		color = color.lerp(season.darkened(0.23), strain * (0.28 if woody else 0.54))
		if organ == Organ.LEAF:
			color = color.lerp(season, (1.0 - seasonal_foliage) * 0.92)
			color *= Color.WHITE.lerp(seasonal_tint, 0.26 + 0.55 * plant.phenology.z)
		elif organ == Organ.PETAL:
			color *= Color.WHITE.lerp(seasonal_tint, 0.14 + dna.grain * 0.18)
		if organ == Organ.FRUIT and fruiting:
			color = color.lerp(dna.palette[Organ.PETAL], smoothstep(0.18, 0.52, age_fraction) * lerpf(0.24, 0.66, fruit_ripeness))
		if dead:
			var litter: Color = dna.palette[Organ.ROOT].lerp(Color("#57485a"), dna.grain * 0.75)
			color = color.lerp(litter, 0.65 + 0.27 * decomposition)
		result.append(Color(color.r / maxf(base.r, 0.045), color.g / maxf(base.g, 0.045),
				color.b / maxf(base.b, 0.045), 1.0))
	return result
