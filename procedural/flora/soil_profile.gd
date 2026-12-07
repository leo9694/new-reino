extends RefCounted
## Hydraulic parameters derived in global coordinates.

enum Kind { SAND, CLAY, LOAM, SILT, ROCK, ORGANIC, ALLUVIAL, COMPACT, ARID }
const LABELS: Array[String] = ["Arenoso", "Argiloso", "Franco", "Siltoso", "Rochoso",
		"Orgânico", "Aluvial", "Compactado", "Árido"]

var texture: Vector3
var rock: float
var depth: float
var porosity: float
var permeability: float
var compaction: float
var capacity: Vector2
var field_capacity: Vector2
var wilting: Vector2
var kind: Kind


static func sample(point: Vector2, seed: int, slope: float, desert: float, humidity: float,
		bank: float, altitude: float, biome: int = -1) -> RefCounted:
	var result := new()
	var offset: float = float(posmod(seed, 65521)) * 0.037
	var geology: float = 0.5 + 0.28 * sin(point.x * 0.004 + offset) * cos(point.y * 0.0031 - offset)
	geology += 0.15 * sin(point.y * 0.012 + point.x * 0.004 + offset)
	var sand: float = 0.18 + desert * 0.52 + geology * 0.18
	var clay: float = 0.16 + (1.0 - geology) * 0.57 + humidity * 0.17
	var silt: float = 0.24 + bank * 0.55 + humidity * 0.18 - desert * 0.13
	if biome == 10:
		clay *= 1.45
		silt *= 1.30
	elif biome in [7, 8]:
		sand *= 1.22
	result.texture = Vector3(sand, clay, silt) / (sand + clay + silt)
	result.rock = clampf(slope * 0.72 + smoothstep(30.0, 130.0, altitude) * 0.35, 0.0, 0.85)
	result.compaction = clampf(result.texture.y * 0.52 + (1.0 - humidity) * 0.22 - bank * 0.09, 0.0, 0.75)
	result.depth = clampf(0.26 + humidity * 0.73 + bank * 0.31 - result.rock * 0.67, 0.14, 1.20)
	if biome in [7, 8]:
		result.depth *= 0.62
	result.porosity = 0.34 + result.texture.y * 0.27 + humidity * 0.09 - result.compaction * 0.13
	result.permeability = clampf(0.14 + result.texture.x * 0.76 - result.compaction * 0.39, 0.07, 0.70)
	if biome == 10:
		result.permeability *= 0.56
	var storage: float = result.porosity * result.depth * (1.0 - result.rock) * 1000.0
	result.capacity = Vector2(0.39, 0.61) * storage
	result.field_capacity = result.capacity * (0.53 + result.texture.y * 0.25)
	result.wilting = result.capacity * (0.11 + result.texture.y * 0.22)
	result.kind = _kind(result.rock, result.compaction, result.texture, bank, desert, humidity)
	return result


static func _kind(rock: float, compaction: float, texture: Vector3, bank: float, desert: float, humidity: float) -> Kind:
	if rock > 0.49:
		return Kind.ROCK
	if bank > 0.59:
		return Kind.ALLUVIAL
	if desert > 0.89 and humidity < 0.28:
		return Kind.ARID
	if desert > 0.68:
		return Kind.SAND
	if humidity > 0.79:
		return Kind.ORGANIC
	if compaction > 0.45:
		return Kind.COMPACT
	if texture.y > 0.45:
		return Kind.CLAY
	if texture.z > 0.37:
		return Kind.SILT
	return Kind.LOAM
