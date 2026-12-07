extends RefCounted
## Version applies to both the hash and generated world. Bump it for layout changes.

const VERSION: int = 1
const STREAM_VERSION: int = 2
const VEGETATION_VERSION: int = 5
const VEGETATION_WATER_FILTER_VERSION: int = 1
const LANDSCAPE_VERSION: int = 5
const REGIONAL_ATLAS_VERSION: int = 1
const ECOTONE_VERSION: int = 1
const AQUATIC_HABITAT_VERSION: int = 1
const REGIONAL_LANDSCAPE_VERSION: int = 2
const REGIONAL_VEGETATION_VERSION: int = 1
const WORLD_GEOGRAPHY_VERSION: int = 1
const CLIMATE_VERSION: int = 1
const UNDERGROWTH_VERSION: int = 7
const WILDFLOWER_VERSION: int = 1
const BIOME_DETAIL_VERSION: int = 1
const LUMINOUS_UNDERGROWTH_VERSION: int = 1
const NATURE_MESH_VERSION: int = 4
const REGIONAL_SIGNATURE_VERSION: int = 1
const CRYSTAL_VISUAL_VERSION: int = 1
const SKY_VERSION: int = 1
const MATERIAL_VERSION: int = 2
const FLORA_VERSION: int = 1
const FLORA_REGISTRY_VERSION: int = 1
const FLORA_CELL_STATE_VERSION: int = 3
const SOIL_RESOURCE_VERSION: int = 1
const FLORA_VISUAL_VERSION: int = 2
const FLORA_ANATOMY_VERSION: int = 2
const FLORA_PHENOLOGY_VERSION: int = 1
const FLORA_TISSUE_VERSION: int = 1
const HYDROLOGY_VERSION: int = 1
const HYDROLOGY_RUNTIME_VERSION: int = 2
const HYDROLOGY_CHANNEL_VERSION: int = 3
const HYDROLOGY_SECTION_VERSION: int = 3
const MASK: int = 0xffffffff

static func derive(world_seed: int, category: String, cell: Vector2i = Vector2i.ZERO, version: int = VERSION) -> int:
	return derive_at(category_key(world_seed, category, version), cell)


static func category_key(world_seed: int, category: String, version: int = VERSION) -> int:
	var result: int = _mix(version)
	result = _mix(result ^ (world_seed & MASK))
	result = _mix(result ^ ((world_seed >> 32) & MASK))
	for byte: int in category.to_utf8_buffer():
		result = _mix(result ^ byte)
	return result


static func derive_at(category_seed: int, cell: Vector2i) -> int:
	var result: int = _mix(category_seed ^ (cell.x & MASK))
	return _mix(result ^ (cell.y & MASK))


static func generator(world_seed: int, category: String, cell: Vector2i = Vector2i.ZERO, version: int = VERSION) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = derive(world_seed, category, cell, version)
	return rng


static func _mix(value: int) -> int:
	value = (((value >> 16) ^ value) * 0x45d9f3b) & MASK
	value = (((value >> 16) ^ value) * 0x45d9f3b) & MASK
	return (value >> 16) ^ value
