extends RefCounted
## Version applies to both the hash and generated world. Bump it for layout changes.

const VERSION: int = 1
const MASK: int = 0xffffffff

static func derive(world_seed: int, category: String, cell: Vector2i = Vector2i.ZERO) -> int:
	var result: int = _mix(VERSION)
	result = _mix(result ^ (world_seed & MASK))
	result = _mix(result ^ ((world_seed >> 32) & MASK))
	for byte: int in category.to_utf8_buffer():
		result = _mix(result ^ byte)
	result = _mix(result ^ (cell.x & MASK))
	return _mix(result ^ (cell.y & MASK))


static func generator(world_seed: int, category: String, cell: Vector2i = Vector2i.ZERO) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = derive(world_seed, category, cell)
	return rng


static func _mix(value: int) -> int:
	value = (((value >> 16) ^ value) * 0x45d9f3b) & MASK
	value = (((value >> 16) ^ value) * 0x45d9f3b) & MASK
	return (value >> 16) ^ value
