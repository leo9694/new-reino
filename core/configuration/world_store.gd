extends RefCounted

const Settings = preload("res://core/configuration/terrain_settings.gd")
const Seed = preload("res://core/seeds/world_seed.gd")
const State = preload("res://procedural/flora/flora_state.gd")
const FORMAT: int = 1

var root: String


func _init(folder: String = "user://worlds") -> void:
	root = folder
	DirAccess.make_dir_recursive_absolute(root)


func create(settings: Settings) -> String:
	var id: String = Crypto.new().generate_random_bytes(12).hex_encode()
	var directory: String = path_for(id)
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return ""
	var manifest := {"format": FORMAT, "id": id, "recipe": settings.recipe(), "versions": versions(),
			"created": Time.get_datetime_string_from_system(true)}
	return id if State.save(directory.path_join("manifest.dat"), manifest) == OK else ""


func list_worlds() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in DirAccess.get_directories_at(root):
		var item: Dictionary = manifest(id)
		if not item.is_empty():
			result.append(item)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.created > b.created)
	return result


func manifest(id: String) -> Dictionary:
	if not _valid_id(id):
		return {}
	var data: Dictionary = State.load_snapshot(path_for(id).path_join("manifest.dat"))
	if data.get("format") != FORMAT or data.get("id") != id or not data.get("created") is String:
		return {}
	if not data.get("recipe") is Dictionary or not data.get("versions") is Dictionary:
		return {}
	return data


func open(id: String) -> Settings:
	var data: Dictionary = manifest(id)
	if data.is_empty() or data.versions != versions():
		return null
	var settings: Settings = Settings.from_recipe(data.recipe)
	if settings != null:
		settings.world_id = id
	return settings


func find(settings: Settings) -> String:
	for record: Dictionary in list_worlds():
		if record.versions == versions() and record.recipe == settings.recipe():
			return record.id
	return ""


func path_for(id: String) -> String:
	return root.path_join(id) if _valid_id(id) else ""


func select_world(id: String) -> Error:
	return State.save(root.path_join("active.dat"), {"id": id}) if _valid_id(id) else ERR_INVALID_PARAMETER


func last_world() -> Settings:
	var data: Dictionary = State.load_snapshot(root.path_join("active.dat"))
	return open(str(data.get("id", "")))


func save_runtime(id: String, state: Dictionary) -> Error:
	if not _valid_id(id):
		return ERR_INVALID_PARAMETER
	var path: String = path_for(id).path_join("runtime.dat")
	var previous: Dictionary = State.load_snapshot(path)
	if previous.get("format") == FORMAT and previous.get("id") == id and previous.get("runtime") is Dictionary:
		var backup_error: Error = State.save(path + ".backup", previous)
		if backup_error != OK:
			return backup_error
	return State.save(path, {"format": FORMAT, "id": id, "runtime": state})


func load_runtime(id: String) -> Dictionary:
	if not _valid_id(id):
		return {}
	var path: String = path_for(id).path_join("runtime.dat")
	for candidate: String in [path, path + ".backup"]:
		var data: Dictionary = State.load_snapshot(candidate)
		if data.get("format") == FORMAT and data.get("id") == id and data.get("runtime") is Dictionary:
			return data.runtime
	return {}


static func versions() -> Dictionary:
	return {"geography": Seed.WORLD_GEOGRAPHY_VERSION, "landscape": Seed.LANDSCAPE_VERSION,
			"vegetation": Seed.VEGETATION_VERSION, "flora": Seed.FLORA_VERSION,
			"hydrology": Seed.HYDROLOGY_VERSION, "rivers": Seed.HYDROLOGY_CHANNEL_VERSION,
			"river_sections": Seed.HYDROLOGY_SECTION_VERSION}


static func _valid_id(id: String) -> bool:
	return id.length() == 24 and id.is_valid_hex_number(false)
