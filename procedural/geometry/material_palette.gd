extends RefCounted

const RAMPS: Array = [
	[Color("#385742"), Color("#729653"), Color("#b0bd77")],
	[Color("#3b6659"), Color("#658a50"), Color("#a2b267")],
	[Color("#715c50"), Color("#a78363"), Color("#ccad82")],
	[Color("#a9745e"), Color("#dcac72"), Color("#f3d49b")],
	[Color("#53637c"), Color("#828e94"), Color("#bac0af")],
	[Color("#67443d"), Color("#8b674a"), Color("#c49b70")],
	[Color("#304738"), Color("#688653"), Color("#b2ba7b")],
	[Color("#7d6c52"), Color("#b29b68"), Color("#dac38b")],
	[Color("#416c63"), Color("#698e70"), Color("#a7b287")],
	[Color("#4c4338"), Color("#947450"), Color("#c8a46a")],
	[Color("#a36c54"), Color("#d4a174"), Color("#edc9a1")],
]


static func color_at(kind: int, shade: float) -> Color:
	var ramp: Array = RAMPS[kind]
	var weight: float = clampf(shade, 0.0, 1.0) * 2.0
	var index: int = mini(floori(weight), 1)
	var low: Color = ramp[index]
	return low.lerp(ramp[index + 1], weight - index)
