extends RefCounted

const Genome = preload("res://procedural/flora/plant_genome.gd")
const Builder = preload("res://procedural/geometry/natural_mesh.gd")
const Models = preload("res://procedural/geometry/vegetation_models.gd")
const Art = preload("res://core/configuration/art_settings.gd")
const Materials = preload("res://procedural/geometry/procedural_material_generator.gd").Kind


static func generate(plant: Genome, look: Art, fallback: Material) -> ArrayMesh:
	var paint := Builder.new()
	paint.material_kind = plant.material
	paint.material_phase = float(plant.leaf) * 0.137 + float(plant.branching) * 0.173
	match plant.functional_type:
		Genome.Type.TREE, Genome.Type.EXOTIC:
			Models.tree(paint, (plant.crown + plant.trunk) % Models.TREES.size(), 0)
		Genome.Type.SHRUB:
			Models.shrub(paint, plant.crown % 2, 0)
		Genome.Type.FLOWER:
			Models.flowers(paint, plant.flower % 3, 0)
		Genome.Type.SUCCULENT:
			match plant.trunk if plant.trunk > 0 else plant.leaf % 3:
				0: Models.cactus(paint, plant.branching % 3, 0)
				1: Models.paddle_cactus(paint, plant.crown % 2, 0)
				_: Models.agave(paint, plant.crown % 2, 0)
		_:
			_ground_plant(paint, plant)
	var mesh: ArrayMesh = paint.surface(fallback, look)
	var data: Array = mesh.surface_get_arrays(0)
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var tags: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	for i: int in range(colors.size()):
		if int(tags[i].x) not in [Materials.BARK, Materials.PETAL]:
			colors[i] = colors[i].lerp(plant.pigment, 0.33)
	data[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	result.surface_set_material(0, fallback)
	return result


static func _ground_plant(paint: Builder, plant: Genome) -> void:
	var aquatic: bool = plant.functional_type == Genome.Type.AQUATIC
	var moss: bool = plant.functional_type == Genome.Type.MOSS
	var vine: bool = plant.functional_type == Genome.Type.VINE
	var blades: int = plant.branching + (7 if moss else 5)
	var tint: Color = plant.pigment.lerp(Color("#48a994"), 0.36) if aquatic else plant.pigment
	for i: int in range(blades):
		var heading: float = i * 2.399963 + plant.crown * 0.54
		var axis := Vector3(cos(heading), 0.0, sin(heading))
		var rise: float = (0.63 + 0.33 * sin(float(i) * 1.8 + plant.leaf)) * (0.38 if moss else 1.0)
		var reach: float = (0.27 + 0.11 * plant.leaf + float(i % 3) * 0.10) * (1.5 if vine or moss else 1.0)
		var base: Vector3 = axis * (0.08 if not moss else 0.21)
		var belly: Vector3 = axis * reach * 0.48 + Vector3.UP * rise * 0.67
		var tip: Vector3 = axis * reach + Vector3.UP * rise
		var span: float = (0.043 + plant.leaf * 0.016) * (2.7 if aquatic or moss else 1.0)
		var leaf_tint: Color = tint.lightened(0.12 * float(i % 3))
		_leaf(paint, base, belly, tip, axis.cross(Vector3.UP) * span, leaf_tint)


static func _leaf(paint: Builder, base: Vector3, belly: Vector3, tip: Vector3, span: Vector3, tint: Color) -> void:
	var center: Vector3 = belly
	var left: Vector3 = belly - span
	var right: Vector3 = belly + span
	var peak: Vector3 = belly + Vector3.UP * span.length() * 0.52
	var back: Vector3 = belly - Vector3.UP * span.length() * 0.23
	var rim: Array[Vector3] = [base, left, tip, right]
	for i: int in range(rim.size()):
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % rim.size()]
		paint.triangle(peak, a, b, (peak + a + b) / 3.0 - center, tint.lightened(0.12))
		paint.triangle(back, b, a, (back + a + b) / 3.0 - center, tint.darkened(0.24))
