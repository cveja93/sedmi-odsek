extends Node
## Saves and loads GameState as JSON files in user://saves/<slot>.json.
## (On Linux user:// is ~/.local/share/godot/app_userdata/Sedmi odsek/.)

const SAVE_DIR: String = "user://saves/"


func save_path(slot: String) -> String:
	return SAVE_DIR + slot + ".json"


func has_save(slot: String) -> bool:
	return FileAccess.file_exists(save_path(slot))


func save_game(slot: String = "auto") -> Error:
	var err: Error = DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	if err != OK:
		return err
	var file: FileAccess = FileAccess.open(save_path(slot), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(GameState.to_dict(), "\t"))
	file.close()
	return OK


## Loads a save, reloads its case data and tells the UI to rebuild (EventBus.state_loaded).
func load_game(slot: String = "auto") -> Error:
	if not has_save(slot):
		return ERR_FILE_NOT_FOUND
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path(slot))) != OK or not json.data is Dictionary:
		push_error("Corrupt save '%s': %s" % [slot, json.get_error_message()])
		return ERR_PARSE_ERROR
	var data: Dictionary = json.data
	if int(data.get("version", 0)) != GameState.SAVE_FORMAT_VERSION:
		push_error("Save '%s' has unsupported version %s" % [slot, data.get("version")])
		return ERR_FILE_UNRECOGNIZED
	if not DataDB.load_case(str(data.get("case_id", ""))):
		return ERR_FILE_CORRUPT
	GameState.from_dict(data)
	EventBus.state_loaded.emit()
	return OK


func delete_save(slot: String) -> Error:
	if not has_save(slot):
		return OK
	return DirAccess.remove_absolute(save_path(slot))
