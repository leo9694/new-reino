extends RefCounted

const Genome = preload("res://procedural/flora/plant_genome.gd")
enum Stage { SEED, GERMINATION, YOUNG, ADULT, OLD, DEAD, DECOMPOSITION }

var id: int
var species: int
var position: Vector2
var age_days: int
var development_days: float
var stage: Stage
var health: float = 0.72
var biomass: float
var vigor: float = 0.72
var water_stress: float
var reproductive: bool
var updated_day: int


func advance(genome: Genome, habitat: float, soil_water: float, days: int) -> void:
	age_days += days
	updated_day += days
	if stage >= Stage.DEAD:
		stage = Stage.DECOMPOSITION
		biomass *= exp(-0.012 * days)
		return
	water_stress = lerpf(water_stress, 1.0 - smoothstep(0.06, genome.water, soil_water + 0.15 * genome.drought_resistance),
			1.0 - exp(-0.035 * days)) if genome.functional_type != Genome.Type.AQUATIC else 0.0
	vigor = clampf(habitat * (1.0 - 0.35 * water_stress), 0.0, 1.0)
	health = lerpf(health, vigor, 1.0 - exp(-0.009 * days))
	reproductive = false
	if age_days >= genome.life_days or (stage != Stage.SEED and health < 0.095 and age_days > 20):
		stage = Stage.DEAD
		return
	if habitat >= 0.16:
		development_days += days * clampf(vigor * 1.5, 0.0, 1.0)
	if development_days < 4.0:
		stage = Stage.SEED
	elif development_days < 12.0:
		stage = Stage.GERMINATION
	elif development_days < genome.maturity_days:
		stage = Stage.YOUNG
	elif age_days < genome.life_days * 0.76:
		stage = Stage.ADULT
	else:
		stage = Stage.OLD
	var target: float = genome.biomass * smoothstep(4.0, float(genome.maturity_days), development_days) * vigor
	biomass = lerpf(biomass, target, 1.0 - exp(-genome.growth * days / maxf(20.0, genome.maturity_days * 0.45)))
	reproductive = stage == Stage.ADULT and health > 0.25
