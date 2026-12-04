extends RefCounted

const Clock = preload("res://core/time/world_time.gd")
const NAMES: Array[String] = ["Primavera", "Verão", "Outono", "Inverno"]


static func progress(minute: int, year_days: int) -> float:
	var period: int = maxi(year_days, 1) * Clock.MINUTES_PER_DAY
	return float(posmod(minute, period)) / period


static func label(annual: float) -> String:
	return NAMES[posmod(floori(annual * NAMES.size()), NAMES.size())]


static func heat(annual: float) -> float:
	return cos((annual - 0.38) * TAU)


static func wet(annual: float, maritime: float, humidity: float) -> float:
	var phase: float = lerpf(0.43, 0.18, humidity) + maritime * 0.08
	return cos((annual - phase) * TAU) * lerpf(0.94, 0.54, maritime)


static func solar_lift(annual: float, latitude: float) -> float:
	return heat(annual) * (0.10 + absf(latitude) * 0.085)


static func day_length(annual: float, latitude: float) -> float:
	return 24.0 * acos(clampf(-solar_lift(annual, latitude) / 0.59, -1.0, 1.0)) / PI
