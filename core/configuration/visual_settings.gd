extends RefCounted

enum Profile { ULTRA, LIGHT, BALANCED, HIGH }

const PROFILE_NAMES: Array[String] = ["Ultra Leve", "Leve", "Equilibrado", "Alto"]
const RESOLUTION_HEIGHTS: Array[int] = [540, 720, 900, 1080]
const RESOLUTION_NAMES: Array[String] = ["540p", "720p", "900p", "1080p"]
const DEFAULT_RADIUS: int = 3

var profile: Profile = Profile.LIGHT
var radius: int = DEFAULT_RADIUS
var height: int = 720
var trees: float = 1.0
var shrubs: float = 1.0
var flowers: float = 1.0
var grass: float = 1.0
var rocks: float = 1.0
var near_detail: float = 16.0
var far_detail: float = 65.0
var shadows: bool = true
var contact_shadows: bool = true
var shadow_distance: float = 34.0
var shadow_intensity: float = 0.67
var shadow_softness: float = 0.62
var shadow_quality: Profile = Profile.LIGHT
var compare_without_shadows: bool = false
var vegetation: bool = true
var secondary_vegetation: bool = true
var lod: bool = true


func apply_profile(next: Profile) -> void:
	profile = next
	shadow_quality = next
	contact_shadows = true
	shadow_intensity = 0.67
	shadow_softness = 0.62
	compare_without_shadows = false
	radius = DEFAULT_RADIUS
	trees = 1.0
	shrubs = 1.0
	flowers = 1.0
	grass = 1.0
	rocks = 1.0
	height = RESOLUTION_HEIGHTS[next]
	near_detail = [8.0, 16.0, 22.0, 38.0][next]
	far_detail = [62.0, 65.0, 82.0, 116.0][next]
	match next:
		Profile.ULTRA:
			shadow_distance = 22.0
			shadows = false
		Profile.LIGHT:
			shadow_distance = 34.0
			shadows = true
		Profile.BALANCED:
			shadow_distance = 68.0
			shadow_softness = 0.72
			shadows = true
		Profile.HIGH:
			shadow_distance = 86.0
			shadow_softness = 0.78
			shadows = true


func dynamic_shadows() -> bool:
	return shadows and not compare_without_shadows and shadow_intensity > 0.0


func visible_contacts() -> bool:
	return contact_shadows and not compare_without_shadows and shadow_intensity > 0.0


func contact_horizon() -> float:
	return [54.0, 72.0, 106.0, 116.0][profile]
