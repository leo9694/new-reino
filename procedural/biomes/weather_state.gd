extends RefCounted

enum Event { CLEAR, RAINY, DRY, DROUGHT, STORM, HEAT, COLD, GALE, MIST }

const VISIBLE_RAIN: float = 0.065

const EVENT_NAMES: Array[String] = ["Sem evento", "Período chuvoso", "Estiagem", "Seca prolongada",
		"Tempestade", "Onda de calor", "Período frio", "Ventos fortes", "Neblina"]

var temperature: float
var moisture: float
var rain: float
var pressure: float
var cloud: float
var evaporation: float
var sunlight: float
var coast: float
var wind := Vector2.ZERO
var rain_mean: float
var event: Event = Event.CLEAR
var intensity: float
var event_start: int
var event_length: int
var event_radius: float
var annual: float
var daylight_hours: float


func rain_factor() -> float:
	return clampf(rain * 1.8 + rain_mean * 0.55, 0.0, 4.0)


func has_visible_rain() -> bool:
	return rain >= VISIBLE_RAIN
