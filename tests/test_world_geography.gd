extends SceneTree

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Field = preload("res://procedural/terrain/world_field.gd")
const Geography = preload("res://procedural/terrain/world_geography.gd")
const Store = preload("res://core/configuration/world_store.gd")
const Clock = preload("res://core/time/world_time.gd")
const Hydrology = preload("res://procedural/hydrology/hydrology_manager.gd")
const Overview = preload("res://procedural/terrain/world_overview.gd")
const WaterMap = preload("res://procedural/hydrology/minimap_water.gd")


func _initialize() -> void:
	var good: bool = Settings.new().width_km == 64 and Settings.new().length_km == 64
	for size: int in [4, 16, 64, 128]:
		good = _verify_envelope(size) and good
	good = _verify_saves() and good
	good = _verify_water_map() and good
	var small := Settings.new()
	small.width_km = 4
	small.length_km = 4
	var atlas: Overview = Overview.build(small)
	good = good and atlas.maps.size() == 8 and atlas.area_land_km2 > 4.0 and atlas.area_sea_km2 > 4.0
	print("Geografia e saves: %d falhas." % int(not good))
	quit(int(not good))


func _verify_water_map() -> bool:
	var hydro := Hydrology.new()
	var region := Hydrology.Region.new()
	region.side = 4
	region.step_m = 8.0
	region.heights.resize(16)
	region.lake_levels.resize(16)
	region.lake_levels.fill(2.0)
	var lake := Hydrology.Depressions.Lake.new()
	lake.cells = PackedInt32Array([4, 5, 9])
	lake.level = 2.0
	lake.volume_m3 = 30.0
	lake.capacity_m3 = 30.0
	region.lakes.append(lake)
	var river := Hydrology.Region.Rivers.Reach.new()
	river.stations = PackedVector2Array([Vector2(2, 7), Vector2(14, 7), Vector2(30, 22)])
	river.discharge = 1.0
	region.reaches.append(river)
	hydro.cache.publish(region)
	var map := WaterMap.new()
	var bounds := Rect2(8.0, 0.0, 24.0, 25.0)
	map.refresh(hydro, bounds)
	var clipped: PackedVector2Array = WaterMap.clip_segment(map.rivers[0], map.rivers[1], bounds)
	var good: bool = map.rivers.size() == 4 and map.lakes.size() == 2
	good = good and clipped == PackedVector2Array([Vector2(8, 7), Vector2(14, 7)])
	hydro.runoff = 0.0
	lake.volume_m3 = 0.0
	map.refresh(hydro, bounds)
	return good and map.rivers.is_empty() and map.lakes.is_empty()


func _verify_envelope(size: int) -> bool:
	var settings := Settings.new()
	settings.width_km = size
	settings.length_km = size
	var field := Field.new(settings)
	var repeat := Field.new(settings)
	var different: Settings = Settings.from_recipe(settings.recipe())
	different.world_seed += 31
	var other := Field.new(different)
	var half: float = size * 500.0
	var good: bool = field.geography.half_extent == Vector2.ONE * half
	good = good and field.geography.contains(field.geography.clamp_point(Vector2(half, -half)))
	good = good and not field.geography.contains_chunk(Vector2i(ceili(half / 64.0), 0))
	good = good and not field.geography.contains_chunk(Vector2i(floori(-half / 64.0) - 1, 0))
	var differences: int = 0
	var coast: bool = false
	for z: int in range(-12, 13):
		var shore: float = field.height(half - 1.0, half * z / 13.0)
		good = good and shore < Geography.SEA_LEVEL
		for x: int in range(-12, 13):
			var px: float = half * x / 13.0
			var pz: float = half * z / 13.0
			var height: float = field.height(px, pz)
			good = good and height == repeat.height(px, pz) and is_finite(height)
			differences += int(absf(other.height(px, pz) - height) > 0.1)
			coast = coast or absf(height - Geography.SEA_LEVEL) < 3.0
	return good and differences > 180 and coast and field.height(0.0, 0.0) > Geography.SEA_LEVEL


func _verify_saves() -> bool:
	var folder: String = "user://geography_test_%d" % OS.get_process_id()
	var store := Store.new(folder)
	var settings := Settings.new()
	var first: String = store.create(settings)
	var second: String = store.create(settings)
	var clock := Clock.new()
	clock.advance(3600)
	var good: bool = first != second and not first.is_empty() and not second.is_empty()
	good = good and store.save_runtime(first, {"clock": clock.snapshot()}) == OK
	good = good and store.save_runtime(first, {"clock": {"minute": 7}}) == OK
	good = good and store.load_runtime(second).is_empty() and store.open(first).recipe() == store.open(second).recipe()
	good = good and store.select_world(first) == OK and store.last_world().world_id == first
	good = good and store.open("../outside") == null
	DirAccess.remove_absolute(store.path_for(first).path_join("runtime.dat"))
	good = good and store.load_runtime(first).get("clock", {}) == clock.snapshot()
	good = _verify_water(store.path_for(first), settings) and good
	for id: String in DirAccess.get_directories_at(folder):
		var directory: String = folder.path_join(id)
		for file: String in DirAccess.get_files_at(directory):
			DirAccess.remove_absolute(directory.path_join(file))
		DirAccess.remove_absolute(directory)
	DirAccess.remove_absolute(folder.path_join("active.dat"))
	DirAccess.remove_absolute(folder)
	return good


func _verify_water(folder: String, settings: Settings) -> bool:
	var hydro := Hydrology.new()
	hydro.configure(settings)
	hydro.set_runtime(720, folder, {})
	hydro.advance_logical(735)
	hydro.advance_logical(735)
	var reached: bool = hydro.simulated_s == 900.0
	var region := Hydrology.Region.new()
	region.side = 32
	var lake := Hydrology.Depressions.Lake.new()
	lake.capacity_m3 = 150.0
	lake.volume_m3 = 40.0
	region.lakes.append(lake)
	hydro._publish(region)
	region.lake_revision += 1
	hydro.flush()
	var saved: Dictionary = hydro.snapshot()
	hydro.close()
	var reopened := Hydrology.new()
	reopened.configure(settings)
	reopened.set_runtime(735, folder, saved)
	lake.volume_m3 = 140.0
	reopened._publish(region)
	reopened.advance_logical(735)
	reached = reached and reopened.simulated_s == 900.0 and lake.volume_m3 == 40.0
	reopened.close()
	return reached
