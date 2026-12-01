extends RefCounted

const Grid = preload("res://procedural/geometry/height_grid.gd")
const Scatter = preload("res://procedural/biomes/scatter.gd")
const Settings = preload("res://core/configuration/terrain_settings.gd")

const STEP: float = Settings.STEP
const CELLS: int = 32
const OFFSET_Y: float = 0.045

var vertices := PackedVector3Array()
var uv := PackedVector2Array()
var visibility := PackedVector2Array()
var indices := PackedInt32Array()


func stamp(grid: Grid, placement: Scatter.Placement, batch: int, threshold: float) -> void:
	var kind: int = Scatter.kind_of(batch)
	var rock: bool = Scatter.is_rock(kind)
	var canopy: bool = Scatter.is_canopy(kind)
	var shrub: bool = kind == Scatter.Kind.SHRUB or (kind == Scatter.Kind.DRY and Scatter.variant_of(batch) == 0)
	if not (rock or canopy or shrub):
		return
	var dims: Vector3 = placement.transform.basis.get_scale()
	if rock and maxf(dims.x, dims.z) < 0.46:
		return
	var shape := Vector2(1.0, 0.82)
	match kind:
		Scatter.Kind.TREE:
			shape = Vector2(1.32, 1.00)
		Scatter.Kind.CACTUS:
			shape = Vector2(0.74, 0.48)
		Scatter.Kind.DRY, Scatter.Kind.SHRUB:
			shape = Vector2(0.78, 0.64)
	var extent: Vector2 = (shape * Vector2(dims.x, dims.z)).clamp(Vector2(0.32, 0.32), Vector2(1.82, 1.82))
	var origin: Vector3 = placement.transform.origin
	var center := Vector2(origin.x, origin.z)
	center += Vector2(extent.x, -extent.y) * 0.11
	var first: Vector2i = Vector2i(((center - extent) / STEP).floor()).clamp(Vector2i(-1, -1), Vector2i(CELLS, CELLS))
	var past: Vector2i = Vector2i(((center + extent) / STEP).ceil()).clamp(Vector2i.ZERO, Vector2i(CELLS + 1, CELLS + 1))
	var at: int = vertices.size()
	for z: int in range(first.y, past.y + 1):
		for x: int in range(first.x, past.x + 1):
			var point := Vector2(x, z) * STEP
			var texcoord: Vector2 = (point - center) / extent * 0.5 + Vector2(0.5, 0.5)
			vertices.append(Vector3(point.x, grid.lattice_height(x, z) + OFFSET_Y, point.y))
			uv.append(texcoord)
			visibility.append(Vector2(threshold, 0.0 if rock else (1.0 if canopy else 2.0)))
	var width: int = past.x - first.x + 1
	for z: int in range(past.y - first.y):
		for x: int in range(past.x - first.x):
			var home: int = at + z * width + x
			var south: int = home + width
			indices.append_array(PackedInt32Array([home, home + 1, south, home + 1, south + 1, south]))


func build() -> ArrayMesh:
	if indices.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = visibility
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
