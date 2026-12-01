extends RefCounted


static func accumulate(order: PackedInt32Array, downstream: PackedInt32Array,
		inputs: PackedFloat32Array, retain: PackedFloat32Array) -> PackedFloat32Array:
	var flow: PackedFloat32Array = inputs.duplicate()
	for i: int in range(order.size() - 1, -1, -1):
		var cell: int = order[i]
		var target: int = downstream[cell]
		if target >= 0:
			flow[target] += flow[cell] * retain[cell]
	return flow
