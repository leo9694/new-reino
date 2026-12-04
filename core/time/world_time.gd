extends RefCounted

signal minute_changed(previous: int, current: int)
signal day_changed(previous: int, current: int)

const MINUTES_PER_DAY: int = 1440
const DEFAULT_DAY_SECONDS: float = 1800.0
const FORMAT: int = 1
const MAX_MINUTE: int = 525600000

var minute: int = 720
var seconds_per_day: float = DEFAULT_DAY_SECONDS
var speed: float = 1.0
var paused: bool
var days_per_month: int = 30
var months_per_year: int = 12
var _fraction: float


func tick(fixed_seconds: float) -> void:
	if paused or fixed_seconds <= 0.0 or minute >= MAX_MINUTE:
		return
	_fraction += fixed_seconds * speed * MINUTES_PER_DAY / maxf(1.0, seconds_per_day)
	var whole: int = floori(_fraction + 0.000000001)
	if whole > 0:
		_fraction = maxf(0.0, _fraction - whole)
		advance(whole)


func advance(minutes: int) -> void:
	if minutes <= 0 or minute >= MAX_MINUTE:
		return
	var previous: int = minute
	var previous_day: int = day()
	minute += mini(minutes, MAX_MINUTE - minute)
	minute_changed.emit(previous, minute)
	if day() != previous_day:
		day_changed.emit(previous_day, day())


@warning_ignore("integer_division")
func day() -> int:
	return minute / MINUTES_PER_DAY


func hour() -> float:
	return (posmod(minute, MINUTES_PER_DAY) + _fraction) / 60.0


@warning_ignore("integer_division")
func time_label() -> String:
	return "%02d:%02d" % [posmod(minute, MINUTES_PER_DAY) / 60, minute % 60]


@warning_ignore("integer_division")
func label() -> String:
	var month: int = day() / days_per_month
	return "%02d/%02d/%04d · %s" % [day() % days_per_month + 1, month % months_per_year + 1,
			month / months_per_year + 1, time_label()]


func snapshot() -> Dictionary:
	return {"format": FORMAT, "minute": minute, "fraction": _fraction, "day_seconds": seconds_per_day,
			"days_per_month": days_per_month, "months_per_year": months_per_year, "speed": speed, "paused": paused}


func restore(data: Dictionary) -> bool:
	if data.get("format") != FORMAT or not data.get("minute") is int or data.minute < 0 or data.minute > MAX_MINUTE:
		return false
	minute = data.minute
	_fraction = clampf(float(data.get("fraction", 0.0)), 0.0, 0.999999)
	seconds_per_day = clampf(float(data.get("day_seconds", DEFAULT_DAY_SECONDS)), 60.0, 86400.0)
	days_per_month = clampi(int(data.get("days_per_month", 30)), 1, 100)
	months_per_year = clampi(int(data.get("months_per_year", 12)), 1, 24)
	speed = clampf(float(data.get("speed", 1.0)), 1.0, 600.0)
	paused = data.get("paused", false) == true
	return true
