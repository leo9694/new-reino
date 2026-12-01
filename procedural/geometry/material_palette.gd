extends RefCounted

const RAMPS: Array = [
	[Color("#255c48"), Color("#628f38"), Color("#b7ce65")],
	[Color("#254e4c"), Color("#56824a"), Color("#a8bc65")],
	[Color("#725647"), Color("#a68760"), Color("#d2b483")],
	[Color("#ac795a"), Color("#dbab6b"), Color("#f7d998")],
	[Color("#465c7b"), Color("#7a8796"), Color("#ddd3a9")],
	[Color("#493841"), Color("#88624a"), Color("#c29e72")],
	[Color("#244d49"), Color("#4d853d"), Color("#a5bd58")],
	[Color("#756744"), Color("#ae9254"), Color("#e2c783")],
	[Color("#2c6257"), Color("#60905f"), Color("#b5bd74")],
	[Color("#564a37"), Color("#94704b"), Color("#d6aa64")],
	[Color("#99654e"), Color("#cea479"), Color("#f0d7ab")],
	[Color("#4f7d3b"), Color("#9cba48"), Color("#dbe77a")],
	[Color("#3c517d"), Color("#6684ac"), Color("#adc2c7")],
	[Color("#9a6359"), Color("#ca9470"), Color("#f0d4a0")],
	[Color("#967659"), Color("#c5a171"), Color("#e8cf94")],
	[Color("#aca4be"), Color("#d9ccd1"), Color("#fff1d6")],
]


static func color_at(kind: int, shade: float) -> Color:
	var ramp: Array = RAMPS[kind]
	var weight: float = clampf(shade, 0.0, 1.0) * 2.0
	var index: int = mini(floori(weight), 1)
	var low: Color = ramp[index]
	return low.lerp(ramp[index + 1], weight - index)
