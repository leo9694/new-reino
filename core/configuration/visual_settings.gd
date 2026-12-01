extends RefCounted

enum Profile { ULTRA, LIGHT, BALANCED }

const PROFILE_NAMES: Array[String] = ["Ultra Leve", "Leve", "Equilibrado"]

var profile: Profile = Profile.LIGHT
var radius: int = 2
var height: int = 720
var trees: float = 0.88
var shrubs: float = 0.74
var flowers: float = 0.68
var grass: float = 0.58
var rocks: float = 0.85
var near_detail: float = 22.0
var far_detail: float = 82.0
var shadows: bool = false
var vegetation: bool = true
var secondary_vegetation: bool = true
var lod: bool = true


func apply_profile(next: Profile) -> void:
	profile = next
	match next:
		Profile.ULTRA:
			radius = 1
			height = 720
			trees = 0.69
			shrubs = 0.51
			flowers = 0.46
			grass = 0.27
			rocks = 0.67
			shadows = false
		Profile.LIGHT:
			radius = 2
			height = 720
			trees = 0.88
			shrubs = 0.74
			flowers = 0.68
			grass = 0.58
			rocks = 0.85
			shadows = false
		Profile.BALANCED:
			radius = 3
			height = 900
			trees = 1.0
			shrubs = 1.0
			flowers = 1.0
			grass = 1.0
			rocks = 1.0
			shadows = true
