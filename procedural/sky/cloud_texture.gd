extends RefCounted
## A periodic 3D pigment field shared by all cloud volumes.

const SIDE: int = 32


static func slices() -> Array[Image]:
	var result: Array[Image] = []
	for z: int in range(SIDE):
		var pixels := PackedByteArray()
		pixels.resize(SIDE * SIDE)
		for y: int in range(SIDE):
			for x: int in range(SIDE):
				var p := Vector3(x, y, z) * (TAU / SIDE)
				var swirl: float = sin(p.y * 2.0 + p.z) * 0.68 + cos(p.x - p.y) * 0.38
				var broad: float = sin(p.x * 2.0 + p.z + swirl) * cos(p.z * 2.0 - p.y + swirl)
				var grain: float = cos(p.x * 5.0 + p.y * 3.0 - p.z * 2.0 + swirl) * sin(p.z * 5.0 + p.y * 4.0)
				pixels[y * SIDE + x] = roundi(127.5 + 91.0 * broad + 28.0 * grain)
		result.append(Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_R8, pixels))
	return result
