extends SceneTree

const Horizon = preload("res://rendering/distant_landscape.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")

var _failures: int


func _initialize() -> void:
	var settings := Settings.new()
	settings.world_seed = -930758057
	var field := Field.new(settings)
	var center := Vector2i(-3, 2)
	for radius: int in [1, 2, 4]:
		_verify(field, center, radius)
	var elsewhere: Array = Horizon.build(field, center + Vector2i(9, -4), 2)
	var here: Array = Horizon.build(field, center, 2)
	_check(elsewhere[Mesh.ARRAY_VERTEX] != here[Mesh.ARRAY_VERTEX], "relevo de fundo muda com a região")
	print("Horizonte: %d falhas." % _failures)
	quit(1 if _failures > 0 else 0)


func _verify(field: Field, center: Vector2i, radius: int) -> void:
	var arrays: Array = Horizon.build(field, center, radius)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var origin: Vector2 = Vector2(center) * Horizon.SIZE + Vector2.ONE * (Horizon.SIZE * 0.5)
	var divisions: int = (radius * 2 + 1) * 32
	for i: int in range(divisions * 4):
		var point: Vector3 = vertices[i]
		var world: Vector2 = origin + Vector2(point.x, point.z)
		_check(is_equal_approx(point.y, field.height(world.x, world.y)), "costura coincide com o relevo")
		_check(is_zero_approx(fposmod(world.x, 2.0)) and is_zero_approx(fposmod(world.y, 2.0)),
				"costura compartilha a grade de 2 metros")
	var valid: bool = true
	for i: int in range(0, indices.size(), 3):
		var a: Vector3 = vertices[indices[i]]
		var b: Vector3 = vertices[indices[i + 1]]
		var c: Vector3 = vertices[indices[i + 2]]
		if (c - a).cross(b - a).y <= 0.0:
			valid = false
			break
	_check(valid, "costuras dos anéis apontam para cima")


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		printerr(description)
