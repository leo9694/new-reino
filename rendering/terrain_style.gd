extends RefCounted

const Math = preload("res://core/mathematics/world_math.gd")

const MEADOW_DARK := Color("#51784a")
const MEADOW_LIGHT := Color("#a3aa65")
const RIDGE := Color("#b9b17c")
const SOIL := Color("#9a825e")
const STONE := Color("#7f8374")
const SKY_TOP := Color("#3b78b5")
const SKY_HORIZON := Color("#b6d3de")
const HAZE := Color("#bfd1cf")
const SUN := Color("#ffe0b1")


static func ground_color(height: float, up: float, tint: float, amplitude: float) -> Color:
	var grass: Color = MEADOW_DARK.lerp(MEADOW_LIGHT, tint)
	var high: float = Math.smooth_range(height, amplitude * 0.10, amplitude * 0.75)
	var slope: float = 1.0 - up
	var soil_weight: float = Math.smooth_range(slope, 0.045, 0.24)
	var rock_weight: float = Math.smooth_range(slope, 0.22, 0.52)
	return grass.lerp(RIDGE, high * 0.65).lerp(SOIL, soil_weight * 0.85).lerp(STONE, rock_weight)


static func configure(environment: Environment, sun: DirectionalLight3D) -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = SKY_TOP
	sky_material.sky_horizon_color = SKY_HORIZON
	sky_material.ground_bottom_color = HAZE
	sky_material.ground_horizon_color = SKY_HORIZON
	sky_material.sun_angle_max = 8.0
	environment.sky = Sky.new()
	environment.sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#c8d8ef")
	environment.ambient_light_energy = 0.68
	environment.fog_enabled = true
	environment.fog_light_color = HAZE
	environment.fog_density = 0.002
	environment.fog_sky_affect = 0.0
	sun.light_color = SUN
	sun.light_energy = 0.82
	sun.rotation_degrees = Vector3(-36.0, -42.0, 0.0)
